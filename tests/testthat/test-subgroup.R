test_that("grouped validation aligns shuffled IDs and retains empty and unresolved groups", {
  a <- study_rows(rbind(c(TRUE, TRUE), c(FALSE, FALSE), c(TRUE, FALSE),
                        c(TRUE, TRUE), c(FALSE, FALSE), c(FALSE, FALSE)))
  frame <- data.frame(unit = 6:1, occupation = c("C", "B", "B", "A", "A", "A"))
  h <- data.frame(unit = 4:1, help = c(NA, TRUE, TRUE, TRUE))
  rel <- foundry_reliability(a, h, group_by = occupation, data = frame, boot = 50, seed = 10)
  s <- rel$summary
  expect_equal(s$group, c("A", "B", "C"))
  expect_equal(s$units, c(3, 2, 1))
  expect_equal(s$reviewed, c(3, 0, 0))
  expect_equal(s$missing_reviews, c(0, 1, 0))
  expect_equal(s$comparison_coverage, c(2 / 3, 0, 0))
  expect_equal(s$resolution, c(2 / 3, 1, 1))
  expect_equal(s$excluded, c(1, 0, 0))
  expect_equal(s$accuracy, c(.5, NA, NA))
  expect_true(is.finite(s$lower[1]))
  expect_match(s$diagnostic[3], "Alpha undefined")
  expect_equal(sum(rel$confusion$n), 2)
  expect_setequal(rel$per_class$group, s$group)
  expect_setequal(rel$confusion$group, s$group)
  expect_match(report(rel), "occupation C")
  expect_error(foundry_provenance(a, reliability = rel), "foundry_study")
  a$occupation <- frame$occupation[match(a$unit, frame$unit)]
  expect_equal(foundry_reliability(a, h, group_by = "occupation", boot = 50, seed = 10)$summary, s)
  if (requireNamespace("ggplot2", quietly = TRUE)) {
    for (type in c("agreement", "confusion", "alpha")) expect_true(inherits(plot(rel, type), "ggplot"))
  }
})


test_that("grouping cannot split units, omit IDs or bypass review checks", {
  a <- study_rows(matrix(rep(c(TRUE, FALSE), 6), ncol = 2))
  frame <- data.frame(unit = 1:6, type = letters[1:6])
  rel <- function(x, h = NULL) foundry_reliability(a, h, group_by = type, data = x, boot = 0)
  expect_error(rel(frame[-1, ]), "population")
  expect_error(rel(rbind(frame, frame[1, ])), "unique")
  frame$type[1] <- NA
  expect_error(rel(frame), "nonmissing")
  a$type <- rep(1:2, 6)
  expect_error(rel(NULL), "one distinct")
  h <- foundry_gold_design(frame, 4, seed = 1)$sample
  h$help <- TRUE
  expect_error(rel(NULL, h[-1, ]), "sample IDs")
})
