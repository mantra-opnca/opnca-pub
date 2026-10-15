"""Parse the raw Criterion output copied to OUTPUTS/validation/ into tidy CSVs.

Run from publication/:  python3 scripts/collect_benchmarks.py

Runs (each a directory of crit_<harness>.txt and terminal_memory.txt):
  raw             primary run, current code (scripts/run_benchmarks.sh)
  raw-replicate   a second complete run, same code and harness
  raw-earlier     a complete run on the earlier code, before the pure log-down rule and the
                  IV-bolus segment were added to the exposure kernels
  raw-noiseless   the first set of runs (earlier code) on noiseless monoexponential batches
  raw-controls/   {old1, old2, new1, new2, ...}: the control runs that separate the effect
                  of the code from run-to-run noise (four harnesses, no terminal sweep)
Output: OUTPUTS/validation/benchmark-measurements{,-replicate,-earlier,-noiseless}.csv
        columns: harness, group, condition, size, mean_us, low_us, high_us
        (mean_us is the Criterion point estimate; low/high bound its confidence interval)
        OUTPUTS/validation/terminal-memory{,-replicate,-earlier,-noiseless}.csv
        OUTPUTS/validation/benchmark-agreement{,-replicate}.csv  (the AGREEMENT lines printed by the
        harnesses before each batch was timed: harness, group, N, T, comparison, max_diff)
        OUTPUTS/validation/benchmark-controls.csv  (every measurement of the control runs, one column per run)
"""
import csv
import re
from pathlib import Path

out = Path("OUTPUTS/validation")
UNIT = {"ns": 1e-3, "µs": 1.0, "us": 1.0, "ms": 1e3, "s": 1e6}
PAT = re.compile(
    r"(?:^|\n)(?P<name>\S[^\n]*?)\s*\n?\s+time:\s+\[(?P<a>[\d.]+) (?P<au>\S+) (?P<b>[\d.]+) (?P<bu>\S+) (?P<c>[\d.]+) (?P<cu>\S+)\]"
)
AGREE = re.compile(r"^AGREEMENT (?P<group>\S+) N=(?P<n>\d+) T=(?P<t>\d+) (?P<what>\S+) max_diff=(?P<d>\S+)$", re.M)


def parse(raw: Path) -> list[dict]:
    rows = []
    for path in sorted(raw.glob("crit_*.txt")):
        harness = path.stem.removeprefix("crit_")
        seen = set()
        for m in PAT.finditer(path.read_text()):
            name = m["name"].strip()
            if name in seen or "/" not in name or name.startswith("AGREEMENT"):
                continue
            seen.add(name)
            parts = name.split("/")
            group, size = parts[0], parts[-1]
            condition = "/".join(parts[1:-1]) if len(parts) > 2 else parts[1]
            if len(parts) == 2:  # no size component (e.g. a single named benchmark)
                condition, size = parts[1], ""
            rows.append({
                "harness": harness, "group": group, "condition": condition, "size": size,
                "mean_us": float(m["b"]) * UNIT[m["bu"]],
                "low_us": float(m["a"]) * UNIT[m["au"]],
                "high_us": float(m["c"]) * UNIT[m["cu"]],
            })
    return rows


def memory(raw: Path):
    m = re.search(r"eager=(\d+), staged=(\d+)", (raw / "terminal_memory.txt").read_text())
    return int(m[1]), int(m[2])


def collect(raw: Path, suffix: str) -> None:
    rows = parse(raw)
    with open(out / f"benchmark-measurements{suffix}.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)
    e, s = memory(raw)
    with open(out / f"terminal-memory{suffix}.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["profiles", "samples", "eager_peak_bytes", "staged_peak_bytes", "ratio"])
        w.writerow([512, 96, e, s, round(e / s, 2)])
    print(f"{raw.name}: {len(rows)} measurements; terminal memory eager {e} staged {s} ratio {e / s:.2f}")


def collect_agreement(raw: Path, suffix: str = "") -> None:
    rows = []
    for path in sorted(raw.glob("crit_*.txt")):
        harness = path.stem.removeprefix("crit_")
        for m in AGREE.finditer(path.read_text()):
            rows.append({"harness": harness, "group": m["group"], "n": int(m["n"]), "t": int(m["t"]),
                         "comparison": m["what"], "max_diff": float(m["d"])})
    with open(out / f"benchmark-agreement{suffix}.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["harness", "group", "n", "t", "comparison", "max_diff"])
        w.writeheader()
        w.writerows(rows)
    print(f"{raw.name}: {len(rows)} agreement checks, largest difference {max(r['max_diff'] for r in rows):.2e}")


def collect_controls() -> None:
    ctl = out / "raw-controls"
    runs = {p.name: {(r["harness"], r["group"], r["condition"], r["size"]): r["mean_us"] for r in parse(p)}
            for p in sorted(ctl.iterdir()) if p.is_dir()}
    keys = sorted(set.intersection(*[set(v) for v in runs.values()]))
    with open(out / "benchmark-controls.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["harness", "group", "condition", "size"] + list(runs))
        for k in keys:
            w.writerow(list(k) + [runs[r][k] for r in runs])
    print(f"controls: {list(runs)} on {len(keys)} common measurements")


if __name__ == "__main__":
    collect(out / "raw", "")
    collect(out / "raw-replicate", "-replicate")
    collect(out / "raw-earlier", "-earlier")
    collect(out / "raw-noiseless", "-noiseless")
    collect_agreement(out / "raw")
    collect_agreement(out / "raw-replicate", "-replicate")
    collect_controls()
