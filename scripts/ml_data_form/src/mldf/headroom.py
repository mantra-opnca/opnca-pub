"""Oracle MAP/empirical-Bayes fits of the true one-compartment model, with and without the subject's other period.

The oracle knows the model, the population parameters, the IIV/IOV variances and the residual SD, so it bounds what any
learner can reach from the same sparse data and shows how much the other period can add (the headroom of the context)
before a network is trained. Metrics are computed with the independent numpy NCA on the predicted curve at the observed
times and, for unobserved slots, the nominal schedule times.
"""
from __future__ import annotations

import numpy as np
from scipy.optimize import least_squares

from . import reference as ref
from . import sim

BASE = np.log(np.array([sim.POP["ka"], sim.POP["ke"], sim.POP["v"]]))


def _curve(theta: np.ndarray, t: np.ndarray) -> np.ndarray:
    ka, ke, v = np.exp(BASE + theta)
    return sim.conc_1cmt(t, np.array(ka), np.array(ke), np.array(v))


def _fit_single(t, c, r):
    sd = sim.OMEGA * np.sqrt(1 + r ** 2)
    if len(t) == 0:
        return np.zeros(3)

    def res(b):
        pred = np.maximum(_curve(b, t), 1e-12)
        return np.concatenate([(np.log(c) - np.log(pred)) / sim.SIGMA, b / sd])
    return least_squares(res, np.zeros(3), method="lm").x


def _fit_joint(t0, c0, t1, c1, r):
    w_eta, w_kap = sim.OMEGA, sim.OMEGA * r

    def res(x):
        eta, k0, k1 = x[:3], x[3:6], x[6:9]
        parts = []
        for t, c, k in ((t0, c0, k0), (t1, c1, k1)):
            if len(t):
                parts.append((np.log(c) - np.log(np.maximum(_curve(eta + k, t), 1e-12))) / sim.SIGMA)
        parts += [eta / w_eta, k0 / w_kap, k1 / w_kap]
        return np.concatenate(parts)
    return least_squares(res, np.zeros(9), method="lm").x


def oracle_metrics(ds: sim.Dataset, context: bool, subjects: slice | None = None) -> np.ndarray:
    """[subject, period, 2] predicted (auclast, cmax) of the full noise-free profile."""
    r = ds.ior_ratio
    sl = subjects or slice(0, ds.n_subjects)
    out = []
    for s in range(sl.start or 0, sl.stop or ds.n_subjects):
        obs = []
        for p in range(2):
            m = ds.usable[s, p].copy(); m[0] = False                       # post-dose samples only
            obs.append((ds.times[s, p][m], ds.obs[s, p][m]))
        if context:
            x = _fit_joint(*obs[0], *obs[1], r)
            theta = [x[:3] + x[3:6], x[:3] + x[6:9]]
        else:
            theta = [_fit_single(*obs[p], r) for p in range(2)]
        row = []
        for p in range(2):
            t = np.where(ds.observed[s, p], ds.times[s, p], sim.SCHEDULE)
            curve = _curve(theta[p], t)
            curve[0] = 0.0
            row.append([ref.auc_last_lud(t, curve), ref.cmax(curve)])
        out.append(row)
    return np.array(out, dtype=float)


def median_abs_rel_error(pred: np.ndarray, label_auc: np.ndarray, label_cmax: np.ndarray) -> tuple[float, float]:
    ea = np.abs(pred[..., 0] / label_auc - 1.0); ec = np.abs(pred[..., 1] / label_cmax - 1.0)
    return float(np.nanmedian(ea)), float(np.nanmedian(ec))


def _fit_joint_multi(obs: list, r: float) -> np.ndarray:
    """Joint MAP over P occasions: subject-level eta (3) plus occasion-level kappa (3 each). Returns [P, 3] log-parameters."""
    p = len(obs)
    w_eta, w_kap = sim.OMEGA, sim.OMEGA * r

    def res(x):
        eta = x[:3]; parts = []
        for j, (t, c) in enumerate(obs):
            if len(t):
                k = x[3 + 3 * j:6 + 3 * j]
                parts.append((np.log(c) - np.log(np.maximum(_curve(eta + k, t), 1e-12))) / sim.SIGMA)
        parts.append(eta / w_eta)
        parts += [x[3 + 3 * j:6 + 3 * j] / np.maximum(w_kap, 1e-9) for j in range(p)]
        return np.concatenate(parts)
    x = least_squares(res, np.zeros(3 + 3 * p), method="lm").x
    return np.array([x[:3] + x[3 + 3 * j:6 + 3 * j] for j in range(p)])


def oracle_metrics_multi(ds: sim.Dataset, context: bool, subjects: slice | None = None) -> np.ndarray:
    """[subject, period, 2] predicted (auclast, cmax) for any number of periods (context = all of the subject's profiles)."""
    r = ds.ior_ratio
    p_n = ds.times.shape[1]
    sl = subjects or slice(0, ds.n_subjects)
    out = []
    for s in range(sl.start or 0, sl.stop or ds.n_subjects):
        obs = []
        for p in range(p_n):
            m = ds.usable[s, p].copy(); m[0] = False
            obs.append((ds.times[s, p][m], ds.obs[s, p][m]))
        theta = _fit_joint_multi(obs, r) if context else [_fit_single(*obs[p], r) for p in range(p_n)]
        row = []
        for p in range(p_n):
            t = np.where(ds.observed[s, p], ds.times[s, p], sim.SCHEDULE)
            curve = _curve(theta[p], t); curve[0] = 0.0
            row.append([ref.auc_last_lud(t, curve), ref.cmax(curve)])
        out.append(row)
    return np.array(out, dtype=float)
