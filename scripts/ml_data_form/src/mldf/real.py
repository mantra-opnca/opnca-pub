"""Real data: mavoglurant (validation/ml/public_datasets/mavoglurant), IV infusion, 120 subjects, 78 with two occasions.

The full profiles (11 to 15 samples) are sparsified to K randomly chosen samples; labels are the opnca metrics of the full
observed profiles, dose-normalized. Tensor form: the tensors of `opnca tensors` over the sample positions of the full profile
(unselected positions flagged missing, padded positions structural); profile-wise form: the K records. Subjects with one
occasion have no context (flag 0). Folds are grouped by subject.
"""
from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

import numpy as np
import pandas as pd
import torch

from . import models as M
from . import opnca_io as oi
from . import sim
from . import train as T

SRC = Path("/Users/jprybylski/opnca/validation/ml/public_datasets/mavoglurant/opnca_input.csv")
S_SLOTS = 15
DOSE_REF = 25.0


@dataclass
class Real:
    frame: pd.DataFrame            # full profiles, long
    pids: list                     # profile ids in row order
    subject: np.ndarray            # [N]
    occasion: np.ndarray           # [N]
    partner: np.ndarray            # [N] index of the subject's other profile or -1
    y: np.ndarray                  # [N, 3] log dose-normalized labels (auclast, cmax, half_life)
    t_full: np.ndarray             # [N, S_SLOTS]
    c_full: np.ndarray             # [N, S_SLOTS] dose-normalized
    n_full: np.ndarray             # [N]


def load(work: Path) -> Real:
    f = pd.read_csv(SRC)
    f = f.sort_values(["SOURCE_SUBJECT", "OCCASION", "ACTUAL_TIME"], kind="stable").reset_index(drop=True)
    work.mkdir(parents=True, exist_ok=True)
    src, dst = work / "mav_full.csv", work / "mav_labels.csv"
    f.to_csv(src, index=False)
    oi._run(["calculate", "--input", str(src), "--metrics", "cmax,auclast,half_life", "--terminal-exclude-tmax", "--output", str(dst), "--format", "csv"])
    lab = pd.read_csv(dst, low_memory=False)
    pids = list(dict.fromkeys(f["USUBJID"]))
    w = lab.pivot(index="profile_id", columns="metric", values="value").reindex(pids)
    dose = f.groupby("USUBJID")["DOSE"].first().reindex(pids).to_numpy()
    y = np.log(np.column_stack([w["auclast"] / dose * DOSE_REF, w["cmax"] / dose * DOSE_REF, w["half_life"]]))
    g = f.groupby("USUBJID", sort=False)
    t_full = np.zeros((len(pids), S_SLOTS)); c_full = np.zeros((len(pids), S_SLOTS)); n_full = np.zeros(len(pids), dtype=int)
    for i, (pid, d) in enumerate(g):
        n = len(d); n_full[i] = n
        t_full[i, :n] = d["ACTUAL_TIME"].to_numpy(); c_full[i, :n] = d["CONC"].to_numpy() / d["DOSE"].iloc[0] * DOSE_REF
    subj = g["SOURCE_SUBJECT"].first().reindex(pids).to_numpy(); occ = g["OCCASION"].first().reindex(pids).to_numpy()
    partner = -np.ones(len(pids), dtype=int)
    for i in range(len(pids)):
        same = np.where((subj == subj[i]) & (occ != occ[i]))[0]
        if len(same):
            partner[i] = same[0]
    return Real(f, pids, subj, occ, partner, y, t_full, c_full, n_full)


def design(real: Real, k: int, rng: np.random.Generator) -> np.ndarray:
    """[N, S_SLOTS] boolean: K randomly chosen sample positions per profile."""
    sel = np.zeros((len(real.pids), S_SLOTS), dtype=bool)
    for i, n in enumerate(real.n_full):
        sel[i, rng.choice(n, size=min(k, n), replace=False)] = True
    return sel


class PairedTensors(T.Tensors):
    """The tensors of one design draw with an explicit partner map (subjects with one occasion have no context)."""

    def __init__(self, real: Real, sel: np.ndarray, workdir: Path, tag: str):
        self.real = real
        n = len(real.pids)
        rows = []
        for i, pid in enumerate(real.pids):
            for j in range(real.n_full[i]):
                rows.append((pid, real.t_full[i, j], real.c_full[i, j] if sel[i, j] else 0.0, not sel[i, j]))
        fr = pd.DataFrame(rows, columns=["USUBJID", "ACTUAL_TIME", "CONC", "MISSING"])
        fr["DOSE"] = DOSE_REF; fr["ROUTE"] = "intravenous_infusion"
        src, dst = workdir / f"{tag}.csv", workdir / f"{tag}.npz"
        fr.to_csv(src, index=False)
        oi._run(["tensors", "--input", str(src), "--output", str(dst), "--stage", "prepared", "--missing-col", "MISSING"])
        z = np.load(dst, allow_pickle=False)
        conc, time, mask = z["prepared__concentration"], z["prepared__actual_time"], z["prepared__usable"]
        self.conc = torch.from_numpy(conc.astype(np.float32)); self.time = torch.from_numpy(time.astype(np.float32))
        self.mask = torch.from_numpy(mask)
        self.y = torch.from_numpy(real.y.astype(np.float32)); self.n = n
        self.records = [(time[i][mask[i]], conc[i][mask[i]]) for i in range(n)]
        self.partner = real.partner
        self.split = None

    def _ctx(self, idx: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
        p = self.partner[idx]
        return np.where(p >= 0, p, idx), p >= 0

    def tensor_batch(self, idx: np.ndarray, context: bool) -> dict:
        i = torch.from_numpy(idx)
        b = {"conc": self.conc[i], "time": self.time[i], "mask": self.mask[i]}
        if context:
            o, has = self._ctx(idx); o = torch.from_numpy(o); has = torch.from_numpy(has)
            cm = self.mask[o] & has.unsqueeze(1)
            b.update(ctx_conc=self.conc[o], ctx_time=self.time[o], ctx_mask=cm, ctx_flag=cm.any(1).float())
        return b

    def record_batch(self, idx: np.ndarray, context: bool) -> dict:
        tok, mask = self._pad(idx)
        b = {"rec": tok, "rec_mask": mask}
        if context:
            o, has = self._ctx(idx)
            ctok, cmask = self._pad(o)
            cmask = cmask & torch.from_numpy(has).unsqueeze(1)
            b.update(ctx_rec=ctok, ctx_rec_mask=cmask, ctx_flag=cmask.any(1).float())
        return b


class SubTensors:
    """A subset of the profiles of a PairedTensors with local indexing (contexts stay within the subject's fold)."""

    def __init__(self, parent: PairedTensors, ix: np.ndarray):
        self.parent, self.ix = parent, np.asarray(ix)
        self.n = len(self.ix)
        self.y = parent.y[torch.from_numpy(self.ix)]

    def batch(self, arm: str, idx: np.ndarray) -> dict:
        return self.parent.batch(arm, self.ix[idx])
