"""Writes OUTPUTS/chronology.csv: the dated record behind Table 1 and the personal record supplement/record.qmd (when each rule, control, or correction was
committed, and of which kind), with the date and subject read from git, not typed. `kind` is the author's classification:
  constitutive  a rule in the specification or project guide before the comparison it governs
  pre-run       baselines or thresholds declared in a protocol before the run
  post-look     a control added after seeing a first result and logged as a deviation (the run was repeated)
  correction    an earlier claim of the project withdrawn or relabelled by a later audit
  result        a measured outcome committed
  implemented   a capability added to the software during this work
"""
import csv, subprocess
from pathlib import Path

REPOS = {"pub": Path("."), "opnca": Path("/Users/jprybylski/opnca")}
ITEMS = [  # key, repo, hash, kind
    ("spec", "opnca", "860a167", "constitutive"),
    ("phase0", "opnca", "0224ee4", "constitutive"),
    ("ml_protocol", "pub", "70cb40c", "pre-run"),
    ("ml_endpoints", "pub", "8d3ab72", "pre-run"),
    ("ml_padded", "pub", "bc6d429", "post-look"),
    ("ml_occasions", "pub", "a080970", "pre-run"),
    ("tw_protocol", "pub", "5541b85", "pre-run"),
    ("tw_kernel", "pub", "d44f75f", "pre-run"),
    ("tw_b2", "pub", "8b152b5", "pre-run"),
    ("audit_sim", "opnca", "159c0bb", "correction"),
    ("audit_figures", "opnca", "5018367", "correction"),
    ("e2_result", "pub", "0c10265", "result"),
    ("e3_lean", "pub", "f9b6c0d", "post-look"),
    ("e4_arms", "pub", "4e12b9a", "pre-run"),
    ("e4_f32", "pub", "83239f4", "post-look"),
    ("closed", "pub", "f178efb", "result"),
    ("input_hash", "opnca", "f4d3cfc", "implemented"),
]
rows = []
for key, repo, h, kind in ITEMS:
    out = subprocess.run(["git", "-C", str(REPOS[repo]), "log", "-1", "--format=%H|%cI|%s", h], capture_output=True, text=True, check=True).stdout.strip()
    full, when, subject = out.split("|", 2)
    rows.append((key, repo, full[:7], when, kind, subject))
with open("OUTPUTS/chronology.csv", "w", newline="") as fh:
    w = csv.writer(fh); w.writerow(["key", "repo", "hash", "committed", "kind", "subject"]); w.writerows(rows)
for r in rows:
    print(r[0], r[2], r[3][:16], r[4])
