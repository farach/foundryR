test_that("integer plans respect precision, price, minima and assignment fingerprints", {
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  frame <- demo$tasks
  frame$sector <- rep(c("office", "field"), c(90, 30))
  costs <- c(field = 4, office = 1)
  plan <- function(rule, ...) {
    foundry_plan(demo$a, demo$human, frame, strata = sector, allocation = rule,
                 review_cost = costs, annotation_cost = .01, min_reviews = 4, ...)
  }
  for (rule in c("proportional", "equal", "neyman", "optimal", "cost")) {
    p <- plan(rule, margin = .08, effect = .03)
    n <- p$reviews
    v <- sum((c(.75, .25) * p$residual_sd)^2 * (1 / n - 1 / c(90, 30)))
    expect_equal(p$half_width[1], qnorm(.975) * sqrt(v))
    expect_true(all(p$half_width <= .08 & n >= 4 & n <= p$population))
    expect_equal(p$total_usd[1], 1.2 + sum(n * c(1, 4)))
    expect_equal(attr(p, "sensitivity")$half_width, p$half_width[1] * c(.8, 1, 1.2))
    budget <- plan(rule, budget_usd = 85)
    expect_true(all(budget$total_usd <= 85))
  }
  p <- plan("cost", budget_usd = 85)
  draw <- foundry_gold_design(frame, plan = p, seed = 14)
  expect_equal(draw$record$selected, p$reviews)
  reverse <- foundry_gold_design(frame[120:1, ], plan = p, seed = 14)
  expect_equal(reverse$record$selected, rev(p$reviews))
  expect_error(foundry_gold_design(frame[-1, ], plan = p), "IDs")
  bad <- frame
  bad$sector[1] <- "field"
  expect_error(foundry_gold_design(bad, plan = p), "membership")
  bad <- p
  bad$reviews[1] <- 1
  expect_error(foundry_gold_design(frame, plan = bad), "allocation")
  expect_error(plan("cost", budget_usd = 4), "minimum")
  expect_error(plan("cost", budget_usd = 85, margin = .08), "exactly")
  expect_error(plan("cost", margin = .08, residual_sd = c(bad = .3)), "name")
  expect_equal(plan("equal", budget_usd = 1000)$reviews, c(90, 30))
  expect_equal(plan("optimal", margin = .08)$reviews, plan("neyman", margin = .08)$reviews)
  h <- draw$sample
  h$help <- startsWith(h$text, "Summarize")
  x <- foundry_study(demo$book, demo$a, draw, h, plan = p, pilot = list(annotations = demo$a, human = demo$human))
  expect_true(foundry_validate_study(x))
  files <- foundry_export_study(x, withr::local_tempfile())
  expect_true("sensitivity.csv" %in% basename(files))
  expect_false(any(grepl("office|field", unlist(lapply(files, readLines)))))
})


test_that("separate frames and explicit SD scenarios handle sparse pilots and censuses", {
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  pilot <- transform(demo$tasks, sector = "A")
  future <- data.frame(id = 1001:1201, sector = c(rep("A", 200), "B"))
  plan <- function(...) foundry_plan(demo$a, demo$human, future, .03, strata = sector, pilot_data = pilot, ...)
  expect_error(plan(), "variation")
  p <- plan(residual_sd = c(A = .3, B = .2), min_reviews = 10)
  expect_equal(p$reviews[2], 1)
  expect_equal(p$pilot_reviews[2], 0)
  expect_true(all(p$assumed_sd))
  expect_true(all(is.na(p$total_usd)))
  expect_equal(p$probability[2], 1)
})
