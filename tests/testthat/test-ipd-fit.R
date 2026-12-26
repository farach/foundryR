test_that("PPI and PPI++ match independent mean and sample covariance calculations", {
  skip_on_cran()
  skip_if_not_installed("ipd", "0.4.1")
  study <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
  ann <- study$ann
  human <- study$human
  dat <- foundry_to_ipd(ann, human)
  keep <- !is.na(dat$Y)
  n <- sum(keep)
  m <- sum(!keep)
  y <- dat$Y[keep]
  l <- dat$f[keep]
  u <- dat$f[!keep]
  expect_equal(c(n, m), c(250, 2150))
  expect_equal(sum(!dat$.stable), 204)
  # The ipd OLS implementation clips the estimated weight to [0, 1].
  # Use explicit centered sums, independently of the fitted weight.
  cov_l <- sum((y - mean(y)) * (l - mean(l))) / n
  weight <- cov_l / ((1 + n / m) * stats::var(c(l, u)))
  expect_true(weight > 0 && weight < 1)
  for (method in c("ppi_plusplus", "ppi")) {
    fit <- foundry_estimate(ann, human, method = method, conf = 0.9)
    w <- if (method == "ppi") 1 else weight
    est <- mean(y) + w * (mean(u) - mean(l))
    se <- sqrt(stats::var(y - w * l) / n + w^2 * stats::var(u) / m)
    expect_equal(fit$estimate, est, tolerance = 1e-10)
    expect_equal(fit$std.error, se, tolerance = 1e-10)
    expect_equal(fit$conf.low, est - stats::qnorm(.95) * se)
    expect_equal(fit$conf.high, est + stats::qnorm(.95) * se)
    expect_equal(fit$lambda, w)
    expect_equal(fit$model_mean, mean(dat$f))
    expect_equal(fit$human_mean, mean(y))
    expect_equal(fit$n_unstable, 204)
    expect_equal(fit$n_labeled + fit$n_unlabeled, nrow(dat))
  }
  expect_equal(ipd::ppi_plusplus_mean_est(matrix(y), matrix(l), matrix(u)),
               mean(y) + weight * (mean(u) - mean(l)))
})


test_that("real fits handle uninformative predictions, tied votes, and numeric values", {
  skip_on_cran()
  skip_if_not_installed("ipd", "0.4.1")
  human <- data.frame(unit = 1:4, help = c(TRUE, FALSE, TRUE, FALSE))
  ann <- study_rows(rep(TRUE, 10))
  fit <- foundry_estimate(ann, human)
  expect_equal(fit$lambda, 0)
  expect_equal(fit$estimate, .5)
  expect_equal(fit$std.error, stats::sd(human$help) / 2)
  tied <- study_rows(rbind(c(TRUE, FALSE), c(FALSE, FALSE), c(TRUE, TRUE),
                           c(FALSE, FALSE), c(TRUE, TRUE), c(TRUE, FALSE)))
  fit <- foundry_estimate(tied, human, collapse = "mean")
  expect_equal(fit$n_unstable, 2)
  expect_equal(fit$n_unlabeled, 2)
  values <- study_rows(matrix(1:16, nrow = 8, byrow = TRUE), schema_number())
  human$help <- c(-1, 4, 3, 8)
  fit <- foundry_estimate(values, human, collapse = "mean", method = "ppi")
  expect_equal(fit$estimate, mean(human$help) + 8)
  design <- foundry_gold_design(data.frame(unit = 1:8, group = rep(1:2, 4)), 4, group, 42)
  gold <- design$sample
  gold$help <- 1:4
  expect_error(foundry_estimate(values, gold, collapse = "mean"), "stratified")
  external <- data.frame(unit = gold$unit, help = gold$help)
  unweighted <- foundry_estimate(values, external, collapse = "mean")
  expect_error(foundry_provenance(values, estimate = unweighted, gold = design), "stratified")
  expect_error(foundry_estimate(values, gold[-1, ], collapse = "mean"), "recorded design")
})


