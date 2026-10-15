"""Every benchmark ratio quoted in the manuscript, from the tidy CSVs.

Run from publication/:  python3 scripts/benchmark_facts.py
Reads  OUTPUTS/validation/benchmark-measurements{,-replicate,-earlier,-noiseless}.csv  and terminal-memory*.csv
Writes OUTPUTS/validation/benchmark-ratios.csv  (one row per ratio: primary, replicate, earlier, noiseless, relative departure of the replicate)
and prints a summary. The primary run is on the current code; replicate is a second complete run of the same code; earlier
is a complete run on the earlier code (before the pure log-down rule and the IV-bolus segment were added to the exposure
kernels); the noiseless column is the first set of runs on synthetic_batch (noiseless monoexponential declines), also on the
earlier code.
"""
import csv
import statistics

V = "OUTPUTS/validation/"


def load(f):
    return {(r["harness"], r["group"], r["condition"], r["size"]): float(r["mean_us"]) for r in csv.DictReader(open(V + f))}


RUNS = {"primary": load("benchmark-measurements.csv"), "replicate": load("benchmark-measurements-replicate.csv"),
        "earlier": load("benchmark-measurements-earlier.csv"), "noiseless": load("benchmark-measurements-noiseless.csv")}


def ratios(d):
    g = lambda h, gr, c, s: d[(h, gr, c, str(s))]
    out = {}
    for t in [12, 24, 48, 96, 192, 384, 768, 1536]:
        rf, ro, st = (g("terminal_sweep", "terminal_by_time", c, t) for c in ("reference:refit", "reference:rolling", "tensor:staged"))
        out[f"terminal S_math, T={t}"] = rf / ro
        out[f"terminal S_execution, T={t}"] = ro / st
        out[f"terminal S_combined, T={t}"] = rf / st
        out[f"terminal ns per profile-sample, refit, T={t}"] = rf * 1000 / (64 * t)
        out[f"terminal total ms, refit, T={t}"] = rf / 1000
    for n in [8, 32, 128, 512, 2048, 8192]:
        rf, ro, st = (g("terminal_sweep", "terminal_by_profiles_t24", c, n) for c in ("reference:refit", "reference:rolling", "tensor:staged"))
        out[f"terminal S_math, N={n}"] = rf / ro
        out[f"terminal S_execution, N={n}"] = ro / st
        out[f"terminal S_combined, N={n}"] = rf / st
    for n in [8, 32, 128, 512, 2048]:
        ref = g("auc", "exposure_metrics", "reference", n)
        out[f"exposure fused/reference, N={n}"] = g("auc", "exposure_metrics", "tensor:fused", n) / ref
        out[f"exposure eager/reference, N={n}"] = g("auc", "exposure_metrics", "tensor:eager", n) / ref
    for t in [12, 24, 48, 96]:
        ref = g("auc", "exposure_metrics_by_time", "reference", t)
        out[f"exposure fused/reference, T={t}"] = g("auc", "exposure_metrics_by_time", "tensor:fused", t) / ref
        out[f"exposure eager/reference, T={t}"] = g("auc", "exposure_metrics_by_time", "tensor:eager", t) / ref
    for tag, gr, sz in (("N", "layout_by_profiles_t24", [8, 32, 128, 512, 2048]), ("T", "layout_by_time_n128", [12, 24, 48, 96])):
        for s in sz:
            pm = g("layout_simd", gr, "profile_major:kernel_only", s)
            out[f"layout blocked/profile-major, {tag}={s}"] = g("layout_simd", gr, "blocked_aosoa:kernel_only", s) / pm
            out[f"layout blocked+conversion/profile-major, {tag}={s}"] = g("layout_simd", gr, "blocked_aosoa:with_conversion", s) / pm
            out[f"layout time-major/profile-major, {tag}={s}"] = g("layout_simd", gr, "time_major:kernel_only", s) / pm
    for t in [16, 64, 256, 1024]:
        a = g("associative", "segment_tree_point_update", "full_recompute", t)
        b = g("associative", "segment_tree_point_update", "segment_tree_update", t)
        out[f"segment tree factor, T={t}"] = a / b
        out[f"segment tree rebuild us, T={t}"] = a
        out[f"segment tree update us, T={t}"] = b
    for tag, gr, sz in (("N", "exposure_apso_by_n_t24", [8, 32, 128, 512, 2048]), ("T", "exposure_apso_by_time_n64", [12, 24, 48, 96])):
        for s in sz:
            out[f"apso/fused, {tag}={s}"] = g("exposure_apso", gr, "apso", s) / g("exposure_apso", gr, "fused", s)
    return out


R = {k: ratios(v) for k, v in RUNS.items()}
rows = []
for k in R["primary"]:
    a, b, e, c = R["primary"][k], R["replicate"][k], R["earlier"][k], R["noiseless"][k]
    rows.append({"ratio": k, "primary": a, "replicate": b, "earlier": e, "noiseless": c, "drift_max": abs(b / a - 1)})
with open(V + "benchmark-ratios.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0]))
    w.writeheader()
    w.writerows(rows)

times = [abs(RUNS["replicate"][k] / RUNS["primary"][k] - 1) for k in RUNS["primary"]]
ratio_rows = [r for r in rows if "us," not in r["ratio"] and "ns per" not in r["ratio"] and "total ms" not in r["ratio"]]
print(f"timings: median |replicate/primary - 1| = {statistics.median(times):.1%}, max {max(times):.1%}")
print(f"ratios: median |replicate/primary - 1| {statistics.median(r['drift_max'] for r in ratio_rows):.1%}, "
      f"max {max(r['drift_max'] for r in ratio_rows):.1%}; {sum(r['drift_max'] > .10 for r in ratio_rows)} of {len(ratio_rows)} differ by more than 10%")

# Controls: the same harness on the earlier and the current code, alternated (old1, new1, old2, new2).
ctl = list(csv.DictReader(open(V + "benchmark-controls.csv")))
def med(a, b):
    return statistics.median(abs(float(r[a]) / float(r[b]) - 1) for r in ctl)
print(f"controls ({len(ctl)} measurements): same code, repeated: old1/old2 {med('old1','old2'):.1%}, new1/new2 {med('new1','new2'):.1%}; "
      f"earlier vs current code: old1/new1 {med('old1','new1'):.1%}, old2/new2 {med('old2','new2'):.1%}")
for r in rows:
    flag = " *" if r["drift_max"] > .10 and "us," not in r["ratio"] else ""
    print(f"{r['ratio']:<52} {r['primary']:9.3f} {r['replicate']:9.3f} {r['earlier']:9.3f} {r['noiseless']:9.3f}{flag}")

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
add("controls_n", len(ctl), "number of control measurements (same harness, earlier and current code, alternated)")
add("controls_same_old", med("old1", "old2"), "median |old2/old1 - 1|: earlier code repeated")
add("controls_same_new", med("new1", "new2"), "median |new2/new1 - 1|: current code repeated")
add("controls_code_old1_new1", med("old1", "new1"), "median |new1/old1 - 1|: earlier against current code, first pair")
add("controls_code_old2_new2", med("old2", "new2"), "median |new2/old2 - 1|: earlier against current code, second pair")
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
