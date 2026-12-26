# Rebuild the offline teaching study from the repository root.
# No service calls, real credentials, task records or human judgments.
pkgload::load_all(".", export_all = FALSE, helpers = FALSE, quiet = TRUE)

make_study <- function() {
  withr::local_seed(130)
  n <- 2400L
  features <- data.frame(task_id = seq_len(n), office = rep(0:1, each = n / 2L))
  design <- foundry_gold_design(features, 250, seed = 42)
  truth <- stats::runif(n) < 0.25 + 0.30 * features$office
  human <- design$sample
  human$ai_applicable <- truth[human$task_id]

  # Systematic false positives persist across calls. Five calls can agree
  # on an incorrect answer. Simulate additional variation between calls.
  typical <- stats::runif(n) < ifelse(truth, 0.92, 0.29)
  draws <- xor(rep(typical, each = 5L), stats::runif(n * 5L) < 0.1)
  testthat::local_mocked_bindings(
    foundry_extract = function(text, ...) {
      stopifnot(length(text) == length(draws))
      tibble::tibble(
        .data = lapply(draws, function(x) list(ai_applicable = x)),
        raw_response = rep(list(list()), length(draws)),
        .error = FALSE, .error_msg = NA_character_
      )
    },
    foundry_utc_now = function() as.POSIXct("2026-01-01", tz = "UTC"),
    .package = "foundryR"
  )
  book <- foundry_codebook(
    "task-assistance", "1.0.0",
    "Could a text-only AI materially assist with this task? Exclude incidental advice.",
    foundry_schema(ai_applicable = schema_boolean())
  )
  tasks <- transform(features, text = paste("Simulated task", features$task_id))
  ann <- foundry_annotate(
    tasks, text, book, model = "simulation", id = task_id, reps = 5L,
    chunk_size = length(draws), cache = FALSE, verbose = FALSE,
    endpoint = "https://example.org"
  )
  record <- design$record
  record$created <- as.POSIXct("2026-01-01", tz = "UTC")
  attr(human, "gold_design") <- record
  list(ann = ann, human = human, features = features, simulation_mean = mean(truth))
}

saveRDS(make_study(), "inst/extdata/inference.rds", version = 2, compress = "xz")
