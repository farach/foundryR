# From the repository root, run Rscript maintainer/simulation-1.5.R with survey and pkgload.
# Repeat unequal-probability draws from one fixed, completely known population.
pkgload::load_all(".", export_all = FALSE, helpers = FALSE, quiet = TRUE)
demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
tasks <- demo$tasks
tasks$sector <- rep(c("office", "field"), c(90, 30))
truth <- startsWith(tasks$text, "Summarize")
votes <- foundry_consensus(demo$a)
pred <- as.numeric(votes$help[match(tasks$id, votes$id)])
errors <- truth - pred

# Compute the variance independently using stratum shares and sample variances.
variance <- function(values, office, field) {
  .75^2 * (1 / 40 - 1 / 90) * var(values[office]) +
    .25^2 * (1 / 20 - 1 / 30) * var(values[field])
}

trial <- function(seed) {
  design <- foundry_gold_design(tasks, 60, sector, seed = seed, allocation = c(office = 40, field = 20))
  human <- design$sample
  id <- match(human$id, tasks$id)
  human$help <- truth[id]
  fit <- foundry_estimate(demo$a, human, method = "difference")
  office <- id[human$sector == "office"]
  field <- id[human$sector == "field"]
  expected <- mean(pred) + .75 * mean(errors[office]) + .25 * mean(errors[field])
  stopifnot(
    abs(fit$estimate - expected) < 1e-12,
    abs(fit$std.error^2 - variance(errors, office, field)) < 1e-12,
    abs(fit$human_se^2 - variance(truth, office, field)) < 1e-12
  )
  c(estimate = fit$estimate, variance = fit$std.error^2,
    covered = as.numeric(fit$conf.low <= mean(truth) && fit$conf.high >= mean(truth)))
}

trials <- vapply(seq_len(500), trial, numeric(3))
theory <- sqrt(variance(errors, 1:90, 91:120))
results <- data.frame(
  draws = ncol(trials), truth = mean(truth), mean_estimate = mean(trials[1, ]),
  analytic_sd = theory, empirical_sd = sd(trials[1, ]),
  estimated_rms_se = sqrt(mean(trials[2, ])), coverage = mean(trials[3, ])
)
stopifnot(abs(results$mean_estimate - mean(truth)) < 4 * theory / sqrt(results$draws),
          abs(results$empirical_sd / theory - 1) < .15)
print(results)
write.csv(results, "maintainer/simulation-1.5.csv", row.names = FALSE)
