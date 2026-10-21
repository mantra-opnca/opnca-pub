"""Bridges to the opnca CLI: labels from `opnca calculate`, ML-ready tensors from `opnca tensors`."""
from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path

import numpy as np
import pandas as pd

from . import sim

OPNCA_BIN = os.environ.get("OPNCA_BIN", "/Users/jprybylski/opnca/target/release/opnca")
LABEL_METRICS = ["cmax", "tmax", "auclast", "lambda_z", "half_life"]


def profile_id(s: int, p: int) -> str:
    return f"S{s:05d}P{p}"


def _run(args: list[str]) -> None:
    r = subprocess.run([OPNCA_BIN, *args], capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(f"opnca {' '.join(args[:2])} failed: {r.stderr[-400:]}")


def truth_frame(ds: sim.Dataset) -> pd.DataFrame:
    """Long format of the noise-free full profiles at their actual times (the label source)."""
    s, p, n = ds.truth.shape
    ids = np.repeat([profile_id(i, j) for i in range(s) for j in range(p)], n)
    return pd.DataFrame({
        "USUBJID": ids, "ACTUAL_TIME": ds.times.reshape(-1), "CONC": ds.truth.reshape(-1),
        "DOSE": sim.DOSE, "ROUTE": "extravascular",
    })


def observed_frame(ds: sim.Dataset) -> pd.DataFrame:
    """Long format of the sparse design, one row per slot as tabulated data would be: unobserved slots carry a
    MISSING flag (concentration 0 and the nominal time, never read), below-quantification samples a BLQ flag."""
    s, p, n = ds.truth.shape
    ids = np.repeat([profile_id(i, j) for i in range(s) for j in range(p)], n)
    nominal = np.broadcast_to(sim.SCHEDULE, ds.times.shape)
    t = np.where(ds.observed, ds.times, nominal)
    c = np.where(ds.observed, ds.obs, 0.0)
    return pd.DataFrame({
        "USUBJID": ids, "ACTUAL_TIME": t.reshape(-1), "CONC": c.reshape(-1), "DOSE": sim.DOSE,
        "ROUTE": "extravascular", "LLOQ": sim.LLOQ,
        "BLQ": ds.blq.reshape(-1), "MISSING": (~ds.observed).reshape(-1),
    })


def labels(ds: sim.Dataset, workdir: Path, tag: str) -> pd.DataFrame:
    """opnca metrics of the full noise-free profiles: [subject, period, metric] array as a frame wide on metric."""
    workdir.mkdir(parents=True, exist_ok=True)
    src, dst = workdir / f"{tag}_truth.csv", workdir / f"{tag}_labels.csv"
    truth_frame(ds).to_csv(src, index=False)
    _run(["calculate", "--input", str(src), "--metrics", ",".join(LABEL_METRICS), "--terminal-exclude-tmax",
          "--output", str(dst), "--format", "csv"])
    return _wide(pd.read_csv(dst), ds)


def sparse_nca(ds: sim.Dataset, workdir: Path, tag: str) -> pd.DataFrame:
    """Conventional NCA of the sparse observed profiles (the sparse-sample baseline), default BLQ policy."""
    workdir.mkdir(parents=True, exist_ok=True)
    src, dst = workdir / f"{tag}_sparse.csv", workdir / f"{tag}_sparse_nca.csv"
    observed_frame(ds).to_csv(src, index=False)
    _run(["calculate", "--input", str(src), "--metrics", ",".join(LABEL_METRICS), "--terminal-exclude-tmax",
          "--lloq-col", "LLOQ", "--blq-col", "BLQ", "--missing-col", "MISSING", "--output", str(dst), "--format", "csv"])
    return _wide(pd.read_csv(dst), ds)


def _wide(long: pd.DataFrame, ds: sim.Dataset) -> pd.DataFrame:
    s, p = ds.truth.shape[:2]
    order = [profile_id(i, j) for i in range(s) for j in range(p)]
    w = long.pivot(index="profile_id", columns="metric", values="value").reindex(order)
    st = long.pivot(index="profile_id", columns="metric", values="status").reindex(order)
    w = w[LABEL_METRICS]
    w.attrs["status"] = st[LABEL_METRICS]
    return w


def tensors(ds: sim.Dataset, workdir: Path, tag: str) -> dict[str, np.ndarray]:
    """The analysis tensors of the sparse design as exported by `opnca tensors` (prepared stage), reshaped to
    [subject, period, slot]. Row order of the export is checked against the profile ids of the manifest."""
    workdir.mkdir(parents=True, exist_ok=True)
    src, dst = workdir / f"{tag}_sparse.csv", workdir / f"{tag}_tensors.npz"
    observed_frame(ds).to_csv(src, index=False)
    _run(["tensors", "--input", str(src), "--output", str(dst), "--stage", "prepared",
          "--lloq-col", "LLOQ", "--blq-col", "BLQ", "--missing-col", "MISSING"])
    z = np.load(dst, allow_pickle=False)
    m = json.loads((workdir / f"{tag}_tensors.manifest.json").read_text())
    ids = m["snapshots"][0]["coordinates"]["profile_id"]
    s, p, n = ds.truth.shape
    expected = [profile_id(i, j) for i in range(s) for j in range(p)]
    if ids != expected:
        raise RuntimeError("tensor export row order differs from the profile order")
    out = {k.split("__", 1)[1]: z[k] for k in z.files}
    return {k: v.reshape(s, p, *v.shape[1:]) for k, v in out.items()}
