test_that("batch jobs round trip, match shuffled IDs, recover partial results and cache successes", {
  root <- withr::local_tempdir()
  data <- data.frame(id = letters[1:3], text = c("private input", "b", "c"))
  resource <- "https://example.org"
  run <- function(...) {
    foundry_annotate(data, text, study_book(), "my-batch", id, mode = "batch",
                     cache_dir = root, verbose = FALSE, endpoint = resource,
                     api_key = "private-key", ...)
  }
  lines <- NULL
  status <- "in_progress"
  errors <- NULL
  testthat::local_mocked_bindings(
    foundry_file_upload = function(path, purpose, ...) {
      expect_equal(purpose, "batch")
      lines <<- lapply(readLines(path), jsonlite::fromJSON, simplifyVector = FALSE)
      list(file_id = "file")
    },
    foundry_batch_create = function(input_file_id, endpoint, ...) {
      expect_identical(input_file_id, "file")
      expect_identical(endpoint, "/v1/responses")
      list(batch_id = "batch")
    },
    foundry_batch_get = function(...) {
      list(status = status, endpoint = "/v1/responses", output_file_id = "output",
           error_file_id = "errors")
    },
    foundry_file_content_lines = function(file_id, ...) {
      if (file_id == "errors") return(errors)
      as.character(jsonlite::toJSON(list(
        custom_id = lines[[2]]$custom_id,
        response = list(status_code = 200L, body = mock_response_api_response('{"help":true}'))
      ), auto_unbox = TRUE))
    }
  )
  job <- run()
  expect_s3_class(job, "foundry_annotation_job")
  expect_length(lines, 3)
  expect_identical(lines[[1]]$body$input, "private input")
  expect_match(lines[[1]]$body$instructions, "Write a memo")
  expect_null(lines[[1]]$body$temperature)
  expect_false(lines[[1]]$body$store)
  expect_false(any(grepl("private-key|private input|example.org", capture.output(dput(job)))))
  path <- tempfile()
  saveRDS(job, path)
  job <- readRDS(path)
  edited <- job
  edited$ids <- rev(job$ids)
  expect_error(foundry_annotate_collect(edited, resource), "mapping")
  expect_error(foundry_annotate_collect(job, resource), "still")
  expect_error(foundry_annotate_status(job, "https://other.org"), "same resource")
  status <- "expired"
  failure <- function(id) as.character(jsonlite::toJSON(
    list(custom_id = id, error = list(message = "capacity")), auto_unbox = TRUE
  ))
  errors <- failure(lines[[2]]$custom_id)
  expect_error(foundry_annotate_collect(job, resource), "duplicate")
  errors <- failure("wrong")
  expect_error(foundry_annotate_collect(job, resource), "Unexpected")
  errors <- failure(lines[[1]]$custom_id)
  ann <- foundry_annotate_collect(job, resource)
  expect_equal(ann$help, c(NA, TRUE, NA))
  expect_match(ann$.error_msg[1], "capacity")
  expect_match(ann$.error_msg[3], "Missing")
  expect_equal(nrow(attr(ann, "failures")), 2)
  expect_equal(run(dry_run = TRUE)$requests, 2)
  data <- data[2, ]
  local <- run(max_requests = 0)
  expect_true(is.na(local$batch_id))
  expect_true(foundry_annotate_collect(local)$.from_cache)
})


test_that("cached chunks can be resumed after interruption", {
  data <- data.frame(id = 1:2, text = c("a", "b"))
  root <- withr::local_tempdir()
  i <- 0
  testthat::local_mocked_bindings(foundry_extract = function(...) {
    i <<- i + 1
    if (i == 2) stop("interrupted")
    tibble::tibble(.data = list(list(help = TRUE)), raw_response = list(list()),
                   .error = FALSE, .error_msg = NA_character_)
  })
  run <- function() foundry_annotate(data, text, study_book(), "demo", id, cache_dir = root,
                                     endpoint = "https://example.org", chunk_size = 1,
                                     verbose = FALSE)
  expect_error(run(), "interrupted")
  expect_equal(run()$.from_cache, c(TRUE, FALSE))
  expect_equal(i, 3)
})
