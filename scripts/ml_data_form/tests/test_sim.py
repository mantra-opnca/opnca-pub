import numpy as np

from mldf import reference as ref
from mldf import sim


def test_truth_matches_the_analytic_curve():
    ds = sim.simulate(200, 0.5, 4, "t1")
    ka, ke, v = (ds.params[..., i][..., None] for i in range(3))
    expect = sim.DOSE * ka / (v * (ka - ke)) * (np.exp(-ke * ds.times) - np.exp(-ka * ds.times))
    assert np.allclose(ds.truth, expect, rtol=1e-12, atol=1e-12)
    assert np.all(ds.truth[..., 0] == 0.0) and np.all(ds.times[..., 0] == 0.0)
    assert np.all(np.diff(ds.times, axis=-1) > 0)


def test_variability_and_icc_order():
    lo = sim.simulate(4000, 0.25, 4, "t2"); hi = sim.simulate(4000, 1.0, 4, "t2")
    assert sim.icc_log_auc(lo.truth, lo.times) > sim.icc_log_auc(hi.truth, hi.times) + 0.1
    # IIV SD of log(ke) at the subject level is about 0.4: the period mean of log ke varies with SD ~ sqrt(w^2 + (r w)^2 / 2)
    s = np.log(lo.params[..., 1]).mean(axis=1).std()
    assert abs(s - 0.4 * np.sqrt(1 + 0.25**2 / 2)) < 0.03


def test_design_counts_noise_and_masks():
    ds = sim.simulate(3000, 0.5, 4, "t3")
    sampled = ds.observed[..., 1:].sum(-1)
    assert sampled.max() <= 4 and abs(sampled.mean() - 4 * (1 - sim.P_MISSING)) < 0.05
    assert ds.observed[..., 0].all() and not ds.blq[..., 0].any()
    ratio = np.log(ds.obs[ds.observed][ds.truth[ds.observed] > 0] / ds.truth[ds.observed][ds.truth[ds.observed] > 0])
    assert abs(ratio.std() - sim.SIGMA) < 0.01
    assert np.all(ds.obs[ds.blq] < sim.LLOQ) and np.all(ds.obs[ds.usable][ds.times[ds.usable] > 0] >= sim.LLOQ)


def test_streams_are_deterministic_and_independent():
    a = sim.simulate(50, 0.5, 4, "x"); b = sim.simulate(50, 0.5, 4, "x"); c = sim.simulate(50, 0.5, 4, "y")
    assert np.array_equal(a.obs, b.obs, equal_nan=True) and not np.array_equal(a.truth, c.truth)
    # the subjects are shared across designs for the same keys (common random numbers), the sparse design is not
    k3 = sim.simulate(50, 0.5, 3, "x")
    assert np.array_equal(a.truth, k3.truth) and not np.array_equal(a.observed, k3.observed)


def test_numpy_reference_on_a_known_profile():
    t = np.array([[0.0, 1.0, 2.0, 4.0]]); c = np.array([[0.0, 4.0, 2.0, 1.0]])
    expected = 0.5 * 1 * (0 + 4) + 1 * (4 - 2) / np.log(2) + 2 * (2 - 1) / np.log(2)
    assert np.isclose(ref.auc_last_lud(t, c)[0], expected)
    assert ref.cmax(c)[0] == 4.0
