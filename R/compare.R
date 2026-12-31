#' Compare completed annotation runs on the same units
#'
#' Compares unique modes on the same IDs and text hashes. Each run may use
#' a different deployment, prompt or replication count. Check that all
#' codebooks measure the same construct. An imported review can be reused
#' across prompts with matching label definitions here. Keep the evaluation
#' sample separate from any prompt selection or tuning.
#'
#' @param ... At least two uniquely named [foundry_annotate()] results.
#' @inheritParams foundry_reliability
#' @return A `foundry_comparison` list. `summary` includes within-run alpha,
#'   accuracy on available reviews, stability and estimated USD per 1,000
#'   units at each run's supplied rates. Cost assumes all planned ratings
#'   are purchased afresh using observed token counts, including cached or
#'   shared ratings. It is missing for incomplete usage or failed ratings.
#'   `pairs` reports nominal alpha and agreement between runs and the first
#'   minus second accuracy on jointly resolved reviews. Percentile limits
#'   resample those reviews in pairs, conditional on these runs. No adjustment
#'   is made for multiple comparisons. See `interval_note` when limits
#'   are missing. With `weighted = FALSE`, paired intervals require
#'   independent simple random reviews and variation in paired differences.
#'   With `weighted = TRUE`, paired accuracy uses a design-weighted mean
#'   difference and linearized interval on jointly resolved cases. Cluster
#'   designs use a t critical value as in [foundry_estimate()].
#'   Bootstrap settings still apply to alpha. Costs cover the full frame.
#' @export
#' @examples
#' demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
#' cmp <- foundry_compare(first = demo$a, second = demo$b, human = demo$human,
#'                        boot = 100, seed = 14)
#' cmp$pairs
foundry_compare <- function(..., human = NULL, by = NULL, boot = 1000L,
                            conf = 0.95, seed = NULL, threshold = 0.8, design = NULL, weighted = FALSE) {
  runs <- list(...)
  labels <- names(runs)
  if (length(runs) < 2L || is.null(labels)) cli::cli_abort("Supply at least two named runs.")
  foundry_check_ids(labels, "runs")
  boot <- measurement_integer(boot, "boot", 0)
  if (boot || !is.null(seed)) seed <- measurement_seed(seed)
  groups <- lapply(runs, measurement_groups)
  first <- groups[[1]]
  id <- first$meta$id_col
  keys <- as.character(runs[[1]][[id]][first$first])
  hashes <- runs[[1]]$.text_hash[first$first]
  fields <- by %||% first$fields
  if (!is.null(by)) foundry_check_character_scalar(by, "by")
  if (!is.null(human)) {
    book <- attr(human, "codebook_hash")
    if (!is.null(book) && !any(vapply(groups, function(g) identical(g$book$hash, book), logical(1)))) {
      cli::cli_abort("No run shares the review codebook.")
    }
    if (!is.null(by) && !by %in% names(human)) cli::cli_abort("Missing human label for {.field {by}}.")
    # The common labels are deliberately reused when testing alternative prompts.
    attr(human, "codebook_hash") <- NULL
    foundry_gold_join(runs[[1]], human)
  }
  sampling <- validation_sample(runs[[1]], human, design, weighted)
  record <- attr(human, "gold_design")
  stratified <- !is.null(record) && any(record$method != "simple random")
  if (stratified && !weighted) {
    cli::cli_warn("Stratified reviews give unweighted descriptions only. Accuracy intervals are omitted.")
  }
  ratings <- summaries <- list()
  for (i in seq_along(runs)) {
    g <- groups[[i]]
    ann <- runs[[i]]
    m <- g$meta
    if (!identical(m$id_col, id) || length(g$rows) != m$units ||
          any(lengths(g$rows) != m$reps) || m$units != length(keys)) {
      cli::cli_abort("Supply complete runs on the same IDs.")
    }
    index <- match(keys, as.character(ann[[id]][g$first]))
    if (anyNA(index) || !identical(hashes, ann$.text_hash[g$first][index])) {
      cli::cli_abort("Runs must have matching IDs and source texts.")
    }
    if (is.null(by) && !setequal(g$fields, fields)) cli::cli_abort("Choose a common label with {.arg by}.")
    for (field in fields) {
      a <- first$book$schema$properties[[field]]
      b <- g$book$schema$properties[[field]]
      if (is.null(a) || is.null(b) || !identical(a$type, b$type) || !identical(a$enum, b$enum)) {
        cli::cli_abort("Incompatible label definitions for {.field {field}}.")
      }
    }
    rel <- foundry_reliability(ann, human, by = by, boot = boot, conf = conf,
                               seed = seed, threshold = threshold, weighted = weighted)
    votes <- foundry_consensus(ann, threshold = threshold)
    ratings[[i]] <- votes[index, fields, drop = FALSE]
    cost <- NA_real_
    if (all(c(".prompt_tokens", ".completion_tokens", ".error") %in% names(ann)) &&
          !is.null(m$rates) && isFALSE(any(ann$.error))) {
      cost <- (sum(ann$.prompt_tokens) * m$rates[["input"]] +
                 sum(ann$.completion_tokens) * m$rates[["output"]]) * 1000 / m$units
    }
    summaries[[i]] <- tibble::tibble(
      run = labels[i], deployment = m$model, model = observed_id(m, ".model") %||% NA_character_,
      model_version = observed_id(m, ".model_version") %||% NA_character_,
      codebook_hash = g$book$hash, reps = m$reps, usd_per_1000 = cost,
      resolved = rel$summary$units - rel$summary$unresolved,
      rel$summary
    )
  }
  pairs <- utils::combn(seq_along(runs), 2L, simplify = FALSE)
  comparisons <- lapply(fields, function(field) {
    truth <- rep(NA, length(keys))
    if (field %in% names(human)) {
      truth <- human[[field]][match(keys, as.character(human[[id]]))]
      if (is.factor(truth)) truth <- as.character(truth)
    }
    dplyr::bind_rows(lapply(pairs, function(pair) {
      a <- ratings[[pair[1]]][[field]]
      b <- ratings[[pair[2]]][[field]]
      result <- matched_metrics(a, b, truth, field, labels[pair], boot, conf, seed, stratified || weighted)
      if (weighted) {
        idx <- match(as.character(human[[id]]), keys)
        diff <- ((a == truth) - (b == truth))[idx]
        missing <- anyNA(truth[idx])
        stats <- review_ratio(sampling, diff, !is.na(diff), conf, missing)
        result$raw_accuracy_diff <- result$accuracy_diff
        result$accuracy_diff <- stats[[1]]
        result$std.error <- stats[[2]]
        result$lower <- stats[[3]]
        result$upper <- stats[[4]]
        result$interval_note <- if (missing) {
          "Missing human reviews."
        } else if (is.na(stats[2])) {
          "Insufficient paired variation."
        } else {
          "Design-weighted interval."
        }
      }
      result
    }))
  })
  output <- list(summary = dplyr::bind_rows(summaries), pairs = dplyr::bind_rows(comparisons),
                 boot = boot, conf = conf, seed = seed, threshold = threshold)
  if (weighted) output$weighted <- TRUE
  structure(output, class = "foundry_comparison")
}


