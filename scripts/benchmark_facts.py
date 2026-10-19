"""Every benchmark ratio quoted in the manuscript, from the tidy CSVs.

Run from publication/:  python3 scripts/benchmark_facts.py
Reads  OUTPUTS/validation/benchmark-measurements{,-replicate}.csv  and terminal-memory*.csv
Writes OUTPUTS/validation/benchmark-ratios.csv  (one row per ratio: primary, replicate, relative departure of the replicate)
and prints a summary. The primary run is the first complete run on the primary processor (scripts/collect_benchmarks.py);
the replicate is a second complete run of the same code on a new virtual machine of the same type.
"""
import csv
import statistics

from bench_ratios import ratios

V = "OUTPUTS/validation/"


def load(f):
    return {(r["harness"], r["group"], r["condition"], r["size"]): float(r["mean_us"]) for r in csv.DictReader(open(V + f))}


RUNS = {"primary": load("benchmark-measurements.csv"), "replicate": load("benchmark-measurements-replicate.csv")}


R = {k: ratios(v) for k, v in RUNS.items()}
rows = []
for k in R["primary"]:
    a, b = R["primary"][k], R["replicate"][k]
    rows.append({"ratio": k, "primary": a, "replicate": b, "drift_max": abs(b / a - 1)})
with open(V + "benchmark-ratios.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0]))
    w.writeheader()
    w.writerows(rows)

times = [abs(RUNS["replicate"][k] / RUNS["primary"][k] - 1) for k in RUNS["primary"]]
ratio_rows = [r for r in rows if "us," not in r["ratio"] and "ns per" not in r["ratio"] and "total ms" not in r["ratio"]]
print(f"timings: median |replicate/primary - 1| = {statistics.median(times):.1%}, max {max(times):.1%}")
print(f"ratios: median |replicate/primary - 1| {statistics.median(r['drift_max'] for r in ratio_rows):.1%}, "
      f"max {max(r['drift_max'] for r in ratio_rows):.1%}; {sum(r['drift_max'] > .10 for r in ratio_rows)} of {len(ratio_rows)} differ by more than 10%")

for r in rows:
    flag = " *" if r["drift_max"] > .10 and "us," not in r["ratio"] else ""
    print(f"{r['ratio']:<52} {r['primary']:9.3f} {r['replicate']:9.3f}{flag}")

# ---------------------------------------------------------------------------
# Summary statistics quoted in the text, written once here so that the prose
# (scripts/facts.R) reads them by name: benchmark-summary.csv (name, value, definition).
summary = []
def add(name, value, definition):
    summary.append({"name": name, "value": value, "definition": definition})

add("drift_times_median", statistics.median(times), "median |second run / first run - 1| over every timed measurement")
add("drift_times_max", max(times), "largest |second run / first run - 1| over every timed measurement")
add("drift_ratios_median", statistics.median(r["drift_max"] for r in ratio_rows), "median |second run / first run - 1| over the benchmark ratios")
add("ratios_n", len(ratio_rows), "number of ratios compared between the two runs")
add("ratios_over_10pct", sum(r["drift_max"] > .10 for r in ratio_rows), "ratios whose second run differs from the first by more than 10%")
# the interval widths of the Criterion estimates, relative to the mean time
for name, f in (("primary", "benchmark-measurements.csv"),):
    w = [(float(r["high_us"]) - float(r["low_us"])) / float(r["mean_us"]) for r in csv.DictReader(open(V + f))]
    add("ci_width_median", statistics.median(w), "median (upper - lower bound) / mean over all timed measurements")
    add("ci_width_max", max(w), "largest (upper - lower bound) / mean over all timed measurements")
# agreement checks made before timing
for tag, f in (("primary", "benchmark-agreement.csv"), ("replicate", "benchmark-agreement-replicate.csv")):
    a = [float(r["max_diff"]) for r in csv.DictReader(open(V + f))]
    add(f"agreement_{tag}_n", len(a), f"agreement checks made before timing, {tag} run")
    add(f"agreement_{tag}_max", max(a), f"largest scaled difference in the agreement checks, {tag} run")
with open(V + "benchmark-summary.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=["name", "value", "definition"])
    w.writeheader()
    w.writerows(summary)
