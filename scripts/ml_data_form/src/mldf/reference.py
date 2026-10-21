"""Independent numpy NCA used to check the opnca labels and for the oracle baselines.

AUClast with the linear-up/log-down rule and Cmax/Tmax over usable samples, written separately from opnca.
"""
from __future__ import annotations

import numpy as np


def auc_last_lud(t: np.ndarray, c: np.ndarray, usable: np.ndarray | None = None) -> np.ndarray:
    """Linear-up/log-down AUClast per profile over [..., slot]; unusable samples are skipped (bridged)."""
    if usable is None:
        usable = np.isfinite(c)
    lead = c.shape[:-1]
    t2 = t.reshape(-1, t.shape[-1]); c2 = c.reshape(-1, c.shape[-1]); u2 = usable.reshape(-1, usable.shape[-1])
    out = np.zeros(t2.shape[0])
    for i in range(t2.shape[0]):
        tt = t2[i][u2[i]]; cc = c2[i][u2[i]]
        if len(tt) < 2:
            out[i] = np.nan
            continue
        dt = np.diff(tt); c0 = cc[:-1]; c1 = cc[1:]
        lin = 0.5 * dt * (c0 + c1)
        down = (c1 < c0) & (c0 > 0) & (c1 > 0)
        with np.errstate(divide="ignore", invalid="ignore"):
            log = dt * (c0 - c1) / np.log(c0 / c1)
        out[i] = np.sum(np.where(down, log, lin))
    return out.reshape(lead)


def cmax(c: np.ndarray, usable: np.ndarray | None = None) -> np.ndarray:
    if usable is None:
        usable = np.isfinite(c)
    return np.max(np.where(usable, c, -np.inf), axis=-1)