matched_metrics <- function(a, b, truth, field, labels, boot, conf, seed, stratified) {
  ok <- !is.na(a) & !is.na(b)
  keep <- ok & !is.na(truth)
  delta <- ((a == truth) - (b == truth))[keep]
  n <- length(delta)
  limits <- rep(NA_real_, 2L)
  reason <- if (stratified) {
    "Stratified sample. Descriptive only."
  } else if (!boot) {
    "Bootstrap disabled."
  } else if (n < 2L) {
    "Insufficient matched reviews."
  } else if (length(unique(delta)) == 1L) {
    "No variation in paired accuracy differences."
  } else {
    NA_character_
  }
  if (is.na(reason)) {
    draws <- withr::with_seed(seed, replicate(boot, mean(delta[sample.int(n, n, replace = TRUE)])))
    limits <- stats::quantile(draws, c(1 - conf, 1 + conf) / 2, names = FALSE)
  }
  ratings <- c(a, b)
  codes <- match(ratings, unique(ratings[!is.na(ratings)]))
  stat <- measurement_alpha(codes, rep(seq_along(a), 2L), length(a), "nominal", boot, conf, seed)
  tibble::tibble(
    field = field, first = labels[1], second = labels[2], paired = sum(ok),
    agreement = if (any(ok)) mean(a[ok] == b[ok]) else NA_real_,
    alpha = stat$value, alpha_lower = stat$limits[1], alpha_upper = stat$limits[2],
    compared = n, accuracy_diff = if (n) mean(delta) else NA_real_,
    lower = limits[1], upper = limits[2], interval_note = reason
  )
}


#' @export
print.foundry_comparison <- function(x, ..., width = Inf) {
  cat("Paired comparisons (accuracy difference = first minus second)\n")
  print(x$pairs, ..., width = width)
  invisible(x)
}
