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
                 "Graphics processor, double precision (64-bit), tensor operations", "Graphics processor, double precision (64-bit), hand-written kernel", "Graphics processor, single precision (32-bit), compiled tensor operations",
                 "Networks given tensor tokens or records", "Networks given the other occasions"),
  `Matched comparator` = c("Better profile-wise kernel (the integrations of one profile in the lanes)", "The same",
                           "Hand-derived derivatives of opnca", "Plain scalar loop computing only the loss and gradient",
                           "All processor cores, double precision", "All processor cores, double precision", "All processor cores, single precision",
                           "Networks given records of the same information, same architecture and budget", "Networks given one occasion"),
  Result = c(sprintf("%s times as fast", f(fct$tw_fim_1c)), sprintf("%s times as fast", f(fct$tw_fim_2c)),
             sprintf("Agreed to %s away from ties; near a tie of consecutive concentrations the error was %s times the largest derivative", agree, signif(tie, 2)),
             sprintf("%s and %s times as long (1,000 and 10,000 participants)", f(fct$tw_ad_lean_fold_1k), f(fct$tw_ad_lean_fold)),
             sprintf("%s times as fast", f(fct$tw_gpu_f64_eager)), sprintf("%s times as fast", f(fct$tw_gpu_f64_kernel)),
             sprintf("%s times as fast (a hand-written kernel, %s times)", f(fct$tw_gpu_f32_compiled), f(fct$tw_gpu_f32_kernel)),
             sprintf("Ratio of the errors of AUClast %s; equivalent in %s of %s scenarios", f(fct$ml_he_auclast), f(fct$ml_he_equiv_auclast), f(fct$ml_scen_n)),
             sprintf("Error lower by %s at one tenth of inter-individual variability, by %s at equal variability or less", f(fct$ml_ctx_r01_p4), f(fct$ml_ctx_r10_max))),
  `Criterion set in advance` = c("At least 1.5 times, at both numbers of profiles and both structures", "The same",
                                 "Agreement away from decision boundaries", "None (a capability, not a speed claim)",
                                 "At least 3 times", "At least 3 times", "At least 3 times", "Equivalence within 5%", "Smallest meaningful reduction of 10%"),
  Decision = c("Below criterion; branch stopped", "Below criterion; branch stopped",
               "Capability retained, with a boundary qualification", "No benefit in time",
               "Below criterion", "Above criterion, but a loop over profiles can use the same kernel; not a result of the formulation",
               "Above criterion; the same holds for a loop over profiles in a hand-written kernel, so not a result of the formulation",
               "Equivalent in most scenarios", "A benefit of the information, not of the form"),
  check.names = FALSE, stringsAsFactors = FALSE)
