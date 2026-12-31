# Keep all hashes independent of row order, R serialization and factor levels.
review_hash <- function(ids, hashes = NULL) {
  ids <- enc2utf8(as.character(ids))
  index <- order(ids, method = "radix")
  x <- list(ids = I(unname(ids[index])))
  if (!is.null(hashes)) x$text <- I(unname(hashes[index]))
  annotation_sha(as.character(jsonlite::toJSON(x, na = "null")))
}


design_hash <- function(record) {
  columns <- setdiff(names(record), "created")
  annotation_sha(as.character(jsonlite::toJSON(record[columns], na = "null", digits = NA)))
}


review_text_hash <- function(x) {
  vapply(x, function(z) if (is.na(z)) NA_character_ else annotation_sha(z),
         character(1), USE.NAMES = FALSE)
}


review_columns <- function(data, id, text) {
  fields <- names(data)
  if (is.null(id)) {
    choices <- grep("(^id$|_id$|^unit$|^key$|^[.]id$)", fields, value = TRUE)
    if (length(choices) == 1L) id <- choices
  }
  if (is.null(text)) {
    choices <- intersect(c("text", "task", "comment", "note"), fields)
    if (length(choices) == 1L && is.character(data[[choices]])) text <- choices
  }
  if (!is.null(id)) {
    if (!id %in% fields) cli::cli_abort("Unknown sample ID column {.field {id}}.")
    foundry_check_ids(data[[id]])
  }
  if (!is.null(text) && (!is.character(data[[text]]) || identical(id, text))) {
    cli::cli_abort("Choose a character text column separate from the ID.")
  }
  list(id = id, text = text)
}


review_record <- function(record, data, selected, id, text) {
  fields <- review_columns(data, id, text)
  id <- fields$id
  text <- fields$text
  if (is.null(id)) return(record)
  record$id_col <- id
  record$text_col <- text %||% NA_character_
  record$sample_sha256 <- review_hash(selected[[id]])
  record$population_sha256 <- review_hash(data[[id]])
  if (!is.null(text)) {
    record$text_sha256 <- review_hash(selected[[id]], review_text_hash(selected[[text]]))
    record$data_sha256 <- review_hash(data[[id]], review_text_hash(data[[text]]))
  }
  record
}


review_verify <- function(record, sample_hash = NULL, ann = NULL) {
  if (is.null(record)) return(invisible(NULL))
  if (!is.data.frame(record) || !nrow(record) || is.null(record[["sample_sha256"]]) ||
        is.null(record[["population_sha256"]])) {
    cli::cli_abort("Unverifiable review sample. Recreate the design with {.arg id} and the original seed.")
  }
  if (!is.null(record[["membership_sha256"]])) {
    group <- attr(record, "membership")
    if (is.null(group) || !identical(unique(record$membership_sha256), membership_hash(record, group))) {
      cli::cli_abort("Review stratum membership or allocation has changed.")
    }
  }
  if (!is.null(sample_hash) && !identical(sample_hash, record$sample_sha256[[1]])) {
    cli::cli_abort("Review sample IDs differ from the recorded design.")
  }
  if (!is.null(ann)) {
    id <- attr(ann, "run_meta")$id_col
    first <- !duplicated(ann[[id]])
    ids <- ann[[id]][first]
    if (!identical(review_hash(ids), record$population_sha256[[1]])) {
      cli::cli_abort("Review sample and annotation have different population IDs.")
    }
    if (!is.null(record[["data_sha256"]]) &&
          !identical(review_hash(ids, ann$.text_hash[first]), record$data_sha256[[1]])) {
      cli::cli_abort("Review sample and annotation have different source texts.")
    }
  }
  invisible(record)
}


review_check <- function(human, id, ann = NULL) {
  book <- attr(human, "codebook_hash")
  if (!is.null(ann) && !is.null(book) && !identical(book, attr(ann, "codebook")$hash)) {
    cli::cli_abort("Review and annotation use different codebooks.")
  }
  record <- attr(human, "gold_design")
  if (any(c(".review_key", ".gold") %in% names(human)) && is.null(record)) {
    cli::cli_abort(c(
      "Review design metadata is missing.",
      "i" = "Use {.fn foundry_gold_export} and {.fn foundry_gold_import} with the original design."
    ))
  }
  if (!is.null(record)) {
    review_verify(record, review_hash(human[[id]]), ann)
    strata <- record$strata[[1]]
    membership <- attr(record, "membership")
    psu <- record[["cluster"]][1]
    if (!is.null(psu) && psu %in% names(human) &&
          !identical(unname(as.character(human[[psu]])),
                     unname(attr(record, "psu")[as.character(human[[id]])]))) {
      cli::cli_abort("Review cluster membership has changed.")
    }
    if (!is.null(membership) && strata %in% names(human)) {
      expected <- record$stratum[unname(membership[as.character(human[[id]])])]
      if (!identical(unname(as.character(human[[strata]])), expected)) {
        cli::cli_abort("Review stratum membership has changed.")
      }
    }
    text <- record$text_col[[1]]
    if (!is.na(text) && text %in% names(human) &&
          !identical(review_hash(human[[id]], review_text_hash(human[[text]])), record$text_sha256[[1]])) {
      cli::cli_abort("Review sample texts have changed.")
    }
  }
  invisible(record)
}
