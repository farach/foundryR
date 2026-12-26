study_book <- function() {
  foundry_codebook("tasks", "1.0.0", "Is AI useful?",
                   foundry_schema(help = schema_boolean()),
                   examples = list(list(text = "Write a memo", help = TRUE)))
}


study_rows <- function(x, spec = schema_boolean()) {
  x <- as.matrix(x)
  data <- data.frame(unit = seq_len(nrow(x)), text = paste("text", seq_len(nrow(x))))
  book <- foundry_codebook("tasks", "1.0.0", "Classify.", foundry_schema(help = spec))
  testthat::local_mocked_bindings(
    foundry_extract = function(...) {
      labels <- as.vector(t(x))
      tibble::tibble(.data = lapply(labels, function(x) list(help = x)),
                     raw_response = rep(list(list()), length(labels)),
                     .error = is.na(labels), .error_msg = NA_character_)
    }
  )
  foundry_annotate(data, text, book, "demo", unit, reps = ncol(x), cache = FALSE,
                   verbose = FALSE, chunk_size = length(x), endpoint = "https://example.org")
}