save_tbl(style_ft(flextable(sm), c(1.2, 1.4, 1.5, 1.1, 1.4), size = 8), "exploration-summary.rds",
         paste("Comparisons of the tensor form with a matched profile-wise implementation. The criterion of each comparison was recorded in a project protocol before the run and is a",
               "decision rule of this project, not a general standard. Double precision is 64-bit and single precision 32-bit floating point, and each graphics-processor arm is compared with the processor loop of the same precision. The speed of the kernel and the graphics processor is a ratio of times; for the networks it is a ratio of median relative errors."),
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
  Criterion = c("Actual times, observation-state masks, and explicit policies for below-quantification and missing data; observed-only kept apart from model-assisted estimands",
                "The profile-wise reference engine shares no scientific algorithm with the tensor engine; PKNCA and NonCompart are comparators of conventions and never a timing baseline",
                "Refitting, rolling sums, and tensor execution timed in one language with the same flags, precision, policy, and one thread",
                "Arms, matched baselines, and the threshold below which a result is null written to a protocol, with later changes listed as deviations",
                "A lean scalar loop for automatic differentiation, single-precision processor arms for the graphics processor, and records padded once for the networks",
                "The same architecture, information, tuning budget, and error criterion in both forms; equivalence and smallest-effect margins fixed in advance",
                "Every speed statement labelled an algorithm effect, a language effect, a flawed baseline, or a matched comparison, and corrected where needed",
                "Engine, backend, a hash of the calculation specification, and a hash of the input batch carried in each result row"),
  `When established` = c(when("spec"), when("phase0"), when("spec"), paste(when("ml_protocol"), when("tw_protocol"), sep = "; "),
                         paste(when("e3_lean"), when("e4_f32"), when("ml_padded"), sep = "; "), when("ml_protocol"),
                         when("audit_sim"), paste0("plan hash: ", when("spec"), "; input hash: ", when("input_hash"))),
  Evidence = c(sprintf("Three policy differences from PKNCA and NonCompart traced to conventions (%s tests listed)", f(fct$tests_listed)),
               sprintf("Conventional metrics agreed with PKNCA and NonCompart to within %s, except where conventions differed", f(fct$agree_bound)),
               sprintf("%s-fold gain from reuse at %s samples; ratio for tensor execution %s", f(fct$sm_long), f(fct$T_long), f(fct$se_long)),
               sprintf("Kernel gain %s and %s against a criterion of %s", f(fct$tw_fim_1c), f(fct$tw_fim_2c), f(fct$tw_fim_thr)),
               sprintf("Automatic differentiation %s times as long as the lean loop; graphics-processor ratio %s with the matched precision", f(fct$tw_ad_lean_fold), f(fct$tw_gpu_f64_eager)),
               sprintf("Error ratio %s; equivalent in %s of %s scenarios", f(fct$ml_he_auclast), f(fct$ml_he_equiv_auclast), f(fct$ml_scen_n)),
               "Table 2", "Unit tests of the hash; the hash of the specification does not cover the data"),
  Decision = c("Convention differences reported as policy, not as numerical noise",
               "Agreement credited to matched conventions only, not to accuracy",
               "Reuse retained; the gain withdrawn as a tensor effect",
               "Branch stopped when below the criterion; the estimate reported regardless",
               "Speed lead withdrawn or attributed to the added control",
               "Benefit of other occasions credited to information, not to form",
               "Claims withdrawn or relabelled ahead of the public release of the repositories",
               "Limits stated: the specification hash is shared by both engines and the input hash is new"),
  check.names = FALSE, stringsAsFactors = FALSE)
save_tbl(style_ft(flextable(ru), c(1.0, 1.7, 1.2, 1.4, 1.3), size = 7.5), "rules-decisions.rds",
         paste("Rules that governed the agent-assisted work, with the operational criterion of each, when it was established, the evidence it produced, and the decision it supported. The kind and date of each entry are read from the commit",
               "record. Constitutive rules were written in the specification and project guide before the comparison they govern. Pre-run declarations were committed before the run. Controls added after a first look are marked and were",
               "logged as deviations. Thresholds were set by the author after earlier comparisons had found no benefit and are decision rules of this project, not preregistered or general standards."))

# ------------------------------------------------------------------ what the software provides and the evidence for it (Table 4)
sw <- data.frame(
  Part = c("Conventional core", "Observation-state policies", "Provenance", "Exploratory functions", "Interfaces", "Not implemented"),
  `What exists` = c("Exposure by linear, log, and linear-up/log-down rules, extrema, terminal-slope selection, and the derived metrics",
                    "Below-quantification rules, missing and excluded samples with bridging, and the intravenous-bolus concentration at the dose time",
                    "Engine, backend, hash of the calculation specification, hash of the input batch, observation-state counts; input hash and array manifest of the tensor export; checksums of the validation fixtures",
                    "Censored-likelihood terminal fit, multiple imputation, steady state, urine, bioequivalence, outlier screening, associative summaries, morphometry, sampling design",
                    "Command line, R package, export of the analysis tensors",
                    "Division of continuous multi-dose profiles, analyst-chosen terminal windows, joins across analytes and periods, accelerator backends"),
  `Evidence in this work` = c(sprintf("Validated: closed forms, a separately written engine, PKNCA and NonCompart (%s tests listed)", f(fct$tests_listed)),
                              "Validated for the conventional paths; Theoph and Indometh",
                              "Demonstrated by unit tests and by results from both engines; the specification hash does not cover the data and the input hash is not in every output route",
                              sprintf("Implemented; %s tests of the suite not listed here, and not part of the comparisons", f(fct$tests_not_listed)),
                              "Implemented; tests of the R package",
                              "Not implemented; proposed work"),
  check.names = FALSE, stringsAsFactors = FALSE)
save_tbl(style_ft(flextable(sw), c(1.2, 3.0, 2.4), size = 8), "software-status.rds",
         paste("Parts of the software and the evidence for each. The existence of code is not evidence that a part is validated, and none of this is a claim of regulatory qualification."))
