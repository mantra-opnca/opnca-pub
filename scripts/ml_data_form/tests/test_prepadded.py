from pathlib import Path
import tempfile

import numpy as np

from mldf import models as M
from mldf import train as T
from mldf.data import build_split
from mldf.prepadded import PrePadded


def test_prepadded_arms_train_the_same_models_as_ragged_records():
    work = Path(tempfile.mkdtemp())
    tr = build_split(80, 0.5, 4, "tr", work); va = build_split(40, 0.5, 4, "va", work)
    st = T.standardize(tr)
    for ragged, padded in (("P1", "P1p"), ("P2", "P2p")):
        a_tr, a_va = T.Tensors(tr), T.Tensors(va)
        b_tr, b_va = PrePadded(tr), PrePadded(va)
        h = M.width_for(ragged, 20000)
        ma, ia = T.train_arm(ragged, h, a_tr, a_va, st, lr=3e-3, wd=1e-5, order_seed=3, init_seed=4, epochs=5)
        mb, ib = T.train_arm(padded, h, b_tr, b_va, st, lr=3e-3, wd=1e-5, order_seed=3, init_seed=4, epochs=5)
        pa, pb = T.predict(ma, ragged, a_va, st), T.predict(mb, padded, b_va, st)
        assert ia["epochs"] == ib["epochs"] and np.allclose(pa, pb, rtol=1e-5, atol=1e-6), ragged
