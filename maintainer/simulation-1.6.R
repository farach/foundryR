# Run from the repository root with pkgload, survey and ipd.
# The fixed population experiment conditions on all 120 predictions.
# The regression experiment varies the human outcomes and draws a separate
# simple random review. It targets the expected office slope under that law.
pkgload::load_all(".", export_all = FALSE, helpers = FALSE, quiet = TRUE)
demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
tasks <- demo$tasks
tasks$sector <- rep(c("A", "B"), c(90, 30))
tasks$office <- rep(0:1, 60)
truth <- startsWith(tasks$text, "Summarize")
predict_run <- function(run) {
  votes <- foundry_consensus(run)
  as.numeric(votes$help[match(tasks$id, votes$id)])
}
a <- predict_run(demo$a)
b <- predict_run(demo$b)
gap <- function(y) mean(y[tasks$office == 1]) - mean(y[tasks$office == 0])
delta <- (a == truth) - (b == truth)
targets <- c(group_gap = gap(truth), accuracy = mean(a == truth), paired = mean(delta))

# Independent reference variances use all units and both original strata.
design_sd <- function(y) {
  sqrt(.75^2 * (1 / 40 - 1 / 90) * var(y[1:90]) + .25^2 * (1 / 20 - 1 / 30) * var(y[91:120]))
}
reference <- c(design_sd((truth - a) * ifelse(tasks$office == 1, 2, -2)), design_sd(a == truth), design_sd(delta))

sample_trial <- function(i) {
  h <- foundry_gold_design(tasks, 60, sector, seed = i, allocation = c(A = 40, B = 20))$sample
  idx <- match(h$id, tasks$id)
  h$help <- truth[idx]
  groups <- foundry_estimate(demo$a, h, method = "difference", data = tasks, group_by = office)
  contrast <- foundry_contrast(groups, "1", "0")
  compared <- foundry_compare(first = demo$a, second = demo$b, human = h, weighted = TRUE, boot = 0)
  scores <- cbind((truth - a) * ifelse(tasks$office == 1, 2, -2), a == truth, delta)
  one <- scores[idx[1:40], ]
  two <- scores[idx[41:60], ]
  expected <- c(gap(a), 0, 0) + .75 * colMeans(one) + .25 * colMeans(two)
  variances <- .75^2 * (1 / 40 - 1 / 90) * apply(one, 2, var) + .25^2 * (1 / 20 - 1 / 30) * apply(two, 2, var)
  point <- c(contrast$estimate, compared$summary$accuracy[1], compared$pairs$accuracy_diff)
  se <- c(contrast$std.error, compared$summary$accuracy_se[1], compared$pairs$std.error)
  stopifnot(max(abs(point - expected)) < 1e-10, all(is.na(se) | abs(se^2 - variances) < 1e-10))
  c(point, se)
}

summarize_trials <- function(scenario, target, estimate, se, reference_sd = NA_real_) {
  ok <- is.finite(estimate) & is.finite(se)
  error <- estimate[ok] - target
  data.frame(scenario = scenario, target = target, trials = length(ok), unavailable = sum(!ok),
             bias = mean(error), rmse = sqrt(mean(error^2)), empirical_sd = sd(error),
             rms_se = sqrt(mean(se[ok]^2)), reference_sd = reference_sd,
             coverage = mean(abs(error) <= qnorm(.975) * se[ok]))
}

draws <- vapply(seq_len(500), sample_trial, numeric(6))
design <- lapply(1:3, function(i) {
  summarize_trials(names(targets)[i], unname(targets[i]), draws[i, ], draws[i + 3, ], reference[i])
})

# Repeated independent Bernoulli labels on the same covariate frame.
# Compare the PPI++ slope against separate sample slopes in every fit.
regression <- function(prob, scenario) {
  trial <- function(i) {
    set.seed(3000 + i)
    y <- runif(nrow(tasks)) < prob
    h <- foundry_gold_design(tasks, 45, seed = i)$sample
    idx <- match(h$id, tasks$id)
    h$help <- y[idx]
    f <- tryCatch(foundry_regress(demo$a, h, tasks, help ~ office), error = function(e) NULL)
    if (is.null(f)) return(rep(NA_real_, 2))
    w <- f$lambda
    slope <- function(y, x) mean(y[x == 1]) - mean(y[x == 0])
    ref <- slope(y[idx] - w * a[idx], h$office) + w * slope(a[-idx], tasks$office[-idx])
    stopifnot(abs(f$coefficients$estimate[2] - ref) < 1e-9)
    c(ref, f$coefficients$std.error[2])
  }
  z <- vapply(seq_len(200), trial, numeric(2))
  stopifnot(sum(is.finite(z[2, ])) > 100)
  summarize_trials(scenario, gap(prob), z[1, ], z[2, ])
}

rows <- c(design, list(
  regression(.08 + .45 * a + .25 * tasks$office, "differential_error"),
  regression(.3 + .15 * tasks$office, "uninformative_predictions"),
  regression(.025 + .045 * a + .04 * tasks$office, "rare_outcome")
))
results <- do.call(rbind, rows)
print(results)
write.csv(results, "maintainer/simulation-1.6.csv", row.names = FALSE)
