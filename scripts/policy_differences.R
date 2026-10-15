#!/usr/bin/env Rscript
# Values behind the first policy difference reported in Results: the AUMC of a
# linear segment as the trapezoid on the sampled products t*C (PKNCA, Phoenix
# WinNonlin, and the default of opnca) and as the exact integral of t*C(t).
# Reads the stored PKNCA fixture of the opnca repository and recomputes both rules from
# its profile, so the numbers in the text are not copied from a README.
# Run from publication/:  Rscript scripts/policy_differences.R
# Writes OUTPUTS/validation/policy-differences.csv (name, value, definition).
fx_file <- file.path("..", "validation", "pknca-fixtures", "aumc_linear_extravascular.json")
stopifnot(file.exists(fx_file))
fx <- jsonlite::read_json(fx_file, simplifyVector = TRUE)
stopifnot(identical(fx$integration$method, "linear"), nrow(fx$profiles) == 1L)
p <- fx$profiles
t <- p$times[[1]]; cc <- p$concentrations[[1]]
dt <- diff(t); t1 <- head(t, -1); t2 <- tail(t, -1); c1 <- head(cc, -1); c2 <- tail(cc, -1)
trap_moment <- sum(dt * (t1 * c1 + t2 * c2) / 2)
b <- (c2 - c1) / dt; a <- c1 - b * t1
exact <- sum(a * (t2^2 - t1^2) / 2 + b * (t2^3 - t1^3) / 3)
stored <- p$expected$aumclast[[1]]
stopifnot(abs(trap_moment - stored) / stored < 1e-8)           # the fixture is the trapezoid-on-moment rule
sum_formula <- -sum(dt^2 * (c2 - c1)) / 6                       # difference exact - trapezoid on moment
stopifnot(abs((exact - trap_moment) - (-sum(dt^2 * (c2 - c1)) / 6)) < 1e-9)
d <- data.frame(
  name = c("linear_aumclast_pknca", "linear_aumclast_trapezoid_moment", "linear_aumclast_exact"),
  value = c(stored, trap_moment, exact),
  definition = c("AUMClast stored in the PKNCA fixture (linear integration)",
                 "AUMClast recomputed as the trapezoid on t*C",
                 "AUMClast recomputed as the exact integral of t*C(t) over linear segments"))
write.csv(d, file.path("OUTPUTS", "validation", "policy-differences.csv"), row.names = FALSE)
print(d)
