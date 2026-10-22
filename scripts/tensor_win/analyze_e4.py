"""E4 of PROTOCOL.md: ratios to the best all-cores CPU arm of the same precision, and lines of code per arm."""
import json
import re
from pathlib import Path

import pandas as pd

d = json.loads(Path("../../OUTPUTS/tensor_win/e4_gpu_trial.json").read_text())
rows = []
for arm, v in d["results"].items():
    prec = "f32" if "f32" in arm else "f64"
    base = d["results"][f"rust_scalar_{prec}_mt"]
    for total, x in v.items():
        rows.append({"arm": arm, "precision": prec, "trials": int(total), "median_s": x["median_s"], "min_s": min(x["seconds"]), "max_s": max(x["seconds"]),
                     "per_million_s": x["per_million_s"], "speedup_vs_all_cores_rust": base[total]["median_s"] / x["median_s"],
                     "speedup_vs_one_thread_rust": d["results"][f"rust_scalar_{prec}_1t"][total]["median_s"] / x["median_s"]})
t = pd.DataFrame(rows)
t.to_csv("../../OUTPUTS/tensor_win/e4_speedups.csv", index=False)
print(t[t.trials == 1_000_000][["arm", "median_s", "speedup_vs_all_cores_rust", "speedup_vs_one_thread_rust"]].round(3).to_string(index=False))


def lines(text):
    return sum(1 for ln in text.splitlines() if ln.strip() and not ln.strip().startswith(("#", "//", '"""', "///")))


arms = Path("e4/arms.py").read_text()
rust = Path("e4/scalar_rust/src/main.rs").read_text()
def span(src, start, end):
    i = src.index(start); j = src.index(end, i); return src[i:j]
loc = {"numpy": lines(span(arms, "def sim_numpy", "def tost")) + lines(span(arms, "def tost", "def make_torch")),
       "torch (eager or compiled)": lines(span(arms, "def make_torch", "CUDA_SRC")) + lines(span(arms, "def tost", "def make_torch")),
       "cupy raw kernel (CUDA C + wrapper)": lines(span(arms, "CUDA_SRC", "def make_cupy")) + lines(arms[arms.index("def make_cupy"):]),
       "scalar rust": lines(span(rust, "macro_rules! make_trial", "make_trial!(trial, f64)"))}
print("\nlines of code:", loc)
Path("../../OUTPUTS/tensor_win/e4_loc.json").write_text(json.dumps(loc, indent=1))
