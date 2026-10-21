"""One (IOV/IIV ratio, occasions) scenario of the multi-occasion extension (PROTOCOL.md, addendum)."""
from __future__ import annotations

import json
import time
from pathlib import Path

import numpy as np
import torch

from . import headroom as H
from . import models as M
from . import multi as X
from . import sim
from . import train as T
from .run import N_TR, N_VA, _seed, sample_configs

N_TE, ORACLE_N, K = 3000, 600, 4
ARMS = ["T1b", "TJ", "PJ"]


def run_scenario_occ(r: float, p: int, out_dir: str, n_reps: int = 20, n_trials: int = 20, tag: str = "") -> dict:
    torch.set_num_threads(1)
    out = Path(out_dir); out.mkdir(parents=True, exist_ok=True)
    work = Path("work") / f"occ_r{r}_p{p}{tag}"
    t0 = time.time()
    va = X.build_split_p(N_VA, r, K, "val", work, p, master="0"); te = X.build_split_p(N_TE, r, K, "test", work, p, master="0")
    tva, tte = X.MultiTensors(va), X.MultiTensors(te)
    la = te.labels["auclast"].to_numpy().reshape(N_TE, p); lc = te.labels["cmax"].to_numpy().reshape(N_TE, p)
    sl = slice(0, ORACLE_N)
    base = {"icc_log_auc": sim.icc_log_auc(te.ds.truth, te.ds.times)}
    for ctx in (False, True):
        a, c = H.median_abs_rel_error(H.oracle_metrics_multi(te.ds, ctx, sl), la[sl], lc[sl])
        base[f"oracle_{'ctx' if ctx else 'noctx'}_auclast"] = a; base[f"oracle_{'ctx' if ctx else 'noctx'}_cmax"] = c
    res = {"r": r, "periods": p, "k": K, "n_tr": N_TR, "n_va": N_VA, "n_te": N_TE, "baselines": base}
    configs = sample_configs(n_trials)
    tune_sets = []
    for i in (0, 1):
        s = X.build_split_p(N_TR, r, K, "train", work, p, master=f"tune{i}")
        tune_sets.append((X.MultiTensors(s), T.standardize(s)))
    best, tuning = {}, []
    for arm in ARMS:
        scores = []
        for ci, cfg in enumerate(configs):
            h = M.width_for(arm, cfg["budget"]); vls = []
            for i, (ttr, st) in enumerate(tune_sets):
                _, info = T.train_arm(arm, h, ttr, tva, st, lr=cfg["lr"], wd=cfg["wd"], order_seed=_seed("order", "tune", i),
                                      init_seed=_seed("init", "tune", i, arm))
                vls.append(info["val_loss"])
            scores.append(float(np.mean(vls)))
            tuning.append({"arm": arm, "config": ci, **cfg, "width": h, "val_loss": scores[-1]})
        j = int(np.argmin(scores)); best[arm] = {**configs[j], "width": M.width_for(arm, configs[j]["budget"]), "val_loss": scores[j]}
    res["best"], res["tuning"] = best, tuning
    rows = []
    for rep in range(n_reps):
        tr = X.build_split_p(N_TR, r, K, "train", work, p, master=f"rep{rep}")
        ttr, st = X.MultiTensors(tr), T.standardize(tr)
        for arm in ARMS:
            b = best[arm]
            model, info = T.train_arm(arm, b["width"], ttr, tva, st, lr=b["lr"], wd=b["wd"], order_seed=_seed("order", rep),
                                      init_seed=_seed("init", rep, arm))
            e = T.errors(T.predict(model, arm, tte, st), te)
            rows.append({"rep": rep, "arm": arm, "epochs": info["epochs"], "val_loss": info["val_loss"],
                         **{f"{m}_{q}": v[q] for m, v in e.items() for q in ("mdae", "bias", "p90")}})
    res["rows"], res["seconds"] = rows, time.time() - t0
    (out / f"occasions_r{r}_p{p}{tag}.json").write_text(json.dumps(res))
    return res
