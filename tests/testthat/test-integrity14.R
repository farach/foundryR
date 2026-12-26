test_that("inference and review operate without a live backend", {
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  testthat::local_mocked_bindings(
    annotate_backend.default = function(job, ...) demo$a,
    foundry_extract = function(...) stop("unexpected transport")
  )
  run <- foundry_annotate(demo$tasks, text, demo$book, "quick", id, reps = 3,
                          cache = FALSE, verbose = FALSE, endpoint = "https://example.org")
  expect_equal(nrow(foundry_to_ipd(run, demo$human)), 120)
  expect_error(foundry_reliability(run, boot = 1), "at least two")
  expect_equal(foundry_reliability(run, demo$human, boot = 0)$summary$compared, 60)
})


test_that("a same-size review subset cannot be substituted", {
  ann <- study_rows(rep(c(TRUE, FALSE), 12))
  d <- data.frame(unit = 1:24, text = paste("text", 1:24))
  a <- foundry_gold_design(d, 10, seed = 7)
  b <- foundry_gold_design(d, 10, seed = 8)
  human <- a$sample
  human$help <- rep(c(TRUE, FALSE), 5)
  rel <- suppressWarnings(foundry_reliability(ann, human, boot = 0))
  expect_error(foundry_provenance(ann, rel, gold = b), "sample")
  expect_error(foundry_provenance(ann, rel, gold = b$record), "sample")
  human$unit[1] <- setdiff(d$unit, human$unit)[1]
  expect_error(foundry_to_ipd(ann, human), "sample")
})


test_that("CSV review round trips carry a verifiable design", {
  d <- data.frame(unit = 1:24, text = paste("text", 1:24), group = rep(1:2, 12))
  review <- foundry_gold_design(d, 10, group, seed = 9)
  path <- withr::local_tempfile()
  ann <- study_rows(rep(c(TRUE, FALSE), 12))
  book <- attr(ann, "codebook")
  foundry_gold_export(review, path, book)
  rows <- utils::read.csv(path)
  rows$help <- rep(c(TRUE, FALSE), 5)
  utils::write.csv(rows[10:1, ], path, row.names = FALSE)
  human <- foundry_gold_import(path, review, book)
  expect_identical(attr(human, "gold_design"), review$record)
  expect_error(foundry_to_ipd(ann, rows), "import")
  legacy <- review$sample
  legacy$help <- human$help
  utils::write.csv(legacy, path, row.names = FALSE)
  expect_error(foundry_estimate(ann, utils::read.csv(path)), "design metadata")
  expect_error(foundry_estimate(ann, human), "stratified")
})


test_that("one rating gives a label but no stability claim", {
  ann <- study_rows(c(TRUE, FALSE))
  votes <- foundry_consensus(ann)
  expect_true(all(is.na(votes$.stable)))
  expect_true(all(is.na(votes$.agreement)))
  expect_identical(votes$help, c(TRUE, FALSE))
  rel <- suppressWarnings(foundry_reliability(ann, boot = 0))
  expect_true(is.na(rel$summary$pct_unanimous))
  expect_true(is.na(rel$summary$unstable))
  expect_match(report(rel), "not assessed")
})


test_that("service model identity survives caching separately from the deployment", {
  dir <- withr::local_tempdir()
  testthat::local_mocked_bindings(foundry_extract = function(...) {
    tibble::tibble(.data = list(list(help = TRUE)), .error = FALSE, .error_msg = NA_character_,
                   raw_response = list(list(model = "returned", model_version = "v2")))
  })
  run <- function() {
    foundry_annotate(
      data.frame(unit = 1L, text = "A"), text, study_book(), "alias", unit,
      cache_dir = dir, endpoint = "https://example.org", verbose = FALSE
    )
  }
  for (ann in list(run(), run())) {
    expect_identical(ann$.model, "returned")
    expect_identical(ann$.deployment, "alias")
    expect_identical(ann$.model_version, "v2")
    expect_identical(foundry_provenance(ann)$model$id, "returned")
  }
})
