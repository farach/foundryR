test_that("domain contrasts use shared stratum covariance and survive study replay", {
  skip_if_not_installed("survey")
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  tasks <- demo$tasks
  tasks$sector <- rep(c("office", "field"), c(90, 30))
  tasks$region <- rep(c("east", "west"), 60)
  d <- foundry_gold_design(tasks, 60, sector, seed = 14, allocation = c(office = 40, field = 20))
  h <- d$sample
  h$help <- startsWith(h$text, "Summarize")
  z <- foundry_estimate(demo$a, h[60:1, ], method = "difference", data = tasks[120:1, ], group_by = region)
  votes <- foundry_consensus(demo$a)
  pred <- votes$help[match(tasks$id, votes$id)]
  e <- h$help - pred[match(h$id, tasks$id)]
  diff <- e * ifelse(h$region == "east", 1, -1) / 60
  val <- mean(pred[tasks$region == "east"]) - mean(pred[tasks$region == "west"]) +
    90 * mean(diff[1:40]) + 30 * mean(diff[41:60])
  variance <- 90^2 * (1 / 40 - 1 / 90) * var(diff[1:40]) + 30^2 * (1 / 20 - 1 / 30) * var(diff[41:60])
  gap <- foundry_contrast(z, "east", "west")
  expect_equal(gap$estimate, val)
  expect_equal(gap$std.error^2, variance)
  expect_equal(foundry_contrast(z, "west", "east")$estimate, -val)
  expect_error(foundry_contrast(z, "west", "west"), "distinct")
  changed <- z
  changed$estimate[1] <- 1
  expect_error(foundry_contrast(changed, "east", "west"), "intact")
  expect_error(foundry_estimate(demo$a, h, group_by = region, data = tasks), "difference")
  st <- foundry_study(demo$book, demo$a, d, h[60:1, ], estimate = z)
  expect_true(foundry_validate_study(st))
  files <- foundry_export_study(st, withr::local_tempfile())
  expect_true(all(c("groups.csv", "covariance.csv") %in% basename(files)))
  expect_false(any(grepl("east|west", unlist(lapply(files, readLines)))))
  if (requireNamespace("ggplot2", quietly = TRUE)) expect_true(inherits(plot(z), "ggplot"))
})


test_that("domains without observations and census domains stay explicit", {
  skip_if_not_installed("survey")
  a <- study_rows(rep(c(TRUE, FALSE), 6))
  frame <- data.frame(unit = 1:12, help = rep(c(TRUE, TRUE, FALSE), 4))
  h <- foundry_gold_design(frame, 6, seed = 15)$sample
  frame$group <- ifelse(frame$unit %in% h$unit, "A", "B")
  z <- foundry_estimate(a, h, method = "difference", group_by = group, data = frame)
  expect_true(is.na(z$estimate[z$group == "B"]))
  expect_true(is.na(foundry_contrast(z, "A", "B")$std.error))
  census <- foundry_gold_design(frame, 12, seed = 10)$sample
  z <- foundry_estimate(a, census, method = "difference", group_by = group, data = frame)
  expect_equal(foundry_contrast(z, "A", "B")$std.error, 0)
  expect_equal(z$estimate[z$group == "A"], mean(h$help))
})
