measurement_groups <- function(ann, collapsed = FALSE) {
  meta <- attr(ann, "run_meta")
  book <- attr(ann, "codebook")
  if (!inherits(ann, "foundry_annotation") || !nrow(ann) || is.null(meta) || is.null(book)) {
    cli::cli_abort("Supply a non-empty annotation from {.fn foundry_annotate}.")
  }
  fields <- names(annotation_specs(book))
  needed <- c(meta$id_col, fields, ".text_hash", ".model", ".deployment", ".codebook_hash")
  if (!all(needed %in% names(ann)) || !all(ann$.codebook_hash %in% book$hash) ||
        !all(ann$.deployment %in% meta$model)) {
    cli::cli_abort("Use an intact annotation from one deployment and codebook.")
  }
  for (field in fields) {
    values <- ann[[field]]
    spec <- book$schema$properties[[field]]
    if (!is.atomic(values) || !is.null(dim(values)) || is.object(values) ||
          !all(vapply(unique(values[!is.na(values)]), annotation_scalar, logical(1), field = spec))) {
      cli::cli_abort("Model ratings for {.field {field}} do not match the codebook.")
    }
  }
  ids <- ann[[meta$id_col]]
  ix <- match(ids, unique(ids))
  if (anyNA(ids)) cli::cli_abort("Missing annotation ID.")
  if (isTRUE(attr(ann, "collapsed"))) {
    if (!collapsed) cli::cli_abort("Use the original replicate rows before consensus.")
    if (anyDuplicated(ix)) cli::cli_abort("Duplicate consensus ID.")
  } else {
    if (is.null(ann[[".rep"]]) || !all(ann$.rep %in% seq_len(meta$reps)) ||
          anyDuplicated(data.frame(unit = ix, rep = ann$.rep))) {
      cli::cli_abort("Missing, invalid or duplicate replicate keys.")
    }
    if (anyDuplicated(unique(data.frame(unit = ix, hash = ann$.text_hash))$unit)) {
      cli::cli_abort("A unit has multiple text hashes.")
    }
  }
  list(index = ix, rows = unname(split(seq_along(ix), ix)), first = which(!duplicated(ix)),
       fields = fields, meta = meta, book = book)
}


measurement_vote <- function(x, groups, threshold, unanimous = FALSE) {
  values <- x[rep(NA_integer_, length(groups$rows))]
  agreement <- numeric(length(values))
  complete <- logical(length(values))
  for (i in seq_along(groups$rows)) {
    y <- x[groups$rows[[i]]]
    y <- y[!is.na(y)]
    if (!length(y)) next
    levels <- unique(y)
    counts <- tabulate(match(y, levels))
    best <- which(counts == max(counts))
    agreement[i] <- counts[best[1]] / groups$meta$reps
    complete[i] <- length(y) == groups$meta$reps
    if (length(best) == 1L && (!unanimous || agreement[i] == 1)) values[i] <- levels[best]
  }
  if (groups$meta$reps == 1L) {
    return(list(values = values, agreement = rep(NA_real_, length(values)),
                stable = rep(NA, length(values))))
  }
  list(values = values, agreement = agreement,
       stable = complete & !is.na(values) & agreement >= threshold)
}


#' Collapse replicate labels to one row per unit
#'
#' @param ann Original replicate rows from [foundry_annotate()].
#' @param method Choose the unique mode or require every planned replicate
#'   to return the same value. Tied modes are missing.
#' @param ties Only `"na"` is supported.
#' @param threshold Minimum share of planned replicates in agreement.
#' @return An annotation tibble with one row per unit. The lowest agreement
#'   across fields determines `.agreement`. Any missing replicate, unresolved
#'   vote or share below the threshold sets `.stable` to false. All units stay
#'   in the result. For one planned rating, agreement and stability are NA.
#' @export
#' @examples
#' \dontrun{
#' votes <- foundry_consensus(ann, threshold = 0.8)
#' votes[!votes$.stable, ]
#' }
foundry_consensus <- function(ann, method = c("majority", "unanimous"), ties = "na",
                              threshold = 0.8) {
  method <- match.arg(method)
  if (!identical(ties, "na")) cli::cli_abort("Use {.code ties = 'na'}.")
  measurement_number(threshold, "threshold", 0, 1)
  g <- measurement_groups(ann)
  keep <- c(g$meta$id_col, ".text_hash", g$fields, ".model", ".deployment",
            ".temperature", ".codebook", ".codebook_version", ".codebook_hash")
  if (".model_version" %in% names(ann)) keep <- c(keep, ".model_version")
  out <- ann[g$first, keep, drop = FALSE]
  for (nm in intersect(c(".model", ".model_version"), keep)) {
    out[[nm]] <- vapply(g$rows, function(i) {
      ids <- unique(stats::na.omit(ann[[nm]][i]))
      if (length(ids) == 1L) ids[[1]] else NA_character_
    }, character(1))
  }
  out$.agreement <- 1
  out$.stable <- TRUE
  for (field in g$fields) {
    vote <- measurement_vote(ann[[field]], g, threshold, method == "unanimous")
    out[[field]] <- vote$values
    out$.agreement <- pmin(out$.agreement, vote$agreement)
    out$.stable <- out$.stable & vote$stable
  }
  attr(out, "collapsed") <- TRUE
  attr(out, "run_meta") <- g$meta
  attr(out, "codebook") <- g$book
  attr(out, "failures") <- attr(ann, "failures")
  out
}
