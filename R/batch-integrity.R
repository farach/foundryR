foundry_check_ids <- function(values, arg = "id") {
  if (!is.atomic(values) || !is.null(dim(values)) || anyNA(values) ||
      any(!nzchar(trimws(as.character(values)))) || anyDuplicated(as.character(values))) {
    cli::cli_abort("{.arg {arg}} must contain unique, non-missing, non-empty identifiers.")
  }
  invisible(values)
}


# Keep raw identifiers out of the request file. Bind each key to the schema
# and the entire submitted set, independently of the two tables' row order.
foundry_batch_keys <- function(data, text_col, schema, id) {
  foundry_check_character_scalar(text_col, "text_col")
  if (!text_col %in% names(data) || !nrow(data)) {
    cli::cli_abort("Supply a non-empty table with text column {.val {text_col}}.")
  }
  if (!is.null(id)) {
    foundry_check_character_scalar(id, "id")
    if (!id %in% names(data)) cli::cli_abort("Unknown {.arg id} column {.val {id}}.")
    foundry_check_ids(data[[id]])
  }
  columns <- if (is.null(id)) names(data) else unique(c(id, text_col))
  fields <- lapply(data[columns], function(x) if (is.factor(x)) as.character(x) else x)
  hash <- function(x) digest::digest(x, algo = "sha256", serializeVersion = 2L)
  keys <- vapply(seq_len(nrow(data)), function(i) {
    hash(lapply(fields, function(x) x[[i]]))
  }, character(1))
  if (anyDuplicated(keys)) {
    cli::cli_abort("Found identical rows. Add a unique {.arg id} column before submitting.")
  }
  batch <- hash(list(sort(keys, method = "radix"), text_col, id, foundry_canonical_json(schema)))
  prefix <- paste0("fr1-", match(text_col, names(data)), "-")
  paste0(prefix, vapply(keys, function(key) substr(hash(c(batch, key)), 1L, 48L),
                        character(1), USE.NAMES = FALSE))
}


foundry_batch_match <- function(keys, data, text_col, schema, id, legacy) {
  foundry_check_logical_scalar(legacy, "legacy")
  if (!length(keys)) return(integer())
  if (anyNA(keys) || anyDuplicated(keys)) {
    cli::cli_abort("Batch results contain missing or duplicate custom IDs.")
  }
  if (all(grepl("^row-[1-9][0-9]*$", keys))) {
    if (!legacy || !is.null(id)) {
      cli::cli_abort(c(
        "These legacy row numbers cannot verify the order of {.arg data}.",
        "i" = "Only with the unchanged original table, omit {.arg id} and set {.code legacy = TRUE}."
      ))
    }
    index <- match(keys, paste0("row-", seq_len(nrow(data))))
  } else {
    if (!all(grepl("^fr1-[1-9][0-9]*-[a-f0-9]{48}$", keys))) {
      cli::cli_abort("Batch IDs do not match the extraction format.")
    }
    col <- as.integer(strsplit(keys[[1L]], "-", fixed = TRUE)[[1L]][2L])
    if (is.na(col) || col > ncol(data)) cli::cli_abort("Batch columns do not match.")
    text_col <- text_col %||% names(data)[col]
    expected <- foundry_batch_keys(data, text_col, schema, id)
    index <- match(keys, expected)
  }
  if (anyNA(index)) {
    cli::cli_abort("Batch IDs do not match. Check the submitted data, ID column, text column and schema.")
  }
  index
}
