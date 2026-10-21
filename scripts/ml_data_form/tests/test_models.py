import numpy as np
import pytest
import torch

from mldf import models as M
from mldf import train as T
from mldf.data import Split

TARGET = 20000


def _batch(b=7, n=10, seed=0):
    g = torch.Generator().manual_seed(seed)
    conc = torch.rand(b, n, generator=g) * 2 + 0.05
    time = torch.sort(torch.rand(b, n, generator=g) * 24, dim=1).values
    mask = torch.rand(b, n, generator=g) > 0.4
    mask[0] = False                                      # an empty profile
    return conc, time, mask


def _records(conc, time, mask, extra_pad=0):
    ln = mask.sum(1)
    L = max(int(ln.max()), 1) + extra_pad
    tok = torch.zeros(conc.shape[0], L, 2); rm = torch.zeros(conc.shape[0], L, dtype=torch.bool)
    for i in range(conc.shape[0]):
        k = int(ln[i]); tok[i, :k, 0] = time[i][mask[i]]; tok[i, :k, 1] = conc[i][mask[i]]; rm[i, :k] = True
    return tok, rm


def test_parameter_counts_match_within_five_percent():
    counts = {a: M.n_params(M.ARMS[a](M.width_for(a, TARGET))) for a in M.ARMS}
    assert max(counts.values()) / min(counts.values()) < 1.05, counts


def test_masked_entries_and_padding_do_not_matter():
    conc, time, mask = _batch()
    tok, rm = _records(conc, time, mask)
    tokp, rmp = _records(conc, time, mask, extra_pad=5)
    torch.manual_seed(1)
    for arm in M.ARMS:
        m = M.ARMS[arm](24).eval()
        b = {"conc": conc, "time": time, "mask": mask, "rec": tok, "rec_mask": rm,
             "ctx_conc": conc.flip(0), "ctx_time": time.flip(0), "ctx_mask": mask.flip(0),
             "ctx_rec": tok.flip(0), "ctx_rec_mask": rm.flip(0), "ctx_flag": mask.flip(0).any(1).float()}
        out = m(b)
        pert = dict(b); pert["conc"] = torch.where(mask, conc, torch.full_like(conc, 99.0))
        pert["time"] = torch.where(mask, time, torch.full_like(time, -5.0))
        pert["ctx_conc"] = torch.where(mask.flip(0), conc.flip(0), torch.full_like(conc, 77.0))
        assert torch.allclose(out, m(pert), atol=1e-6), arm
        padded = dict(b, rec=tokp, rec_mask=rmp, ctx_rec=tokp.flip(0), ctx_rec_mask=rmp.flip(0))
        assert torch.allclose(out, m(padded), atol=1e-6), arm


def test_set_encoders_are_order_invariant():
    conc, time, mask = _batch(seed=3)
    tok, rm = _records(conc, time, mask)
    m = M.P1(24).eval()
    perm = torch.randperm(tok.shape[1], generator=torch.Generator().manual_seed(0))
    # records are left-aligned; permute within the valid records of every profile
    ptok = tok.clone()
    for i in range(tok.shape[0]):
        k = int(rm[i].sum())
        if k > 1:
            ptok[i, :k] = tok[i, :k][torch.randperm(k, generator=torch.Generator().manual_seed(i))]
    assert torch.allclose(m({"rec": tok, "rec_mask": rm}), m({"rec": ptok, "rec_mask": rm}), atol=1e-6)


def test_training_is_deterministic_by_seed():
    from mldf.data import build_split
    from pathlib import Path
    import tempfile
    work = Path(tempfile.mkdtemp())
    tr = build_split(60, 0.5, 4, "tr", work); va = build_split(30, 0.5, 4, "va", work)
    st = T.standardize(tr); ttr, tva = T.Tensors(tr), T.Tensors(va)
    outs = []
    for _ in range(2):
        model, _ = T.train_arm("T2", 24, ttr, tva, st, lr=3e-3, wd=0.0, order_seed=5, init_seed=9, epochs=3)
        outs.append(T.predict(model, "T2", tva, st))
    assert np.array_equal(outs[0], outs[1])
