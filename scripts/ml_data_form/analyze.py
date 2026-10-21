"""Tables A and the paired contrasts of PROTOCOL.md from OUTPUTS/ml/scenario_*.json (simulated run)."""
import json
from pathlib import Path

import numpy as np
import pandas as pd
from scipy import stats

OUT = Path("../../OUTPUTS/ml")
MARGIN, SME = np.log(1.05), np.log(0.90)      # equivalence margin (5%) and smallest meaningful effect (10% lower error)
PAIRS = {"H-E  P1 vs T1b": ("P1", "T1b"), "arch T1 vs T1b": ("T1", "T1b"), "H-S  T2b vs T1b": ("T2b", "T1b"),
         "H-S  P2 vs P1": ("P2", "P1"), "H-J  T2b vs P2": ("T2b", "P2"), "natural T2 vs T1": ("T2", "T1")}
ENDPOINTS = ["auclast", "cmax", "half_life"]


def load():
    rows, base = [], []
    for f in sorted(OUT.glob("scenario_r*_k*.json")):
        if "smoke" in f.name:
            continue
        d = json.loads(f.read_text())
        for r in d["rows"]:
            rows.append({"r": d["r"], "k": d["k"], **r})
        base.append({"r": d["r"], "k": d["k"], **d["baselines"], **{f"best_{a}": b["budget"] for a, b in d["best"].items()}})
    return pd.DataFrame(rows), pd.DataFrame(base)


def paired(df, a, b, col):
    w = df.pivot(index="rep", columns="arm", values=col)
    d = np.log(w[a] / w[b]).to_numpy()
    n = len(d); m = d.mean(); se = d.std(ddof=1) / np.sqrt(n); tcrit = stats.t.ppf(0.975, n - 1)
    return m, m - tcrit * se, m + tcrit * se, int((d < 0).sum()), n


def main():
    df, base = load()
    print("scenarios", len(base), "replicates per arm", df.groupby(["r", "k", "arm"]).size().min())
    ta = df.groupby(["r", "k", "arm"])[[f"{e}_mdae" for e in ENDPOINTS]].mean().round(4)
    ta.to_csv(OUT / "table_accuracy_by_scenario.csv")
    print(base[["r", "k", "sparse_auclast", "sparse_cmax", "oracle_noctx_auclast", "oracle_ctx_auclast", "oracle_noctx_cmax", "oracle_ctx_cmax", "icc_log_auc"]].round(3).to_string(index=False))
    pivot = df.groupby("arm")[[f"{e}_mdae" for e in ENDPOINTS]].mean().round(4)
    print("\nmean mdae over all scenarios:\n", pivot)
    res = []
    for name, (a, b) in PAIRS.items():
        for (r, k), g in df.groupby(["r", "k"]):
            for e in ENDPOINTS[:2]:
                m, lo, hi, wins, n = paired(g, a, b, f"{e}_mdae")
                res.append({"contrast": name, "r": r, "k": k, "endpoint": e, "log_ratio": m, "lo": lo, "hi": hi, "wins_a": wins, "n": n,
                            "equivalent_5pct": bool(lo > -MARGIN and hi < MARGIN), "better_10pct": bool(hi < SME)})
    R = pd.DataFrame(res); R.to_csv(OUT / "table_contrasts.csv", index=False)
    for name in PAIRS:
        s = R[R.contrast == name]
        print(f"\n{name}: ratio of median |rel error| a/b (95% CI), by r and K, AUClast | Cmax")
        for r in (0.25, 0.5, 1.0):
            line = []
            for k in (3, 4, 6):
                x = s[(s.r == r) & (s.k == k)]
                a_, c_ = x[x.endpoint == "auclast"].iloc[0], x[x.endpoint == "cmax"].iloc[0]
                f = lambda z: f"{np.exp(z.log_ratio):.3f}[{np.exp(z.lo):.3f},{np.exp(z.hi):.3f}]{'=' if z.equivalent_5pct else ''}"
                line.append(f"K{k}: {f(a_)} | {f(c_)}")
            print(f"  r={r}:  " + "   ".join(line))
    # epochs to the best validation loss, matched pairs
    ep = []
    for name, (a, b) in (("P1 vs T1b", ("P1", "T1b")), ("P2 vs T2b", ("P2", "T2b")), ("T1 vs T1b", ("T1", "T1b"))):
        for (r, k), g in df.groupby(["r", "k"]):
            w = g.pivot(index="rep", columns="arm", values="epochs")
            ep.append({"pair": name, "r": r, "k": k, "epochs_a": w[a].median(), "epochs_b": w[b].median(), "log_ratio": float(np.log(w[a] / w[b]).mean())})
    E = pd.DataFrame(ep); E.to_csv(OUT / "table_epochs.csv", index=False)
    print("\nepochs to best validation loss (median over replicates), a vs b:")
    print(E.groupby("pair")[["epochs_a", "epochs_b", "log_ratio"]].mean().round(3))
    print("\nepochs by arm (median over all):", df.groupby("arm").epochs.median().to_dict())


main()
