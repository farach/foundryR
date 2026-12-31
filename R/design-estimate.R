review_critical <- function(conf, df = Inf) {
  stats::qt((1 - conf) / 2, df = df, lower.tail = FALSE)
}


cluster_df <- function(record) {
  if (is.null(record[["clusters"]])) return(Inf)
  df <- sum((record$drawn - 1)[record$drawn < record$clusters])
  if (df > 0) df else Inf
}


sampling_counts <- function(record) {
  size <- record[["clusters"]] %||% record$population
  drawn <- record[["drawn"]] %||% record$selected
  list(size = size, drawn = drawn, probability = drawn / size)
}


check_review_variance <- function(record, units) {
  if (sum(record$population) != units || any(record$selected == 0)) {
    cli::cli_abort("Every population stratum needs reviews. Check population sizes and allocation.")
  }
  counts <- sampling_counts(record)
  if (any(counts$drawn < 2 & counts$drawn < counts$size)) {
    cli::cli_abort("Each non-census stratum needs at least two reviews or two sampled clusters.")
  }
  if (!requireNamespace("survey", quietly = TRUE)) {
    cli::cli_abort("Install the optional {.pkg survey} package for finite-population estimates.")
  }
}


membership_hash <- function(record, group) {
  key <- list(record$method, record$stratum, record$population, record$selected, record$probability, group)
  if (!is.null(record[["cluster"]])) {
    key <- c(key, list(record$cluster, record$clusters, record$drawn,
                       record$frame_sha256, attr(record, "psu")))
  }
  digest::digest(key, algo = "sha256", serializeVersion = 2L)
}


#' Recover sampling probabilities for a private human review
#'
#' Uses the realized stratum sizes before nonresponse. Keep these data
#' separate from the blinded review files. For stratified designs made
#' before 1.5.0, repeat the draw with the original row order and seed.
#' @param design A [foundry_gold_design()] result with an ID column.
#' @return A tibble with the sampled ID, stratum, population and sample
#'   counts, inclusion probability and inverse probability weight. Cluster
#'   designs also return the private cluster ID (`psu`) and cluster counts.
#' @export
#' @examples
#' tasks <- data.frame(id = 1:12, sector = rep(c("A", "B"), c(8, 4)))
#' d <- foundry_gold_design(tasks, 6, sector, seed = 9, allocation = c(A = 3, B = 3))
#' foundry_review_weights(d)
foundry_review_weights <- function(design) {
  if (!inherits(design, "foundry_gold_design") ||
        !identical(attr(design$sample, "gold_design"), design$record)) {
    cli::cli_abort("Supply an intact review design.")
  }
  id <- design$record[["id_col"]][1]
  if (is.null(id)) cli::cli_abort("Recreate the design with an explicit ID.")
  review_check(design$sample, id)
  x <- review_weights(design$record, design$sample[[id]])
  if (id %in% names(x)) cli::cli_abort("Rename the ID to avoid a weight column name.")
  data <- design$sample[id]
  dplyr::bind_cols(data, x)
}


review_weights <- function(record, ids) {
  if (is.null(record)) cli::cli_abort("Supply reviews with a recorded sampling design.")
  review_verify(record, review_hash(ids))
  if (identical(record$method, "simple random")) {
    k <- rep(1L, length(ids))
  } else {
    group <- attr(record, "membership")
    if (is.null(group) || is.null(record[["membership_sha256"]])) {
      cli::cli_abort("Recreate the stratified design to record per-ID stratum membership.")
    }
    k <- unname(group[as.character(ids)])
  }
  if (anyNA(k) || any(tabulate(k, nrow(record)) != record$selected) ||
        any(record$population < record$selected) || any(record$population < 1)) {
    cli::cli_abort("Invalid allocation for the reviewed IDs.")
  }
  counts <- sampling_counts(record)
  probability <- counts$probability[k]
  out <- tibble::tibble(stratum = record$stratum[k], population = record$population[k],
                        selected = record$selected[k], probability = probability, weight = 1 / probability)
  if (!is.null(record[["cluster"]])) {
    out$psu <- unname(attr(record, "psu")[as.character(ids)])
    out$clusters <- counts$size[k]
    out$drawn <- counts$drawn[k]
  }
  out
}


difference_estimate <- function(dat, info, reviewed, conf) {
  record <- info$gold
  sampling <- review_survey(record, dat[[info$id_col]][reviewed], nrow(dat))
  truth <- dat$Y[reviewed]
  census <- all(reviewed)
  # A fully enumerated frame has neither sampling error nor a variance to fit.
  if (census) {
    human <- estimate <- mean(truth)
    se <- human_se <- 0
  } else {
    # With unequal cluster sizes the sum of weights is random. Divide by
    # the known frame size, including for the human-only reference.
    scores <- cbind(truth, truth - dat$f[reviewed]) / nrow(dat)
    totals <- colSums(scores * sampling$weights)
    human <- unname(totals[1])
    estimate <- mean(dat$f) + unname(totals[2])
    errors <- sqrt(diag(review_covariance(sampling, scores)))
    human_se <- errors[1]
    se <- errors[2]
    if (!is.finite(se) || se <= 0) {
      cli::cli_abort("No residual variance detected. Increase reviews before estimating an interval.")
    }
  }
  notes <- c(
    if (census) "Full census. No sampling uncertainty.",
    if (any(sampling_counts(record)$drawn < 30 & record$selected < record$population)) "Small non-census stratum.",
    if (!census && info$binary && min(sum(truth == 0), sum(truth == 1)) < 10) {
      "Fewer than ten reviews in one class."
    },
    if (info$n_incomplete) "Predictions include units with missing ratings.",
    if (!census && human_se == 0) "No estimated sampling variance in the human-only mean."
  )
  width <- review_critical(conf, sampling$df) * se
  out <- tibble::tibble(
    outcome = info$outcome, method = "difference", estimate = estimate,
    std.error = se, conf.low = estimate - width, conf.high = estimate + width,
    conf = conf, lambda = 1, model_mean = mean(dat$f), human_mean = human,
    model_se = 0, human_se = human_se, n_labeled = sum(reviewed), n_unlabeled = sum(!reviewed),
    n_unstable = sum(!dat$.stable), n_incomplete = info$n_incomplete, n_used = nrow(dat),
    collapse = info$collapse, positive = info$positive %||% NA_character_, threshold = info$threshold,
    diagnostic = if (length(notes)) paste(notes, collapse = " ") else NA_character_
  )
  info$survey_version <- as.character(utils::packageVersion("survey"))
  attr(out, "foundry_ipd") <- info
  class(out) <- c("foundry_estimate", class(out))
  out
}
