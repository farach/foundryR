#' Check reviewer agreement and resolve disputed labels
#'
#' @param ... Two or more uniquely named [foundry_gold_import()] results
#'   from the same sample and codebook.
#' @param decisions Optional table containing the original ID column,
#'   `field` and `decision`. Supply one explicit decision per disputed cell
#'   you want to resolve. A blank rating requires adjudication.
#' @return A list with pairwise complete-case agreement and Cohen's kappa
#'   (`agreement`), original long-format disputed ratings (`disagreements`),
#'   one row per outstanding decision (`unresolved`) and a typed review
#'   table (`human`). Unresolved cells remain missing. Decisions never
#'   change the agreement statistics.
#' @export
#' @examples
#' demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
#' design <- foundry_gold_design(demo$tasks, 60, seed = 14)
#' file <- tempfile(fileext = ".csv")
#' foundry_gold_export(design, file, demo$book)
#' sheet <- utils::read.csv(file)
#' sheet$help <- demo$human$help
#' utils::write.csv(sheet, file, row.names = FALSE)
#' a <- foundry_gold_import(file, design, demo$book)
#' sheet$help[1] <- !sheet$help[1]
#' utils::write.csv(sheet, file, row.names = FALSE)
#' b <- foundry_gold_import(file, design, demo$book)
#' foundry_adjudicate(first = a, second = b)$unresolved
foundry_adjudicate <- function(..., decisions = NULL) {
  reviews <- list(...)
  names_in <- names(reviews)
  if (length(reviews) < 2L || is.null(names_in)) cli::cli_abort("Supply at least two named reviews.")
  foundry_check_ids(names_in, "reviewers")
  out <- reviews[[1L]]
  record <- attr(out, "gold_design")
  specs <- attr(out, "review_specs")
  if (is.null(specs) || is.null(record)) cli::cli_abort("Supply imported review tables.")
  id <- record$id_col[1]
  if (id %in% c("field", "decision", "reviewer", "rating")) {
    cli::cli_abort("ID name {.field {id}} conflicts with adjudication columns.")
  }
  for (i in seq_along(reviews)) {
    tab <- reviews[[i]]
    if (!identical(attr(tab, "gold_design"), record) ||
          !identical(attr(tab, "codebook_hash"), attr(out, "codebook_hash")) ||
          !all(c(id, names(specs)) %in% names(tab))) {
      cli::cli_abort("Reviewers must use the same sample and codebook.")
    }
    review_check(tab, id)
    index <- match(out[[id]], tab[[id]])
    reviews[[i]] <- tab[index, , drop = FALSE]
  }
  attr(out, "reviewer") <- NULL
  if (!is.null(decisions)) {
    if (!is.data.frame(decisions) || !all(c(id, "field", "decision") %in% names(decisions)) ||
          anyDuplicated(decisions[c(id, "field")]) || anyNA(decisions[c(id, "field")]) ||
          !all(decisions$field %in% names(specs))) {
      cli::cli_abort("Supply unique ID and field pairs with a decision column.")
    }
  }
  pairs <- utils::combn(seq_along(reviews), 2L, simplify = FALSE)
  metrics <- disputes <- pending <- list()
  for (field in names(specs)) {
    ratings <- lapply(reviews, function(x) {
      rating <- x[[field]]
      valid <- vapply(rating, function(z) is.na(z) || annotation_scalar(z, specs[[field]]), logical(1))
      if (!all(valid)) cli::cli_abort("Invalid reviewer ratings for {.field {field}}.")
      rating
    })
    metrics[[field]] <- dplyr::bind_rows(lapply(pairs, function(pair) {
      a <- ratings[[pair[1]]]
      b <- ratings[[pair[2]]]
      ok <- !is.na(a) & !is.na(b)
      levels <- unique(c(a[ok], b[ok]))
      kappa <- if (length(levels) > 1L) foundry_cohen_kappa(a[ok], b[ok], levels) else NA_real_
      tibble::tibble(field = field, first = names_in[pair[1]], second = names_in[pair[2]],
                     compared = sum(ok), agreement = if (any(ok)) mean(a[ok] == b[ok]) else NA_real_,
                     kappa = kappa)
    }))
    agreed <- Reduce(`&`, lapply(ratings, function(x) !is.na(x) & !is.na(ratings[[1]]) & x == ratings[[1]]))
    out[[field]][!agreed] <- NA
    disputes[[field]] <- dplyr::bind_rows(lapply(seq_along(ratings), function(i) {
      df <- tibble::tibble(key = out[[id]][!agreed], field = field, reviewer = names_in[i],
                           rating = as.character(ratings[[i]][!agreed]))
      names(df)[1] <- id
      df
    }))
    if (!is.null(decisions)) {
      chosen <- decisions[decisions$field == field, , drop = FALSE]
      if (nrow(chosen)) {
        index <- match(as.character(chosen[[id]]), as.character(out[[id]]))
        if (anyNA(index) || any(agreed[index])) {
          cli::cli_abort("Only disputed cells in the original sample may be adjudicated.")
        }
        out[[field]][index] <- review_parse(as.character(chosen$decision), specs[[field]], field, FALSE)
      }
    }
    df <- tibble::tibble(key = out[[id]][is.na(out[[field]])], field = field)
    names(df)[1] <- id
    pending[[field]] <- df
  }
  out <- list(agreement = dplyr::bind_rows(metrics), disagreements = dplyr::bind_rows(disputes),
              unresolved = dplyr::bind_rows(pending), human = out)
  attr(out, "decisions") <- decisions
  out
}
