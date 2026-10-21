"""Multi-occasion extension: IOV/IIV ratio x number of occasions, in parallel (PROTOCOL.md, addendum)."""
import sys
from concurrent.futures import ProcessPoolExecutor

from mldf.run_occ import run_scenario_occ

if __name__ == "__main__":
    smoke = "--smoke" in sys.argv
    out = "../../OUTPUTS/ml" if not smoke else "work/smoke"
    kw = dict(n_reps=2, n_trials=2, tag="_smoke") if smoke else {}
    scen = [(r, p) for r in (0.1, 0.25, 0.5, 1.0) for p in (2, 3, 4)]
    if smoke:
        scen = scen[:1]
    with ProcessPoolExecutor(max_workers=min(10, len(scen))) as ex:
        futs = {ex.submit(run_scenario_occ, r, p, out, **kw): (r, p) for r, p in scen}
        for f, (r, p) in futs.items():
            res = f.result()
            print(f"r={r} P={p} done in {res['seconds']:.0f}s", flush=True)
