"""Real-data supporting analysis: mavoglurant, grouped 5-fold cross-validation, 10 repeats, K = 3, 4, 6 (PROTOCOL.md, Real)."""
import json
import sys
import time
from pathlib import Path

import numpy as np
import torch

from mldf import models as M
from mldf import real as R
from mldf import sim
from mldf import train as T

torch.set_num_threads(1)
M.N_SLOTS = R.S_SLOTS                      # sample positions of the full profile; the simulated run used 10 post-dose slots
work = Path("work/real"); OUT = Path("../../OUTPUTS/ml"); OUT.mkdir(parents=True, exist_ok=True)
REPEATS, FOLDS = (2, 3) if "--smoke" in sys.argv else (10, 5)
BUDGET, LR, WD = 10000, 3e-3, 1e-4
real = R.load(work)
subjects = np.unique(real.subject)
rows = []
for k in (3, 4, 6):
    for rep in range(REPEATS):
        rng = sim.rng_for("real", k, rep)
        sel = R.design(real, k, rng)
        tt = R.PairedTensors(real, sel, work, f"mav_k{k}_r{rep}")
        order = rng.permutation(subjects); fold_of = {s: i % FOLDS for i, s in enumerate(order)}
        fold = np.array([fold_of[s] for s in real.subject])
        pred = {a: np.full((tt.n, 3), np.nan) for a in M.ARMS}
        for f in range(FOLDS):
            te_idx = np.where(fold == f)[0]
            tr_subj = [s for s in subjects if fold_of[s] != f]
            va_subj = set(rng.choice(tr_subj, size=max(1, len(tr_subj) // 10), replace=False))
            tr_idx = np.array([i for i in range(tt.n) if fold[i] != f and real.subject[i] not in va_subj])
            va_idx = np.array([i for i in range(tt.n) if fold[i] != f and real.subject[i] in va_subj])
            yfin = real.y[tr_idx]
            st = T.Stats(np.nanmean(yfin, 0), np.nanstd(yfin, 0))
            for arm in M.ARMS:
                h = M.width_for(arm, BUDGET)
                sub = lambda ix: R.SubTensors(tt, ix)
                model, info = T.train_arm(arm, h, sub(tr_idx), sub(va_idx), st, lr=LR, wd=WD, order_seed=sim.seed_for("ord", k, rep, f) % 2 ** 31,
                                          init_seed=sim.seed_for("init", k, rep, f, arm) % 2 ** 31)
                pred[arm][te_idx] = T.predict(model, arm, sub(te_idx), st)
        lab = np.exp(real.y)
        for arm in M.ARMS:
            rel = pred[arm] / lab - 1.0
            rows.append({"k": k, "rep": rep, "arm": arm, **{f"{m}_mdae": float(np.nanmedian(np.abs(rel[:, j]))) for j, m in enumerate(["auclast", "cmax", "half_life"])},
                         **{f"{m}_bias": float(np.nanmedian(rel[:, j])) for j, m in enumerate(["auclast", "cmax", "half_life"])}})
        print(f"k={k} rep={rep} done", flush=True)
json.dump({"rows": rows, "n_profiles": int(tt.n), "n_subjects": int(len(subjects)), "n_two_occasion": int((real.partner >= 0).sum() // 2)},
          open(OUT / ("real_smoke.json" if "--smoke" in sys.argv else "real.json"), "w"))
