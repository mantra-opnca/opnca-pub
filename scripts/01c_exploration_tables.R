#| packages:
#|   - flextable
#|   - officer
#|   - jsonlite
# Tables of the exploration as reportifyr artifacts (OUTPUTS/tables/*.rds + sidecar .json), consumed through `{rpfy}:<file>`
# magic strings in sections/02_materials_and_methods.qmd, sections/03_results.qmd and sections/04_discussion.qmd:
#   exploration-summary.rds  comparisons of the tensor form with matched profile-wise implementations (Table 3)
#   claims-audit.rds         the repository's speed claims withdrawn or relabelled by the audit (Table 2)
#   rules-decisions.rds      rules, criteria, when established, evidence, decision (Table 1)
#   software-status.rds      what the software provides and the evidence for each part (Table 4)
# Numbers come from the single source of facts (scripts/facts.R) or from the data files; none is typed.
# Standalone so that the other tables of scripts/01_generate_tables.R are not regenerated.
#
# Run from publication/: Rscript scripts/01c_exploration_tables.R   (after scripts/audit_claims_table.py and scripts/chronology.py)

library(reportifyr)
library(flextable)
library(officer)
library(jsonlite)
stopifnot(basename(getwd()) == "publication")

config_yaml <- file.path("report", "config.yaml")
local({ e <- new.env(); sys.source("scripts/facts.R", envir = e); assign("fct", e$fct, envir = globalenv()) })
border_all <- fp_border(color = "#000000", width = 1)
style_ft <- function(ft, widths, size = 8) {
  ft |>
    set_table_properties(layout = "fixed") |> width(width = widths) |>
    align(align = "left", part = "all") |> valign(valign = "top", part = "all") |>
    bold(bold = TRUE, part = "header") |> bg(bg = "#D9D9D9", part = "header") |>
    border(border = border_all, part = "all") |>
    font(fontname = "Times New Roman", part = "all") |> fontsize(size = size, part = "all") |>
    line_spacing(space = 1.05, part = "all") |>
    padding(padding.bottom = 2, padding.top = 2, padding.left = 3, padding.right = 3, part = "all")
}
save_tbl <- function(ft, name, notes, abbrevs = NULL) {
  save_rds_with_metadata(object = ft, file = file.path("OUTPUTS", "tables", name), config_yaml = config_yaml,
                         meta_notes = notes, meta_abbrevs = abbrevs)
  cat("Wrote OUTPUTS/tables/", name, "\n", sep = "")
}
chron <- read.csv(file.path("OUTPUTS", "chronology.csv"), stringsAsFactors = FALSE)
when <- function(key) { x <- chron[chron$key == key, ]; stopifnot(nrow(x) == 1)
  sprintf("%s, %s (%s)", x$kind, substr(x$committed, 1, 10), x$hash) }
f <- function(x) as.character(x)

# ------------------------------------------------------------------ comparisons of the tensor form (Table 3)
e3 <- fromJSON(file.path("OUTPUTS", "tensor_win", "e3_gradients_vm.json"))
agree <- formatC(max(unlist(e3$correctness$autograd_vs_rust)), format = "e", digits = 0)
tie <- fromJSON(file.path("OUTPUTS", "tensor_win", "e3_gradients_vm.json"))$correctness$near_ties_autograd_vs_rust[["1e-09"]]$auc_dc
sm <- data.frame(
  Comparison = c("Kernel with profiles in the lanes, one compartment", "Kernel with profiles in the lanes, two compartments",
                 "Automatic differentiation, derivatives", "Automatic differentiation, time",
                 "Graphics processor, double precision (64-bit), tensor operations", "Graphics processor, double precision (64-bit), hand-written kernel",
                 "Graphics processor, single precision (32-bit)",
                 "Networks given tensor tokens or records", "Networks given the other occasions"),
  `Matched comparator` = c("The better of two profile-wise kernels, the second with the integrations of one profile in the lanes", "As above",
                           "The hand-derived derivatives of opnca", "A scalar loop that computes only the loss and its gradient",
                           "All processor cores in double precision", "All processor cores in double precision", "All processor cores in single precision",
                           "Networks given records with the same information, architecture, and tuning budget", "Networks given one occasion"),
  Result = c(sprintf("%s times as fast", f(fct$tw_fim_1c)), sprintf("%s times as fast", f(fct$tw_fim_2c)),
             sprintf("Agreement to %s away from ties; near a tie of consecutive concentrations the error was %s times the largest derivative", agree, signif(tie, 2)),
             sprintf("%s and %s times as long, for 1,000 and 10,000 participants", f(fct$tw_ad_lean_fold_1k), f(fct$tw_ad_lean_fold)),
             sprintf("%s times as fast", f(fct$tw_gpu_f64_eager)), sprintf("%s times as fast", f(fct$tw_gpu_f64_kernel)),
             sprintf("%s times as fast with compiled tensor operations and %s times with a hand-written kernel", f(fct$tw_gpu_f32_compiled), f(fct$tw_gpu_f32_kernel)),
             sprintf("The ratio of the errors of AUClast was %s, and the forms were equivalent in %s of %s scenarios", f(fct$ml_he_auclast), f(fct$ml_he_equiv_auclast), f(fct$ml_scen_n)),
             sprintf("The error was lower by %s when inter-occasion variability was a tenth of inter-individual variability, and by at most %s when they were equal", f(fct$ml_ctx_r01_p4), f(fct$ml_ctx_r10_max))),
  `Criterion set in advance` = c("A gain of at least 1.5 at both numbers of profiles and both structures", "As above",
                                 "Agreement away from decision boundaries", "None, since differentiation was assessed as a capability",
                                 "A gain of at least 3", "A gain of at least 3", "A gain of at least 3", "Equivalence within 5%", "A reduction of at least 10%"),
  Decision = c("Below the criterion, so the branch was stopped", "Below the criterion, so the branch was stopped",
               "Kept as a capability, with a qualification at ties", "No gain in time",
               "Below the criterion", "Above the criterion, but a loop over profiles could use the same kernel, so the gain is not attributed to the formulation",
               "Above the criterion, with the same reservation as for the hand-written kernel in double precision",
               "Equivalent in most scenarios", "Attributed to the added information"),
  check.names = FALSE, stringsAsFactors = FALSE)
