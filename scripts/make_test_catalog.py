"""Writes OUTPUTS/validation/test-catalog.csv: the validation tests of opnca,
grouped, with the oracle and comparison of each group.

Compiled by reading crates/opnca-validation/{src,tests} and the fixture runner of the
version evaluated; the number of tests per group sums to the 94 tests recorded in
OUTPUTS/validation/raw/validation_tests.txt (checked below and again in
supplement/supplement.qmd).
"""
import csv

CF, REF, PROP, IND, PK, CON = ("Closed form", "Reference engine", "Random inputs",
                               "Independent computation", "PKNCA", "Consistency")

# area, file, n, checks, oracle, comparison
R = [
 ("Exposure", "analytical_exposure", 2, "Constant concentration, and a linear ramp on an irregular grid: exact AUC and AUMC (exact piecewise-linear rule), both engines", CF, "abs 1e-9"),
 ("Exposure", "analytical_exposure", 1, "Linear ramp under the default trapezoid-on-moment rule: AUMC equals the hand-summed trapezoid on (t, tC) and exceeds the exact value by the sum of h^2 dC / 6", CF, "abs 1e-9"),
 ("Exposure", "analytical_exposure", 1, "Monoexponential decline: exact log AUC and AUMC, linear-up/log-down and log-down variants", CF, "abs 1e-9; exact for the log-down variant"),
 ("Exposure", "exposure_properties", 4, "AUC scales with concentration and is invariant to a shared time shift; AUMC changes by shift x AUC; AUC changes by the exact identity for a change in sampling times", PROP + " (200)", "rel 1e-6 (1e-4 for AUMC)"),
 ("Exposure", "exposure_properties", 1, "Partial AUC to the final time equals AUClast", PROP + " (200)", "rel 1e-6"),
 ("Exposure", "exposure_properties", 1, "Linear-up/log-down AUC and AUMC are finite with rising or non-positive segments", PROP + " (200)", "finite"),
 ("Exposure", "analytical_exposure", 1, "Pure log-down rule on a rising and a falling segment: exact logarithmic AUC and AUMC for both, differing from the linear and linear-up/log-down rules; tensor and reference engine", CF + "; " + REF, "abs 1e-12"),
 ("Exposure", "exposure_properties", 1, "Pure log-down AUC and AUMC are finite with non-positive segments", PROP + " (200)", "finite"),
 ("Exposure", "exposure_vs_reference", 1, "All exposure and extrema metrics, both AUMC rules; fused and eager tensor paths; tensor and reference engine", PROP + " (200); " + REF, "fused vs eager: exact extrema, 1e-10 with a relative floor of 1e-8; vs reference: abs 1e-9 extrema, abs 1e-6 AUC, 1e-5 with a relative floor of 1e-8 for AUMC"),
 ("Exposure", "exposure_vs_reference", 1, "Partial AUC by reuse, by naive recomputation, and by the reference engine", PROP + " (200); " + REF, "abs 1e-6"),
 ("Exposure", "exposure_vs_reference", 1, "Regression for a bridged gap with a very small concentration difference (issue 17)", REF, "abs 1e-8"),
 ("Exposure", "tensor_vs_reference", 1, "Cmax, Tmax and linear AUClast", PROP + " (200); " + REF, "abs 1e-9 (Cmax, Tmax), abs 1e-6 (AUC)"),
 ("Exposure", "conventional_and_sparse", 1, "BLQ rules (pre-dose zero, post-dose half LLOQ, terminal exclude) and explicit exclusions give the same prepared data and counts", REF, "exact"),
 ("Exposure", "conventional_and_sparse", 2, "Bridged and unbridged gaps (AUC 9.0 and 5.0); an excluded interior sample bridges like a missing one; structural padding does not", CF + " (by hand); " + REF, "abs 1e-12; exact between engines"),
 ("Exposure", "conventional_and_sparse", 1, "Sparse composite AUC (13.5) and the variance under independent occasions (14/3), repeated complete cases (12), and one missing cell (36)", CF + " (by hand); " + REF, "abs 1e-12"),
 ("IV-bolus leading area", "leading_area_iv_bolus", 1, "Monoexponential bolus profile without a dose-time sample: the area from the dose time to the first sample is added from a log-linear C0, and AUC equals the closed form under linear-up/log-down and log-down; both engines; the back-extrapolation is flagged", CF + "; " + REF, "rel 1e-12; exact flag"),
 ("IV-bolus leading area", "leading_area_iv_bolus", 1, "With the policy off, the observed-only area is kept and the missing leading area is flagged", CF + "; " + REF, "rel 1e-12; exact flag"),
 ("IV-bolus leading area", "leading_area_iv_bolus", 1, "A profile with a dose-time sample is unchanged and not flagged", CF + "; " + REF, "rel 1e-12; exact flag"),
 ("IV-bolus leading area", "leading_area_iv_bolus", 1, "Extravascular and infusion profiles are unchanged by the policy", CON, "exact"),
 ("IV-bolus leading area", "leading_area_iv_bolus", 1, "A rising or flat first pair, a zero second sample, and a single sample cannot be extrapolated: the area falls back to the observed-only value and is flagged, in both engines", REF, "exact flags; exact area"),
 ("IV-bolus leading area", "leading_area_iv_bolus", 1, "The extrapolated C0 never changes the observed Cmax and Tmax", CF, "rel 1e-12; exact"),
 ("IV-bolus leading area", "leading_area_iv_bolus", 1, "Random batches with a leading gap: the fused, eager, and summary-based exposure paths equal the reference engine, with identical flags, for both bridging settings and both AUMC rules", PROP + " (200); " + REF, "rel 1e-8; exact flags"),
 ("Associative summaries", "associative_operators", 1, "Random binary merge trees, divide and conquer, and the streaming accumulator agree, and match the tensor engine", PROP + " (100)", "exact extrema; rel 1e-10 AUC"),
 ("Associative summaries", "associative_operators", 1, "A segment-tree point update equals reduction from scratch", PROP + " (100)", "exact counts; rel 1e-10"),
 ("Associative summaries", "associative_operators", 1, "A segmented scan over two occasions equals separate reduction of each occasion", PROP + " (100)", "exact counts; rel 1e-10"),
 ("Associative summaries", "associative_operators", 1, "Summary-based exposure over multi-profile batches equals the fused exposure kernel (12 quantities, both bridge settings and AUMC rules)", PROP + " (100)", "rel 1e-8"),
 ("Associative summaries", "associative_operators", 4, "Hard barrier, unbridged gap, bridged gap, and an early barrier followed by a later gap, each on a small profile", CF + "; tensor engine", "abs 1e-12 (closed form), abs 1e-10 (tensor engine)"),
 ("Backends", "backend_differential", 2, "Constant concentration and monoexponential terminal statistics give the same values on the standard, time-major, and blocked layouts, and the stated closed-form values", CF + "; alternate layouts", "abs 1e-12 to 1e-10 with a relative floor of 1e-9"),
 ("Backends", "backend_differential", 1, "Standard, time-major, and blocked layouts, and the reference engine, on exposure metrics", PROP + " (100); " + REF, "abs 1e-12 extrema, 1e-10 AUC, 1e-8 AUMC, with a relative floor of 1e-9"),
 ("Backends", "backend_differential", 1, "Standard and time-major terminal selection kernels", PROP + " (100)", "exact start index; abs 1e-10 with a relative floor of 1e-9"),
 ("Terminal slope", "analytical_terminal", 1, "Exact monoexponential: lambda_z, half-life, AUCinf", CF, "abs 1e-8 (lambda_z, half-life), abs 1e-6 (AUCinf)"),
 ("Terminal slope", "analytical_terminal", 1, "Exact lambda_z, half-life and AUCinf with a concentration of about 1.9e130 at the first sample (offset in log space)", CF, "rel 1e-8"),
 ("Terminal slope", "terminal_vs_reference", 1, "Staged and eager tensor selection agree on 13 fields, and with the reference engine on selection and key fields, over random selection settings", PROP + " (200); " + REF, "exact selection; rel 1e-6 (abs 1e-6 for lambda_z and adjusted R^2)"),
 ("Dose-normalized metrics", "analytical_dose", 1, "Intravenous bolus: CL = dose lambda_z / C0, Vz = Vss = dose / C0, both engines", CF, "abs 1e-6"),
 ("Dose-normalized metrics", "dose_vs_reference", 3, "CL, Vz, CL/F, Vss and MRT for intravenous bolus, intravenous infusion, and extravascular routes", PROP + " (100 each); " + REF, "exact identifiability flags; rel 1e-6"),
 ("Dose-normalized metrics", "dose_vs_reference", 2, "Steady-state metrics (AUC over tau, Cmax,ss, Cmin,ss) and urine amount excreted", PROP + " (100 each); " + REF, "rel 1e-6"),
 ("Likelihood", "likelihood_vs_reference", 1, "Batched local and occasion log-likelihoods against separately written evaluators", PROP + " (200); " + REF, "rel 1e-12; exact counts and flags"),
 ("Likelihood", "likelihood_vs_reference", 1, "Three observed terms and one censored term at the mean: 3(-ln sigma - 0.5 ln 2 pi) - ln 2", CF, "rel 1e-12"),
 ("Likelihood", "likelihood_vs_reference", 2, "Batched optimizers and tiled terminal fits reach the maximized log-likelihood of a derivative-free control", REF, "abs 2e-5 (log-likelihood only)"),
 ("Bioequivalence", "bioequivalence_differential", 1, "2 x 2 crossover, 24 subjects, true GMR 1.05: GMR and limits of the 90% CI", REF, "abs 1e-10"),
 ("Bioequivalence", "bioequivalence_differential", 3, "Joint TOST accepts non-degenerate data, its p-value responds to a true difference (GMR 1.0 against 1.6), and it rejects collinear metrics", CON, "range and threshold checks"),
 ("Bioequivalence", "bioequivalence_differential", 1, "Wild bootstrap (1,000 resamples, 20 subjects, GMR 1.0): mean GMR near 1 and interval inside 0.80 to 1.25", CON, "abs 0.05; interval bounds"),
 ("Bioequivalence", "bioequivalence_differential", 1, "Decision sensitivity at one cell against a central finite difference", IND + " (finite difference)", "abs 1e-4"),
 ("Bioequivalence", "bioequivalence_custom_differential", 1, "General crossover engine, tensor and reference, over 2 x 2, replicated 2 x 4, partial replicate, and parallel designs with random effects", PROP + "; " + REF, "abs 1e-8 (log difference, GMR); abs 1e-6 (standard error); exact df"),
 ("Bioequivalence", "bioequivalence_custom_differential", 1, "General engine against the 2 x 2 path and a true effect of 5%", IND + "; known effect", "abs 0.01 (2 x 2 path); abs 0.02 (true value)"),
 ("Bioequivalence", "bioequivalence_custom_differential", 2, "Williams 4 x 4 uses the period structure (fewer df than a parallel analysis); three-treatment design compares each non-reference treatment with the reference", IND + "; known effect; " + REF, "abs 0.02 to 0.03 (true value); abs 1e-8 (engines)"),
 ("Bioequivalence", "lme_equivalence", 1, "Textbook fixed-effects ANOVA written in the test, on one 24-subject 2 x 2 data set: GMR, residual variance, standard error, 90% CI", IND, "rel 1e-9 (CI rel 1e-5); exact df"),
 ("Bioequivalence", "be_exposure_policy", 1, "The test data separate linear from linear-up/log-down AUClast (premise of the tests below)", CON, "rel 1e-6"),
 ("Bioequivalence", "be_exposure_policy", 1, "The pure log-down rule differs from the linear and linear-up/log-down rules profile by profile, in both engines", REF, "rel 1e-6 (difference)"),
 ("Bioequivalence", "be_exposure_policy", 1, "The BE log contrast equals the 2 x 2 contrast of per-profile AUClast from the calculation path, for three integration methods; tensor and reference BE agree", IND + "; " + REF, "abs 1e-12 (own path); abs 1e-9 (engines)"),
 ("Bioequivalence", "be_exposure_policy", 1, "BLQ and missingness policies (2 x 2 x 3 combinations) act on BE as they do on the calculation path", IND + "; " + REF, "abs 1e-12 (own path); abs 1e-9 (engines)"),
 ("Bioequivalence", "be_exposure_policy", 3, "The GMR and joint F depend on the integration rule, and Cmax does not", CON, "abs 1e-6 or 1e-9 (changes); exact (Cmax)"),
 ("Bioequivalence", "be_exposure_policy", 2, "Unsupported metrics and non-2 x 2 designs are rejected for BE and sensitivity", CON, "error message"),
 ("Bioequivalence", "be_exposure_policy", 1, "Decision sensitivity (GMR and CI width) against central finite differences, 5 cells and 3 integration methods", IND + " (finite difference)", "rel 1e-6 (GMR); rel 1e-5 (CI width)"),
 ("Bioequivalence", "be_exposure_policy", 1, "AUClast derivative against a central finite difference of the calculated AUClast, 4 cells and 3 methods", IND + " (finite difference)", "rel 1e-6"),
 ("Outlier screening", "be_exposure_policy", 1, "Sensitivity, leave-one-timepoint-out, cohort mean, and trajectory swing agree between engines for every method and policy", REF, "rel 1e-8; exact leverage indices"),
 ("Outlier screening", "be_exposure_policy", 1, "Crossover delta screen agrees between engines and follows the integration rule", REF, "abs 1e-10"),
 ("Outlier screening", "leading_area_iv_bolus", 1, "The AUC derivative and leave-one-timepoint-out deltas include the extrapolated leading segment", IND + " (finite difference); recomputation", "rel 1e-12 (AUC); abs 1e-5 (derivative); abs 1e-9 (deltas)"),
 ("Outlier screening", "outlier_differential", 3, "Five observation rules, the trajectory screen, and four metric-fence rules flag a planted spike; tensor and reference agree", REF + "; known spike", "exact masks; abs 1e-10 (abs 1e-8 for Mahalanobis)"),
 ("Outlier screening", "outlier_differential", 3, "Crossover delta screen; sensitivity and leave-one-timepoint-out over all 30 cells; log-scale screen excluding zero and BLQ cells", REF, "exact masks and indices; abs 1e-10 (abs 1e-8 for Mahalanobis)"),
 ("Outlier screening", "outlier_differential", 1, "Cohort mean sensitivity for the geometric mean (AUClast) and arithmetic mean (Tmax = 7/6)", REF + "; " + CF, "abs 1e-8 (geometric); abs 1e-10 (Tmax); exact zero derivatives"),
 ("Data preparation", "analysis_tensor_snapshot", 2, "The input snapshot keeps the parsed axes, order, and padding, and preparing never changes it", CON, "exact"),
 ("Data preparation", "analysis_tensor_snapshot", 3, "Four BLQ rules and two missingness policies, barrier masks, mixed rules, and provenance counts agree between engines; substituted values are 0, 0.5, and 1/sqrt(2)", REF + "; " + CF, "exact"),
 ("Data preparation", "analysis_tensor_snapshot", 2, "Field selection copies only the requested tensors; unknown or absent fields are errors", CON, "exact; error message"),
 ("Reproducibility", "src (unit tests)", 2, "Repeated runs of the imputation and censoring simulations give identical reports; the censored fraction increases with the LLOQ", CON, "exact"),
 ("Reproducibility", "version_consistency", 1, "The VERSION file equals the package version", CON, "exact"),
]
assert sum(r[2] for r in R) == 94, sum(r[2] for r in R)
with open("OUTPUTS/validation/test-catalog.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["area", "file", "n", "checks", "oracle", "comparison"])
    w.writerows(R)
print(len(R), "groups,", sum(r[2] for r in R), "tests")
