test_that("nominal alpha matches Krippendorff's missing data example", {
  # Krippendorff, Computing Krippendorff's Alpha-Reliability (2011), p.4 C.
  # 40 pairable ratings. Coincidence disagreement 8, expected 1216/39.
  x <- rbind(
    c(1, 2, 3, 3, 2, 1, 4, 1, 2, NA, NA, NA),
    c(1, 2, 3, 3, 2, 2, 4, 1, 2, 5, NA, 3),
    c(NA, 3, 3, 3, 2, 3, 4, 2, 2, 5, 1, NA),
    c(1, 2, 3, 3, 2, 4, 4, 1, 2, 5, 1, NA)
  )
  ann <- study_rows(t(x), schema_integer())
  rel <- foundry_reliability(ann, boot = 50, seed = 13)
  expect_equal(rel$summary$alpha, 1 - 39 * 8 / 1216, tolerance = 1e-6)
  expect_equal(rel$summary$paired, 11)
  expect_equal(rel$summary, foundry_reliability(ann, boot = 50, seed = 13)$summary)
  expect_true(rel$summary$lower < rel$summary$upper)
  expect_equal(rel$summary$valid_draws, 50)
  expect_match(report(rel), "Unanimity")
})


test_that("ordinal distances follow the supplied enum and omit singleton ratings", {
  x <- matrix(c("low", "mid", "high", "high", "low", NA), byrow = TRUE, ncol = 2)
  ann <- study_rows(x, schema_enum(c("low", "mid", "high")))
  # Pooled frequencies (1,1,2) give midpoints (.5,1.5,3).
  # Observed ordered disagreement 2. Expected (2 + 25 + 9)/3.
  rel <- foundry_reliability(ann, level = "ordinal", boot = 0)
  expect_equal(rel$summary$alpha, 1 - 2 / 12)
  expect_equal(rel$summary$paired, 2)
  expect_equal(rel$summary$unstable, 2)
  expect_error(foundry_reliability(study_rows(x, schema_string()), level = "ordinal"), "enum")
})


test_that("kappa reproduces Cohen 1960 and reports actual comparison counts", {
  # Cohen (1960), Table 1. Reconstruct the reported margins and diagonal:
  # agreement 140/200, chance agreement .60*.50 + .30*.30 + .10*.20 = .41.
  tab <- matrix(c(88, 16, 16, 8, 40, 12, 4, 4, 12), nrow = 3, byrow = TRUE)
  pred <- rep(1:3, rowSums(tab))
  truth <- rep(rep(1:3, 3), as.vector(t(tab)))
  ann <- study_rows(cbind(pred, pred), schema_integer())
  human <- data.frame(unit = rev(seq_along(truth)), help = rev(truth))
  rel <- foundry_reliability(ann, human, boot = 0)
  expect_equal(rel$summary$alpha, 1)
  expect_equal(rel$summary$kappa, .29 / .59, tolerance = 1e-6)
  expect_equal(rel$summary$accuracy, .7)
  expect_equal(rel$per_class$precision[1], 88 / 120)
  expect_equal(rel$per_class$recall[1], 88 / 100)
  expect_equal(sum(rel$confusion$n), 200)
})


test_that("ties, failures and degenerate inputs do not invent agreement", {
  x <- matrix(c(TRUE, FALSE, FALSE, TRUE), nrow = 2)
  ann <- study_rows(x)
  expect_equal(foundry_reliability(ann, boot = 0)$summary$alpha, -.5)
  expect_true(all(is.na(foundry_consensus(ann)$help)))
  a <- study_rows(matrix(TRUE, 2, 2))
  expect_warning(one <- foundry_reliability(a, boot = 0), "undefined")
  expect_true(is.na(one$summary$alpha))
  expect_warning(none <- foundry_reliability(study_rows(matrix(NA, 2, 2)), boot = 0),
                 "undefined")
  expect_equal(none$summary$unstable, 2)
  expect_error(foundry_reliability(foundry_consensus(ann)), "replicate")
  expect_error(foundry_consensus(ann[c(1, 1), ]), "duplicate")
})


test_that("unstable modes survive, including partial reviews", {
  x <- rbind(c(TRUE, FALSE, TRUE), c(FALSE, FALSE, FALSE), c(TRUE, NA, TRUE))
  ann <- study_rows(x)
  out <- foundry_consensus(ann)
  expect_s3_class(out, "foundry_annotation")
  expect_equal(out$help, c(TRUE, FALSE, TRUE))
  expect_equal(out$.agreement, c(2/3, 1, 2/3))
  expect_equal(out$.stable, c(FALSE, TRUE, FALSE))
  expect_equal(foundry_consensus(ann, threshold = .6)$.stable, c(TRUE, TRUE, FALSE))
  expect_equal(foundry_consensus(ann, "unanimous")$help, c(NA, FALSE, NA))
  human <- data.frame(unit = c(2L, 1L), help = c(FALSE, TRUE))
  joined <- foundry_gold_join(out, human)
  expect_equal(joined$help_human, c(TRUE, FALSE, NA))
  rel <- foundry_reliability(ann, human, by = "help", boot = 0)
  expect_equal(rel$summary$compared, 2)
  expect_equal(rel$per_class$specificity, c(1, 1))
  expect_error(foundry_gold_join(out, data.frame(unit = 1L, help = "bad")), "bad")
  expect_error(foundry_gold_join(ann, human[c(1, 1), ]), "unique")
  expect_error(foundry_gold_join(ann, data.frame(unit = 4, help = TRUE)), "outside")
})


test_that("proportional allocation handles singletons and records its seed", {
  data <- data.frame(id = 1:10, group = rep(letters[1:3], c(5, 4, 1)))
  set.seed(22)
  before <- .Random.seed
  d <- foundry_gold_design(data, 6, group, seed = 29)
  expect_identical(.Random.seed, before)
  expect_equal(d$record$selected, c(3, 2, 1))
  expect_true(10 %in% d$sample$id)
  expect_true(all(d$sample$.gold))
  s <- foundry_gold_design(data, 4)
  expect_identical(s$sample$id, foundry_gold_design(data, 4, seed = s$record$seed)$sample$id)
  expect_error(foundry_gold_design(data, 11), "rows")
  expect_error(foundry_gold_design(data, 3, bad), "stratum")
})
