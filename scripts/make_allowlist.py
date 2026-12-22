import csv
rows = [
 # labels
 ("*", r"Participants? \d+(?:(?:, | and |, and )\d+)*", "participant labels of the worked example"),
 ("*", r"Supplemental \d|Additional file \d|Additional_file_\d", "supplement callouts and file names"),
 ("*", r"(?m)^[ \t]*\d(?=\. \*\*)", "numbered list markers"),
 ("*", r"\bis [01]\b|and 0 (?:where|otherwise)|from 1, and 0 is", "definitions of masks and sentinels"),
 ("*", r"(?:about|below|above) 1\b", "comparisons with 1 whose truth is checked by claim() in facts.R"),
 ("*", r"more than 10%", "threshold used for the comparison of two runs"),
 ("*", r"\$10\^\{-\d+\}\$", "tolerances and thresholds fixed in the design of the comparisons"),
 # design of the timing study and of the comparisons (fixed choices, not measurements)
 ("sections/02_materials_and_methods.qmd", r"5 typical concentration-time profiles", "the example data"),
 ("sections/02_materials_and_methods.qmd", r"the 24 h sample", "the example data"),
 ("sections/02_materials_and_methods.qmd", r"about 3% missing samples", "generator of the timing batches"),
 ("sections/02_materials_and_methods.qmd", r"a 95% bootstrap|with 95% bootstrap", "Criterion default"),
 ("sections/02_materials_and_methods.qmd", r"profiles of 24 samples, and on 128 profiles of", "design of the exposure sweep"),
 ("sections/02_materials_and_methods.qmd", r"\(200 cases per property\)", "random cases per property"),
 ("sections/02_materials_and_methods.qmd", r"first sample at 0\.25 h", "the Indometh data"),
 ("sections/02_materials_and_methods.qmd", r"Claude Sonnet 5, GPT-5\.6-Sol, and Gemini 3\.8 Flash", "models used"),
 ("sections/02_materials_and_methods.qmd", r"Apache License 2\.0", "license"),
 ("sections/03_results.qmd", r"profiles of 24 samples", "design of the exposure sweep"),
 ("sections/03_results.qmd", r"\(95th percentile", "percentile reported in the schedule analysis"),
 ("sections/03_results.qmd", r"BLQ\} sample at 0\.5 h", "the example data"),
 ("sections/02_materials_and_methods.qmd", r"SHA-256", "name of the hash function"),
 ("sections/02_materials_and_methods.qmd", r"\((?:64|32)-bit\)", "widths of the floating-point formats"),
 ("supplement/metrics.qmd", r"5 typical concentration-time profiles", "the example data"),
 ("supplement/metrics.qmd", r"the 24 h sample", "the example data"),
 ("supplement/specifications.qmd", r"\(95th percentile", "percentile reported in the schedule analysis"),
 ("supplement/record.qmd", r"Table 1 of the main text", "table callout"),
 ("supplement/record.qmd", r"inspected on 2026-10-21", "date of the source audit"),
]

