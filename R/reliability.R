#' Measure repeatability and compare consensus with human labels
#'
#' Krippendorff's alpha uses all units with at least two observed ratings.
#' Ordinal distances use cumulative category frequencies in codebook order,
#' or increasing numeric order. Percentile confidence limits resample whole
#' units, recomputing distances in each draw. The interval excludes undefined
#' draws. Unanimity and stability use *all* planned units as the denominator.
#'
#' Human comparisons use the unique modal label, including unstable modes.
#' Unresolved labels and missing reviews are excluded from the comparison,
#' with denominators reported. Kappa is unweighted. Class metrics use
#' one-versus-rest counts. Repeated model agreement alone cannot establish
#' validity against human judgments.
#'
#' @param ann Original replicate rows from [foundry_annotate()].
#' @param human Optional human labels keyed by the same ID as `ann`, as in
#'   [foundry_gold_join()].
#' @param by Optional character name of one codebook field to analyze.
#' @param level Nominal or ordinal measurement.
#' @param boot Number of bootstrap draws. Use zero to skip intervals or
#'   at least two. Inspect `valid_draws`. An alpha interval requires at least
#'   two finite draws. Use many more for a stable percentile interval.
#' @param conf Confidence level strictly between zero and one.
#' @param seed Optional integer seed for resampling units.
#' @param threshold Stability threshold as in [foundry_consensus()].
#' @param group_by Optional bare or quoted name of a group column. Every
#'   unit must have one group shared by all its replicates.
#' @param data Optional population table containing this column and the
#'   annotation ID exactly once per unit. Otherwise use a column in `ann`.
#'   Grouped results include resolution, review and comparison coverage
#'   as fractions of all units in the group. Accuracy describes resolved
#'   reviews without design weights. Groups with fewer than 30 comparisons
#'   are flagged for inspection. Empty comparisons have a zero-count row.
#' @param design Optional [foundry_gold_design()] to cross-check against
#'   the design retained by `human` when weighting.
#' @param weighted Use inverse selection probabilities from the recorded
#'   review. The default is descriptive. With weighting, accuracy, kappa
#'   and class rates describe reviewed cases with resolved predictions.
#'   Raw counts remain alongside estimated population totals. The optional
#'   survey package provides linearized ratio standard errors. Pointwise
#'   limits use a t critical value for cluster samples and a normal critical
#'   value otherwise. They are omitted for missing reviews or insufficient variation
#'   outside a census. No adjustment is made for nonresponse. `npv` is
#'   negative predictive value. Alpha still describes all replicate ratings.
#' @return A `foundry_reliability` list with `summary`, `per_class` and
#'   `confusion` tibbles and resampling metadata. Undefined statistics are NA.
#'   The summary counts unresolved modal predictions across all units,
#'   missing reviews within the review set, and observed reviews excluded
#'   from comparisons because the prediction was unresolved.
#' @importFrom rlang .data
#' @references Krippendorff, K. (2011). Computing Krippendorff's
#'   Alpha-Reliability. Cohen, J. (1960). A coefficient of agreement
#'   for nominal scales. Educational and Psychological Measurement, 20, 37-46.
#' @export
#' @examples
#' demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
#' tasks <- demo$tasks
#' tasks$sector <- rep(c("A", "B"), c(90, 30))
#' foundry_reliability(demo$a, demo$human, group_by = sector,
#'                     data = tasks, boot = 20, seed = 14)$summary
#' \dontrun{
#' rel <- foundry_reliability(ann, human = human, boot = 500, seed = 12)
#' rel$confusion
#' report(rel)
#' }
foundry_reliability <- function(ann, human = NULL, by = NULL,
                                level = c("nominal", "ordinal"), boot = 1000L,
                                conf = 0.95, seed = NULL, threshold = 0.8,
                                group_by = NULL, data = NULL, design = NULL, weighted = FALSE) {
  g <- measurement_groups(ann)
  level <- match.arg(level)
  boot <- measurement_integer(boot, "boot", 0)
  if (boot == 1L) cli::cli_abort("Use zero or at least two bootstrap draws.")
  measurement_number(conf, "conf", 0, 1)
  if (conf == 0 || conf == 1) cli::cli_abort("Use a confidence level strictly between 0 and 1.")
  measurement_number(threshold, "threshold", 0, 1)
  fields <- g$fields
  if (!is.null(by)) {
    foundry_check_character_scalar(by, "by")
    if (!by %in% fields) cli::cli_abort("Unknown label {.field {by}}.")
    fields <- by
  }
  if (length(g$rows) != g$meta$units || any(lengths(g$rows) != g$meta$reps)) {
    cli::cli_abort("Supply the full annotation, including failed ratings.")
  }
  joined <- if (!is.null(human)) foundry_gold_join(ann, human)
  if (boot || !is.null(seed)) seed <- measurement_seed(seed)
  sampling <- validation_sample(ann, human, design, weighted)
  group <- rlang::enexpr(group_by)
  if (is.null(group) && !is.null(data)) cli::cli_abort("Specify {.arg group_by} with {.arg data}.")
  tables <- if (is.null(group)) {
    reliability_tables(ann, human, joined, g, fields, level, boot, conf, seed, threshold)
  } else {
    subgroup_tables(ann, human, joined, g, fields, level, boot, conf, seed, threshold,
                    rlang::as_name(group), data)
  }
  if (weighted) tables <- weighted_validation(tables, ann, human, g, sampling, conf, threshold)
  structure(c(tables, list(
    level = level, boot = boot, conf = conf,
    seed = seed, threshold = threshold, run = annotation_signature(ann),
    gold = attr(human, "gold_design"), n_human = nrow(human),
    sample_hash = if (!is.null(human)) review_hash(human[[g$meta$id_col]]),
    reviews = review_signatures(human, g$meta$id_col, fields)
  )), class = "foundry_reliability")
}


