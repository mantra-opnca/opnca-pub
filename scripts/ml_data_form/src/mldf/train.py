"""Batching of the two forms and the shared training loop (Adam, MSE on standardized log targets, early stopping)."""
from __future__ import annotations

import copy
import time as _time
from dataclasses import dataclass

import numpy as np
import torch
from torch.nn.utils.rnn import pad_sequence

from . import models as M
from . import sim
from .data import Split


@dataclass
class Stats:
    mean: np.ndarray
    std: np.ndarray


class Tensors:
    """Float32 tensors of a split, indexed by profile number j = s * P + p (the other period is j ^ 1)."""

    def __init__(self, split: Split):
        s, p, n = split.conc.shape
        assert p == 2
        self.split = split
        self.conc = torch.from_numpy(split.conc.reshape(s * p, n).astype(np.float32))
        self.time = torch.from_numpy(split.time.reshape(s * p, n).astype(np.float32))
        self.mask = torch.from_numpy(split.mask.reshape(s * p, n))
        self.y = torch.from_numpy(split.y.reshape(s * p, -1).astype(np.float32))
        self.records = [split.records[i][j] for i in range(s) for j in range(p)]
        self.n = s * p

    def tensor_batch(self, idx: np.ndarray, context: bool) -> dict:
        i = torch.from_numpy(idx)
        b = {"conc": self.conc[i], "time": self.time[i], "mask": self.mask[i]}
        if context:
            o = torch.from_numpy(idx ^ 1)
            b.update(ctx_conc=self.conc[o], ctx_time=self.time[o], ctx_mask=self.mask[o],
                     ctx_flag=self.mask[o].any(1).float())
        return b

    def _pad(self, ids: np.ndarray) -> tuple[torch.Tensor, torch.Tensor]:
        seqs, lens = [], []
        for j in ids:
            t, c = self.records[j]
            seqs.append(torch.from_numpy(np.stack([t, c], -1).astype(np.float32)) if len(t) else torch.zeros((1, 2)))
            lens.append(len(t))
        tok = pad_sequence(seqs, batch_first=True)
        mask = torch.arange(tok.shape[1]).unsqueeze(0) < torch.tensor(lens).unsqueeze(1)
        return tok, mask

    def record_batch(self, idx: np.ndarray, context: bool) -> dict:
        tok, mask = self._pad(idx)
        b = {"rec": tok, "rec_mask": mask}
        if context:
            ctok, cmask = self._pad(idx ^ 1)
            b.update(ctx_rec=ctok, ctx_rec_mask=cmask, ctx_flag=cmask.any(1).float())
        return b

    def batch(self, arm: str, idx: np.ndarray) -> dict:
        ctx = arm in M.CONTEXT_ARMS
        return self.record_batch(idx, ctx) if arm in ("P1", "P2") else self.tensor_batch(idx, ctx)


def masked_mse(pred: torch.Tensor, y: torch.Tensor) -> torch.Tensor:
    ok = torch.isfinite(y)
    d = torch.where(ok, pred - torch.where(ok, y, torch.zeros_like(y)), torch.zeros_like(y))
    return (d ** 2).sum() / ok.sum().clamp(min=1)


def standardize(split: Split) -> Stats:
    flat = split.y.reshape(-1, split.y.shape[-1])
    return Stats(np.nanmean(flat, axis=0), np.nanstd(flat, axis=0))


def _scaled(tr: Tensors, st: Stats) -> torch.Tensor:
    return (tr.y - torch.from_numpy(st.mean.astype(np.float32))) / torch.from_numpy(st.std.astype(np.float32))


@torch.no_grad()
def predict(model: torch.nn.Module, arm: str, tr: Tensors, st: Stats, batch_size: int = 1024) -> np.ndarray:
    model.eval()
    out = []
    for a in range(0, tr.n, batch_size):
        idx = np.arange(a, min(a + batch_size, tr.n))
        out.append(model(tr.batch(arm, idx)).numpy())
    z = np.concatenate(out)
    return np.exp(z * st.std + st.mean)          # back to the metric scale


def train_arm(arm: str, h: int, tr: Tensors, va: Tensors, st: Stats, *, lr: float, wd: float, order_seed: int,
              init_seed: int, epochs: int = 150, patience: int = 15, batch: int = 128) -> tuple[torch.nn.Module, dict]:
    torch.manual_seed(init_seed)
    model = M.ARMS[arm](h)
    opt = torch.optim.Adam(model.parameters(), lr=lr, weight_decay=wd)
    ytr, yva = _scaled(tr, st), _scaled(va, st)
    order = np.random.default_rng(order_seed)
    best, best_state, bad, hist = np.inf, None, 0, []
    for ep in range(epochs):
        model.train()
        perm = order.permutation(tr.n)
        for a in range(0, tr.n, batch):
            idx = perm[a:a + batch]
            opt.zero_grad()
            loss = masked_mse(model(tr.batch(arm, idx)), ytr[torch.from_numpy(idx)])
            loss.backward(); opt.step()
        model.eval()
        with torch.no_grad():
            vl = float(masked_mse(torch.cat([model(va.batch(arm, np.arange(a, min(a + 1024, va.n))))
                                             for a in range(0, va.n, 1024)]), yva))
        hist.append(vl)
        if vl < best - 1e-6:
            best, best_state, bad = vl, copy.deepcopy(model.state_dict()), 0
        else:
            bad += 1
            if bad >= patience:
                break
    model.load_state_dict(best_state)
    return model, {"val_loss": best, "epochs": len(hist), "history": hist}


def errors(pred: np.ndarray, split: Split) -> dict:
    """Relative errors of the predicted metrics against the opnca labels of the full profiles."""
    lab = np.exp(split.y.reshape(-1, split.y.shape[-1]))
    rel = pred / lab - 1.0
    out = {}
    for k, name in enumerate(["auclast", "cmax", "half_life"]):
        r = rel[:, k][np.isfinite(rel[:, k])]
        out[name] = {"mdae": float(np.median(np.abs(r))), "bias": float(np.median(r)),
                     "p90": float(np.quantile(np.abs(r), 0.9)), "n": int(len(r))}
    return out
