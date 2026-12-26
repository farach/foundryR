test_that("tidy transformations cannot turn unknown prices into zero or recode ratings", {
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  reduced <- dplyr::select(demo$a, -c(".prompt_tokens", ".completion_tokens"))
  cmp <- foundry_compare(first = reduced, second = demo$b, boot = 0)
  expect_true(is.na(cmp$summary$usd_per_1000[1]))
  usage <- foundry_provenance(reduced)$usage
  expect_false(usage$complete)
  expect_null(usage$est_cost_usd)
  withr::local_options(list(width = 80))
  expect_output(print(cmp), "accuracy_diff")
  expect_output(print(cmp), "interval_note")
  recoded <- dplyr::mutate(demo$a, help = "private-canary")
  expect_error(foundry_reliability(recoded, demo$human, boot = 0), "codebook")
  expect_error(foundry_provenance(recoded), "codebook")
})


test_that("resolution counts follow fields when prompts and field order differ", {
  run <- function(schema, version) {
    book <- foundry_codebook("tasks", version, paste("Rate", version), schema)
    testthat::local_mocked_bindings(foundry_extract = function(...) {
      values <- list(list(x = TRUE, y = TRUE), list(x = TRUE, y = FALSE),
                     list(x = FALSE, y = FALSE), list(x = FALSE, y = FALSE))
      tibble::tibble(.data = values, .error = FALSE, .error_msg = NA_character_,
                     raw_response = rep(list(list()), 4))
    })
    foundry_annotate(data.frame(id = 1:2, text = letters[1:2]), text, book, "test", id,
                     reps = 2, cache = FALSE, verbose = FALSE, endpoint = "https://example.org")
  }
  a <- run(foundry_schema(x = schema_boolean(), y = schema_boolean()), "1.0.0")
  b <- run(foundry_schema(y = schema_boolean(), x = schema_boolean()), "1.1.0")
  results <- foundry_compare(a = a, b = b, boot = 0)$summary
  expect_equal(results$resolved[results$field == "x"], c(2, 2))
  expect_equal(results$resolved[results$field == "y"], c(1, 1))
  expect_length(unique(results$codebook_hash), 2)
})


test_that("paired uncertainty needs a suitable design and variation", {
  y <- c(TRUE, TRUE, FALSE, FALSE)
  a <- study_rows(cbind(y, y))
  b <- study_rows(cbind(!y, !y))
  human <- data.frame(unit = 1:4, help = y)
  for (other in list(a, b)) {
    cmp <- foundry_compare(a = a, other = other, human = human, seed = 42, boot = 50)
    expect_match(cmp$pairs$interval_note, "No variation")
    expect_true(is.na(cmp$pairs$lower))
  }
  human$help[1] <- FALSE
  design <- foundry_gold_design(transform(human, group = c(1, 1, 2, 2)), 4, group, seed = 40)
  expect_warning(cmp <- foundry_compare(a = a, b = b, human = design$sample, boot = 50), "Stratified")
  expect_equal(cmp$pairs$accuracy_diff, .5)
  expect_true(is.na(cmp$pairs$upper))
  expect_true(is.finite(cmp$pairs$alpha))
})


test_that("comparisons align rows by ID and use paired errors", {
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  a <- demo$a
  b <- demo$b
  human <- demo$human
  y <- human$help
  score <- function(ann) {
    votes <- foundry_consensus(ann)
    votes$help[match(human$id, votes$id)] == y
  }
  result <- foundry_compare(a = a, b = b, human = human, boot = 50, seed = 5)
  expect_equal(result$pairs$accuracy_diff, mean(score(a) - score(b)))
  expect_equal(result$pairs$compared, nrow(human))
  expect_equal(result$summary$usd_per_1000, c(.42, 1.68))
  expect_equal(result$summary$model, c("sim-quick", "sim-deep"))
  expect_equal(result$pairs, foundry_compare(a = a, b = b[rev(seq_len(nrow(b))), ],
                                             human = human, boot = 50, seed = 5)$pairs)
  expect_output(print(result), "first minus second")
  expect_error(foundry_compare(a, b), "named")
  expect_error(foundry_compare(a = a, b = b[-1, ]), "complete")
  b$.text_hash[b$id == b$id[1]] <- "changed"
  expect_error(foundry_compare(a = a, b = b), "texts")
})


test_that("pairwise denominators exclude unresolved predictions", {
  a <- study_rows(rbind(c(TRUE, TRUE), c(TRUE, FALSE), c(FALSE, FALSE)))
  b <- study_rows(rbind(c(TRUE, TRUE), c(TRUE, TRUE), c(TRUE, FALSE)))
  human <- data.frame(unit = 1:3, help = c(FALSE, TRUE, TRUE))
  result <- foundry_compare(a = a, b = b, human = human, boot = 5)
  expect_equal(result$pairs$paired, 1)
  expect_equal(result$pairs$compared, 1)
  expect_true(is.na(result$pairs$lower))
  expect_true(all(is.na(result$summary$usd_per_1000)))
  expect_true(is.na(foundry_compare(a = a, b = b, boot = 0)$pairs$accuracy_diff))
  bad <- study_rows(matrix(1:6, 3), schema_integer())
  expect_error(foundry_compare(a = a, b = bad, boot = 0), "Incompatible")
})
