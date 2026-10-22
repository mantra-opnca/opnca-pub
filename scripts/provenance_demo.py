"""Writes OUTPUTS/provenance_demo.csv: opnca run on the Theoph profiles under four conditions, with the hashes of each result row
(first 12 hexadecimal digits), to show what the two hashes do and do not follow. The CLI of the opnca commit in the reproducibility
bundle is used (OPNCA_BIN, default /Users/jprybylski/opnca/target/release/opnca); the same hashes come from the R interface."""
import csv, hashlib, os, subprocess, tempfile
from pathlib import Path

BIN = os.environ.get("OPNCA_BIN", "/Users/jprybylski/opnca/target/release/opnca")
OUT = Path("OUTPUTS/provenance_demo.csv")
tmp = Path(tempfile.mkdtemp())
subprocess.run(["Rscript", "-e", f'd<-Theoph; o<-data.frame(USUBJID=as.character(d$Subject),ACTUAL_TIME=d$Time,CONC=d$conc,DOSE=d$Dose*d$Wt,ROUTE="extravascular"); write.csv(o,"{tmp}/theoph.csv",row.names=FALSE)'], check=True)
rows = list(csv.reader(open(tmp / "theoph.csv")))
changed = [r[:] for r in rows]; changed[5][2] = repr(float(changed[5][2]) * 1.1)
csv.writer(open(tmp / "theoph_changed.csv", "w", newline="")).writerows(changed)
version = subprocess.run([BIN, "--version"], capture_output=True, text=True, check=True).stdout.strip()

def run(name, inp, extra, label, change):
    out = tmp / f"{name}.csv"
    subprocess.run([BIN, "calculate", "--input", str(tmp / inp), "--metrics", "cmax,auclast,lambda_z", "--output", str(out), *extra], check=True, capture_output=True)
    r = list(csv.DictReader(open(out)))
    ph, ih = {x["plan_hash"] for x in r}, {x["input_hash"] for x in r}
    assert len(ph) == 1 and len(ih) == 1
    return [label, change, next(iter(ph))[:12], next(iter(ih))[:12], len(r)]

cases = [
    ("base", "theoph.csv", [], "Tensor engine, default policies", "None"),
    ("ref", "theoph.csv", ["--engine", "reference"], "Reference engine, default policies", "Engine"),
    ("data", "theoph_changed.csv", [], "Tensor engine, one concentration changed", "Data"),
    ("policy", "theoph.csv", ["--blq-postdose", "zero"], "Tensor engine, post-dose BLQ rule changed", "Policy"),
]
res = [run(*c) for c in cases]
base = res[0]
with open(OUT, "w", newline="") as fh:
    w = csv.writer(fh)
    w.writerow(["condition", "changed", "plan_hash", "input_hash", "rows", "plan_hash_same_as_base", "input_hash_same_as_base", "opnca"])
    for r in res:
        w.writerow(r + [r[2] == base[2], r[3] == base[3], version])
print(open(OUT).read())
