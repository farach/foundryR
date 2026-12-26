test_that("one row per unit keeps split votes and joins shuffled human IDs", {
  ann <- study_rows(rbind(c(TRUE, FALSE, TRUE), c(FALSE, FALSE, FALSE),
                          c(TRUE, NA, TRUE), c(FALSE, FALSE, TRUE)))
  human <- data.frame(unit = c(3, 1), help = c(FALSE, TRUE))
  dat <- foundry_to_ipd(ann, human)
  expect_equal(dat$unit, 1:4)
  expect_identical(dat$Y, c(1, NA, 0, NA))
  expect_identical(dat$f, c(1, 0, 1, 0))
  expect_equal(dat$set_label, rep(c("labeled", "unlabeled"), 2))
  expect_equal(dat$.stable, c(FALSE, TRUE, FALSE, FALSE))
  expect_equal(dat$.agreement, c(2 / 3, 1, 2 / 3, 2 / 3))
  expect_equal(foundry_to_ipd(ann, human, collapse = "mean")$f, c(2 / 3, 0, 1, 1 / 3))
  expect_equal(foundry_to_ipd(ann, human, collapse = "unanimous")$f, c(NA, 0, NA, NA))
  shuffled <- foundry_to_ipd(ann[12:1, ], human[2:1, ])
  expect_equal(shuffled$Y[match(dat$unit, shuffled$unit)], dat$Y)
  expect_equal(shuffled$f[match(dat$unit, shuffled$unit)], dat$f)
  expect_error(foundry_to_ipd(ann[-1, ], human), "full annotation")
  expect_error(foundry_to_ipd(foundry_consensus(ann), human), "replicate")
  expect_error(foundry_to_ipd(ann, human[c(1, 1), ]), "unique")
  expect_error(foundry_to_ipd(ann, transform(human, unit = c(3, 8))), "outside")
  expect_error(foundry_to_ipd(ann, transform(human, help = NA)), "complete human")
  expect_error(foundry_to_ipd(ann, human, "other"), "Unknown")
  expect_error(foundry_to_ipd(ann, human, positive = "TRUE"), "enum")
  expect_error(foundry_to_ipd(ann, data.frame(unit = 1:4, help = TRUE)), "subset")
})


test_that("positive categories are explicit and continuous ratings keep their scale", {
  x <- rbind(c("b", "b", "a"), c("c", "c", "b"), c("a", "b", "c"))
  ann <- study_rows(x, schema_enum(c("c", "b", "a")))
  human <- data.frame(unit = 1:2, help = factor(c("b", "a")))
  expect_error(foundry_to_ipd(ann, human), "positive")
  expect_error(foundry_to_ipd(ann, human, positive = "d"), "positive")
  dat <- foundry_to_ipd(ann, human, positive = "b")
  expect_equal(dat$Y, c(1, 0, NA))
  expect_equal(dat$f, c(1, 0, NA))
  expect_equal(foundry_to_ipd(ann, human, collapse = "mean", positive = "b")$f,
               c(2 / 3, 1 / 3, 1 / 3))
  expect_error(foundry_to_ipd(study_rows(x, schema_string()), human), "free text")
  num <- study_rows(rbind(c(1.2, 1.4), c(2, 4), c(-3, NA)), schema_number())
  continuous <- foundry_to_ipd(num, data.frame(unit = 2, help = 3.3), collapse = "mean")
  expect_equal(continuous$f, c(1.3, 3, -3))
  expect_equal(continuous$Y, c(NA, 3.3, NA))
})


test_that("unresolved predictions and inadequate reviews never shrink the target population", {
  ann <- study_rows(rbind(c(TRUE, FALSE), c(TRUE, TRUE), c(FALSE, FALSE), c(NA, NA)))
  human <- data.frame(unit = 1:2, help = c(FALSE, TRUE))
  expect_equal(foundry_to_ipd(ann, human)$f, c(NA, 1, 0, NA))
  expect_error(foundry_estimate(ann, human), "2 units")
  expect_error(foundry_estimate(ann, human, collapse = "mean"), "1 unit")
  expect_error(foundry_estimate(ann, human[1, ]), "at least two")
  expect_error(foundry_estimate(ann, human, conf = 1), "strictly")
  ann <- study_rows(c(TRUE, FALSE, TRUE, TRUE))
  expect_error(foundry_estimate(ann, transform(human, help = TRUE)), "no variation")
})


test_that("the adapter supports multiple fields and checks ID conflicts", {
  book <- foundry_codebook("test", "1.0.0", "Label.",
                           foundry_schema(flag = schema_boolean(), score = schema_number()))
  testthat::local_mocked_bindings(foundry_extract = function(...) {
    tibble::tibble(.data = lapply(1:6, function(i) list(flag = TRUE, score = i)),
                   raw_response = rep(list(list()), 6), .error = FALSE, .error_msg = NA_character_)
  })
  data <- data.frame(key = 1:3, text = letters[1:3])
  ann <- foundry_annotate(data, text, book, "demo", key, 2, cache = FALSE, verbose = FALSE,
                          endpoint = "https://example.org")
  human <- data.frame(key = 2, flag = FALSE, score = 5)
  expect_error(foundry_to_ipd(ann, human), "Choose")
  expect_true(all(foundry_to_ipd(ann, human, "flag")$.stable))
  expect_equal(foundry_to_ipd(ann, human, "score", "mean")$f, c(1.5, 3.5, 5.5))
  data$Y <- data$key
  reserved <- foundry_annotate(data, text, book, "demo", Y, 2, cache = FALSE, verbose = FALSE,
                               endpoint = "https://example.org")
  expect_error(foundry_to_ipd(reserved, human, "flag"), "conflicts")
})


test_that("the adapter needs no ipd installation and the estimator explains its dependency", {
  ann <- study_rows(c(TRUE, FALSE, TRUE, FALSE))
  human <- data.frame(unit = 3:4, help = c(TRUE, FALSE))
  testthat::local_mocked_bindings(ipd_available = function() FALSE)
  dat <- foundry_to_ipd(ann, human)
  expect_equal(nrow(dat), 4)
  expect_error(foundry_estimate(ann, human), "ipd")
})
