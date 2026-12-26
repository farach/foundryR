test_that("plans account for repeated texts, blanks, replicates and caps before I/O", {
  data <- data.frame(id = 1:4, text = c("a", "a", "", NA))
  run <- function(...) foundry_annotate(
    data, text, study_book(), "pilot", id, 3, rates = c(input = 0, output = .01),
    max_output_tokens = 100, cache_dir = tempdir(), verbose = FALSE,
    endpoint = "https://example.org", ...
  )
  plan <- run(dry_run = TRUE)
  expect_equal(plan$requests, 3)
  expect_equal(plan$reused, 3)
  expect_equal(plan$est_cost_usd, 3)
  expect_equal(run(cache = FALSE, dry_run = TRUE)$requests, 6)
  expect_error(run(budget_usd = 2), "budget_usd")
  expect_error(run(max_requests = 2), "max_requests")
  expect_error(run(max_requests = 1.5), "whole number")
  expect_error(run(mode = "batch", budget_usd = 0), "budget_usd")
  data$id[2] <- 1L
  expect_error(run(), "unique")
  expect_warning(foundry_annotate(data, text, study_book(), "demo", dry_run = TRUE,
                                 endpoint = "https://example.org", verbose = FALSE),
                 "row numbers")
  expect_error(foundry_annotate(data, text, study_book(), "demo", budget_usd = 3,
                               id = text), "unique")
  data$id <- 1:4
  expect_error(foundry_annotate(data, text, study_book(), "demo", budget_usd = 3,
                               id = id), "rates")
})


test_that("typed records survive cache replay and failures are retried", {
  setup_mock_env()
  root <- withr::local_tempdir()
  calls <- 0L
  testthat::local_mocked_bindings(req_perform_parallel = function(reqs, ...) {
    lapply(reqs, function(req) {
      calls <<- calls + 1L
      value <- if (calls == 2) '{"help":"bad"}' else '{"help":true}'
      mock_httr2_response(mock_response_api_response(value))
    })
  }, .package = "httr2")
  data <- data.frame(unit = 1:4, note = c("confidential", "confidential", "b", NA))
  run <- function(book = study_book(), ...) {
    foundry_annotate(data, "note", book, "demo", "unit", reps = 2, verbose = FALSE,
                     cache_dir = root, chunk_size = 2, ...)
  }
  ann <- run()
  expect_s3_class(ann, "foundry_annotation")
  expect_equal(ann$unit, rep(1:4, each = 2))
  expect_identical(ann$.rep, rep(1:2, 4))
  expect_type(ann$help, "logical")
  expect_type(ann$.prompt_tokens, "integer")
  expect_s3_class(ann$.created, "POSIXct")
  expect_true(all(is.na(ann$.temperature)))
  expect_equal(sum(ann$.error), 4)
  expect_equal(nrow(attr(ann, "failures")), 4)
  expect_equal(sum(ann$.shared), 2)
  expect_equal(calls, 4)
  expect_equal(foundry_cache_status(root)$entries, 3)
  again <- run()
  expect_equal(calls, 5)
  expect_equal(sum(again$.error), 2)
  expect_true(all(is.na(again$.response_id[again$.from_cache])))
  expect_equal(run(dry_run = TRUE)$requests, 0)
  expect_equal(run(seed = 2, dry_run = TRUE)$requests, 4)
  expect_equal(run(temperature = 0, dry_run = TRUE)$requests, 4)
  expect_equal(run(endpoint = "https://other.org", dry_run = TRUE)$requests, 4)
  expect_equal(run(max_output_tokens = 100, dry_run = TRUE)$requests, 4)
  files <- list.files(root, recursive = TRUE, full.names = TRUE)
  expect_false(any(grepl("confidential", readLines(files[1]))))
  copy <- tempfile()
  file.copy(files[1], copy)
  writeLines(copy, files[1])
  expect_equal(run(dry_run = TRUE)$requests, 1)
  writeLines("{bad", files[1])
  expect_equal(run(dry_run = TRUE)$requests, 1)
  expect_equal(sum(run()$.error), 2)
  edited <- study_book()
  edited$instructions <- "Changed"
  expect_error(run(edited), "changed")
  other <- foundry_codebook("tasks", "1.1.0", "Changed", edited$schema)
  expect_equal(run(other, dry_run = TRUE)$requests, 4)
  expect_equal(foundry_cache_clear(root, other), 0)
  expect_equal(foundry_cache_clear(root, study_book()), 4)
  expect_equal(foundry_cache_status(root)$entries, 0)
})


test_that("scalar labels retain type and missing records", {
  ann <- study_rows(matrix(c(1, NA, 2, 2), nrow = 2), schema_integer())
  expect_identical(ann$help, c(1L, 2L, NA_integer_, 2L))
  expect_equal(ann$.error, c(FALSE, FALSE, TRUE, FALSE))
})
