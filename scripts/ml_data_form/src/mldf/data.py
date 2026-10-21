"""Assembles one scenario: simulated sparse data, opnca labels, and the two forms of the same data.

Tensor form: arrays [subject, period, slot] straight from `opnca tensors` (concentration, actual_time, usable) over
the ten post-dose slots. Profile-wise form: for each profile the variable-length list of its usable
(time, concentration) records, as tabulated data would give them. Both are views of the same usable samples.
"""
from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

import numpy as np

from . import opnca_io as oi
from . import sim

TARGETS = ["auclast", "cmax", "half_life"]
POST = slice(1, None)          # the pre-dose slot (concentration 0) carries no information


@dataclass
class Split:
    conc: np.ndarray      # [S, P, 10] raw concentration (arbitrary where not usable)
    time: np.ndarray      # [S, P, 10]
    mask: np.ndarray      # [S, P, 10] usable
    y: np.ndarray         # [S, P, 3] log labels (NaN where the label is not estimable)
    ds: sim.Dataset
    labels: "object"      # DataFrame of opnca labels (wide)
    records: list         # records[s][p] = (time array, conc array) of usable samples, in time order

    @property
    def n(self) -> int:
        return self.conc.shape[0]


def build_split(n_subjects: int, ior_ratio: float, k: int, role: str, workdir: Path, master: int | str = 0) -> Split:
    keys = (master, role)
    ds = sim.simulate(n_subjects, ior_ratio, k, *keys)
    tag = f"{role}_r{ior_ratio}_k{k}_n{n_subjects}_m{master}"
    lab = oi.labels(ds, workdir, f"truth_{role}_r{ior_ratio}_n{n_subjects}_m{master}")
    ten = oi.tensors(ds, workdir, tag)
    s, p, _ = ds.truth.shape
    y = np.log(lab[TARGETS].to_numpy(dtype=float)).reshape(s, p, len(TARGETS))
    conc, time, mask = ten["concentration"][..., POST], ten["actual_time"][..., POST], ten["usable"][..., POST]
    records = [[(time[i, j][mask[i, j]], conc[i, j][mask[i, j]]) for j in range(p)] for i in range(s)]
    return Split(conc, time, mask, y, ds, lab, records)


def label_stats(split: Split) -> tuple[np.ndarray, np.ndarray]:
    flat = split.y.reshape(-1, split.y.shape[-1])
    return np.nanmean(flat, axis=0), np.nanstd(flat, axis=0)
