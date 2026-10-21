"""One scenario of the full run: baselines, equal-budget tuning of every arm, then replicates (PROTOCOL.md)."""
from __future__ import annotations

import json
import time
from pathlib import Path

import numpy as np
import torch

from . import headroom as H
from . import models as M
from . import opnca_io as oi
from . import sim
from . import train as T
from .data import build_split

N_TR, N_VA, N_TE = 1500, 500, 5000
ORACLE_N = 1000
BUDGETS = (10000, 20000, 40000)
WDS = (0.0, 1e-6, 1e-5, 1e-4)


def sample_configs(n: int) -> list[dict]:
    rng = sim.rng_for("tune", "configs")
    return [{"lr": float(10 ** rng.uniform(-3, -2)), "wd": float(rng.choice(WDS)), "budget": int(rng.choice(BUDGETS))} for _ in range(n)]


def _seed(*keys) -> int:
    return sim.seed_for(*keys) % (2 ** 31)


def baselines(te, r: int, k: int, work: Path) -> dict:
    n = te.n
    la = te.labels["auclast"].to_numpy().reshape(n, 2); lc = te.labels["cmax"].to_numpy().reshape(n, 2)
    sp = oi.sparse_nca(te.ds, work, f"sparse_test_r{r}_k{k}")
    out = {"sparse_auclast": float(np.nanmedian(np.abs(sp["auclast"].to_numpy().reshape(n, 2) / la - 1))),
           "sparse_cmax": float(np.nanmedian(np.abs(sp["cmax"].to_numpy().reshape(n, 2) / lc - 1))),
           "icc_log_auc": sim.icc_log_auc(te.ds.truth, te.ds.times)}
    sl = slice(0, ORACLE_N)
    for ctx in (False, True):
        a, c = H.median_abs_rel_error(H.oracle_metrics(te.ds, ctx, sl), la[sl], lc[sl])
        out[f"oracle_{'ctx' if ctx else 'noctx'}_auclast"] = a; out[f"oracle_{'ctx' if ctx else 'noctx'}_cmax"] = c
    return out


def run_scenario(r: float, k: int, out_dir: str, n_reps: int = 20, n_trials: int = 20, arms=None, tag: str = "") -> dict:
    torch.set_num_threads(1)
    arms = arms or list(M.ARMS)
    out = Path(out_dir); out.mkdir(parents=True, exist_ok=True)
    work = Path("work") / f"scn_r{r}_k{k}{tag}"
    t0 = time.time()
    va = build_split(N_VA, r, k, "val", work, master=0); te = build_split(N_TE, r, k, "test", work, master=0)
    tva, tte = T.Tensors(va), T.Tensors(te)
    res = {"r": r, "k": k, "n_tr": N_TR, "n_va": N_VA, "n_te": N_TE, "baselines": baselines(te, r, k, work)}
    configs = sample_configs(n_trials)
    # tuning: the same configurations for every arm, two tuning seeds, selection by mean validation loss
    tune_sets = []
    for i in (0, 1):
        s = build_split(N_TR, r, k, "train", work, master=f"tune{i}")
        tune_sets.append((T.Tensors(s), T.standardize(s)))
    best = {}
    tuning = []
    for arm in arms:
        scores = []
        for ci, cfg in enumerate(configs):
            h = M.width_for(arm, cfg["budget"])
            vls = []
            for i, (ttr, st) in enumerate(tune_sets):
                _, info = T.train_arm(arm, h, ttr, tva, st, lr=cfg["lr"], wd=cfg["wd"], order_seed=_seed("order", "tune", i),
                                      init_seed=_seed("init", "tune", i, arm))
                vls.append(info["val_loss"])
            scores.append(float(np.mean(vls)))
            tuning.append({"arm": arm, "config": ci, **cfg, "width": h, "val_loss": scores[-1]})
        j = int(np.argmin(scores)); best[arm] = {**configs[j], "width": M.width_for(arm, configs[j]["budget"]), "val_loss": scores[j]}
    res["best"] = best; res["tuning"] = tuning
    # replicates
    rows = []
    for rep in range(n_reps):
        tr = build_split(N_TR, r, k, "train", work, master=f"rep{rep}")
        ttr, st = T.Tensors(tr), T.standardize(tr)
        for arm in arms:
            b = best[arm]
            model, info = T.train_arm(arm, b["width"], ttr, tva, st, lr=b["lr"], wd=b["wd"], order_seed=_seed("order", rep),
                                      init_seed=_seed("init", rep, arm))
            e = T.errors(T.predict(model, arm, tte, st), te)
            rows.append({"rep": rep, "arm": arm, "epochs": info["epochs"], "val_loss": info["val_loss"],
                         **{f"{m}_{q}": v[q] for m, v in e.items() for q in ("mdae", "bias", "p90")}})
    res["rows"] = rows; res["seconds"] = time.time() - t0
    (out / f"scenario_r{r}_k{k}{tag}.json").write_text(json.dumps(res))
    return res
