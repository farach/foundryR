test_that("collecting a sorted table cannot swap labels, even with shuffled output", {
  data <- data.frame(id = c("A", "B"), text = c("love it", "hate it"))
  schema <- foundry_schema(label = schema_string())
  path <- withr::local_tempfile(fileext = ".jsonl")
  ids <- NULL
  local_mocked_bindings(
    foundry_file_upload = function(path, ...) {
      ids <<- vapply(readLines(path), function(x) jsonlite::parse_json(x)$custom_id,
                     character(1), USE.NAMES = FALSE)
      list(file_id = "file")
    },
    foundry_batch_create = function(...) list(batch_id = "b"),
    foundry_batch_wait = function(...) list(batch_id = "b"),
    foundry_batch_results = function(...) {
      tibble::tibble(
        custom_id = rev(ids), .error = FALSE,
        structured = list(list(label = "negative"), list(label = "positive")),
        structured_error = NA_character_, response_id = c("r2", "r1"),
        status = "completed", output_text = c("negative", "positive"),
        raw_response = list(list(), list())
      )
    }
  )
  foundry_extract_batch(data, "text", schema, "batch", path = path)
  collect <- function(d, ...) foundry_extract_batch_results("b", d, schema, text_col = "text", ...)
  result <- collect(data[2:1, ])
  expect_equal(result$label[match(data$id, result$id)], c("positive", "negative"))
  expect_identical(result$id, c("B", "A"))
  expect_error(collect(transform(data, text = c("changed", "hate it"))), "match")
  expect_error(collect(data[1, ]), "match")
  expect_error(foundry_extract_batch_results("b", data, foundry_schema(other = schema_string())), "match")
  ids[2] <- ids[1]
  expect_error(collect(data), "duplicate")
  ids <- c("row-1", "row-2")
  expect_error(collect(data), "legacy")
  ids <- c("row-1", "row-2x")
  expect_error(collect(data, legacy = TRUE), "match")
  result <- foundry_extract_batch(data, "text", schema, "batch", path = path, wait = TRUE, id = "id")
  expect_equal(result$label, c("positive", "negative"))
  expect_equal(collect(transform(data, note = 1), id = "id")$label, result$label)
  expect_error(collect(transform(data, id = "A"), id = "id"), "unique")
  expect_error(collect(transform(data, text = "other"), id = "id"), "match")
})

test_that("invalid batch identity fails before upload", {
  data <- data.frame(id = c("a", "a"), text = "same")
  path <- withr::local_tempfile()
  schema <- foundry_schema(label = schema_string())
  expect_error(foundry_batch_requests(data, "text", path, "batch", custom_id = "id"), "unique")
  expect_error(foundry_extract_batch(data, "text", schema, "batch", id = "id"), "unique")
  expect_error(foundry_extract_batch(data, "text", schema, "batch"), "identical")
  data$id <- c("a", NA)
  expect_error(foundry_extract_batch(data, "text", schema, "batch", id = "id"), "missing")
  expect_false(file.exists(path))
})

test_that("empty and all-error output files retain typed fields", {
  d <- data.frame(id = 1:2, text = c("one", "two"))
  schema <- foundry_schema(flag = schema_boolean(), score = schema_integer())
  keys <- foundry_batch_keys(d, "text", schema, "id")
  rows <- foundry_empty_batch_results()
  local_mocked_bindings(foundry_batch_results = function(...) rows)
  collect <- function() foundry_extract_batch_results("b", d, schema, "text", id = "id")
  expect_warning(empty <- collect(), "no result")
  expect_identical(empty$flag, logical())
  expect_identical(empty$score, integer())
  rows <- tibble::tibble(
    custom_id = keys, .error = TRUE, .error_msg = "failed", raw_response = list(NULL, NULL)
  )
  failed <- collect()
  expect_true(all(failed$.error))
  expect_identical(failed$score, c(NA_integer_, NA_integer_))
  expect_identical(failed$flag, c(NA, NA))
})
