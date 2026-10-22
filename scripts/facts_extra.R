# Facts of the machine-learning experiment (scripts/ml_data_form, OUTPUTS/ml) and of the search for a benefit of the tensor
# formulation (scripts/tensor_win, OUTPUTS/tensor_win). Sourced by scripts/facts.R with local = TRUE, so it uses the
# helpers and the registry defined there.

ML <- file.path("OUTPUTS", "ml"); TW <- file.path("OUTPUTS", "tensor_win")
library(jsonlite)

# ------------------------------------------------------------------ data form (simulated, 9 scenarios x 20 replicates)
as_lgl <- function(x) x %in% c("True", "TRUE", TRUE)
ctr <- rd(ML, "table_contrasts.csv"); ctr$ratio <- exp(ctr$log_ratio)
ctr$equivalent_5pct <- as_lgl(ctr$equivalent_5pct); ctr$better_10pct <- as_lgl(ctr$better_10pct)
cg <- function(contrast, endpoint) { x <- ctr[ctr$contrast == contrast & ctr$endpoint == endpoint, ]; stopifnot(nrow(x) == 9); x }
ml_scen <- nrow(unique(ctr[, c("r", "k")]))
fact("ml_scen_n", f_word(ml_scen), ml_scen, "table_contrasts.csv: scenarios (3 IOV/IIV ratios x 3 sample counts)")
fact("ml_reps", as.character(unique(ctr$n)), unique(ctr$n), "table_contrasts.csv: paired replicates per scenario")
for (e in c("auclast", "cmax")) {
  he <- cg("H-E  P1 vs T1b", e)
  fact(paste0("ml_he_", e), f_range(he$ratio, 2), NA, paste("table_contrasts.csv: ratio of the median relative errors, records over tensor tokens,", e))
  fact(paste0("ml_he_equiv_", e), f_word(sum(he$equivalent_5pct)), sum(he$equivalent_5pct), paste("table_contrasts.csv: scenarios with the 95% interval of the ratio inside 5%,", e))
  claim(!any(he$better_10pct), paste("no scenario had records or tokens better by 10% or more,", e))
  hj <- cg("H-J  T2b vs P2", e)
  fact(paste0("ml_hj_", e), f_range(hj$ratio, 2), NA, paste("table_contrasts.csv: ratio, subject-by-period tensor over profile-wise join,", e))
  fact(paste0("ml_hj_equiv_", e), f_word(sum(hj$equivalent_5pct)), sum(hj$equivalent_5pct), paste("table_contrasts.csv: scenarios equivalent within 5%,", e))
  claim(!any(hj$better_10pct), paste("no scenario had the tensor with the period axis better than the join by 10%,", e))
}
arch <- rbind(cg("arch T1 vs T1b", "auclast"), cg("arch T1 vs T1b", "cmax"))
fact("ml_arch", f_range(arch$ratio, 2), NA, "table_contrasts.csv: ratio, flattened-input network over set encoder on the same tokens, both endpoints")
claim(min(arch$ratio) > 1.05, "the flattened-input network had a higher error than the set encoder in every scenario")

# ---------------------------------------------------------------- real data (mavoglurant)
rl <- fromJSON(file.path(ML, "real.json"))
fact("ml_real_profiles", as.character(rl$n_profiles), rl$n_profiles, "real.json")
fact("ml_real_subjects", as.character(rl$n_subjects), rl$n_subjects, "real.json")
fact("ml_real_two", as.character(rl$n_two_occasion), rl$n_two_occasion, "real.json: subjects with two occasions")
rr <- aggregate(auclast_mdae ~ arm, data = rl$rows, FUN = mean)
fact("ml_real_spread", f_dec(max(rr$auclast_mdae) / min(rr$auclast_mdae), 2), NA, "real.json: largest over smallest mean median relative error of AUClast among the six arms")

