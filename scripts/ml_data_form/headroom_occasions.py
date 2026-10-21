"""Oracle headroom of the context versus the number of occasions P and the IOV/IIV ratio (K = 4)."""
import sys
from pathlib import Path

import numpy as np

from mldf import headroom as H
from mldf import opnca_io as oi
from mldf import sim

work = Path("work/headroom_occ"); N = int(sys.argv[1]) if len(sys.argv) > 1 else 400
print("r      P   icc   oracle no-ctx (auc,cmax)   oracle ctx (auc,cmax)    reduction auc/cmax")
for r in (0.0, 0.1, 0.25, 0.5, 1.0, 2.0):
    for p in (2, 3, 4):
        ds = sim.simulate(N, r, 4, "occ", periods=p)
        lab = oi.labels(ds, work, f"t_{r}_{p}_{N}")
        la = lab["auclast"].to_numpy().reshape(N, p); lc = lab["cmax"].to_numpy().reshape(N, p)
        a0, c0 = H.median_abs_rel_error(H.oracle_metrics_multi(ds, False), la, lc)
        a1, c1 = H.median_abs_rel_error(H.oracle_metrics_multi(ds, True), la, lc)
        icc = float(np.corrcoef(np.log(0.5 * np.sum((ds.times[..., 1:] - ds.times[..., :-1]) * (ds.truth[..., 1:] + ds.truth[..., :-1]), -1))[:, :2].T)[0, 1])
        print(f"{r:<5} {p}   {icc:.2f}   {a0:.3f} {c0:.3f}               {a1:.3f} {c1:.3f}              {(a0 - a1) / a0:6.1%} {(c0 - c1) / c0:6.1%}", flush=True)
