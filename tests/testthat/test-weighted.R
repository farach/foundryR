test_that("weighted validation recovers weighted cell totals and a design-based paired difference", {
  skip_if_not_installed("survey")
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  tasks <- demo$tasks
  tasks$sector <- rep(c("office", "field"), c(90, 30))
  d <- foundry_gold_design(tasks, 60, sector, seed = 14, allocation = c(office = 40, field = 20))
  h <- d$sample
  h$help <- startsWith(h$text, "Summarize")
  rel <- foundry_reliability(demo$a, h[60:1, ], design = d, weighted = TRUE, boot = 0)
  expect_equal(rel$summary$raw_accuracy, 46 / 60)
  expect_equal(rel$summary$accuracy, .78125)
  expect_equal(sum(rel$confusion$weighted_n), 120)
  expect_equal(sum(rel$per_class$weighted_support), 120)
  expect_equal(sum(rel$confusion$n), 60)
  pred <- function(x) {
    votes <- foundry_consensus(x)
    votes$help[match(h$id, votes$id)]
  }
  p <- pred(demo$a)
  w <- rep(c(2.25, 1.5), c(40, 20))
  metrics <- rel$per_class[rel$per_class$label == "TRUE", ]
  expect_equal(metrics$precision, weighted.mean(h$help[p], w[p]))
  expect_equal(metrics$npv, weighted.mean(!h$help[!p], w[!p]))
  expect_equal(metrics$sensitivity, weighted.mean(p[h$help], w[h$help]))
  expect_equal(metrics$specificity, weighted.mean(!p[!h$help], w[!h$help]))
  cmp <- foundry_compare(a = demo$a, b = demo$b, human = h, weighted = TRUE, design = d, boot = 0)
  diff <- (p == h$help) - (pred(demo$b) == h$help)
  variance <- function(x) {
    .75^2 * (1 / 40 - 1 / 90) * var(x[1:40]) + .25^2 * (1 / 20 - 1 / 30) * var(x[41:60])
  }
  expect_equal(cmp$pairs$accuracy_diff, weighted.mean(diff, w))
  expect_equal(cmp$pairs$std.error^2, variance(diff))
  expect_equal(rel$summary$accuracy_se^2, variance(p == h$help))
  expect_true(is.finite(cmp$pairs$lower))
  expect_true(all(is.finite(cmp$summary$usd_per_1000)))
  expect_error(foundry_reliability(demo$a, h, design = d, boot = 0), "weighted")
  other <- foundry_gold_design(tasks, 60, seed = 14)
  expect_error(foundry_reliability(demo$a, h, design = other, weighted = TRUE, boot = 0), "differs")
  st <- foundry_study(demo$book, demo$a, d, h, reliability = rel, runs = list(second = demo$b))
  expect_true(foundry_validate_study(st))
  expect_true("pairs.csv" %in% basename(foundry_export_study(st, withr::local_tempfile())))
  h$help[1] <- NA
  grouped <- foundry_reliability(demo$a, h, group_by = sector, data = tasks, weighted = TRUE, boot = 0)
  expect_true(is.na(grouped$summary$accuracy_low[1]))
  expect_equal(grouped$summary$missing_reviews, c(1, 0))
  expect_equal(grouped$summary$accuracy[2], .65)
  expect_true(is.finite(grouped$summary$accuracy_low[2]))
})
