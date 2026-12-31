# Incomplete returns need a different contract from estimation. Reconstruct
# the entire draw by ID and retain absent rows in every denominator.
response_frame <- function(design, human, outcome, positive) {
  w <- foundry_review_weights(design)
  id <- design$record$id_col[1]
  keys <- as.character(w[[id]])
  if (!is.data.frame(human) || !id %in% names(human) || anyDuplicated(names(human))) {
    cli::cli_abort("Supply a review table with the original ID column.")
  }
  foundry_check_ids(human[[id]])
  known <- attr(human, "gold_design")
  if (!is.null(known) && !identical(known, design$record)) {
    cli::cli_abort("The review design differs from the original sample.")
  }
  if (!all(as.character(human[[id]]) %in% keys)) cli::cli_abort("Unknown review ID outside the sample.")
  i <- match(keys, as.character(human[[id]]))
  if (is.null(outcome)) {
    choices <- setdiff(names(human), c(names(design$sample), ".review_key"))
    if (length(choices) == 1L) outcome <- choices
  }
  if (length(outcome) != 1L || !is.character(outcome) ||
        !outcome %in% names(human) || outcome %in% c(id, ".gold", ".review_key")) {
    cli::cli_abort("Choose one returned label column using {.arg outcome}.")
  }
  raw <- human[[outcome]]
  if (!is.null(dim(raw)) || !is.atomic(raw)) cli::cli_abort("Supply scalar review outcomes.")
  if (!is.null(positive)) {
    foundry_check_character_scalar(positive, "positive")
    if (!is.character(raw) && !is.factor(raw)) cli::cli_abort("Use positive for categorical labels.")
    raw <- as.character(raw) == positive
  }
  if ((!is.numeric(raw) && !is.logical(raw)) || any(is.infinite(raw) | is.nan(raw))) {
    cli::cli_abort("Use finite numeric or logical outcomes, or set {.arg positive} for a category.")
  }
  y <- as.numeric(raw[i])
  psu <- if (is.null(design$record[["cluster"]])) keys else w$psu
  tibble::tibble(key = keys, stratum = w$stratum, psu = psu, weight = w$weight,
                 absent = is.na(i), complete = !is.na(y), y = y)
}