rows += [
 # Supplemental 2: environment and design of the benchmark batches (fixed choices, not measurements)
 ("supplement/specifications.qmd", r"warm-up of 1 s, then collected 20 samples within a measurement time of 3 s", "Criterion settings"),
 ("supplement/specifications.qmd", r"a 95% bootstrap", "Criterion default"),
 ("supplement/specifications.qmd", r"\(seed 20261012\)", "generator seed"),
 ("supplement/specifications.qmd", r"a dose of 100 mg", "generator"),
 ("supplement/specifications.qmd", r"\$k_a = 1\.5\\,e\^\{0\.4 z_1\}\$, \$k_e = 0\.15\\,e\^\{0\.4 z_2\}\$, and \$V = 50\\,e\^\{0\.25 z_3\}\$", "generator"),
 ("supplement/specifications.qmd", r"\$e\^\{0\.10 z\}\$", "generator"),
 ("supplement/specifications.qmd", r"between 0 and 24 h, \$24\\,j/\(T-1\)\$ for \$j = 0, \\ldots, T-1\$", "generator"),
 ("supplement/specifications.qmd", r"probability of 3%, and a sample after the time of the peak whose concentration is below 0\.05 is marked below the limit of quantification \(0\.05\)", "generator"),
 ("supplement/specifications.qmd", r"\$100\\,e\^\{-\\lambda t\}\$, \$\\lambda = 0\.15 \+ 0\.01\\,\(i \\bmod 7\)\$, sampled every 0\.5 h", "earlier noiseless generator"),
 ("supplement/specifications.qmd", r"at 128 profiles of 24 samples, for example", "design of the example"),
 ("supplement/specifications.qmd", r"at 128 profiles on the earlier code", "design of the example"),
 ("supplement/specifications.qmd", r"columns 1 and 3 of Table S2\.2|columns 3 and 4 differ", "table columns"),
 ("supplement/specifications.qmd", r"profiles of 24 samples, and 128 profiles of", "design of the exposure sweep"),
 ("supplement/specifications.qmd", r"profiles of 24 samples and of", "design of the exposure sweep"),
 ("supplement/specifications.qmd", r"100 cases each, with strictly increasing times \(steps of 0\.5 to 5\), concentrations of 0\.1 to 100, and each sample usable with a probability of 0\.85 and a barrier with a probability of 0\.1", "design of the property tests"),
 ("supplement/specifications.qmd", r"\([1-4]\) ", "enumeration"),
 ("supplement/specifications.qmd", r"\(at least 0\.2\)", "design of the timing"),
 # Supplemental 3: rules and design of the tests
 ("supplement/validation.qmd", r"factor of 2", "comparison rule"),
 ("supplement/validation.qmd", r"replaced by 10\^-9 \(backend\) or 10\^-8 \(exposure\) times the larger of the two values if that is larger, so a stated tolerance of 10\^-12 on a value near 300 allows about 3 x 10\^-7 in the backend tests", "comparison rule"),
 ("supplement/validation.qmd", r"steps uniform on 0\.01 to 5, concentrations uniform on 0 to 100", "design of the random tests"),
 ("supplement/validation.qmd", r"a dose of 100, and an extravascular route", "design of the random tests"),
 ("supplement/validation.qmd", r"comparing 26 scalar metrics", "the validate battery"),
 ("supplement/validation.qmd", r"\\tau = 10\^\{-6\}", "tolerance of the battery"),
 ("supplement/validation.qmd", r"a dose of 100\. The absorption rate \(median 1\.5 per hour\), elimination rate \(0\.15 per hour\), and volume \(50\) varied between profiles with log-normal standard deviations of 0\.4, 0\.4, and 0\.25, and the sampling times were taken from the schedule [\d., ]+ and 24 h, keeping 8 to 12 samples per profile and perturbing the times with a log-normal standard deviation of 0\.03\. Concentrations had a log-normal proportional error with a standard deviation of 0\.10", "design of the 300 simulated profiles"),
 ("supplement/validation.qmd", r"The seed was 20261012", "seed"),
 ("supplement/validation.qmd", r"25 mg assumed, samples from 0\.25 h", "the Indometh data"),
 ("supplement/validation.qmd", r"divided by 1000", "unit conversion of NonCompart"),
 ("supplement/validation.qmd", r"the first sample, at 0\.25 h", "the Indometh data"),
 ("supplement/validation.qmd", r"above 1e-12", "threshold of the table"),
 ("sections/04_discussion.qmd", r"August and October 2026", "dates of the searches"),
 ("supplement/specifications.qmd", r"\(seed 20261021\)|multiplied by \$e\^\{0\.03 z\}\$|standard deviation of 0\.10", "generator of the simulated participants"),
]

rows += [
 # further comparisons: margins and thresholds fixed in the protocols before the runs, and names of hardware
 ("sections/02_materials_and_methods.qmd", r"a 5% margin for equivalence", "equivalence margin fixed in the protocol"),
 ("sections/03_results.qmd", r"within 5% in", "equivalence margin fixed in the protocol"),
 ("supplement/specifications.qmd", r"The 95% intervals are|within 5% and as different|upper limit is below 0\.90|the 90% interval of the ratio", "interval, margins, and bioequivalence limits fixed in the design"),
 ("supplement/specifications.qmd", r"Intel Core i9-10850K|GeForce RTX 4070 SUPER", "names of the hardware"),
]

rows += [
 # Additional file 2, bioequivalence simulation on a graphics processor (rows previously added to the csv by hand)
 ("supplement/specifications.qmd", r"received 100 mg orally|clearance 5 L/h, volume 20 L, and absorption rate constant 1\.5|standard deviations of 0\.3, 0\.25, and 0\.4|between periods \(0\.2\)|proportional error \(0\.1\)", "generator of the bioequivalence simulation (scripts/tensor_win/e4/common.py)"),
 ("supplement/specifications.qmd", r"taken at 0, 0\.25, 0\.5, 1, 2, 3, 4, 6, 8, 12, 16, and 24 h|The AUC to 24 h", "sampling design of the bioequivalence simulation"),
 ("supplement/specifications.qmd", r"the 90% interval of the mean difference|\$t_\{0\.95,23\}\$|within 0\.80 to 1\.25", "bioequivalence limits fixed in the design"),
 ("supplement/specifications.qmd", r"chunks of 50,000 trials on the graphics processor and 5,000 on the processor|Draws for 100,000 trials", "design of the timing (scripts/tensor_win/e4/run_e4.py)"),
 # AAPS Open front and back matter of manuscript.qmd: contact details and identifiers, not measurements
 ("manuscript.qmd", r"225 Binney Street, Cambridge, MA 02142", "institutional address of the author"),
 ("manuscript.qmd", r"ORCID 0000-0001-5802-0539", "author identifier"),
 ("manuscript.qmd", r"SHA-256: secure hash algorithm with a 256-bit digest", "name of the hash function"),
 ("manuscript.qmd", r"Apache License 2\.0", "license"),
]

with open("scripts/number_allowlist.csv", "w", newline="") as f:
    w = csv.writer(f); w.writerow(["file", "regex", "reason"]); w.writerows(rows)
