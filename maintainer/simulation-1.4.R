# Run from the project root with ipd 0.4.1, pkgload and package dependencies.
# Target the generating prevalence, not the realized sample proportion.
pkgload::load_all(".", export_all = FALSE, helpers = FALSE, quiet = TRUE)
fit_mean <- getFromNamespace("measurement_fit", "foundryR")

trial <- function(prevalence, fp, n, total = 1000L) {
  y <- rbinom(total, 1, prevalence)
  f <- rbinom(total, 1, ifelse(y == 1, 0.9, fp))
  # Exchangeable units. Reviewing the first n is equivalent to random selection.
  y[-seq_len(n)] <- NA_real_
  dat <- data.frame(Y = y, f = f, set_label = ifelse(is.na(y), "unlabeled", "labeled"))
  one <- function(method) {
    if (length(unique(y[seq_len(n)])) == 1L) return(c(NA_real_, NA_real_))
    fit <- fit_mean(dat, method, 0.95)$result
    c(fit$estimate, as.numeric(fit$conf.low <= prevalence && prevalence <= fit$conf.high))
  }
  c(mean(f), mean(y, na.rm = TRUE), one("ppi"), one("ppi_plusplus"))
}

scenario <- function(prevalence, fp, n, draws = 250L) {
  values <- replicate(draws, trial(prevalence, fp, n))
  summarize <- function(i, method) {
    error <- values[i, ] - prevalence
    coverage <- if (i > 2L) mean(values[i + 1L, ], na.rm = TRUE) else NA_real_
    used <- sum(is.finite(error))
    data.frame(prevalence, fp, n, method, draws, used,
               bias = mean(error, na.rm = TRUE), bias_mcse = sd(error, na.rm = TRUE) / sqrt(used),
               coverage, coverage_mcse = sqrt(coverage * (1 - coverage) / used))
  }
  rbind(summarize(1L, "model"), summarize(2L, "human"),
        summarize(3L, "ppi"), summarize(5L, "ppi_plusplus"))
}

set.seed(140)
grid <- expand.grid(prevalence = c(0.05, 0.4), fp = c(0.05, 0.30), n = c(40L, 250L))
study <- do.call(rbind, Map(scenario, grid$prevalence, grid$fp, grid$n))
print(study, digits = 3)
write.csv(study, "maintainer/simulation-1.4.csv", row.names = FALSE)
