test_that("planning projections reach the requested precision at minimal sample size", {
  a <- study_rows(rep(c(TRUE, FALSE), 10))
  h <- data.frame(unit = 1:16, help = rep(c(TRUE, TRUE, TRUE, FALSE), 4))
  p <- foundry_plan(a, h, 2000, .03, accuracy = c(.7, .95), effect = .04,
                    review_cost = 3, annotation_cost = .1)
  expected <- c(var(h$help), var(h$help - a$help[1:16]), c(.3, .05) * 2000 / 1999)
  expect_equal(p$sd^2, expected)
  half <- function(n) qnorm(.975) * sqrt(expected * (1 / n - 1 / 2000))
  expect_equal(p$half_width, half(p$reviews))
  expect_true(all(p$half_width <= .03 & half(p$reviews - 1) > .03))
  expect_equal(p$total_usd, p$reviews * 3 + c(0, 200, 200, 200))
  expect_equal(p$power, 1 - pnorm(qnorm(.975), .04 * qnorm(.975) / p$half_width) +
                 pnorm(-qnorm(.975), .04 * qnorm(.975) / p$half_width))
  expect_true(all(grepl("Small pilot", p$diagnostic)))
  p <- foundry_plan(a, h, 10, .0001, effect = .04)
  expect_equal(p$reviews, c(10, 10))
  expect_equal(p$power, c(1, 1))
  expect_true(all(is.na(p$total_usd)))
  h$help <- a$help[1:16]
  p <- foundry_plan(a, h, 1000, .05)
  expect_true(is.na(p$reviews[2]))
  expect_match(p$diagnostic[2], "No usable")
})


test_that("planning rejects unsuitable samples and scenarios", {
  a <- study_rows(rep(1:4, 3), schema_number())
  h <- data.frame(unit = 1:12, help = 1:12, group = rep(c("A", "B"), 6))
  plan <- function(...) foundry_plan(a, h, 1000, .03, ...)
  expect_error(plan(accuracy = .9), "binary")
  expect_error(plan(review_cost = -1), "review_cost")
  expect_error(plan(conf = 1), "conf")
  expect_error(foundry_plan(a, h, 1000, 0), "margin")
  expect_equal(plan()$pilot_reviews, c(12, 12))
  d <- foundry_gold_design(h, 8, group, seed = 8)
  expect_error(foundry_plan(a, d$sample, 1000, .03), "simple random")
})
