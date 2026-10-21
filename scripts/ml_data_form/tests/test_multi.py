from pathlib import Path
import tempfile

import numpy as np
import torch

from mldf import models as M
from mldf import multi as X
from mldf import train as T


def test_context_is_the_other_occasions_of_the_same_subject_and_exchangeable():
    work = Path(tempfile.mkdtemp())
    sp = X.build_split_p(40, 0.5, 4, "t", work, periods=3)
    mt = X.MultiTensors(sp)
    idx = np.arange(12)
    o = mt.others(idx)
    assert o.shape == (12, 2)
    for j, row in zip(idx, o):
        assert set(row) == {(j // 3) * 3 + q for q in range(3)} - {j}
    # parameter counts of the two forms are matched by width, and the encoders are exchangeable in the other occasions
    torch.manual_seed(0)
    for arm in ("TJ", "PJ"):
        m = M.ARMS[arm](24).eval()
        b = mt.batch(arm, idx)
        out = m(b)
        perm = {k: (v.flip(1) if k.startswith("ctx_") else v) for k, v in b.items()}
        assert torch.allclose(out, m(perm), atol=1e-6), arm


def test_tensor_and_records_context_carry_the_same_information():
    work = Path(tempfile.mkdtemp())
    sp = X.build_split_p(30, 0.5, 4, "t2", work, periods=4)
    mt = X.MultiTensors(sp)
    idx = np.arange(0, 40, 3)
    bt, br = mt.batch("TJ", idx), mt.batch("PJ", idx)
    # same number of usable context samples per profile in both forms
    assert np.array_equal(bt["ctx_mask"].sum((1, 2)).numpy(), br["ctx_rec_mask"].sum((1, 2)).numpy())
    assert np.array_equal(bt["ctx_flag"].numpy(), br["ctx_flag"].numpy())
    counts = {a: M.n_params(M.ARMS[a](M.width_for(a, 20000))) for a in ("T1b", "TJ", "PJ")}
    assert max(counts.values()) / min(counts.values()) < 1.05, counts
