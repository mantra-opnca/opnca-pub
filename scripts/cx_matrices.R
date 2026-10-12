# LaTeX matrices for the simulated Phase 1 example in Materials and Methods.
#
# Sourced by hidden R chunks in sections/02_materials_and_methods.qmd, so the
# matrices are computed at render time from the SAME data file
# (OUTPUTS/tables/cx-profiles-simple-data.csv) that scripts/01_generate_tables.R
# wrote when it built the TblCxTsimple table -- table and matrices cannot drift
# apart. The tensors come from opnca::opnca_tensors() at stage = "input" (the
# aligned batch before any BLQ/missingness policy). Rows are profiles and
# columns are time positions ([profile, time], opnca's layout). Pandoc turns
# the emitted $$...$$ blocks into native Word equations.

cx_example_data <- function(path = file.path("OUTPUTS", "tables", "cx-profiles-simple-data.csv")) {
  read.csv(path, stringsAsFactors = FALSE)
}

cx_example_tensors <- function(data = cx_example_data()) {
  opnca::opnca_tensors(
    data,
    lloq = "LLOQ", blq = "BLQ", missing = "MS", nominal_time = "NOMINAL",
    stage = "input"
  )
}

latex_matrix <- function(m, fmt, na = "\\mathrm{NA}") {
  cells <- matrix(sprintf(fmt, m), nrow = nrow(m))
  cells[is.na(m)] <- na
  rows <- apply(cells, 1, paste, collapse = " & ")
  paste0("\\begin{bmatrix}\n  ", paste(rows, collapse = " \\\\\n  "), "\n\\end{bmatrix}")
}

# C and A, as two stacked display equations.
cx_axes_latex <- function(x = cx_example_tensors()) {
  paste(
    c(
      "$$", paste0("C = ", latex_matrix(x$tensors$concentration, "%.2f")), "$$",
      "",
      "$$", paste0("A = ", latex_matrix(x$tensors$actual_time, "%.2f")), "$$"
    ),
    collapse = "\n"
  )
}

# ---------------------------------------------------------------------------
# Worked AUC example (Methods, "Exposure integration").
#
# Participants 1, 4 and 5 after the default BLQ policy (stage = "prepared"):
# the pre-dose BLQ becomes a usable zero and Participant 4's terminal BLQ
# sample becomes unusable. Every intermediate matrix of the four-step AUC
# recipe is built here from those tensors, with invalid cells masked BEFORE
# any arithmetic (nothing is multiplied by zero after the fact), and the
# final linear-up/log-down AUC is checked against opnca::opnca() so the
# displayed matrices cannot drift from the engine.
# ---------------------------------------------------------------------------

cx_example_prepared <- function(data = cx_example_data()) {
  opnca::opnca_tensors(
    data,
    lloq = "LLOQ", blq = "BLQ", missing = "MS", nominal_time = "NOMINAL",
    stage = "prepared"
  )
}

cx_auc_example <- function(x = cx_example_prepared(), ids = c("P1", "P4", "P5"),
                           data = cx_example_data()) {
  rows <- match(ids, rownames(x$tensors$concentration))
  stopifnot(!anyNA(rows))
  C <- x$tensors$concentration[rows, , drop = FALSE]
  A <- x$tensors$actual_time[rows, , drop = FALSE]
  U <- x$masks$usable[rows, , drop = FALSE]
  nT <- ncol(C)

  # Overlapping left/right views: [N, T-1]
  Am <- A[, -nT, drop = FALSE]; Ap <- A[, -1, drop = FALSE]
  Cm <- C[, -nT, drop = FALSE]; Cp <- C[, -1, drop = FALSE]
  V <- U[, -nT, drop = FALSE] & U[, -1, drop = FALSE]
  Cm[!V] <- 0; Cp[!V] <- 0

  dA <- Ap - Am
  Cbar <- (Cm + Cp) / 2
  S_lin <- dA * Cbar * V
  auc_lin <- rowSums(S_lin)

  # Log branch: valid, strictly positive and declining; evaluated only there.
  L <- V & Cm > 0 & Cp > 0 & Cp < Cm
  S_hyb <- S_lin
  S_hyb[L] <- dA[L] * (Cm[L] - Cp[L]) / (log(Cm[L]) - log(Cp[L]))
  auc_hyb <- rowSums(S_hyb)

  # Guard: the hand-built hybrid must equal the engine's AUClast.
  ref <- opnca::opnca(
    data, lloq = "LLOQ", blq = "BLQ", missing = "MS", nominal_time = "NOMINAL",
    metrics = "auclast"
  )$results
  ref <- setNames(ref$value[ref$metric == "auclast"], ref$profile_id[ref$metric == "auclast"])
  stopifnot(isTRUE(all.equal(unname(auc_hyb), unname(ref[ids]), tolerance = 1e-6)))

  list(C = C, A = A, U = U, V = V, dA = dA, Cbar = Cbar, S_lin = S_lin,
       auc_lin = auc_lin, L = L, S_hyb = S_hyb, auc_hyb = auc_hyb)
}

