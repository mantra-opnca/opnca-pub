# Synthetic 2x2 crossover bioequivalence example for Methods, "Application to
# bioequivalence studies".
#
# Simulated here, not transcribed: 24 subjects (12 per sequence, RT and TR),
# a single 100 mg oral dose per period, a one-compartment model with
# first-order absorption and an absorption lag. Between-subject variability on
# clearance, volume and absorption rate; within-subject (period-to-period)
# variability on clearance, volume and absorption rate; 10% multiplicative residual error; period effect on
# absorption; the test formulation delivers 95% of the reference
# bioavailability, so the true geometric mean ratio is 0.95.
#
# The analysis is run through opnca_bioequivalence() and then, as an
# independent check of the statistical step, by hand in base R: per-profile
# linear-up/log-down AUClast and Cmax computed with a plain loop, then the
# standard fixed-effects crossover ANOVA via lm() (sequence, subject within
# sequence, period, treatment). stopifnot() fails loudly if the two disagree.
# Sourced by hidden R chunks in sections/02_materials_and_methods.qmd, so the
# numbers quoted in the text are computed at render time.

simulate_be_2x2 <- function(seed = 11, n_per_seq = 12L) {
  set.seed(seed)
  n <- 2L * n_per_seq
  nominal <- c(0, 0.5, 1, 1.5, 2, 3, 4, 6, 8, 12, 24)
  dose <- 100 # mg
  subj <- data.frame(
    USUBJID = sprintf("S%02d", seq_len(n)),
    SEQUENCE = rep(c("RT", "TR"), each = n_per_seq),
    ka = 0.9 * exp(rnorm(n, 0, 0.25)),
    cl = 20 * exp(rnorm(n, 0, 0.25)),
    v = 150 * exp(rnorm(n, 0, 0.2)),
    stringsAsFactors = FALSE
  )
  rows <- lapply(seq_len(n), function(i) {
    trt <- if (subj$SEQUENCE[i] == "RT") c("R", "T") else c("T", "R")
    do.call(rbind, lapply(1:2, function(p) {
      f <- if (trt[p] == "T") 0.95 else 1
      cl <- subj$cl[i] * exp(rnorm(1, 0, 0.2))
      v <- subj$v[i] * exp(rnorm(1, 0, 0.15))
      ka <- subj$ka[i] * exp(rnorm(1, 0, 0.25)) * if (p == 2) 0.9 else 1
      ke <- cl / v
      tt <- pmax(nominal - 0.25, 0)
      cp <- f * dose * 1000 / v * ka / (ka - ke) *
        (exp(-ke * tt) - exp(-ka * tt)) # ng/mL
      data.frame(
        USUBJID = subj$USUBJID[i], SEQUENCE = subj$SEQUENCE[i],
        PERIOD = p, TREATMENT = trt[p], ACTUAL_TIME = nominal,
        CONC = round(cp * exp(rnorm(length(nominal), 0, 0.10)), 3),
        DOSE = dose, ROUTE = "extravascular", stringsAsFactors = FALSE
      )
    }))
  })
  do.call(rbind, rows)
}

# Plain per-profile linear-up/log-down AUClast: deliberately a loop, written
# independently of opnca, as the check on the statistical step. opnca's
# bioequivalence routine takes its exposure from the same path and default
# integration policy as opnca() (opnca issue #56, fixed in 0.1.4 / R 0.2.4).
auclast_by_hand <- function(time, conc) {
  total <- 0
  for (j in seq_len(length(time) - 1L)) {
    h <- time[j + 1L] - time[j]
    cl <- conc[j]; cr <- conc[j + 1L]
    total <- total + if (cl > 0 && cr > 0 && cr < cl) {
      h * (cl - cr) / (log(cl) - log(cr))
    } else {
      h * (cl + cr) / 2
    }
  }
  total
}

be_by_hand <- function(d, metric = c("auclast", "cmax"), alpha = 0.05) {
  metric <- match.arg(metric)
  key <- paste(d$USUBJID, d$PERIOD)
  prof <- lapply(split(d, key), function(g) {
    g <- g[order(g$ACTUAL_TIME), ]
    data.frame(
      USUBJID = g$USUBJID[1], SEQUENCE = g$SEQUENCE[1], PERIOD = factor(g$PERIOD[1]),
      TREATMENT = factor(g$TREATMENT[1], levels = c("R", "T")),
      y = if (metric == "auclast") auclast_by_hand(g$ACTUAL_TIME, g$CONC) else max(g$CONC)
    )
  })
  p <- do.call(rbind, prof)
  p$SEQUENCE <- factor(p$SEQUENCE); p$USUBJID <- factor(p$USUBJID)
  fit <- lm(log(y) ~ SEQUENCE + SEQUENCE:USUBJID + PERIOD + TREATMENT, data = p)
  est <- coef(fit)[["TREATMENTT"]]
  se <- sqrt(diag(vcov(fit)))[["TREATMENTT"]]
  dfr <- df.residual(fit)
  tq <- qt(1 - alpha, dfr)
  c(gmr = exp(est), lower = exp(est - tq * se), upper = exp(est + tq * se),
    cv_w = sqrt(exp(sigma(fit)^2) - 1), df = dfr)
}

be_example <- function(seed = 11) {
  d <- simulate_be_2x2(seed)
  res <- as.data.frame(opnca::opnca_bioequivalence(
    d, design = "2x2", metrics = c("auclast", "cmax")
  ))
  out <- lapply(c("auclast", "cmax"), function(m) {
    hand <- be_by_hand(d, m)
    r <- res[res$metric == m, ]
    stopifnot(
      isTRUE(all.equal(unname(hand["gmr"]), r$gmr, tolerance = 1e-8)),
      # Confidence limits: opnca's TOST path uses a tabulated Student-t critical
      # value (student_t_critical_value in bioequivalence.rs; 1.7171 at df = 22
      # versus 1.717144), so limits agree with lm()/qt() to ~1e-5, not machine
      # precision. The point estimate, CV and df agree to machine precision.
      isTRUE(all.equal(unname(hand["lower"]), r$ci_lower, tolerance = 1e-5)),
      isTRUE(all.equal(unname(hand["upper"]), r$ci_upper, tolerance = 1e-5)),
      isTRUE(all.equal(unname(hand["cv_w"]), r$intra_subject_cv, tolerance = 1e-8)),
      hand[["df"]] == r$df
    )
    list(gmr = r$gmr, lower = r$ci_lower, upper = r$ci_upper, cv_w = r$intra_subject_cv,
         df = r$df, be = r$is_be_regulatory)
  })
  names(out) <- c("auclast", "cmax")
  c(list(n = length(unique(d$USUBJID)), n_profiles = nrow(unique(d[c("USUBJID", "PERIOD")]))), out)
}

# "0.9531 (90% CI 0.8873-1.0238)"-style helpers for inline use.
be_pct <- function(x) sprintf("%.2f", 100 * x)
be_ci <- function(m) sprintf("%s%%–%s%%", be_pct(m$lower), be_pct(m$upper))
