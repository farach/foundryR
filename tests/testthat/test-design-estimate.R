test_that("named allocations stay aligned through masked CSV and adjudication", {
  a <- study_rows(rep(c(TRUE, FALSE), 6))
  tasks <- data.frame(unit = 1:12, text = paste("text", 1:12), sector = rep(c("A", "B"), c(8, 4)))
  d <- foundry_gold_design(tasks, 6, sector, seed = 91, allocation = c(B = 3, A = 3))
  w <- foundry_review_weights(d)
  expect_equal(w$weight, rep(c(8, 4) / 3, each = 3))
  expect_equal(w$probability, 1 / w$weight)
  book <- attr(a, "codebook")
  path <- withr::local_tempfile()
  foundry_gold_export(d, path, book)
  x <- utils::read.csv(path)
  expect_false(any(c("sector", "weight", "stratum") %in% names(x)))
  x$help <- c(TRUE, FALSE, FALSE, FALSE, TRUE, TRUE)
  utils::write.csv(x[6:1, ], path, row.names = FALSE)
  h <- foundry_gold_import(path, d, book)
  final <- foundry_adjudicate(a = h, b = h)$human
  expect_equal(final$help, x$help)
  expect_error(foundry_estimate(a, final), "stratified")
  bad <- d
  attr(bad$record, "membership")[1] <- 2L
  attr(bad$sample, "gold_design") <- bad$record
  expect_error(foundry_review_weights(bad), "membership")
  for (z in list(c(A = 1, B = 5), c(A = 1, C = 5), c(A = 3.5, B = 2.5), c(3, 3))) {
    expect_error(foundry_gold_design(tasks, 6, sector, allocation = z), "allocation")
  }
  expect_error(foundry_gold_design(tasks["sector"], 6, sector, allocation = c(A = 3, B = 3)), "id")
  changed <- d
  changed$sample$sector[1] <- "B"
  expect_error(foundry_review_weights(changed), "membership")
  skip_if_not_installed("survey")
  fit <- foundry_estimate(a, final[6:1, ], method = "difference")
  e <- as.numeric(x$help) - as.numeric(a$help[x$unit])
  expected <- .5 + (2 * mean(e[1:3]) + mean(e[4:6])) / 3
  v <- (2 / 3)^2 * (1 - 3 / 8) * var(e[1:3]) / 3 + (1 / 3)^2 * (1 - 3 / 4) * var(e[4:6]) / 3
  expect_equal(fit$human_mean, 4 / 9)
  expect_equal(fit$estimate, expected)
  expect_equal(fit$std.error, sqrt(v))
  record <- foundry_provenance(a, estimate = fit)
  expect_match(methods_paragraph(record), "finite-population")
  expect_equal(record$gold$design, "custom stratified")
  expect_null(attr(record$gold$counts, "membership"))
  if (requireNamespace("jsonvalidate", quietly = TRUE) && utils::packageVersion("jsonvalidate") >= "1.5.0") {
    expect_true(foundry_validate_provenance(record))
  }
})


test_that("finite population checks handle censuses, sparse strata and unsupported inputs", {
  a <- study_rows(rep(c(1, 0), 4), schema_number())
  data <- data.frame(unit = 1:8, group = rep(c("X", "Y"), c(7, 1)), help = 1:8)
  draw <- function(x, y) {
    foundry_gold_design(data, x + y, group, seed = 15, allocation = c(X = x, Y = y))$sample
  }
  fit <- function(h) foundry_estimate(a, h, method = "difference")
  expect_error(fit(data[1:5, ]), "recorded")
  expect_error(fit(draw(3, 0)), "Every population")
  expect_error(fit(draw(1, 1)), "at least two")
  skip_if_not_installed("survey")
  x <- fit(draw(7, 1))
  expect_equal(x$estimate, 4.5)
  expect_equal(x$std.error, 0)
  if (requireNamespace("jsonvalidate", quietly = TRUE) && utils::packageVersion("jsonvalidate") >= "1.5.0") {
    expect_true(foundry_validate_provenance(foundry_provenance(a, estimate = x)))
  }
  expect_true(is.finite(fit(draw(4, 1))$std.error))
  h <- foundry_gold_design(data, 4, seed = 8)$sample
  expect_equal(fit(h)$human_mean, mean(h$help))
  h$help <- a$help[h$unit]
  expect_error(fit(h), "residual variance")
})
