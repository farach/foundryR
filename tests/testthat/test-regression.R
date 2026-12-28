test_that("corrected coefficients, factor transformations and replay agree with OLS calculations", {
  skip_if_not_installed("ipd", "0.4.1")
  s <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
  z <- s$features
  z$kind <- factor(ifelse(z$office == 1, "private-office", "private-field"))
  z$hours <- seq_len(nrow(z))
  d <- foundry_gold_design(z, 250, seed = 42, id = task_id)
  fit <- foundry_regress(s$ann, s$human, z[rev(seq_len(nrow(z))), ], ai_applicable ~ kind * log(hours), conf = .9)
  dat <- foundry_to_ipd(s$ann, s$human)
  i <- !is.na(dat$Y)
  x <- stats::model.matrix(~ kind * log(hours), data = z)
  w <- fit$lambda
  expected <- stats::lm.fit(x[!i, ], w * dat$f[!i])$coefficients +
    stats::lm.fit(x[i, ], dat$Y[i] - w * dat$f[i])$coefficients
  expect_equal(stats::coef(fit), expected)
  expect_equal(unname(stats::confint(fit)[, 1]), fit$coefficients$conf.low)
  expect_equal(generics::tidy(fit), summary(fit))
  expect_equal(fit$coefficients$human_only, unname(stats::lm.fit(x[i, ], dat$Y[i])$coefficients))
  expect_equal(fit$coefficients$model_only, unname(stats::lm.fit(x, dat$f)$coefficients))
  expect_output(print(fit), "250 reviews")
  if (requireNamespace("ggplot2", quietly = TRUE)) expect_true(inherits(plot(fit), "ggplot"))
  prov <- foundry_provenance(s$ann, estimate = fit)
  expect_equal(prov$provenance_version, "1.3")
  if (requireNamespace("jsonvalidate", quietly = TRUE) && utils::packageVersion("jsonvalidate") >= "1.5.0") {
    expect_true(foundry_validate_provenance(prov))
  }
  st <- foundry_study(attr(s$ann, "codebook"), s$ann, d, s$human, estimate = fit)
  expect_true(foundry_validate_study(st))
  files <- foundry_export_study(st, withr::local_tempfile())
  expect_true("coefficients.csv" %in% basename(files))
  expect_false(any(grepl("private-office|kind|hours", unlist(lapply(files, readLines)))))
  fit$data$hours[1] <- 100
  expect_error(foundry_provenance(s$ann, estimate = fit), "changed")
})


test_that("regression checks whole population input, review design and rank", {
  skip_if_not_installed("ipd", "0.4.1")
  s <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
  z <- s$features
  fit <- function(x) foundry_regress(s$ann, s$human, x, ai_applicable ~ office, method = "ppi")
  expect_equal(fit(z)$lambda, 1)
  low <- s$human
  low$ai_applicable <- FALSE
  expect_error(foundry_regress(s$ann, low, z, ai_applicable ~ office), "no variation")
  low$ai_applicable[1:7] <- TRUE
  sparse <- foundry_regress(s$ann, low, z, ai_applicable ~ office, method = "ppi")
  expect_match(sparse$diagnostic, "Fewer than ten")
  expect_error(fit(z[-1, ]), "IDs")
  expect_error(fit(rbind(z, z[1, ])), "unique")
  expect_error(fit(transform(z, office = NA)), "Missing")
  expect_error(fit(transform(z, office = 1)), "rank")
  expect_error(foundry_regress(s$ann, s$human, z, ai_applicable ~ unknown), "predictors")
  expect_error(foundry_regress(s$ann, s$human, z, ai_applicable ~ office - 1), "intercept")
  h <- foundry_gold_design(z, 120, office, seed = 1)$sample
  h$ai_applicable <- TRUE
  expect_error(foundry_regress(s$ann, h, z, ai_applicable ~ office), "simple random")
})