# ---------------------------------------------------------------- more occasions
oc <- rd(ML, "table_occasions_contrasts.csv"); oc$equivalent_5pct <- as_lgl(oc$equivalent_5pct); oc_cap <- rd(ML, "table_occasions_capture.csv")
tj <- oc_cap[oc_cap$endpoint == "auclast", ]
red <- function(r, p) { x <- tj[abs(tj$r - r) < 1e-9 & tj$p == p, ]; stopifnot(nrow(x) == 1); x$TJ_reduction }
for (p in 2:4) fact(paste0("ml_ctx_r01_p", p), f_pct(red(0.1, p), 0), red(0.1, p), paste("table_occasions_capture.csv: reduction of the AUClast error by the other occasions, IOV/IIV 0.1,", p, "occasions"))
fact("ml_ctx_r10_max", f_pct(max(abs(tj$TJ_reduction[abs(tj$r - 1) < 1e-9])), 0), NA, "table_occasions_capture.csv: largest absolute change at IOV/IIV 1.0")
claim(all(tj$TJ_reduction[abs(tj$r - 1) < 1e-9] < 0.02), "no benefit of other occasions at IOV/IIV 1.0")
claim(all(diff(tj$TJ_reduction[abs(tj$r - 0.1) < 1e-9][order(tj$p[abs(tj$r - 0.1) < 1e-9])]) > 0), "the benefit grows with the number of occasions at IOV/IIV 0.1")
tjpj <- oc[oc$contrast == "TJ vs PJ", ]
fact("ml_tjpj", f_range(tjpj$ratio, 2), NA, "table_occasions_contrasts.csv: ratio, period axis over join, both endpoints, 12 scenarios")
fact("ml_tjpj_equiv", sprintf("%d of %d", sum(tjpj$equivalent_5pct), nrow(tjpj)), sum(tjpj$equivalent_5pct), "table_occasions_contrasts.csv: scenario-endpoint pairs equivalent within 5%")

# ---------------------------------------------------------------- cost of building and training (c3-standard-4)
tp <- fromJSON(file.path(ML, "throughput.json"), simplifyVector = FALSE)
tpa <- function(arm, b, field) tp$arms[[arm]][[as.character(b)]][[field]]
fact("eff_batch", "2,048", 2048, "throughput.json: batch size of the cost comparison")
fact("eff_build_p1", f_sig(tpa("P1", 2048, "build_ms"), 2), tpa("P1", 2048, "build_ms"), "throughput.json: milliseconds to build a batch of records, padded per batch")
fact("eff_build_t1b", f_sig(tpa("T1b", 2048, "build_ms"), 1), tpa("T1b", 2048, "build_ms"), "throughput.json: milliseconds to build a batch of tensor tokens")
fact("eff_build_p1p", f_sig(tpa("P1p", 2048, "build_ms"), 1), tpa("P1p", 2048, "build_ms"), "throughput.json: milliseconds to build a batch of records padded once")
fact("eff_step_fold", f_sig(tpa("T1b", 2048, "step_ms") / tpa("P1p", 2048, "step_ms"), 2), NA, "throughput.json: training-step time of the tensor tokens over records padded once")
claim(abs(tpa("P1", 2048, "step_ms") / tpa("P1p", 2048, "step_ms") - 1) < 0.1, "padding once leaves the training-step time of the records unchanged")
ep <- function(arm) vapply(tp$train[[arm]]$runs, function(r) r$epochs, numeric(1))
claim(identical(ep("P1"), ep("P1p")) && identical(ep("P2"), ep("P2p")), "padding once leaves the epochs to early stopping unchanged")
fact("eff_slots", "10", 10, "scripts/ml_data_form/src/mldf/models.py: nominal slots")

# ---------------------------------------------------------------- the search for a benefit (scripts/tensor_win)
e2 <- rd(TW, "e2_fim_kernel_ratios.csv")
e2d <- e2[e2$build == "default" & e2$n == 1024, ]
fim <- function(s) { x <- e2d[e2d$structure == s, ]; stopifnot(nrow(x) == 1); x$c8_vs_best }
fact("tw_fim_1c", f_dec(fim("one_compartment"), 2), fim("one_compartment"), "e2_fim_kernel_ratios.csv: lane-batched kernel (8 profiles) over the better profile-wise kernel, one-compartment, 1,024 profiles")
fact("tw_fim_2c", f_dec(fim("two_compartment"), 2), fim("two_compartment"), "e2_fim_kernel_ratios.csv: the same, two-compartment")
fact("tw_fim_n", "1,024", 1024, "e2_fim_kernel_ratios.csv: number of profiles of the comparison")
fact("tw_fim_thr", "1.5", 1.5, "scripts/tensor_win/PROTOCOL.md: threshold set before the run")
claim(fim("one_compartment") < 1.5 && fim("two_compartment") < 1.5, "the lane-batched kernel stayed below the threshold set in advance")
fact("tw_fim_naive", f_range(e2d$c8_vs_b, 1), NA, "e2_fim_kernel_ratios.csv: lane-batched kernel over a plain scalar loop over profiles")
fact("tw_fim_interleave", f_range(e2d$b2_vs_b, 1), NA, "e2_fim_kernel_ratios.csv: one profile with its independent integrations interleaved over the plain scalar loop")

