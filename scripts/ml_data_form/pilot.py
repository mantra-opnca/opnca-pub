"""Pilot (PROTOCOL.md, Pilot gate): K = 4, IOV/IIV = 0.5, three seeds, default hyperparameters, all five arms."""
import json
import sys
import time
from pathlib import Path

import numpy as np
import torch

from mldf import headroom as H
from mldf import models as M
from mldf import train as T
from mldf.data import build_split

torch.set_num_threads(1)
work = Path("work/pilot"); R, K = 0.5, 4
N_TR, N_VA, N_TE = 1500, 500, 2000
TARGET = 20000
SEEDS = [int(s) for s in sys.argv[1:]] or [0, 1, 2]
va = build_split(N_VA, R, K, "val", work, master=0); te = build_split(N_TE, R, K, "test", work, master=0)
tva, tte = T.Tensors(va), T.Tensors(te)
widths = {a: M.width_for(a, TARGET) for a in M.ARMS}
print("widths", widths, {a: M.n_params(M.ARMS[a](w)) for a, w in widths.items()})
la, lc = te.labels["auclast"].to_numpy().reshape(N_TE, 2), te.labels["cmax"].to_numpy().reshape(N_TE, 2)
orc = {c: H.median_abs_rel_error(H.oracle_metrics(te.ds, c, slice(0, 600)), la[:600], lc[:600]) for c in (False, True)}
print("oracle floor (no ctx / ctx):", orc)
rows = []
for seed in SEEDS:
    tr = build_split(N_TR, R, K, "train", work, master=f"p{seed}")
    ttr = T.Tensors(tr); st = T.standardize(tr)
    for arm in M.ARMS:
        t0 = time.time()
        model, info = T.train_arm(arm, widths[arm], ttr, tva, st, lr=3e-3, wd=1e-5, order_seed=1000 + seed, init_seed=2000 + seed)
        e = T.errors(T.predict(model, arm, tte, st), te)
        rows.append({"seed": seed, "arm": arm, "epochs": info["epochs"], "secs": time.time() - t0, **{f"{m}_{k}": v[k] for m, v in e.items() for k in ("mdae", "bias")}})
        print(f"seed {seed} {arm:4s} ep {info['epochs']:2d} {time.time() - t0:5.1f}s  auc {e['auclast']['mdae']:.4f} (bias {e['auclast']['bias']:+.3f})  cmax {e['cmax']['mdae']:.4f}  half-life {e['half_life']['mdae']:.4f}", flush=True)
json.dump(rows, open("work/pilot_rows.json", "w"))
import pandas as pd
d = pd.DataFrame(rows)
print(d.groupby("arm")[["auclast_mdae", "cmax_mdae", "half_life_mdae"]].mean().round(4))
piv = d.pivot(index="seed", columns="arm", values="auclast_mdae"); pc = d.pivot(index="seed", columns="arm", values="cmax_mdae")
for a, b in (("P1", "T1b"), ("T1", "T1b"), ("T2", "T1"), ("T2b", "T1b"), ("P2", "P1"), ("T2b", "P2"), ("T2", "P2")):
    la_, lc_ = np.log(piv[a] / piv[b]), np.log(pc[a] / pc[b])
    print(f"log ratio {a}/{b}: auclast {la_.mean():+.3f} (sd {la_.std(ddof=1):.3f})  cmax {lc_.mean():+.3f} (sd {lc_.std(ddof=1):.3f})")
