cluster_example <- function() {
  s <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  z <- s$tasks
  z$sector <- rep(c("A", "B"), c(80, 40))
  z$employer <- paste0("private-firm", rep(1:30, rep(c(2, 6), 15)))
  z$office <- rep(0:1, 60)
  d <- foundry_gold_design(z, 15, sector, seed = 23, cluster = employer, allocation = c(A = 9, B = 6))
  h <- d$sample
  h$help <- startsWith(h$text, "Summarize")
  list(s = s, z = z, d = d, h = h)
}


test_that("one stage draws preserve every row and probability through blinded exchange", {
  e <- cluster_example()
  d <- e$d
  w <- foundry_review_weights(d)
  expect_equal(d$record$clusters, c(20, 10))
  expect_equal(d$record$drawn, c(9, 6))
  expect_equal(w$weight, ifelse(e$h$sector == "A", 20 / 9, 10 / 6))
  expect_setequal(e$h$id, e$z$id[e$z$employer %in% e$h$employer])
  path <- withr::local_tempfile()
  foundry_gold_export(d, path, e$s$book)
  expect_false(any(grepl("private-firm", readLines(path))))
  h <- foundry_gold_import(path, d, e$s$book, allow_missing = TRUE)
  expect_identical(attr(h, "gold_design"), d$record)
  edited <- d
  edited$sample$employer[1] <- "other"
  expect_error(foundry_review_weights(edited), "cluster")
  z <- e$z
  z$sector[1] <- "B"
  expect_error(foundry_gold_design(z, 2, sector, cluster = employer), "one stratum")
  expect_error(foundry_gold_design(z, 31, cluster = employer), "more clusters")
  expect_error(foundry_regress(e$s$a, e$h, z, help ~ office), "simple random")
  expect_error(foundry_estimate(e$s$a, e$h), "stratified")
})


test_that("unequal cluster totals reproduce means, regression covariance and contrasts", {
  skip_if_not_installed("survey")
  e <- cluster_example()
  z <- e$z
  h <- e$h
  a <- e$s$a
  i <- match(h$id, z$id)
  votes <- foundry_consensus(a)
  f <- as.numeric(votes$help[match(z$id, votes$id)])
  x <- stats::model.matrix(~ office, z)
  r <- h$help - f[i]
  scores <- cbind(r / nrow(z), r * x[i, ] %*% solve(crossprod(x)))
  total <- rowsum(scores, h$employer, reorder = FALSE)
  expect_equal(nrow(total), 15L)
  manual <- colSums(total * rep(c(20 / 9, 10 / 6), c(9, 6)))
  v <- 20^2 * (1 - 9 / 20) * stats::cov(total[1:9, ]) / 9 +
    10^2 * (1 - 6 / 10) * stats::cov(total[10:15, ]) / 6
  avg <- foundry_estimate(a, h, method = "difference")
  expect_equal(avg$estimate, mean(f) + unname(manual[1]))
  expect_equal(avg$std.error^2, v[1, 1])
  fit <- foundry_regress(a, h[rev(seq_len(nrow(h))), ], z[120:1, ], help ~ office, method = "difference", design = e$d)
  expect_equal(stats::coef(fit), stats::lm.fit(x, f)$coefficients + manual[-1])
  expect_equal(fit$covariance, v[-1, -1])
  expect_equal(fit$coefficients$conf.high, fit$coefficients$estimate +
                 stats::qt(.975, 13) * fit$coefficients$std.error)
  expect_equal(unname(stats::confint(fit)[, 2]), fit$coefficients$conf.high)
  group <- foundry_estimate(a, h, method = "difference", data = z, group_by = office)
  gap <- foundry_contrast(group, "1", "0")
  expect_equal(gap$estimate, fit$coefficients$estimate[2])
  expect_equal(gap$std.error, fit$coefficients$std.error[2])
  expect_equal(gap$conf.low, fit$coefficients$conf.low[2])
  comp <- foundry_compare(one = a, two = e$s$b, human = h, weighted = TRUE, boot = 0)
  expect_true(is.finite(comp$pairs$std.error))
  study <- foundry_study(e$s$book, a, e$d, h, estimate = fit, runs = list(other = e$s$b), weighted = TRUE)
  expect_true(foundry_validate_study(study))
  files <- foundry_export_study(study, withr::local_tempfile())
  expect_false(any(grepl("private-firm|office", unlist(lapply(files, readLines)))))
  expect_equal(utils::read.csv(files[basename(files) == "design.csv"])$probability, c(9 / 20, 6 / 10))
  skip_if_not_installed("jsonvalidate", "1.5.0")
  for (obj in list(avg, fit)) {
    p <- foundry_provenance(a, estimate = obj)
    expect_true(foundry_validate_provenance(p))
    paths <- write_provenance(p, withr::local_tempfile())
    expect_true(foundry_validate_provenance(paths[1]))
    p$gold$counts$drawn[1] <- 1
    expect_error(foundry_validate_provenance(p), "finite-population")
  }
})


test_that("stratified slopes agree with hand calculations and censuses collapse to OLS", {
  skip_if_not_installed("survey")
  e <- cluster_example()
  z <- e$z
  a <- e$s$a
  d <- foundry_gold_design(z, 60, sector, seed = 6, allocation = c(A = 30, B = 30))
  h <- d$sample
  h$help <- startsWith(h$text, "Summarize")
  fit <- foundry_regress(a, h, z, help ~ office, method = "difference")
  votes <- foundry_consensus(a)
  f <- as.numeric(votes$help[match(z$id, votes$id)])
  x <- stats::model.matrix(~ office, z)
  i <- match(h$id, z$id)
  delta <- (h$help - f[i]) * rep(c(80 / 30, 40 / 30), each = 30)
  expected <- solve(crossprod(x), crossprod(x, f) + crossprod(x[i, ], delta))
  expect_equal(as.numeric(stats::coef(fit)), as.numeric(expected))
  expect_error(foundry_regress(a, h, z, help ~ office, "difference", design = e$d), "differs")
  d <- foundry_gold_design(z, 30, cluster = employer, seed = 18)
  h <- d$sample
  h$help <- startsWith(h$text, "Summarize")
  fit <- foundry_regress(a, h, z, help ~ office, "difference")
  expect_equal(stats::coef(fit), stats::lm.fit(x, h$help)$coefficients)
  expect_equal(fit$coefficients$std.error, c(0, 0))
  one <- foundry_gold_design(z, 1, cluster = employer, seed = 5)$sample
  one$help <- TRUE
  expect_error(foundry_estimate(a, one, method = "difference"), "two sampled clusters")
  skip_if_not_installed("jsonvalidate", "1.5.0")
  expect_true(foundry_validate_provenance(foundry_provenance(a, estimate = fit)))
})
