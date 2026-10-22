"""Tidy summary of the validation runs: OUTPUTS/validation/validation-summary.csv (name, value, definition).

Run from publication/:  python3 scripts/collect_validation.py
Reads  OUTPUTS/validation/raw/validation_tests.txt  (cargo test --release -p opnca-validation)
       OUTPUTS/validation/raw/fixtures.txt          (opnca validate --fixtures)
       OUTPUTS/validation/raw/tobit.txt             (the censored terminal fit test)
       OUTPUTS/validation/test-catalog.csv          (the tests listed in Supplemental 3)
"""
import csv
import re
from pathlib import Path

V = Path("OUTPUTS/validation")
rows = []


def add(name, value, definition):
    rows.append({"name": name, "value": value, "definition": definition})


t = (V / "raw" / "validation_tests.txt").read_text()
passed = sum(int(n) for n in re.findall(r"test result: ok\. (\d+) passed", t))
failed = sum(int(n) for n in re.findall(r"test result: \w+\. \d+ passed; (\d+) failed", t))
named = len(re.findall(r"^test .* \.\.\. ok$", t, flags=re.M))
add("tests_passed", passed, "tests of the validation suite that passed (sum over the test binaries)")
add("tests_failed", failed, "tests of the validation suite that failed")
add("tests_named_ok", named, "tests reported ok by name (must equal tests_passed)")
assert named == passed and failed == 0, (named, passed, failed)

f = (V / "raw" / "fixtures.txt").read_text()
m = re.findall(r"(\d+)/(\d+) case\(s\) agree", f)[-1]
add("fixture_cases_agree", int(m[0]), "fixture cases in which both implementations agree with the stored values")
add("fixture_cases_total", int(m[1]), "fixture cases run")

tb = (V / "raw" / "tobit.txt").read_text()
add("tobit_passed", sum(int(n) for n in re.findall(r"test result: ok\. (\d+) passed", tb)), "tests of the censored terminal fit that passed")

# the randomized battery and the stored PKNCA fixture cases of `opnca validate --fixtures`
bat = re.findall(r"^ok\s+arbitrary_batch(?:_with_route)?\(n_profiles=(\d+), n_time=(\d+)(?:, route=(\w+))?\)", f, flags=re.M)
sizes = sorted({(int(a), int(b)) for a, b, _ in bat})
routes = sorted({r for _, _, r in bat if r})
add("battery_cases", len(bat), "randomized cases of the battery of opnca validate")
add("battery_routes", len(routes), "routes in the battery (besides the case without a fixed route)")
add("battery_sizes", "; ".join(f"{p}/{t}" for p, t in sizes), "profiles/samples of each battery size")
pk = re.findall(r"^ok\s+PKNCA", f, flags=re.M)
add("battery_pknca_cases", len(pk), "stored PKNCA fixture cases checked by opnca validate")
assert len(bat) + len(pk) == int(m[1]), (len(bat), len(pk), m)

cat = list(csv.DictReader(open(V / "test-catalog.csv")))
# Supplemental 3 lists every area except these three, which are not reported in the paper
UNREPORTED = {"Bioequivalence", "Outlier screening", "Associative summaries"}
listed = sum(int(r["n"]) for r in cat if r["area"] not in UNREPORTED)
add("tests_listed", listed, "tests listed in Supplemental 3 (catalog without the bioequivalence, outlier-screening and associative-summary areas)")
add("tests_not_listed", passed - listed, "tests of the suite not listed in Supplemental 3 (bioequivalence, outlier screening and associative summaries)")

with open(V / "validation-summary.csv", "w", newline="") as fh:
    w = csv.DictWriter(fh, fieldnames=["name", "value", "definition"])
    w.writeheader()
    w.writerows(rows)
for r in rows:
    print(f"{r['name']:<24} {r['value']}")