#' Account for incomplete human reviews
#'
#' Align returns to the entire draw. A missing row is absent. A returned
#' row with a missing outcome is unresolved. The sensitivity range sets all
#' missing outcomes to the lower or upper bound and normalizes by the sum of
#' the original sample weights. It describes possible weighted sample means,
#' with no allowance for sampling uncertainty.
#'
#' @param design Original [foundry_gold_design()] including all sampled rows.
#' @param human Returned reviews with unique original IDs. Rows can be absent.
#' @param outcome Name of the human label column. Omit for one new label.
#' @param adjust_by Character vector of pre-review columns on the original
#'   sample. Cross these with the sampling strata. Use `character()` to
#'   adjust within strata alone. The default `NULL` only reports omissions
#'   and sensitivity. Each response cell must have at least one respondent
#'   to compute the adjusted mean. Within a cell assume respondents represent
#'   all sampled rows after accounting for their design weights.
#' @param bounds Two finite ordered limits chosen before reviewing outcomes.
#'   Logical and categorical indicators default to zero and one. Supply
#'   bounds for numeric outcomes to get a sensitivity range.
#' @param positive Optional category to encode as one versus all other
#'   nonmissing categories. Check label spelling against the codebook.
#' @return A list with a summary, response cells, and private per-ID weights.
#'   Respondents receive their sampling weight divided by their cell's
#'   weighted completion rate. No adjusted weights are returned when overlap
#'   fails. Adjusted means are descriptive. Do not substitute these weights
#'   for the sampling design in corrected inference.
#' @export
#' @examples
#' tasks <- data.frame(id = 1:12, sector = rep(c("A", "B"), 6))
#' d <- foundry_gold_design(tasks, 8, sector, seed = 17)
#' h <- d$sample[-1, ]
#' h$help <- h$id > 5
#' h$help[2] <- NA
#' foundry_nonresponse(d, h, "help", adjust_by = "sector")$summary
foundry_nonresponse <- function(design, human, outcome = NULL, adjust_by = NULL,
                                bounds = NULL, positive = NULL) {
  x <- response_frame(design, human, outcome, positive)
  if (is.null(outcome)) {
    outcome <- setdiff(names(human), c(names(design$sample), ".review_key"))
  }
  if (is.null(bounds) && (is.logical(human[[outcome]]) || !is.null(positive))) bounds <- c(0, 1)
  ok <- x$complete
  if (!is.null(bounds) && (!is.numeric(bounds) || length(bounds) != 2L ||
                             any(!is.finite(bounds)) || bounds[1] >= bounds[2] ||
                             any(x$y[ok] < bounds[1] | x$y[ok] > bounds[2]))) {
    cli::cli_abort("Specify increasing finite bounds containing all observed outcomes.")
  }
  adjust <- !is.null(adjust_by)
  if (adjust && (!is.character(adjust_by) || anyDuplicated(adjust_by) ||
                   !all(adjust_by %in% names(design$sample)) ||
                   any(adjust_by %in% c(outcome, ".gold", design$record$id_col)))) {
    cli::cli_abort("Use distinct pre-review sample columns for adjustment.")
  }
  fields <- list(x$stratum)
  for (key in adjust_by) {
    col <- design$sample[[key]]
    if (!is.atomic(col) || !is.null(dim(col)) || anyNA(col) || any(!nzchar(trimws(as.character(col))))) {
      cli::cli_abort("Adjustment columns must be complete.")
    }
    fields[[length(fields) + 1L]] <- match(col, unique(col))
  }
  # Integer codes keep labels containing separators in distinct cells.
  fields[[1]] <- match(x$stratum, unique(x$stratum))
  index <- do.call(paste, fields)
  cells <- match(index, unique(index))
  sets <- split(seq_len(nrow(x)), cells)
  tab <- dplyr::bind_rows(lapply(sets, function(j) {
    w <- x$weight[j]
    r <- ok[j]
    tibble::tibble(cell = cells[j[1]], stratum = x$stratum[j[1]], sampled = length(j),
                   completed = sum(r), absent = sum(x$absent[j]), unresolved = sum(!r & !x$absent[j]),
                   response_rate = sum(w[r]) / sum(w))
  }))
  for (key in adjust_by) {
    tab[[paste0("by_", key)]] <- design$sample[[key]][match(tab$cell, cells)]
  }
  unsampled <- any(design$record$selected == 0)
  overlap <- !unsampled && all(tab$completed > 0)
  w <- x$weight
  adjusted <- rep(NA_real_, length(w))
  if (adjust && overlap) adjusted[ok] <- w[ok] / tab$response_rate[cells[ok]]
  mean_at <- function(bound) {
    if (is.null(bounds)) return(NA_real_)
    (sum(w[ok] * x$y[ok]) + sum(w[!ok]) * bound) / sum(w)
  }
  summary <- tibble::tibble(
    sampled = length(w), completed = sum(ok), absent = sum(x$absent),
    unresolved = sum(!ok & !x$absent), response_rate = sum(w[ok]) / sum(w),
    respondent_mean = if (any(ok)) stats::weighted.mean(x$y[ok], w[ok]) else NA_real_,
    lower = mean_at(bounds[1]), upper = mean_at(bounds[2]), overlap = overlap,
    adjusted_mean = if (adjust && overlap) stats::weighted.mean(x$y[ok], adjusted[ok]) else NA_real_,
    diagnostic = if (unsampled) {
      "Unsampled strata preclude population inference."
    } else if (!overlap) {
      "Collect reviews in empty response cells."
    } else if (any(tab$completed < 2)) {
      "Some cells have only one respondent."
    } else {
      NA_character_
    }
  )
  weights <- tibble::tibble(id = x$key, cell = cells, responded = ok, weight = w, adjusted = adjusted)
  weights$id <- design$sample[[design$record$id_col[1]]]
  list(summary = summary, cells = tab, weights = weights)
}
