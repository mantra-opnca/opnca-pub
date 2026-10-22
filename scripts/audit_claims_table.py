"""Writes OUTPUTS/tensor_win/claims_audit.csv: the speed claims of the opnca repository that the audit (opnca#65, protocol E1)
withdrew or relabelled, with the figure that the matched re-run gives. The measurements are read from the raw Criterion output of
the re-run on the quiet cloud VM (OUTPUTS/validation/raw-audit/crit_*.txt, opnca 159c0bb); the stated figures are those of the
close-out of opnca#16 (2026-08-26), docs/opnca_information_geometry_research.md and validation/reports/benchmarks.md as they stood
before the audit."""
import csv, glob, re
from pathlib import Path

V = Path("OUTPUTS/validation/raw-audit"); OUT = Path("OUTPUTS/tensor_win/claims_audit.csv")
UNIT = {"ns": 1, "µs": 1e3, "us": 1e3, "ms": 1e6, "s": 1e9}
t = {}
for f in sorted(glob.glob(str(V / "crit_*.txt"))):
    lines = Path(f).read_text().splitlines()
    for i, l in enumerate(lines):
        m = re.search(r"time:\s+\[[\d.]+ \S+ ([\d.]+) (ns|µs|us|ms|s) ", l)
        if not m:
            continue
        name = l.split("time:")[0].strip() or lines[i - 1].strip()
        t[name] = float(m.group(1)) * UNIT[m.group(2)]

def g(k):
    return t[k]

sim = "simulation_scale_pipelines/%s/19200"
loops, eng, per = g(sim % "inline_scalar_loops"), g(sim % "whole_batch_engine_call_per_design"), g(sim % "per_profile_batchinput_construction")
adam = g("differentiable_design_optimization/finite_difference_adam") / g("differentiable_design_optimization/analytical_gradient_adam")
K = "metric_inversion_scaling/%s/128"
inv, sol, thomas = g(K % "dense_inverse_ok3"), g(K % "dense_solve_elimination_ok3"), g(K % "thomas_linear_ok")
X = "crossover_bioequivalence/%s/1024"
xo = g(X % "reference_profile_loop") / g(X % "tensor_projection")

rows = [
    ("Simulation pipelines",
     "3.4 to 4.8 times faster, tensor-resident over profile-wise",
     "A scalar loop with an inline trapezoid, labelled tensor-resident, against a baseline that built an input object for every profile",
     "At 19,200 profiles the whole-batch engine call took %.1f times as long as the scalar loops, and per-profile input construction %.1f times as long, which was the former speedup" % (eng / loops, per / loops),
     "Flawed baseline"),
    ("Design optimization gradient",
     "About 7 times faster per iteration than finite differences",
     "Analytical against finite-difference gradients, which a profile-wise loop with analytical gradients also uses",
     "%.1f times on the re-run, for one design" % adam,
     "Algorithm effect"),
    ("Tridiagonal metric solve",
     "Up to 1,203 times faster than the dense inverse",
     "A linear-time solve of a tridiagonal matrix against the full inverse of the same matrix",
     "%.0f times over the dense inverse and %.0f times over a dense elimination solve at order 128" % (inv / thomas, sol / thomas),
     "Algorithm effect"),
    ("Crossover projection",
     "1.27 to 1.70 times faster than the profile loop",
     "A reference that looked up the profiles of each participant by linear search",
     "With a constant-time lookup the tensor projection took %.1f times as long as the profile loop at 1,024 profiles" % (1 / xo),
     "Matched comparison; the ratio reversed"),
    ("Trajectory Mahalanobis distance",
     "A speedup over the profile loop",
     "A reference that computed the distances by brute force",
     "The ratio was withdrawn",
     "Flawed baseline"),
]
with open(OUT, "w", newline="") as fh:
    w = csv.writer(fh)
    w.writerow(["claim", "stated", "what_was_compared", "re_run", "label"])
    w.writerows(rows)
for r in rows:
    print(r)
