# Run from the source root with pkgload, survey and ipd installed.
pkgload::load_all(".", export_all = FALSE, helpers = FALSE, quiet = TRUE)
stopifnot(requireNamespace("survey"), utils::packageVersion("ipd") >= "0.4.1")
demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
z <- demo$tasks
z$sector <- rep(c("A", "B"), c(80, 40))
z$office <- rep(0:1, 60)
z$firm <- rep(1:30, rep(c(2, 6), 15))
votes <- foundry_consensus(demo$a)
a <- as.numeric(votes$help[match(z$id, votes$id)])
y <- startsWith(z$text, "Summarize")
gap <- function(x) mean(x[z$office == 1]) - mean(x[z$office == 0])
p <- .025 + .045 * a + .04 * z$office

trial <- function(i, scenario) {
  if (scenario == "rare_outcome") {
    set.seed(3000 + i)
    y <- runif(nrow(z)) < p
    d <- foundry_gold_design(z, 45, seed = i)
  } else if (scenario == "stratified") {
    d <- foundry_gold_design(z, 60, sector, seed = i, allocation = c(A = 30, B = 30))
  } else if (scenario == "cluster_24") {
    d <- foundry_gold_design(z, 24, sector, seed = i, allocation = c(A = 16, B = 8), cluster = firm)
  } else {
    d <- foundry_gold_design(z, 15, sector, seed = i, allocation = c(A = 9, B = 6), cluster = firm)
  }
  h <- d$sample
  idx <- match(h$id, z$id)
  h$help <- y[idx]
  method <- if (scenario == "rare_outcome") "ppi_plusplus" else "difference"
  fit <- tryCatch(foundry_regress(demo$a, h, z, help ~ office, method),
                  error = function(e) {
                    if (grepl("no variation", conditionMessage(e))) return("constant")
                    if (grepl("undefined|residual variance", conditionMessage(e))) return("undefined")
                    stop(e)
                  })
  if (is.character(fit)) return(c(NA, NA, as.numeric(fit == "constant"), as.numeric(fit == "undefined")))
  if (method == "difference") {
    n <- switch(scenario, stratified = c(30, 30), cluster_24 = c(16, 8), c(9, 6))
    w <- if (scenario == "stratified") c(A = 80, B = 40) / n else c(A = 20, B = 10) / n
    score <- (y[idx] - a[idx]) * (2 * h$office - 1) / 60
    correction <- sum(score * w[h$sector])
    total <- if (scenario == "stratified") score else rowsum(score, h$firm, reorder = FALSE)[, 1]
    variance <- sum((w * n)^2 * (1 - 1 / w) * tapply(total, rep(names(w), n), var) / n)
    stopifnot(abs(stats::coef(fit)[2] - gap(a) - correction) < 1e-9,
              abs(fit$covariance[2, 2] - variance) < 1e-9)
  }
  c(fit$coefficients$estimate[2], fit$coefficients$std.error[2], 0, 0)
}

experiment <- function(scenario, n) {
  results <- vapply(seq_len(n), trial, numeric(4), scenario = scenario)
  ok <- is.finite(results[2, ])
  target <- if (scenario == "rare_outcome") gap(p) else gap(y)
  errors <- results[1, ok] - target
  se <- results[2, ok]
  stopifnot(sum(ok) > n / 2)
  df <- switch(scenario, cluster = 13, cluster_24 = 22, Inf)
  coverage <- mean(abs(errors) <= qt(.975, df) * se)
  data.frame(scenario, trials = n, constant = sum(results[3, ]), undefined = sum(results[4, ]),
             usable = sum(ok), bias = mean(errors), empirical_sd = sd(errors), rms_se = sqrt(mean(se^2)),
             normal_coverage = mean(abs(errors) <= qnorm(.975) * se),
             coverage = coverage, coverage_mcse = sqrt(coverage * (1 - coverage) / sum(ok)))
}

results <- rbind(experiment("rare_outcome", 200), experiment("stratified", 500),
                 experiment("cluster", 500), experiment("cluster_24", 500))
print(results)
write.csv(results, "maintainer/simulation-1.7.csv", row.names = FALSE)