# One display equation: `name = [matrix]`.
latex_display <- function(name, m, fmt) {
  paste(c("$$", paste0(name, " = ", latex_matrix(m, fmt)), "$$"), collapse = "\n")
}

cx_auc_inputs_latex <- function(e = cx_auc_example()) {
  paste(
    latex_display("C", e$C, "%.2f"), "",
    latex_display("A", e$A, "%.2f"), "",
    latex_display("U", e$U * 1L, "%d"),
    sep = "\n"
  )
}

cx_auc_valid_latex <- function(e = cx_auc_example()) latex_display("V", e$V * 1L, "%d")
cx_auc_dA_latex <- function(e = cx_auc_example()) latex_display("\\Delta A", e$dA, "%.2f")
cx_auc_cbar_latex <- function(e = cx_auc_example()) latex_display("\\bar{C}", e$Cbar, "%.2f")
cx_auc_s_latex <- function(e = cx_auc_example()) latex_display("S", e$S_lin, "%.2f")
cx_auc_total_latex <- function(e = cx_auc_example()) {
  latex_display("\\mathrm{AUC}", as.matrix(e$auc_lin), "%.2f")
}

cx_auc_logmask_latex <- function(e = cx_auc_example()) latex_display("L", e$L * 1L, "%d")
cx_auc_s_hybrid_latex <- function(e = cx_auc_example()) latex_display("S", e$S_hyb, "%.2f")
cx_auc_total_hybrid_latex <- function(e = cx_auc_example()) {
  latex_display("\\mathrm{AUC}", as.matrix(e$auc_hyb), "%.2f")
}

# ---------------------------------------------------------------------------
# APSO block-merge example (Methods, "Associative Pharmacokinetic Summary
# Operators"): Participant 1's linear-up/log-down AUC split after the 4th
# sample into a left and a right block. Left and right internal areas and the
# single bridge segment are the entries of the same S matrix used for the
# whole-profile calculation, so the merge identity is checked on real numbers.
# ---------------------------------------------------------------------------
cx_apso_example <- function(e = cx_auc_example(), id_row = 1L, split_after = 4L) {
  s <- e$S_hyb[id_row, ]
  left <- sum(s[seq_len(split_after - 1L)])
  bridge <- s[[split_after]]
  right <- sum(s[(split_after + 1L):length(s)])
  stopifnot(isTRUE(all.equal(left + bridge + right, unname(e$auc_hyb[id_row]))))
  list(left = left, bridge = bridge, right = right, total = left + bridge + right,
       split_time = e$A[id_row, split_after], next_time = e$A[id_row, split_after + 1L])
}

cx_apso_latex <- function(m = cx_apso_example()) {
  paste(
    c(
      "$$",
      sprintf(
        "\\underbrace{%.2f}_{\\mathrm{AUC}(L)} + \\underbrace{%.2f}_{b(L,R)} + \\underbrace{%.2f}_{\\mathrm{AUC}(R)} = %.2f",
        m$left, m$bridge, m$right, m$total
      ),
      "$$"
    ),
    collapse = "\n"
  )
}