save_tbl(style_ft(flextable(sm), c(1.2, 1.4, 1.5, 1.1, 1.4), size = 8), "exploration-summary.rds",
         paste("Comparisons of the tensor form with a matched profile-wise implementation. The criterion of each comparison was recorded in a project protocol before the run and is a",
               "decision rule of this project. Double precision is 64-bit and single precision 32-bit floating point, and each graphics-processor arm is compared with the processor loop of the same precision. The speed of the kernel and the graphics processor is a ratio of times; for the networks it is a ratio of median relative errors."),
         c("AUC"))

# ------------------------------------------------------------------ claims withdrawn or relabelled by the audit (Table 2)
ca <- read.csv(file.path("OUTPUTS", "tensor_win", "claims_audit.csv"), stringsAsFactors = FALSE)
names(ca) <- c("Claim", "Figure stated", "What was compared", "Matched re-run", "Label")
save_tbl(style_ft(flextable(ca), c(1.0, 1.2, 1.8, 1.9, 0.9), size = 8), "claims-audit.rds",
         paste("Speed statements in the opnca repository that the audit of the project's own claims withdrew or relabelled. The re-run used one thread on a Google Cloud virtual machine with agreement of the results asserted before timing.",
               "A label of algorithm effect means that a profile-wise implementation could use the same method."))

