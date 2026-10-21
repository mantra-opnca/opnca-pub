"""H-X (descriptive): cost of the two forms of the data. One thread, float32, medians over repeated measurements.

Per arm and batch size: batch construction (collation, padding, the join or the subject x period view), the forward/backward/
optimizer step on a prebuilt batch, and the end-to-end step; inference throughput including construction. Also the one-time
preparation of each form from the tabulated CSV (`opnca tensors` versus parsing into per-profile records) and the code size
of the two batch builders. The profile-wise join uses an explicit dictionary lookup (as a pipeline without the array layout would).
"""
import inspect
import json
import statistics
import subprocess
import time
from pathlib import Path

import numpy as np
import pandas as pd
import torch

from mldf import models as M
from mldf import opnca_io as oi
from mldf import train as T
from mldf.data import build_split

torch.set_num_threads(1)
work = Path("work/bench"); OUT = Path("../../OUTPUTS/ml"); OUT.mkdir(parents=True, exist_ok=True)
REPS = 30


def med(fn, reps=REPS):
    ts = []
    for _ in range(reps):
        t0 = time.perf_counter(); fn(); ts.append(time.perf_counter() - t0)
    return statistics.median(ts)


def join_batch(tr: T.Tensors, idx: np.ndarray, subject_of: dict) -> dict:
    """Profile-wise pipeline: the other profile of the subject found by an explicit key lookup, then collated."""
    other = np.array([subject_of[(j // 2, 1 - j % 2)] for j in idx])
    tok, mask = tr._pad(idx); ctok, cmask = tr._pad(other)
    return {"rec": tok, "rec_mask": mask, "ctx_rec": ctok, "ctx_rec_mask": cmask, "ctx_flag": cmask.any(1).float()}


def loc(fn) -> int:
    return sum(1 for l in inspect.getsource(fn).splitlines() if l.strip() and not l.strip().startswith(("#", '"""')))


from mldf.prepadded import PrePadded

ALL_ARMS = list(M.ARMS)
split = build_split(1500, 0.5, 4, "train", work, master="bench"); tr = PrePadded(split); st = T.standardize(split)
y = T._scaled(tr, st)
subject_of = {(j // 2, j % 2): j for j in range(tr.n)}
rng = np.random.default_rng(0)
res = {"arms": {}, "prep": {}, "loc": {}}
for arm in ALL_ARMS:
    h = M.width_for(arm, 20000)
    model = M.ARMS[arm](h); opt = torch.optim.Adam(model.parameters(), lr=1e-3)
    res["arms"][arm] = {}
    for B in (32, 256, 2048):
        idx = rng.choice(tr.n, B, replace=False)
        build = (lambda: join_batch(tr, idx, subject_of)) if arm == "P2" else (lambda: tr.batch(arm, idx))
        batch = build(); yb = y[torch.from_numpy(idx)]

        def step():
            opt.zero_grad(); T.masked_mse(model(batch), yb).backward(); opt.step()

        def e2e():
            b = build(); opt.zero_grad(); T.masked_mse(model(b), yb).backward(); opt.step()

        def infer():
            with torch.no_grad():
                model(build())
        c, s, e, i = med(build), med(step), med(e2e), med(infer)
        res["arms"][arm][B] = {"build_ms": 1e3 * c, "step_ms": 1e3 * s, "e2e_ms": 1e3 * e, "infer_profiles_per_s": B / i}
        print(f"{arm:4s} B={B:5d} build {1e3 * c:8.3f} ms  step {1e3 * s:8.3f} ms  e2e {1e3 * e:8.3f} ms  infer {B / i:10.0f}/s", flush=True)
# one-time preparation from the tabulated CSV
csv = work / "bench_sparse.csv"; oi.observed_frame(split.ds).to_csv(csv, index=False)
npz = work / "bench_t.npz"


def run_tensors():
    subprocess.run([oi.OPNCA_BIN, "tensors", "--input", str(csv), "--output", str(npz), "--stage", "prepared", "--lloq-col", "LLOQ",
                    "--blq-col", "BLQ", "--missing-col", "MISSING"], check=True, capture_output=True)


def parse_records():
    d = pd.read_csv(csv)
    d = d[(~d["MISSING"]) & (~d["BLQ"]) & (d["ACTUAL_TIME"] > 0)]
    return [g[["ACTUAL_TIME", "CONC"]].to_numpy() for _, g in d.groupby("USUBJID", sort=True)]


res["prep"] = {"opnca_tensors_s": med(run_tensors, 5), "records_from_csv_s": med(parse_records, 5), "profiles": int(tr.n)}
res["loc"] = {"tensor_batch_builder": loc(T.Tensors.tensor_batch), "record_batch_builder": loc(T.Tensors.record_batch) + loc(T.Tensors._pad),
              "profilewise_join_builder": loc(join_batch)}
# training to early stopping with each arm's tuned configuration (K = 4, r = 0.5), three repeats
import os
from mldf import sim as _sim
best_file = Path(os.environ.get("BEST_JSON", "../../OUTPUTS/ml/scenario_r0.5_k4.json"))
if best_file.exists():
    best = json.loads(best_file.read_text())["best"]
    va = build_split(500, 0.5, 4, "val", work, master=0); tva = PrePadded(va)
    res["train"] = {}
    for arm in ALL_ARMS:
        b = best[arm.rstrip('p') if arm in ('P1p', 'P2p') else arm]; runs = []
        for rep in range(5):
            trs = build_split(1500, 0.5, 4, "train", work, master=f"rep{rep}"); ttr2 = PrePadded(trs); st2 = T.standardize(trs)
            t0 = time.perf_counter()
            mdl, info = T.train_arm(arm, b["width"], ttr2, tva, st2, lr=b["lr"], wd=b["wd"], order_seed=rep, init_seed=100 + rep)
            runs.append({"epochs": info["epochs"], "seconds": time.perf_counter() - t0, "val_loss": info["val_loss"]})
        res["train"][arm] = {"runs": runs, "sec_per_epoch": statistics.median(r["seconds"] / r["epochs"] for r in runs),
                             "epochs": statistics.median(r["epochs"] for r in runs), "seconds": statistics.median(r["seconds"] for r in runs)}
        print(arm, res["train"][arm]["epochs"], round(res["train"][arm]["sec_per_epoch"], 4), round(res["train"][arm]["seconds"], 2), flush=True)
print(res["prep"], res["loc"])
(OUT / "throughput.json").write_text(json.dumps(res, indent=1))