test_that("estimate provenance links the run, reviews and aggregate results", {
  skip_on_cran()
  skip_if_not_installed("ipd", "0.4.1")
  study <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
  ann <- study$ann
  human <- study$human
  fit <- foundry_estimate(ann, human)
  rel <- foundry_reliability(ann, human, boot = 0)
  prov <- foundry_provenance(ann, rel, estimate = fit)
  substitute <- foundry_gold_design(study$features, 250, seed = 43)
  expect_error(foundry_provenance(ann, estimate = fit, gold = substitute), "sample")
  expect_identical(prov$estimate$method, "ppi_plusplus")
  expect_equal(prov$estimate$estimate, fit$estimate)
  expect_identical(prov$estimate$package_versions$ipd, as.character(packageVersion("ipd")))
  expect_equal(prov$gold$n, 250)
  expect_match(methods_paragraph(prov), "PPI++", fixed = TRUE)
  files <- write_provenance(prov, tempfile())
  json <- jsonlite::read_json(files[1])
  expect_equal(json$estimate$conf.low, fit$conf.low)
  expect_false(any(grepl("foundry_ipd|data_l|data_u|text_hash|Simulated task", readLines(files[1]))))
  changed <- ann
  changed$ai_applicable[1] <- !changed$ai_applicable[1]
  expect_error(foundry_provenance(changed, estimate = fit), "same annotation")
  human$ai_applicable[1] <- !human$ai_applicable[1]
  other <- foundry_reliability(ann, human, boot = 0)
  expect_error(foundry_provenance(ann, other, estimate = fit), "different human")
})


test_that("adapter produces the documented stacked data for real ipd regression", {
  skip_on_cran()
  skip_if_not_installed("ipd", "0.4.1")
  study <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
  dat <- foundry_to_ipd(study$ann, study$human)
  dat$office <- study$features$office[match(dat$task_id, study$features$task_id)]
  fit <- ipd::ipd(Y - f ~ office, method = "ppi_plusplus", model = "ols",
                  data = dat, label = "set_label")
  expect_true(all(is.finite(fit@coefficients)))
  expect_equal(nrow(fit@data_l), 250)
  expect_equal(nrow(fit@data_u), 2150)
  prov <- foundry_provenance(study$ann, estimate = fit)
  if (requireNamespace("jsonvalidate", quietly = TRUE) && utils::packageVersion("jsonvalidate") >= "1.5.0") {
    expect_true(foundry_validate_provenance(prov))
    bad <- prov
    bad$estimate$coefficients$conf.high <- -10
    expect_error(foundry_validate_provenance(bad), "coefficient")
  }
  changed <- fit
  changed@data_u$f[1] <- 10
  expect_error(foundry_provenance(study$ann, estimate = changed), "verify ipd")
  attr(changed@data_l, "foundry_ipd") <- NULL
  expect_error(foundry_provenance(study$ann, estimate = changed), "verify ipd")
  expect_equal(prov$estimate$outcome, "ai_applicable")
  expect_equal(prov$estimate$collapse, "majority")
  expect_equal(prov$estimate$formula, "Y - f ~ office")
  expect_equal(prov$estimate$coefficients$term, c("(Intercept)", "office"))
  expect_false(any(c("data_l", "data_u", "fit") %in% names(prov$estimate)))
})


test_that("manual metadata drops ancillary records and formula environments", {
  ann <- study_rows(c(FALSE, TRUE))
  spec <- list(method = "ppi", formula = Y - f ~ x, data = "private",
               package_versions = c(ipd = "0.4.1"))
  prov <- foundry_provenance(ann, estimate = spec)
  expect_equal(prov$estimate$formula, "Y - f ~ x")
  expect_null(prov$estimate$data)
  expect_match(methods_paragraph(prov), "Y - f ~ x")
  expect_error(foundry_provenance(ann, estimate = list(method = "ppi")), "formula")
  expect_error(foundry_provenance(model = "demo", estimate = spec), "annotation")
})
