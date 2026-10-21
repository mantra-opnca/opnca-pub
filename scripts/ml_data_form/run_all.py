"""Full simulated run: nine scenarios (IOV/IIV ratio x sparsity) in parallel, one process each."""
import sys
from concurrent.futures import ProcessPoolExecutor

from mldf.run import run_scenario

if __name__ == "__main__":
    smoke = "--smoke" in sys.argv
    out = "../../OUTPUTS/ml" if not smoke else "work/smoke"
    kw = dict(n_reps=2, n_trials=2, tag="_smoke") if smoke else {}
    scen = [(r, k) for r in (0.25, 0.5, 1.0) for k in (3, 4, 6)]
    if smoke:
        scen = scen[:1]
    with ProcessPoolExecutor(max_workers=min(9, len(scen))) as ex:
        futs = {ex.submit(run_scenario, r, k, out, **kw): (r, k) for r, k in scen}
        for f, (r, k) in futs.items():
            res = f.result()
            print(f"r={r} k={k} done in {res['seconds']:.0f}s", flush=True)
