"""Parse the raw Criterion output copied to OUTPUTS/validation/raw/ into one tidy CSV.

Run from publication/:  python3 scripts/collect_benchmarks.py

Input : OUTPUTS/validation/raw/crit_<harness>.txt   (cargo bench -p opnca-benches --bench <harness>
        -- --warm-up-time 1 --measurement-time 3 --sample-size 20 --noplot; the simulation harness
        used --sample-size 10)
Output: OUTPUTS/validation/benchmark-measurements.csv
        columns: harness, group, condition, size, mean_us, low_us, high_us
        (mean_us is the Criterion point estimate; low/high bound its confidence interval)
Also writes OUTPUTS/validation/terminal-memory.csv from terminal_memory.txt.
"""
import csv
import re
from pathlib import Path

raw = Path("OUTPUTS/validation/raw")
out = Path("OUTPUTS/validation")
UNIT = {"ns": 1e-3, "µs": 1.0, "us": 1.0, "ms": 1e3, "s": 1e6}
PAT = re.compile(
    r"(?:^|\n)(?P<name>\S[^\n]*?)\s*\n?\s+time:\s+\[(?P<a>[\d.]+) (?P<au>\S+) (?P<b>[\d.]+) (?P<bu>\S+) (?P<c>[\d.]+) (?P<cu>\S+)\]"
)

rows = []
for path in sorted(raw.glob("crit_*.txt")):
    harness = path.stem.removeprefix("crit_")
    seen = set()
    for m in PAT.finditer(path.read_text()):
        name = m["name"].strip()
        if name in seen or "/" not in name:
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

with open(out / "benchmark-measurements.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0]))
    w.writeheader()
    w.writerows(rows)
print(f"{len(rows)} measurements from {len(list(raw.glob('crit_*.txt')))} harness outputs")

mem = re.search(r"eager=(\d+), staged=(\d+)", (raw / "terminal_memory.txt").read_text())
with open(out / "terminal-memory.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["profiles", "samples", "eager_peak_bytes", "staged_peak_bytes", "ratio"])
    e, s = int(mem[1]), int(mem[2])
    w.writerow([512, 96, e, s, round(e / s, 2)])
print("terminal memory ratio", round(e / s, 2))
