"""Multi-occasion (IOV) extension of PROTOCOL.md: paired contrasts TJ/T1b, PJ/T1b, TJ/PJ from OUTPUTS/ml/occasions_r*_p*.json.

H-O1: the benefit of context (TJ and PJ against T1b) grows with the number of occasions P at a fixed IOV/IIV ratio, and is
largest at the lowest ratios. H-O2: TJ and PJ are equivalent (5% margin on the paired log ratio). Also the fraction of the
oracle's error reduction (known model, with and without the other occasions) that each arm captures.
"""
import json
from pathlib import Path

import numpy as np
import pandas as pd
from scipy import stats

OUT = Path("../../OUTPUTS/ml")
MARGIN = np.log(1.05)
PAIRS = {"TJ vs T1b": ("TJ", "T1b"), "PJ vs T1b": ("PJ", "T1b"), "TJ vs PJ": ("TJ", "PJ")}
ENDPOINTS = ["auclast", "cmax"]


def load():
    rows, base = [], []
    for f in sorted(OUT.glob("occasions_r*_p*.json")):
        d = json.loads(f.read_text())
        key = {"r": d["r"], "p": d["periods"]}
        rows += [{**key, **r} for r in d["rows"]]
        base.append({**key, **d["baselines"]})
    return pd.DataFrame(rows), pd.DataFrame(base)


def paired(g, a, b, col):
    w = g.pivot(index="rep", columns="arm", values=col)
    d = np.log(w[a] / w[b]).to_numpy()
    n = len(d); m = d.mean(); se = d.std(ddof=1) / np.sqrt(n); t = stats.t.ppf(0.975, n - 1)
    return m, m - t * se, m + t * se, int((d < 0).sum()), n


def main():
    df, base = load()
    print("scenarios", len(base), "replicates per arm", df.groupby(["r", "p", "arm"]).size().min())
    res = []
    for (r, p), g in df.groupby(["r", "p"]):
        for name, (a, b) in PAIRS.items():
            for e in ENDPOINTS:
                m, lo, hi, wins, n = paired(g, a, b, f"{e}_mdae")
                res.append({"contrast": name, "r": r, "p": p, "endpoint": e, "ratio": np.exp(m), "lo": np.exp(lo), "hi": np.exp(hi),
                            "wins_a": wins, "n": n, "equivalent_5pct": bool(lo > -MARGIN and hi < MARGIN)})
    R = pd.DataFrame(res); R.to_csv(OUT / "table_occasions_contrasts.csv", index=False)

    acc = df.groupby(["r", "p", "arm"])[[f"{e}_mdae" for e in ENDPOINTS]].mean().reset_index()
    cap = []
    for _, b in base.iterrows():
        a = acc[(acc.r == b.r) & (acc.p == b.p)].set_index("arm")
        for e, no, ctx in (("auclast", b.oracle_noctx_auclast, b.oracle_ctx_auclast), ("cmax", b.oracle_noctx_cmax, b.oracle_ctx_cmax)):
            gain = no - ctx
            row = {"r": b.r, "p": b.p, "endpoint": e, "icc_log_auc": b.icc_log_auc, "oracle_reduction": 1 - ctx / no}
            for arm in ("TJ", "PJ"):
                red = a.loc["T1b", f"{e}_mdae"] - a.loc[arm, f"{e}_mdae"]
                row[f"{arm}_reduction"] = red / a.loc["T1b", f"{e}_mdae"]
                row[f"{arm}_captured"] = red / (a.loc["T1b", f"{e}_mdae"] * (gain / no)) if gain > 0 else np.nan
            cap.append(row)
    C = pd.DataFrame(cap); C.to_csv(OUT / "table_occasions_capture.csv", index=False)

    f = lambda z: f"{z.ratio:.3f}[{z.lo:.3f},{z.hi:.3f}]{'=' if z.equivalent_5pct else ''}"
    for name in PAIRS:
        s = R[R.contrast == name]
        print(f"\n{name}: ratio of median |rel error| (95% CI, '=' equivalent within 5%), AUClast | Cmax")
        for r in sorted(s.r.unique()):
            line = []
            for p in sorted(s.p.unique()):
                x = s[(s.r == r) & (s.p == p)]
                line.append(f"P{p}: {f(x[x.endpoint == 'auclast'].iloc[0])} | {f(x[x.endpoint == 'cmax'].iloc[0])}")
            print(f"  IOV/IIV {r}:  " + "   ".join(line))
    print("\nerror reduction from the other occasions (1 - ratio), oracle vs arms, AUClast:")
    print(C[C.endpoint == "auclast"][["r", "p", "icc_log_auc", "oracle_reduction", "TJ_reduction", "PJ_reduction", "TJ_captured", "PJ_captured"]].round(3).to_string(index=False))
    # H-O1: reduction against P by ratio (TJ, AUClast)
    print("\nH-O1 (TJ reduction of AUClast error, by P within ratio):")
    for r, g in C[C.endpoint == "auclast"].groupby("r"):
        print(f"  {r}: " + ", ".join(f"P{int(p)} {x:.3f}" for p, x in zip(g.p, g.TJ_reduction)))
    print("\nepochs by arm (median):", df.groupby("arm").epochs.median().to_dict())


main()