e3 <- fromJSON(file.path(TW, "e3_gradients_vm.json"))   # the repeated run on the dedicated virtual machine; correctness, lines, and cost
agr <- max(unlist(e3$correctness$autograd_vs_rust))
fact("tw_ad_agree", f_sci(agr, 0), agr, "e3_gradients_vm.json: largest scaled difference between autograd and the hand-derived derivatives (2,000 profiles)")
ties <- e3$correctness$near_ties_autograd_vs_rust
fact("tw_ad_tie_err", f_sig(ties[["1e-09"]]$auc_dc, 2), ties[["1e-09"]]$auc_dc, "e3_gradients_vm.json: scaled difference near a tie of consecutive concentrations (relative difference 1e-9)")
claim(ties[["1e-09"]]$auc_dc > 1 && ties[["0.0"]]$auc_dc < 1e-6, "autograd fails near, but not at, ties of consecutive concentrations")
# the cost arm, on the dedicated cloud VM (e3_gradients_vm.json)
e3vm <- e3
auto_over_lean <- function(x, s) x$cost_per_iteration[[s]]$torch_batched_autograd_cpu_1thread_s / x$cost_per_iteration[[s]]$rust_lean_scalar_loop_s
lib_over_lean <- function(x, s) x$cost_per_iteration[[s]]$rust_library_per_subject_loop_s / x$cost_per_iteration[[s]]$rust_lean_scalar_loop_s
fact("tw_ad_lean_fold_1k", f_dec(auto_over_lean(e3vm, "1000"), 1), NA, "e3_gradients_vm.json: batched autograd time over a lean scalar loop, 1,000 subjects, quiet cloud VM")
fact("tw_ad_lean_fold", f_dec(auto_over_lean(e3vm, "10000"), 1), NA, "e3_gradients_vm.json: batched autograd time over a lean scalar loop, 10,000 subjects, quiet cloud VM")
fact("tw_ad_lib_fold", f_dec(lib_over_lean(e3vm, "10000"), 1), NA, "e3_gradients_vm.json: the library's loop over participants over the lean scalar loop, 10,000 subjects, quiet cloud VM")
claim(auto_over_lean(e3vm, "1000") > 1 && auto_over_lean(e3vm, "10000") > 1, "batched autograd was slower than the lean scalar loop on the cloud VM")
claim(max(unlist(e3vm$correctness$autograd_vs_rust)) < 1e-6, "the repeated run agrees on the gradients")
loc <- e3$effort
fact("tw_ad_lines", sprintf("%d and %d", loc$autograd_lines$hybrid_auc + loc$autograd_lines$lambda_z, loc$hand_derived_lines$hybrid_auc + loc$hand_derived_lines$lambda_z_and_auc_inf_terminal_sensitivity), NA, "e3_gradients_vm.json: lines of the autograd and the hand-derived functions (not like for like)")

e4 <- rd(TW, "e4_speedups.csv"); e4m <- e4[e4$trials == 1e6, ]
sp <- function(arm) { x <- e4m[e4m$arm == arm, ]; stopifnot(nrow(x) == 1); x$speedup_vs_all_cores_rust }
fact("tw_gpu_trials", "1,000,000", 1e6, "e4_speedups.csv")
fact("tw_gpu_f64_eager", f_dec(sp("torch_gpu_f64_eager"), 1), NA, "e4_speedups.csv: PyTorch eager operations on the GPU over all-core Rust, float64, 10^6 trials")
fact("tw_gpu_f64_kernel", f_dec(sp("cupy_kernel_f64"), 1), NA, "e4_speedups.csv: hand-written kernel on the GPU over all-core Rust, float64")
fact("tw_gpu_f32_compiled", f_dec(sp("torch_gpu_f32_compiled"), 0), NA, "e4_speedups.csv: compiled PyTorch on the GPU over all-core Rust, float32")
fact("tw_gpu_f32_kernel", f_dec(sp("cupy_kernel_f32"), 0), NA, "e4_speedups.csv: hand-written kernel on the GPU over all-core Rust, float32")
fact("ml_equiv_margin", "5%", 0.05, "scripts/ml_data_form/PROTOCOL.md: equivalence margin, declared before the full run")
fact("ml_effect_margin", "10%", 0.10, "scripts/ml_data_form/PROTOCOL.md: smallest meaningful reduction of the error, declared before the full run")
fact("tw_gpu_thr", "3", 3, "scripts/tensor_win/PROTOCOL.md: threshold set before the run")
claim(sp("torch_gpu_f64_eager") < 3 && sp("torch_gpu_f64_compiled") < 3 && sp("cupy_kernel_f64") > 3, "only the hand-written kernel passed the threshold in float64")

# ---------------------------------------------------------------- prior art of the reverse scan (research_notes lambda_prior_art.md; OUTPUTS/lambda_source_audit.csv; personal record only)
fact("lz_versions", "PKNCA 0.12.1, NonCompart 0.8.4, ncappc 1.0.0, and a development snapshot of MetidaNCA 0.8.0", NA, "OUTPUTS/lambda_source_audit.csv: source audit of 2026-10-21, versions and commits pinned there (personal record, not submitted)")
