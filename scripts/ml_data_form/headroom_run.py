"""Headroom of the context: oracle with versus without the other period, and the sparse-sample NCA baseline."""
import sys
import time
from pathlib import Path

import numpy as np

from mldf import headroom as H
from mldf import opnca_io as oi
from mldf import sim

work = Path("work/headroom"); N = int(sys.argv[1]) if len(sys.argv) > 1 else 600
print(f"N subjects {N}")
print("r     K   sparseNCA(auc,cmax)   oracle no-ctx (auc,cmax)   oracle ctx (auc,cmax)   headroom auc/cmax   icc")
for r in (0.25, 0.5, 1.0):
    for k in (3, 4, 6):
        ds = sim.simulate(N, r, k, "headroom")
        lab = oi.labels(ds, work, f"truth_{r}_{N}")
        la = lab["auclast"].to_numpy().reshape(N, 2); lc = lab["cmax"].to_numpy().reshape(N, 2)
        sp = oi.sparse_nca(ds, work, f"sp_{r}_{k}_{N}")
        sa = np.nanmedian(np.abs(sp["auclast"].to_numpy().reshape(N, 2) / la - 1)); sc = np.nanmedian(np.abs(sp["cmax"].to_numpy().reshape(N, 2) / lc - 1))
        t0 = time.time()
        a0, c0 = H.median_abs_rel_error(H.oracle_metrics(ds, False), la, lc)
        a1, c1 = H.median_abs_rel_error(H.oracle_metrics(ds, True), la, lc)
        print(f"{r:<5} {k}   {sa:6.3f} {sc:6.3f}        {a0:6.3f} {c0:6.3f}            {a1:6.3f} {c1:6.3f}          "
              f"{(a0 - a1) / a0:6.1%} {(c0 - c1) / c0:6.1%}   {sim.icc_log_auc(ds.truth, ds.times):.2f}   ({time.time() - t0:.0f}s)", flush=True)