reliability_tables <- function(ann, human, joined, g, fields, level, boot, conf, seed, threshold,
                               grouped = FALSE) {
  summaries <- classes <- matrices <- agreements <- list()
  for (field in fields) {
    x <- ann[[field]]
    spec <- g$book$schema$properties[[field]]
    if (level == "ordinal" && is.character(x) && is.null(spec$enum)) {
      cli::cli_abort("Ordinal strings require a codebook enum in rank order.")
    }
    vote <- measurement_vote(x, g, threshold)
    truth <- rep(NA, length(vote$values))
    if (!is.null(human) && field %in% names(human)) {
      truth <- joined[[paste0(field, "_human")]][g$first]
    }
    categories <- if (!is.null(spec$enum)) {
      unique(unlist(spec$enum, use.names = FALSE))
    } else if (is.logical(x)) {
      c(FALSE, TRUE)
    } else {
      sort(unique(c(x, truth)), na.last = NA)
    }
    stat <- measurement_alpha(match(x, categories), g$index, length(g$rows),
                              level, boot, conf, seed)
    if (is.na(stat$value) && !grouped) {
      cli::cli_warn("Alpha undefined for {.field {field}}. Need paired ratings and variation.")
    }
    cmp <- measurement_compare(field, vote$values, truth, categories)
    summaries[[field]] <- tibble::tibble(
      field = field, units = length(g$rows), paired = stat$paired, alpha = stat$value,
      lower = stat$limits[1], upper = stat$limits[2], valid_draws = stat$valid,
      pct_unanimous = 100 * mean(vote$agreement == 1), unstable = sum(!vote$stable),
      unresolved = sum(is.na(vote$values)), reviewed = sum(!is.na(truth)),
      missing_reviews = (nrow(human) %||% 0L) - sum(!is.na(truth)),
      excluded = sum(!is.na(truth)) - cmp$n,
      compared = cmp$n, accuracy = cmp$accuracy, kappa = cmp$kappa
    )
    if (grouped && !cmp$n) {
      cmp$classes <- tibble::tibble(
        field = field, label = if (length(categories)) as.character(categories) else NA_character_, support = 0L,
        precision = NA_real_, recall = NA_real_, sensitivity = NA_real_, specificity = NA_real_
      )
      cmp$confusion <- tibble::tibble(field = field, predicted = NA_character_, human = NA_character_, n = 0L)
    }
    classes[[field]] <- cmp$classes
    matrices[[field]] <- cmp$confusion
    agreements[[field]] <- vote$agreement
  }
  list(summary = dplyr::bind_rows(summaries), per_class = dplyr::bind_rows(classes),
       confusion = dplyr::bind_rows(matrices), agreement = agreements)
}


measurement_alpha <- function(code, unit, units, level, boot, conf, seed) {
  count <- tabulate(unit[!is.na(code)], nbins = units)
  paired <- sum(count >= 2L)
  result <- list(value = NA_real_, paired = paired, valid = 0L, limits = rep(NA_real_, 2))
  use <- !is.na(code) & count[unit] >= 2L
  if (!any(use)) return(result)
  ids <- unit[use]
  categories <- sort(unique(code[use]))
  if (length(categories) < 2L) return(result)
  k <- match(code[use], categories)
  n <- as.double(count[ids])
  if (level == "nominal") {
    # Number of other coders differing from each observed coder.
    pair <- match((as.double(ids) - 1) * length(categories) + k,
                  unique((as.double(ids) - 1) * length(categories) + k))
    disagree <- (n - tabulate(pair)[pair]) / (n - 1)
  }
  alpha <- function(weights) {
    w <- weights[ids]
    totals <- as.numeric(rowsum(w, k))
    total <- sum(totals)
    if (total < 2 || sum(totals > 0) < 2L) return(NA_real_)
    if (level == "nominal") {
      observed <- sum(w * disagree)
      expected <- total^2 - sum(totals^2)
    } else {
      # Squared distances between midranks give ordinal disagreement.
      mid <- cumsum(totals) - totals / 2
      rank <- mid[k]
      sums <- as.numeric(rowsum(rank, ids))
      deviation <- rank - sums[match(ids, sort(unique(ids)))] / n
      observed <- sum(w * 2 * n * deviation^2 / (n - 1))
      expected <- 2 * total * sum(totals * (mid - total / 2)^2)
    }
    1 - observed * (total - 1) / expected
  }
  result$value <- alpha(rep(1, units))
  if (boot) {
    draws <- withr::with_seed(seed, replicate(boot, {
      alpha(as.double(tabulate(sample.int(units, units, replace = TRUE), nbins = units)))
    }))
    draws <- draws[is.finite(draws)]
    result$valid <- length(draws)
    if (length(draws) >= 2L) {
      result$limits <- stats::quantile(draws, c(1 - conf, 1 + conf) / 2, names = FALSE)
    }
  }
  result
}


