# Offline example, including synthetic service identities, rates and token counts.
pkgload::load_all(".", export_all = FALSE, helpers = FALSE, quiet = TRUE)

make_comparison <- function() {
  withr::local_seed(140)
  n <- 120L
  truth <- sample(rep(c(TRUE, FALSE), n / 2))
  tasks <- data.frame(id = sprintf("T%03d", seq_len(n)),
                      text = paste(ifelse(truth, "Summarize memo", "Repair desk"), seq_len(n)))
  book <- foundry_codebook("tasks", "1.0.0", "Can a text model perform the stated task?",
                           foundry_schema(help = schema_boolean()))
  testthat::local_mocked_bindings(
    foundry_extract = function(text, model, ...) {
      first <- model == "quick"
      typical <- xor(truth, runif(n) < if (first) 0.26 else 0.09)
      draws <- xor(rep(typical, each = 3L), runif(length(text)) < 0.1)
      raw <- list(model = paste0("sim-", model), model_version = "example",
                  usage = list(input_tokens = 100L, output_tokens = 10L))
      tibble::tibble(.data = lapply(draws, function(x) list(help = x)),
                     raw_response = rep(list(raw), length(draws)),
                     .error = FALSE, .error_msg = NA_character_)
    },
    foundry_utc_now = function() as.POSIXct("2026-01-01", tz = "UTC"),
    .package = "foundryR"
  )
  run <- function(model, rate) {
    foundry_annotate(tasks, text, book, model, id, reps = 3L,
                     rates = rate * c(input = 1, output = 4), chunk_size = 3L * n,
                     cache = FALSE, verbose = FALSE, endpoint = "https://example.org")
  }
  design <- foundry_gold_design(tasks, 60, seed = 14)
  human <- design$sample
  human$help <- truth[match(human$id, tasks$id)]
  list(tasks = tasks, book = book, human = human, a = run("quick", 1e-6), b = run("deep", 4e-6))
}

saveRDS(make_comparison(), "inst/extdata/comparison.rds", version = 2, compress = "xz")
