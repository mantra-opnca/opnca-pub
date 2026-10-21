from pathlib import Path

import numpy as np
import pytest

from mldf import opnca_io as oi
from mldf import reference as ref
from mldf import sim


@pytest.fixture(scope="module")
def ds():
    return sim.simulate(300, 0.5, 4, "labels")


@pytest.fixture(scope="module")
def work(tmp_path_factory):
    return Path(tmp_path_factory.mktemp("work"))


def test_cli_labels_equal_the_independent_numpy_nca(ds, work):
    lab = oi.labels(ds, work, "lab")
    auc = ref.auc_last_lud(ds.times, ds.truth).reshape(-1)
    cmax = ref.cmax(ds.truth).reshape(-1)
    assert np.allclose(lab["auclast"].to_numpy(), auc, rtol=1e-10)
    assert np.allclose(lab["cmax"].to_numpy(), cmax, rtol=1e-12)
    st = lab.attrs["status"]
    assert (st["auclast"] == "ok").all() and (st["cmax"] == "ok").all()
    assert (st["half_life"] == "ok").mean() > 0.95        # the full noise-free profiles have a terminal phase


def test_sparse_nca_equals_numpy_on_the_usable_samples(ds, work):
    sp = oi.sparse_nca(ds, work, "sp")
    auc = ref.auc_last_lud(ds.times, ds.obs, ds.usable).reshape(-1)
    assert np.allclose(sp["auclast"].to_numpy(), auc, rtol=1e-10, equal_nan=True)
    assert np.allclose(sp["cmax"].to_numpy(), ref.cmax(ds.obs, ds.usable).reshape(-1), rtol=1e-12)


def test_tensor_export_round_trips_to_the_design(ds, work):
    t = oi.tensors(ds, work, "ten")
    assert t["concentration"].shape == ds.obs.shape
    assert np.array_equal(t["usable"], ds.usable)
    assert np.array_equal(t["blq"], ds.blq) and np.array_equal(t["missing"], ~ds.observed)
    m = ds.usable
    assert np.allclose(t["concentration"][m], ds.obs[m], rtol=0, atol=1e-15)
    assert np.allclose(t["actual_time"][m], ds.times[m], rtol=0, atol=1e-15)