measurement_compare <- function(field, predicted, human, categories) {
  ok <- !is.na(predicted) & !is.na(human)
  n <- sum(ok)
  if (!n) return(list(n = 0L, accuracy = NA_real_, kappa = NA_real_))
  p <- as.character(predicted[ok])
  y <- as.character(human[ok])
  labels <- as.character(categories)
  kappa <- foundry_cohen_kappa(p, y, labels)
  if (!is.finite(kappa)) kappa <- NA_real_
  ratio <- function(a, b) ifelse(b == 0, NA_real_, a / b)
  tp <- tabulate(match(y[p == y], labels), length(labels))
  actual <- tabulate(match(y, labels), length(labels))
  assigned <- tabulate(match(p, labels), length(labels))
  tn <- n - assigned - actual + tp
  recall <- ratio(tp, actual)
  classes <- tibble::tibble(
    field = field, label = labels, support = actual, precision = ratio(tp, assigned),
    recall = recall, sensitivity = recall, specificity = ratio(tn, n - actual)
  )
  # Long form keeps high-cardinality fields sparse. Absent cells have count zero.
  confusion <- dplyr::count(tibble::tibble(field = field, predicted = p, human = y),
                            .data$field, .data$predicted, .data$human)
  list(n = n, accuracy = mean(p == y), kappa = kappa, classes = classes, confusion = confusion)
}


#' @export
print.foundry_reliability <- function(x, ...) {
  cat("Annotation reliability (", x$level, ", ", x$boot, " bootstrap draws)\n", sep = "")
  cat(report(x), "\n", sep = "")
  invisible(x)
}


#' Render reliability results as text
#'
#' @param x A [foundry_reliability()] result.
#' @return A single character string.
#' @export
#' @examples
#' \dontrun{
#' report(foundry_reliability(ann, seed = 42))
#' }
report <- function(x) {
  if (!inherits(x, "foundry_reliability")) cli::cli_abort("Expected a reliability result.")
  paste(vapply(seq_len(nrow(x$summary)), function(i) {
    r <- x$summary[i, ]
    interval <- if (r$valid_draws >= 2L) {
      sprintf(" (%.1f%% CI %.3f to %.3f)", 100 * x$conf, r$lower, r$upper)
    } else {
      ""
    }
    level <- if (x$level == "ordinal") "Ordinal" else "Nominal"
    value <- if (is.na(r$alpha)) "undefined" else sprintf("%.3f%s", r$alpha, interval)
    text <- sprintf(paste("For %s, %d of %d units had paired ratings and %d fell short of stability criteria.",
                          "Unanimity was %.1f%%. %s alpha was %s."),
                    r$field, r$paired, r$units, r$unstable, r$pct_unanimous, level, value)
    if (is.na(r$unstable)) {
      text <- sprintf("For %s, repeatability was not assessed because only one rating was planned.", r$field)
    }
    if (r$reviewed) {
      kappa <- if (is.na(r$kappa)) "undefined" else sprintf("%.3f", r$kappa)
      if (r$compared) {
        text <- paste0(text, sprintf(paste(" We compared %d of %d reviews with modal labels.",
                                           "Accuracy was %.3f and kappa was %s."),
                                     r$compared, r$reviewed, r$accuracy, kappa))
      } else {
        text <- paste(text, "No reviewed units had a resolved modal label.")
      }
    }
    if (isTRUE(x$weighted)) text <- paste(text, "Human comparisons use inverse selection weights.")
    if (!is.null(x$group_by)) {
      text <- paste(x$group_by, r$group, "-", text,
                    sprintf("Compared %d of %d units. Accuracy describes resolved reviews.", r$compared, r$units))
      if (!is.na(r$diagnostic)) text <- paste(text, r$diagnostic)
    }
    text
  }, character(1)), collapse = " ")
}
