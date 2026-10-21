"""Multi-occasion extension (PROTOCOL.md, addendum): P occasions per subject, context = all of the subject's other profiles.

  T1b  tensor tokens, the profile alone (baseline, as before)
  TJ   tensor [subject, period, slot]: shared set encoder per period, masked mean over the other periods (the period axis)
  PJ   profile-wise: shared record encoder per profile, the other profiles found by an explicit key lookup, masked mean over them

TJ and PJ are the generalization of T2b and P2 to any number of occasions; for P = 2 they coincide with them.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
import torch
from torch import nn
from torch.nn.utils.rnn import pad_sequence

from . import models as M
from . import opnca_io as oi
from . import sim
from . import train as T
from .data import POST, Split, TARGETS


def build_split_p(n_subjects: int, ior_ratio: float, k: int, role: str, workdir: Path, periods: int, master="0") -> Split:
    ds = sim.simulate(n_subjects, ior_ratio, k, master, role, periods=periods)
    tag = f"{role}_r{ior_ratio}_k{k}_n{n_subjects}_p{periods}_m{master}"
    lab = oi.labels(ds, workdir, f"truth_{tag}")
    ten = oi.tensors(ds, workdir, tag)
    s, p, _ = ds.truth.shape
    y = np.log(lab[TARGETS].to_numpy(dtype=float)).reshape(s, p, len(TARGETS))
    conc, time, mask = ten["concentration"][..., POST], ten["actual_time"][..., POST], ten["usable"][..., POST]
    records = [[(time[i, j][mask[i, j]], conc[i, j][mask[i, j]]) for j in range(p)] for i in range(s)]
    return Split(conc, time, mask, y, ds, lab, records)


class MultiTensors(T.Tensors):
    """Float32 tensors of a P-occasion split; profile j = s * P + p, the other profiles of the subject are s * P + q (q != p)."""

    def __init__(self, split: Split):
        s, p, n = split.conc.shape
        self.P = p
        self.split = split
        self.conc = torch.from_numpy(split.conc.reshape(s * p, n).astype(np.float32))
        self.time = torch.from_numpy(split.time.reshape(s * p, n).astype(np.float32))
        self.mask = torch.from_numpy(split.mask.reshape(s * p, n))
        self.y = torch.from_numpy(split.y.reshape(s * p, -1).astype(np.float32))
        self.records = [split.records[i][j] for i in range(s) for j in range(p)]
        self.n = s * p

    def others(self, idx: np.ndarray) -> np.ndarray:
        """[B, P-1] indices of the other profiles of each profile's subject (the lookup of the profile-wise join)."""
        p = idx % self.P; base = idx - p
        offs = np.array([[q for q in range(self.P) if q != pp] for pp in range(self.P)])
        return base[:, None] + offs[p]

    def _pad_many(self, ids: np.ndarray) -> tuple[torch.Tensor, torch.Tensor]:
        """ids [B, Q] -> records [B, Q, L, 2] and mask [B, Q, L], padded per batch to the longest record list."""
        flat = ids.reshape(-1)
        seqs = [torch.from_numpy(np.stack([t, c], -1).astype(np.float32)) if len(t) else torch.zeros((1, 2))
                for t, c in (self.records[j] for j in flat)]
        lens = torch.tensor([len(self.records[j][0]) for j in flat])
        tok = pad_sequence(seqs, batch_first=True)
        mask = torch.arange(tok.shape[1]).unsqueeze(0) < lens.unsqueeze(1)
        return tok.reshape(*ids.shape, *tok.shape[1:]), mask.reshape(*ids.shape, -1)

    def batch(self, arm: str, idx: np.ndarray) -> dict:
        if arm == "T1b":
            return self.tensor_batch(idx, False)
        o = self.others(idx)
        if arm == "TJ":
            i, oo = torch.from_numpy(idx), torch.from_numpy(o)
            cm = self.mask[oo]
            return {"conc": self.conc[i], "time": self.time[i], "mask": self.mask[i], "ctx_conc": self.conc[oo],
                    "ctx_time": self.time[oo], "ctx_mask": cm, "ctx_flag": cm.any(-1).float()}
        tok, mask = self._pad(idx)
        ctok, cmask = self._pad_many(o)
        return {"rec": tok, "rec_mask": mask, "ctx_rec": ctok, "ctx_rec_mask": cmask, "ctx_flag": cmask.any(-1).float()}


def _pool(e_o: torch.Tensor, f: torch.Tensor) -> tuple[torch.Tensor, torch.Tensor]:
    c = (e_o * f.unsqueeze(-1)).sum(1) / f.sum(1, keepdim=True).clamp(min=1)
    return c, (f.sum(1, keepdim=True) > 0).float()


class TJ(nn.Module):
    def __init__(self, h: int):
        super().__init__()
        self.enc = M.SetEncoder(2 + M.N_SLOTS, h); self.head = M.head(2 * h + 1, h)

    def forward(self, b: dict) -> torch.Tensor:
        e = self.enc(M.slot_tokens(b["conc"], b["time"], b["mask"]), b["mask"])
        bsz, q, n = b["ctx_conc"].shape
        co, ct, cm = (b[k].reshape(bsz * q, n) for k in ("ctx_conc", "ctx_time", "ctx_mask"))
        e_o = self.enc(M.slot_tokens(co, ct, cm), cm).reshape(bsz, q, -1)
        c, flag = _pool(e_o, b["ctx_flag"])
        return self.head(torch.cat([e, c, flag], dim=-1))


class PJ(nn.Module):
    def __init__(self, h: int):
        super().__init__()
        self.enc = M.SetEncoder(2, h); self.head = M.head(2 * h + 1, h)

    def forward(self, b: dict) -> torch.Tensor:
        e = self.enc(M.record_tokens(b["rec"], b["rec_mask"]), b["rec_mask"])
        bsz, q, length, _ = b["ctx_rec"].shape
        tok, cm = b["ctx_rec"].reshape(bsz * q, length, 2), b["ctx_rec_mask"].reshape(bsz * q, length)
        e_o = self.enc(M.record_tokens(tok, cm), cm).reshape(bsz, q, -1)
        c, flag = _pool(e_o, b["ctx_flag"])
        return self.head(torch.cat([e, c, flag], dim=-1))


M.ARMS["TJ"], M.ARMS["PJ"] = TJ, PJ
M.CONTEXT_ARMS.update({"TJ", "PJ"})
