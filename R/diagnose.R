#' Check a human review before fitting a model
#'
#' Inspect the whole sample and optional population groups. Use these
#' screens to plan additional independent reviews. Counts alone cannot
#' guarantee a reliable interval. Resolve missing ratings and retain the
#' original probability design when collecting further labels.
#'
#' @inheritParams foundry_nonresponse
#' @param group_by Optional bare or quoted name of a grouping variable.
#' @param data Optional full population with the original ID and group.
#'   Supply it to include groups with no sampled rows. Otherwise only
#'   groups in the drawn sample can appear.
#' @return One tibble row overall and one per group. `independent` counts
#'   responding primary sampling units. `effective_n` is the squared sum of
#'   responding row weights divided by the sum of squared weights. It measures
#'   weight dispersion only and ignores clustering and sampling fractions.
#'   `max_weight_ratio` compares the largest to the smallest respondent
#'   weight. Binary counts apply to observed zero-one outcomes. Flags use
#'   screening thresholds of 10 per class, 30 sampling units, a weight ratio
#'   above 10 or effective size below half the number of responses.
#' @export
#' @examples
#' jobs <- data.frame(id = 1:40, office = rep(0:1, 20))
#' d <- foundry_gold_design(jobs, 20, seed = 12)
#' h <- d$sample
#' h$help <- h$id %% 5 == 0
#' foundry_diagnose(d, h, "help", group_by = office, data = jobs)
foundry_diagnose <- function(design, human, outcome = NULL, group_by = NULL,
                             data = NULL, positive = NULL) {
  x <- response_frame(design, human, outcome, positive)
  group <- rlang::enexpr(group_by)
  record <- design$record
  counts <- sampling_counts(record)
  strata <- record$stratum[counts$drawn < 2 & counts$drawn < counts$size]
  binary <- all(x$y[x$complete] %in% 0:1)
  report_group <- function(j, label = NA_character_) {
    done <- j[x$complete[j]]
    y <- x$y[done]
    w <- x$weight[done]
    m <- length(done)
    n <- length(unique(x$psu[done]))
    effective <- if (m) sum(w)^2 / sum(w^2) else 0
    ratio <- if (m) max(w) / min(w) else NA_real_
    notes <- c(
      if (!m) "Collect reviews. No completed labels.",
      if (length(j) > m) "Resolve missing reviews or inspect nonresponse.",
      if (any(counts$drawn == 0)) "Sample all strata before population inference.",
      if (any(x$stratum[j] %in% strata)) "Draw at least two sampling units per non-census stratum.",
      if (m && length(unique(y)) == 1L) "No outcome variation. Check regression feasibility.",
      if (m && binary && min(sum(y == 0), sum(y == 1)) < 10) "Fewer than ten reviews in one class.",
      if (m && n < 30 && any(w > 1)) "Few independent units. Increase reviews before relying on intervals.",
      if (m && (ratio > 10 || effective < m / 2)) "Uneven weights. Inspect the allocation."
    )
    tibble::tibble(group = label, sampled = length(j), completed = m, missing = length(j) - m,
                   events = if (binary) sum(y == 1) else NA_integer_,
                   nonevents = if (binary) sum(y == 0) else NA_integer_, independent = n,
                   effective_n = effective, max_weight_ratio = ratio,
                   diagnostic = if (length(notes)) paste(notes, collapse = " ") else NA_character_)
  }
  overall <- report_group(seq_len(nrow(x)))
  if (is.null(group)) {
    if (!is.null(data)) cli::cli_abort("Use {.arg data} with {.arg group_by}.")
    return(overall)
  }
  key <- rlang::as_name(group)
  id <- record$id_col[1]
  if (is.null(data)) {
    data <- design$sample
  } else {
    if (!is.data.frame(data) || !id %in% names(data) || anyDuplicated(names(data)) ||
          !identical(review_hash(data[[id]]), record$population_sha256[1])) {
      cli::cli_abort("Group data must match the population IDs.")
    }
    foundry_check_ids(data[[id]])
  }
  g <- data[[key]]
  if (is.null(g) || key == id || !is.atomic(g) || !is.null(dim(g)) || anyNA(g) ||
        any(!nzchar(trimws(as.character(g)))) || anyDuplicated(as.character(unique(g)))) {
    cli::cli_abort("Supply a group column with distinct nonmissing labels.")
  }
  labels <- as.character(g)
  sampled <- labels[match(x$key, as.character(data[[id]]))]
  dplyr::bind_rows(overall, lapply(unique(labels), function(k) report_group(which(sampled == k), k)))
}
