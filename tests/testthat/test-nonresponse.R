test_that("response adjustment and bounds account for missing rows and labels", {
  jobs <- data.frame(id = 1:20, area = rep(c("A", "B"), c(12, 8)))
  d <- foundry_gold_design(jobs, 8, area, seed = 5, allocation = c(A = 4, B = 4))
  h <- d$sample
  h$y <- c(TRUE, NA, FALSE, TRUE, FALSE, TRUE, NA, FALSE)
  h <- h[c(8, 6, 7, 4:1), ]
  result <- foundry_nonresponse(d, h, adjust_by = character())
  s <- result$summary
  expect_equal(s$absent, 1)
  expect_equal(s$unresolved, 2)
  expect_equal(s$completed, 5)
  expect_equal(s$response_rate, 13 / 20)
  expect_equal(s$respondent_mean, 8 / 13)
  expect_equal(s$lower, 8 / 20)
  expect_equal(s$upper, 15 / 20)
  expect_equal(s$adjusted_mean, 12 / 20)
  expect_equal(sum(result$weights$adjusted, na.rm = TRUE), 20)
  expect_equal(result$weights$adjusted, c(4, NA, 4, 4, NA, 4, NA, 4))
  expect_true(is.na(foundry_nonresponse(d, h)$summary$adjusted_mean))
  expect_error(foundry_nonresponse(d, h, bounds = c(.1, 1)), "bounds")
  expect_error(foundry_nonresponse(d, h, adjust_by = "y"), "pre-review")
  expect_error(foundry_nonresponse(d, h[c(1, 1), ]), "unique")
  h$id[1] <- 99
  expect_error(foundry_nonresponse(d, h), "outside")
})


test_that("zero overlap blocks adjustments, including with absent categories", {
  z <- data.frame(id = 1:12, block = rep(letters[1:3], each = 4), site = rep(c("a.b", "a"), 6))
  d <- foundry_gold_design(z, 12, seed = 1)
  h <- d$sample[1:8, ]
  h$label <- rep(c("yes", "no"), 4)
  result <- foundry_nonresponse(d, h, positive = "yes", adjust_by = c("block", "site"))
  expect_equal(nrow(result$cells), 6)
  expect_false(result$summary$overlap)
  expect_true(all(is.na(result$weights$adjusted)))
  expect_match(result$summary$diagnostic, "empty")
  h$score <- 1:8
  expect_error(foundry_nonresponse(d, h), "outcome")
  s <- foundry_nonresponse(d, h, "score", bounds = c(-1, 10))$summary
  expect_equal(s$lower, 32 / 12)
  expect_equal(s$upper, 76 / 12)
  expect_true(is.na(foundry_nonresponse(d, h, "score")$summary$lower))
  empty <- foundry_nonresponse(d, h[0, ], "score", bounds = c(-1, 10))$summary
  expect_equal(empty$absent, 12)
  expect_equal(empty$upper, 10)
})


test_that("diagnostics include unsampled groups, sparse classes and extreme weights", {
  z <- data.frame(id = 1:100, sector = rep(c("A", "B"), c(96, 4)))
  d <- foundry_gold_design(z, 6, sector, seed = 1, allocation = c(A = 2, B = 4))
  h <- d$sample
  h$help <- c(TRUE, TRUE, NA, FALSE, TRUE, FALSE)
  z$group <- ifelse(z$id %in% h$id, "draw", "miss")
  x <- foundry_diagnose(d, h, group_by = group, data = z)
  x <- x[match(c(NA, "draw", "miss"), x$group), ]
  expect_equal(x$completed, c(5, 5, 0))
  expect_equal(x$events, c(3, 3, 0))
  expect_equal(x$nonevents, c(2, 2, 0))
  expect_equal(x$effective_n[1], 99^2 / (2 * 48^2 + 3))
  expect_equal(x$max_weight_ratio[1], 48)
  expect_match(x$diagnostic[1], "Uneven weights")
  expect_match(x$diagnostic[3], "No completed")
  expect_error(foundry_diagnose(d, h, group_by = group, data = z[-1, ]), "population IDs")
  z$employer <- rep(1:10, each = 10)
  d <- foundry_gold_design(z, 3, cluster = employer, seed = 4)
  h <- d$sample
  h$help <- FALSE
  x <- foundry_diagnose(d, h)
  expect_equal(x$independent, 3)
  expect_equal(x$effective_n, nrow(h))
  expect_match(x$diagnostic, "No outcome variation")
})