# ------------------------------------------------------------------ rules, criteria, when established, evidence, decision (Table 1)
ru <- data.frame(
  Rule = c("Fix the estimand before optimizing",
           "Calculate by independent paths",
           "Separate reuse from execution",
           "Declare baselines and thresholds before a run",
           "Add a same-work control when a comparison is found to do extra work",
           "Match information and capacity before reading a data-form result",
           "Audit the project's own speed claims",
           "Tie a result to the specification and the data that produced it"),
  Criterion = c("Actual times, observation-state masks, and explicit policies for below-quantification and missing data were specified, and observed-only estimands were kept apart from model-assisted ones",
                "The reference engine shares no scientific algorithm with the tensor engine, and PKNCA and NonCompart were used to compare conventions and never as a timing baseline",
                "Refitting, rolling sums, and tensor execution were timed in one language with the same flags, precision, policy, and one thread",
                "Arms, matched baselines, and the threshold below which a result counts as null were written to a protocol, and later changes were listed as deviations",
                "A scalar loop was added for automatic differentiation, single-precision processor arms for the graphics processor, and records padded once for the networks",
                "Both forms had the same architecture, information, tuning budget, and error criterion, and margins for equivalence and for the smallest effect were fixed in advance",
                "Each speed statement was labelled an algorithm effect, a language effect, a flawed baseline, or a matched comparison, and was corrected where needed",
                "Each result row carries the engine, the backend, a hash of the calculation specification, and a hash of the input batch"),
  `When established` = c(when("spec"), when("phase0"), when("spec"), paste(when("ml_protocol"), when("tw_protocol"), sep = "; "),
                         paste(when("e3_lean"), when("e4_f32"), when("ml_padded"), sep = "; "), when("ml_protocol"),
                         when("audit_sim"), paste0("plan hash: ", when("spec"), "; input hash: ", when("input_hash"))),
  Evidence = c(sprintf("Three policy differences from PKNCA and NonCompart were traced to conventions (%s tests listed)", f(fct$tests_listed)),
               sprintf("Conventional metrics agreed with PKNCA and NonCompart to within %s, except where conventions differed", f(fct$agree_bound)),
               sprintf("Reuse gave a %s-fold gain at %s samples, and the ratio for tensor execution was %s", f(fct$sm_long), f(fct$T_long), f(fct$se_long)),
               sprintf("The kernel gained %s and %s against a criterion of %s", f(fct$tw_fim_1c), f(fct$tw_fim_2c), f(fct$tw_fim_thr)),
               sprintf("Automatic differentiation took %s times as long as the scalar loop, and the graphics processor was %s times as fast in double precision", f(fct$tw_ad_lean_fold), f(fct$tw_gpu_f64_eager)),
               sprintf("The error ratio was %s, and the forms were equivalent in %s of %s scenarios", f(fct$ml_he_auclast), f(fct$ml_he_equiv_auclast), f(fct$ml_scen_n)),
               "Table 2 lists the statements that changed",
               "Unit tests showed that the specification hash follows the policies and the input hash follows the data"),
  Decision = c("Convention differences were reported as differences in policy",
               "Agreement was interpreted as agreement of conventions",
               "The gain from reuse was kept and its attribution to tensor execution was withdrawn",
               "A branch was stopped when its result fell below the criterion, and the estimate was reported",
               "Apparent leads in speed were withdrawn or attributed to the added control",
               "The benefit of other occasions was attributed to information",
               "Claims were withdrawn or relabelled ahead of the public release of the repositories",
               "The specification hash is shared by both engines and does not cover the data, and the input hash is new"),
  check.names = FALSE, stringsAsFactors = FALSE)
save_tbl(style_ft(flextable(ru), c(1.0, 1.7, 1.2, 1.4, 1.3), size = 7.5), "rules-decisions.rds",
         paste("Rules that governed the agent-assisted work, with the operational criterion of each, when it was established, the evidence it produced, and the decision it supported. The kind and date of each entry are read from the commit",
               "record. Constitutive rules were written in the specification and project guide before the comparison they govern. Pre-run declarations were committed before the run. Controls added after a first look are marked and were",
               "logged as deviations. Thresholds were set by the author after earlier comparisons had found no benefit and are local decision rules; none was preregistered."))

# ------------------------------------------------------------------ what the software provides and the evidence for it (Table 4)
sw <- data.frame(
  Part = c("Conventional core", "Observation-state policies", "Provenance", "Exploratory functions", "Interfaces", "Not implemented"),
  `What exists` = c("Exposure by the linear, logarithmic, and linear-up/log-down rules, extrema, terminal-slope selection, and the derived metrics",
                    "Below-quantification rules, missing and excluded samples with bridging, and the intravenous-bolus concentration at the dose time",
                    "Each result carries the engine, the backend, a hash of the calculation specification, a hash of the input batch, and observation-state counts; the tensor export has an input hash and an array manifest, and the validation fixtures have checksums",
                    "Censored-likelihood terminal fit, multiple imputation, steady state, urine, bioequivalence, outlier screening, associative summaries, morphometry, and sampling design",
                    "Command line, R package, and export of the analysis tensors",
                    "Division of continuous multi-dose profiles, analyst-chosen terminal windows, joins across analytes and periods, and accelerator backends"),
  `Evidence in this work` = c(sprintf("Validated against closed forms, a separately written engine, PKNCA, and NonCompart (%s tests listed)", f(fct$tests_listed)),
                              "Validated for the conventional paths, with the Theoph and Indometh data",
                              "Demonstrated by unit tests and by results from both engines; the specification hash does not cover the data, and neither hash covers the software version",
                              sprintf("Implemented, with %s tests of the suite not listed here; these functions were not part of the comparisons", f(fct$tests_not_listed)),
                              "Implemented, with tests of the R package",
                              "Not implemented"),
  check.names = FALSE, stringsAsFactors = FALSE)
save_tbl(style_ft(flextable(sw), c(1.2, 3.0, 2.4), size = 8), "software-status.rds",
         paste("Parts of the software and the evidence for each. Code that exists has not necessarily been validated, and no regulatory qualification is claimed."))
