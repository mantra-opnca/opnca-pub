"""Small unit checks of the E4 arms (run before timing): numpy vs an independent per-trial loop on 50 trials."""
import numpy as np

import arms
from common import *


def loop_trial(d):
    eta, iov, eps = d[:S * 3].reshape(S, 3), d[S * 3:S * 5].reshape(S, 2), d[S * 5:].reshape(S, 2, K)
    da, dc = [], []
    for s in range(S):
        v, ka = V0 * np.exp(OMEGA_V * eta[s, 1]), KA0 * np.exp(OMEGA_KA * eta[s, 2])
        auc, cmax = [], []
        for p in range(2):
            ke = CL0 * np.exp(OMEGA_CL * eta[s, 0] + OMEGA_IOV * iov[s, p]) / v
            c = [DOSE * ka / (v * (ka - ke)) * (np.exp(-ke * t) - np.exp(-ka * t)) * np.exp(SIGMA * eps[s, p, k]) for k, t in enumerate(TIMES)]
            auc.append(sum(0.5 * (TIMES[k] - TIMES[k - 1]) * (c[k] + c[k - 1]) for k in range(1, K))); cmax.append(max(c))
        da.append(np.log(auc[1] / auc[0])); dc.append(np.log(cmax[1] / cmax[0]))
    ok = True
    for dd in (da, dc):
        m, se = np.mean(dd), np.std(dd, ddof=1) / np.sqrt(S)
        ok = ok and m - TCRIT * se >= LO and m + TCRIT * se <= HI
    return ok, np.exp(np.mean(da)), np.exp(np.mean(dc))


def test_numpy_arm_matches_a_loop():
    d = np.random.default_rng(1).standard_normal((50, PER_TRIAL))
    ok, ga, gc = arms.sim_numpy(*arms.split(d))
    for i in range(50):
        r = loop_trial(d[i])
        assert bool(ok[i]) == bool(r[0]) and abs(ga[i] - r[1]) < 1e-12 * r[1] and abs(gc[i] - r[2]) < 1e-12 * r[2]


def test_tcrit():
    from scipy import stats
    assert abs(stats.t.ppf(0.95, 23) - TCRIT) < 1e-12
