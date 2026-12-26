#' Exchange blinded labels with human reviewers
#'
#' Keep the original design and codebook privately. Export sends only the
#' selected IDs, source text, a review key and, when a codebook is supplied,
#' blank outcome columns. Each reviewer should edit only the outcome cells.
#' Import checks every ID and text against the design and restores the ID type,
#' original order, typed outcomes and sampling record. Spreadsheet-sensitive
#' IDs and texts are prefixed with an apostrophe in the CSV. Open as UTF-8
#' and preserve IDs and text as literal strings.
#'
#' @param design A [foundry_gold_design()] with ID and text columns.
#' @param path Path to a UTF-8 CSV file.
#' @param codebook A [foundry_codebook()]. If omitted on export, add the
#'   exact outcome column names in the spreadsheet before importing.
#' @param overwrite Replace an existing export.
#' @param reviewer Optional name for the reviewer.
#' @param allow_missing Allow blank responses for later adjudication.
#' @return Export returns the path invisibly. Import returns the verified
#'   review tibble suitable for [foundry_gold_join()] or [foundry_adjudicate()].
#' @export
#' @examples
#' tasks <- data.frame(id = 1:4, text = letters[1:4])
#' design <- foundry_gold_design(tasks, 2, seed = 42)
#' book <- foundry_codebook("demo", "1.0.0", "Rate.", foundry_schema(ok = schema_boolean()))
#' path <- tempfile(fileext = ".csv")
#' foundry_gold_export(design, path, book)
#' rows <- utils::read.csv(path)
#' rows$ok <- c(TRUE, FALSE)
#' utils::write.csv(rows, path, row.names = FALSE)
#' foundry_gold_import(path, design, book)
foundry_gold_export <- function(design, path, codebook = NULL, overwrite = FALSE) {
  foundry_check_character_scalar(path, "path")
  foundry_check_logical_scalar(overwrite, "overwrite")
  if (file.exists(path) && !overwrite) cli::cli_abort("Review file already exists at {.path {path}}.")
  data <- blinded_rows(design, codebook)
  utils::write.csv(data, path, row.names = FALSE, na = "", fileEncoding = "UTF-8")
  invisible(path)
}


blinded_rows <- function(design, book) {
  if (!inherits(design, "foundry_gold_design")) cli::cli_abort("Supply a review design.")
  record <- design$record
  id <- record[["id_col"]][1]
  text <- record[["text_col"]][1]
  sample <- design$sample
  if (is.null(id) || is.null(text) || is.na(text) || !all(c(id, text) %in% names(sample))) {
    cli::cli_abort("Set both {.arg id} and {.arg text} in {.fn foundry_gold_design}.")
  }
  if (!identical(record, attr(sample, "gold_design"))) cli::cli_abort("Design record differs from sample.")
  review_check(sample, id)
  specs <- if (!is.null(book)) annotation_specs(book) else list()
  fields <- c(id, text, ".review_key", names(specs))
  if (anyDuplicated(fields) || any(grepl("^[[:space:]]*[-+=@]", fields))) {
    cli::cli_abort("Use distinct, spreadsheet-safe names for IDs, texts and fields.")
  }
  if (anyNA(sample[[text]])) cli::cli_abort("Review texts cannot be missing.")
  rows <- sample[c(id, text)]
  for (nm in c(id, text)) {
    values <- as.character(rows[[nm]])
    protect <- grepl("^[[:space:]]*['=+@-]|^0[0-9]", values)
    values[protect] <- paste0("'", values[protect])
    rows[[nm]] <- values
  }
  rows$.review_key <- annotation_sha(paste(design_hash(record), book$hash %||% "open"))
  for (nm in names(specs)) rows[[nm]] <- NA_character_
  rows
}


#' @rdname foundry_gold_export
#' @export
foundry_gold_import <- function(path, design, codebook, reviewer = NULL, allow_missing = FALSE) {
  foundry_check_character_scalar(path, "path")
  if (!is.null(reviewer)) foundry_check_character_scalar(reviewer, "reviewer")
  foundry_check_logical_scalar(allow_missing, "allow_missing")
  specs <- annotation_specs(codebook)
  original <- blinded_rows(design, codebook)
  id <- design$record$id_col[1]
  text <- design$record$text_col[1]
  if (!file.exists(path)) cli::cli_abort("Review file not found at {.path {path}}.")
  rows <- utils::read.csv(path, check.names = FALSE, colClasses = "character",
                          fileEncoding = "UTF-8", na.strings = character(), fill = FALSE)
  if (anyDuplicated(names(rows)) || !setequal(names(rows), names(original))) {
    cli::cli_abort("Expected exactly these review columns: {.field {names(original)}}.")
  }
  foundry_check_ids(rows[[id]], "id")
  index <- match(original[[id]], rows[[id]])
  if (nrow(original) != nrow(rows) || anyNA(index)) {
    cli::cli_abort("Review IDs do not match the original sample.")
  }
  rows <- rows[index, , drop = FALSE]
  if (!identical(rows[[text]], original[[text]])) cli::cli_abort("Review text differs from the original sample.")
  if (!identical(rows$.review_key, original$.review_key) &&
        !identical(rows$.review_key, blinded_rows(design, NULL)$.review_key)) {
    cli::cli_abort("Review key does not match the design or codebook.")
  }
  out <- design$sample[id]
  for (field in names(specs)) {
    out[[field]] <- review_parse(rows[[field]], specs[[field]], field, allow_missing)
  }
  attr(out, "gold_design") <- design$record
  attr(out, "reviewer") <- reviewer
  attr(out, "codebook_hash") <- codebook$hash
  attr(out, "review_specs") <- specs
  out
}


review_parse <- function(x, spec, field, allow_missing) {
  blank <- is.na(x) | !nzchar(trimws(x))
  if (any(blank) && !allow_missing) cli::cli_abort("Missing ratings for {.field {field}}.")
  value <- switch(spec$type,
    string = x,
    boolean = c(TRUE, FALSE)[match(toupper(trimws(x)), c("TRUE", "FALSE"))],
    integer = , number = suppressWarnings(as.numeric(x))
  )
  invalid <- !blank & !vapply(value, annotation_scalar, logical(1), field = spec)
  if (any(invalid)) {
    bad <- utils::head(unique(x[invalid]), 5L)
    cli::cli_abort("{sum(invalid)} invalid ratings for {.field {field}} including {.val {bad}}.")
  }
  value[blank] <- NA
  if (spec$type == "integer") as.integer(value) else value
}