# ---------------------------------------------------------------------------
# Terminal-phase suffix example (Methods, "Terminal-phase regression suffix
# selection"): the last five eligible samples of one participant. x is time
# anchored at the participant's last eligible time (the production kernel's
# anchoring; it changes the intercept's coordinates, never the slope) and
# y = ln(C). Rows of the first matrix are the reverse-scan states for suffixes
# of length 1..5; the second matrix scores the suffixes with n >= 3. The
# scores are checked against the engine's own candidate frontier.
# ---------------------------------------------------------------------------
cx_terminal_example <- function(id = "P1", k = 5L, data = cx_example_data()) {
  x <- cx_example_prepared(data)
  row <- match(id, rownames(x$tensors$concentration))
  conc <- x$tensors$concentration[row, ]
  time <- x$tensors$actual_time[row, ]
  ok <- x$masks$usable[row, ] & conc > 0
  t_el <- time[ok]; y_el <- log(conc[ok])
  anchor <- t_el[length(t_el)]
  tail_idx <- seq(length(t_el) - k + 1L, length(t_el))
  xs <- t_el[tail_idx] - anchor; ys <- y_el[tail_idx]; ts <- t_el[tail_idx]

  # Reverse inclusive scans: state for the suffix starting at each position.
  rev_scan <- function(v) rev(cumsum(rev(v)))
  stats <- cbind(
    n = rev_scan(rep(1, k)), Sx = rev_scan(xs), Sy = rev_scan(ys),
    Sxx = rev_scan(xs^2), Sxy = rev_scan(xs * ys), Syy = rev_scan(ys^2)
  )
  # Present shortest suffix first, the order the backward walk visits them.
  stats <- stats[rev(seq_len(k)), , drop = FALSE]
  starts <- rev(ts)

  Qxx <- stats[, "Sxx"] - stats[, "Sx"]^2 / stats[, "n"]
  Qxy <- stats[, "Sxy"] - stats[, "Sx"] * stats[, "Sy"] / stats[, "n"]
  Qyy <- stats[, "Syy"] - stats[, "Sy"]^2 / stats[, "n"]
  eligible <- stats[, "n"] >= 3
  lambda <- -Qxy / Qxx
  r2 <- 1 - (Qyy - Qxy^2 / Qxx) / Qyy
  adj <- 1 - (1 - r2) * (stats[, "n"] - 1) / (stats[, "n"] - 2)
  scores <- cbind(start = starts, lambda_z = lambda, adj_r2 = adj)[eligible, , drop = FALSE]

  # Guard: agree with the engine's candidate frontier (same data, same policy).
  fit <- opnca::opnca(
    data, lloq = "LLOQ", blq = "BLQ", missing = "MS", nominal_time = "NOMINAL",
    metrics = "lambda_z"
  )
  cand <- opnca::terminal_candidates(fit)
  cand <- cand[cand$profile_id == id, ]
  for (i in seq_len(nrow(scores))) {
    j <- which.min(abs(cand$start_time - scores[i, "start"]))
    stopifnot(
      abs(cand$start_time[j] - scores[i, "start"]) < 1e-9,
      isTRUE(all.equal(cand$lambda_z[j], unname(scores[i, "lambda_z"]), tolerance = 1e-8)),
      isTRUE(all.equal(cand$adjusted_r2[j], unname(scores[i, "adj_r2"]), tolerance = 1e-8))
    )
  }
  list(stats = stats, starts = starts, scores = scores, anchor = anchor)
}

cx_terminal_stats_latex <- function(t = cx_terminal_example()) {
  latex_display("\\mathbf{Z}", t$stats, "%.3f")
}

cx_terminal_scores_latex <- function(t = cx_terminal_example()) {
  best <- which.max(t$scores[, "adj_r2"])
  s <- t$scores
  cells <- cbind(sprintf("%.2f", s[, "start"]), sprintf("%.4f", s[, "lambda_z"]),
                 sprintf("%.4f", s[, "adj_r2"]))
  cells[best, ] <- paste0("\\mathbf{", cells[best, ], "}")
  rows <- apply(cells, 1, paste, collapse = " & ")
  paste(
    c("$$", paste0("\\begin{bmatrix}\n  ", paste(rows, collapse = " \\\\\n  "),
                   "\n\\end{bmatrix}"), "$$"),
    collapse = "\n"
  )
}

# The BLQ and missing masks, side by side in one display equation.
cx_masks_latex <- function(x = cx_example_tensors()) {
  paste(
    c(
      "$$",
      paste0("M_{\\mathrm{BLQ}} = ", latex_matrix(x$masks$blq * 1L, "%d")),
      "\\quad",
      paste0("M_{\\mathrm{missing}} = ", latex_matrix(x$masks$missing * 1L, "%d")),
      "$$"
    ),
    collapse = "\n"
  )
}
