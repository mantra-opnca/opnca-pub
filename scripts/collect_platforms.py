"""Tidy files for the timings on every processor (scripts/cloud_bench.sh).

Run from publication/ after scripts/collect_benchmarks.py:  python3 scripts/collect_platforms.py

Reads   every OUTPUTS/validation/raw-<tag>/ that has a machine.txt (written by cloud_bench.sh); the primary
        processor is PRIMARY of scripts/collect_benchmarks.py
Writes  OUTPUTS/validation/platforms.csv                 one row per run: tag, role, CPU, machine type, zone, flags
        OUTPUTS/validation/benchmark-platform-ratios.csv the benchmark ratios of scripts/bench_ratios.py, one column per run
        OUTPUTS/validation/benchmark-platform-summary.csv name, value, definition (the quantities quoted in the text)

A tag ending in -rep is the second complete run of the platform whose tag precedes it; a tag ending in -native is
the same machine built with -C target-cpu=native; the other tags are primary runs with baseline code generation.
"""
import csv
import re
import statistics
from pathlib import Path

from bench_ratios import ratios
from collect_benchmarks import AGREE, PRIMARY, memory, parse

V = Path("OUTPUTS/validation")
NOT_RATIO = ("us,", "ns per", "total ms")


def machine(raw: Path, tag: str) -> dict:
    t = (raw / "machine.txt").read_text()
    g = lambda pat: (re.search(pat, t, re.M) or [None, ""])[1].strip()
    return {"tag": tag, "machine_type": g(r"^machine_type: (.*)$"), "zone": g(r"^zone: (.*)$"),
            "cpu": g(r"^Model name:\s*(.*)$"), "vcpu": g(r"^CPU\(s\):\s*(.*)$"),
            "rustc": g(r"^rustc: rustc (\S+)"), "rustflags": g(r"^rustflags_extra: (.*)$")}


def role(tag: str) -> str:
    return "replicate" if tag.endswith("-rep") else "native" if tag.endswith("-native") else "primary"


runs = {}
for p in sorted(V.glob("raw-*")):
    if (p / "machine.txt").exists() and (p / "crit_terminal_sweep.txt").exists():     # a benchmark run, not e.g. raw-schedule
        runs[p.name.removeprefix("raw-")] = p

info = [machine(p, t) for t, p in runs.items()]
for r in info:
    r["role"] = role(r["tag"])

meas = {t: {(r["harness"], r["group"], r["condition"], r["size"]): r["mean_us"] for r in parse(p)} for t, p in runs.items()}
width = {t: [(r["high_us"] - r["low_us"]) / r["mean_us"] for r in parse(p)] for t, p in runs.items()}
R = {t: ratios(m) for t, m in meas.items()}
names = [k for k in R[PRIMARY]]

with open(V / "platforms.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=["tag", "role", "cpu", "machine_type", "zone", "vcpu", "rustc", "rustflags"])
    w.writeheader()
    w.writerows(info)
with open(V / "benchmark-platform-ratios.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["ratio"] + list(R))
    for k in names:
        w.writerow([k] + [R[t][k] for t in R])

summary = []
def add(name, value, definition):
    summary.append({"name": name, "value": value, "definition": definition})

add("platform_runs", len(runs), "number of complete runs of the timing harnesses, all platforms")
ratio_names = [k for k in names if not any(s in k for s in NOT_RATIO)]
for t, p in runs.items():
    a = [float(m["d"]) for m in AGREE.finditer("".join(x.read_text() for x in sorted(p.glob("crit_*.txt"))))]
    add(f"agreement_n_{t}", len(a), f"agreement checks made before timing, run {t}")
    add(f"agreement_max_{t}", max(a), f"largest scaled difference in the agreement checks, run {t}")
    add(f"timed_n_{t}", len(meas[t]), f"timed measurements, run {t}")
    add(f"ci_width_median_{t}", statistics.median(width[t]), f"median (upper - lower bound) / mean of the Criterion estimates, run {t}")
    e, s = memory(p)
    add(f"mem_eager_{t}", e, f"peak allocation of eager terminal selection in bytes, run {t}")
    add(f"mem_staged_{t}", s, f"peak allocation of staged terminal selection in bytes, run {t}")
# second run against first run, per platform
for t in runs:
    if role(t) != "replicate":
        continue
    base = t.removesuffix("-rep")
    dt = [abs(meas[t][k] / meas[base][k] - 1) for k in meas[base]]
    dr = [abs(R[t][k] / R[base][k] - 1) for k in ratio_names]
    add(f"drift_times_median_{base}", statistics.median(dt), f"median |second run / first run - 1| over every timed measurement, {base}")
    add(f"drift_ratios_median_{base}", statistics.median(dr), f"median |second run / first run - 1| over the benchmark ratios, {base}")
    add(f"drift_ratios_over_10_{base}", sum(x > .10 for x in dr), f"ratios whose second run differs from the first by more than 10%, {base}")
# another processor against the primary one, on the ratios, from the first baseline runs
for t in runs:
    if t == PRIMARY or role(t) != "primary":
        continue
    d = [abs(R[t][k] / R[PRIMARY][k] - 1) for k in ratio_names]
    add(f"vs_primary_ratios_median_{t}", statistics.median(d), f"median |ratio on {t} / ratio on the primary processor - 1| over the benchmark ratios")
add("ratios_n", len(ratio_names), "number of benchmark ratios compared")
with open(V / "benchmark-platform-summary.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=["name", "value", "definition"])
    w.writeheader()
    w.writerows(summary)

print(f"{len(runs)} runs: {', '.join(runs)}")
for r in summary:
    if r["name"].startswith(("drift", "vs_primary", "agreement_max")):
        print(f"{r['name']:<36} {r['value']}")
