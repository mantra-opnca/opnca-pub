"""E4 of PROTOCOL.md: trial simulation (simulation + NCA + TOST) on CPU and GPU arms, identical draws, agreement before timing.

Run in WSL:  PYTHONPATH=$HOME/e4site ~/torch/bin/python run_e4.py --draws draws.bin --rust-bin scalar_rust/target/release/e4_scalar --out e4_gpu_trial.json
"""
import argparse
import json
import os
import subprocess
import time

import numpy as np

import arms
from common import PER_TRIAL

ap = argparse.ArgumentParser()
ap.add_argument("--draws", default="draws.bin")
ap.add_argument("--n0", type=int, default=100_000)
ap.add_argument("--totals", default="10000,100000,1000000")
ap.add_argument("--reps", type=int, default=5)
ap.add_argument("--rust-bin", default="scalar_rust/target/release/e4_scalar")
ap.add_argument("--out", default="e4_gpu_trial.json")
ap.add_argument("--skip", default="")
a = ap.parse_args()
totals = [int(x) for x in a.totals.split(",")]
skip = set(a.skip.split(",")) - {""}

raw = np.fromfile(a.draws, "<f8").reshape(-1, PER_TRIAL)[: a.n0]
eta, iov, eps = arms.split(raw)
n0 = len(raw)


def smi():
    try:
        return subprocess.run(["nvidia-smi", "--query-gpu=utilization.gpu,memory.used,temperature.gpu,clocks.sm", "--format=csv,noheader"],
                              capture_output=True, text=True).stdout.strip()
    except Exception:
        return ""


def drive(fn, data, chunk, total, sync=lambda: None, collect=False):
    """Calls fn on chunk-sized slices of the cyclic draws until `total` trials are done; returns seconds (and outputs)."""
    chunk = min(chunk, total)
    calls = -(-total // chunk)
    outs = []
    sync(); t0 = time.perf_counter()
    for i in range(calls):
        s = (i * chunk) % n0
        r = fn(*[x[s: s + chunk] for x in data])
        if collect and i * chunk < n0:
            outs.append(r)
    sync()
    return time.perf_counter() - t0, outs


def cat(outs, to_np):
    return [np.concatenate([to_np(o[k]) for o in outs])[:n0] for k in range(3)]


results, agree, notes = {}, {}, {}
ref = None


def record(name, fn, data, chunk, sync=lambda: None, to_np=lambda x: np.asarray(x)):
    global ref
    if name in skip:
        return
    t0 = time.perf_counter()
    drive(fn, data, chunk, min(totals[0], n0), sync)            # warm-up (and compilation)
    notes[name] = {"first_call_s": time.perf_counter() - t0}
    _, outs = drive(fn, data, chunk, n0, sync, collect=True)
    ok, ga, gc = cat(outs, to_np)
    if ref is None:
        ref = (ok.astype(bool), ga.astype(np.float64), gc.astype(np.float64))
    agree[name] = {"decision_agreement": float((ok.astype(bool) == ref[0]).mean()),
                   "max_rel_gmr_auc": float(np.max(np.abs(ga - ref[1]) / ref[1])), "max_rel_gmr_cmax": float(np.max(np.abs(gc - ref[2]) / ref[2]))}
    results[name] = {}
    for total in totals:
        secs = [drive(fn, data, chunk, total, sync)[0] for _ in range(a.reps)]
        results[name][str(total)] = {"seconds": secs, "median_s": float(np.median(secs)), "per_million_s": float(np.median(secs)) / total * 1e6}
        print(name, total, f"{np.median(secs):.4f} s", flush=True)


meta = {"loadavg_start": os.getloadavg(), "smi_start": smi(), "n0": n0, "totals": totals, "reps": a.reps}
# ---- CPU arms
record("numpy_cpu_f64", arms.sim_numpy, (eta, iov, eps), 5000)
import torch
meta["torch"] = torch.__version__; meta["cuda"] = torch.version.cuda
for threads in (1, 20):
    torch.set_num_threads(threads)
    tcpu = arms.make_torch("cpu", torch.float64)
    data = tuple(torch.from_numpy(x) for x in (eta, iov, eps))
    record(f"torch_cpu_f64_{threads}t", tcpu, data, 5000, to_np=lambda x: x.numpy())
torch.set_num_threads(20)
tcpu32 = arms.make_torch("cpu", torch.float32)
record("torch_cpu_f32_20t", tcpu32, tuple(torch.from_numpy(x).float() for x in (eta, iov, eps)), 5000, to_np=lambda x: x.numpy())
# ---- Rust scalar arms
for mode in ("1t", "mt", "1t32", "mt32"):
    name = f"rust_scalar_{'f32' if mode.endswith('32') else 'f64'}_{mode[:2]}"
    if name in skip:
        continue
    results[name] = {}
    for total in totals:
        out = f"/tmp/e4_rust_{mode}.bin"
        r = subprocess.run([a.rust_bin, a.draws, str(n0), str(total), str(a.reps), mode, out], capture_output=True, text=True, check=True)
        secs = [float(x) for x in r.stdout.split()]
        results[name][str(total)] = {"seconds": secs, "median_s": float(np.median(secs)), "per_million_s": float(np.median(secs)) / total * 1e6}
        print(name, total, f"{np.median(secs):.4f} s", flush=True)
    rec = np.frombuffer(open(out, "rb").read(), np.dtype([("ok", "u1"), ("ga", "<f8"), ("gc", "<f8")]))
    agree[name] = {"decision_agreement": float((rec["ok"].astype(bool) == ref[0]).mean()),
                   "max_rel_gmr_auc": float(np.max(np.abs(rec["ga"] - ref[1]) / ref[1])), "max_rel_gmr_cmax": float(np.max(np.abs(rec["gc"] - ref[2]) / ref[2]))}
# ---- GPU arms
if torch.cuda.is_available():
    dev = torch.device("cuda")
    sync = torch.cuda.synchronize
    for dtype, tag in ((torch.float64, "f64"), (torch.float32, "f32")):
        t0 = time.perf_counter()
        data = tuple(torch.from_numpy(x).to(dev, dtype) for x in (eta, iov, eps)); sync()
        notes[f"h2d_{tag}_s"] = time.perf_counter() - t0
        for compiled in (False, True):
            name = f"torch_gpu_{tag}_{'compiled' if compiled else 'eager'}"
            record(name, arms.make_torch(dev, dtype, compiled), data, 50_000, sync, to_np=lambda x: x.cpu().numpy())
    try:
        import cupy as cp
        for dt, tag in ((np.float64, "f64"), (np.float32, "f32")):
            data = tuple(cp.asarray(x, dtype=dt) for x in (eta, iov, eps))
            record(f"cupy_kernel_{tag}", arms.make_cupy(dt), data, 50_000, cp.cuda.Stream.null.synchronize, to_np=lambda x: cp.asnumpy(x))
    except ImportError as e:
        notes["cupy"] = f"not available: {e}"
meta.update({"loadavg_end": os.getloadavg(), "smi_end": smi()})
json.dump({"meta": meta, "notes": notes, "agreement": agree, "results": results}, open(a.out, "w"), indent=1)
print(json.dumps(agree, indent=1))
