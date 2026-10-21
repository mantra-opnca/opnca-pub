"""E2 of PROTOCOL.md: ratios of the lane-batched kernel (C) to the better profile-wise kernel (B or B2) from the Criterion output."""
import re
import sys
from pathlib import Path

import pandas as pd

RAW = Path("../../OUTPUTS/tensor_win/raw-fim")
UNIT = {"ns": 1e-9, "µs": 1e-6, "ms": 1e-3, "s": 1.0}


def parse(path):
    rows, name = [], None
    for line in path.read_text().splitlines():
        m = re.match(r"^(fim_kernel/\S+)\s*(?:time:\s*\[(.*)\])?", line)
        if m and m.group(2) is None and line.startswith("fim_kernel/"):
            name = m.group(1); continue
        t = re.search(r"time:\s*\[([\d.]+) (\S+) ([\d.]+) (\S+) ([\d.]+) (\S+)\]", line)
        if t:
            if line.startswith("fim_kernel/"):
                name = line.split()[0]
            _, structure, arm_n = name.split("/", 2)[0], name.split("/")[1], name.split("/")[2:]
            arm, n = arm_n[0], int(arm_n[1])
            rows.append({"structure": structure, "arm": arm, "n": n, "seconds": float(t.group(3)) * UNIT[t.group(4)],
                         "low": float(t.group(1)) * UNIT[t.group(2)], "high": float(t.group(5)) * UNIT[t.group(6)]})
    return pd.DataFrame(rows)


out = []
for build in ("default", "native"):
    df = parse(RAW / f"crit_fim_kernel_{build}.txt"); df["build"] = build; out.append(df)
df = pd.concat(out)
df.to_csv(RAW.parent / "e2_fim_kernel_times.csv", index=False)
w = df.pivot_table(index=["build", "structure", "n"], columns="arm", values="seconds")
w["best_profilewise"] = w[["b_scalar", "b2_perturbations"]].min(axis=1)
w["c8_vs_best"] = w["best_profilewise"] / w["c8_profiles"]
w["c4_vs_best"] = w["best_profilewise"] / w["c4_profiles"]
w["b2_vs_b"] = w["b_scalar"] / w["b2_perturbations"]
w["c8_vs_b"] = w["b_scalar"] / w["c8_profiles"]
w["b_vs_a"] = w["a_model"] / w["b_scalar"]
w["closed_form_vs_best"] = w["best_profilewise"] / w["d_closed_form"]
w.round(4).to_csv(RAW.parent / "e2_fim_kernel_ratios.csv")
pd.set_option("display.width", 200)
print(w[["a_model", "b_scalar", "b2_perturbations", "c4_profiles", "c8_profiles", "c8_vs_best", "c4_vs_best", "b2_vs_b", "c8_vs_b"]].round(3))
print("\nclosed form (algorithm effect) vs best profile-wise:\n", w["closed_form_vs_best"].dropna().round(1))
