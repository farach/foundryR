#' Plan an independent simple random review from a pilot
#'
#' For a new fixed population of N units, the projected normal half-width
#' is z times s times sqrt(1/n - 1/N). Here s is the pilot standard
#' deviation of Y (human only) or Y minus f (difference estimator).
#' The smallest n of at least two reaching the margin is reported.
#' Zero pilot variation gives no empirical recommendation. For a hard
#' binary prediction with assumed accuracy a, the sensitivity rows use
#' the upper bound N(1-a)/(N-1) for the finite residual variance.
#'
#' Draw the pilot independently and use a representative random sample.
#' The projections assume stable variation, complete review, no clustering
#' and simple random sampling without replacement. Check rare outcomes
#' and allow for pilot uncertainty before fixing a budget. The optional
#' power is for a two-sided one-sample normal test at the recommended n,
#' with significance level 1 minus `conf`. It assumes the projected variance
#' is known. A census observes the target directly.
#'
#' @param pilot Complete pilot annotations from [foundry_annotate()].
#' @inheritParams foundry_to_ipd
#' @param population Number of distinct units in the future population.
#' @param margin Positive target half-width in outcome units.
#' @param conf Confidence level between zero and one.
#' @param accuracy Optional vector of assumed accuracies from zero to below one for
#'   hard binary predictions. These scenarios vary the error rate.
#' @param effect Optional positive departure from a fixed null mean.
#' @param review_cost,annotation_cost Optional USD per reviewed unit and
#'   per annotated unit (including all replicates). Omitted costs are unknown.
#' @return A tibble of human-only, difference and optional sensitivity
#'   scenarios with review counts, precision, costs, diagnostics and power.
#'   Human-only costs exclude annotation. No requests are sent.
#' @export
#' @examples
#' demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
#' foundry_plan(demo$a, demo$human, 10000, 0.03, accuracy = c(.8, .95),
#'              review_cost = 2, annotation_cost = .01, effect = .04)
foundry_plan <- function(pilot, human, population, margin, conf = 0.95, outcome = NULL,
                         collapse = c("majority", "mean", "unanimous"), positive = NULL,
                         threshold = 0.8, accuracy = NULL, effect = NULL,
                         review_cost = NULL, annotation_cost = NULL) {
  population <- measurement_integer(population, "population", 2)
  measurement_number(conf, "conf", 0, 1)
  measurement_number(margin, "margin", 0, .Machine$double.xmax)
  if (conf == 0 || conf == 1 || margin == 0) {
    cli::cli_abort("Use a positive {.arg margin} and {.arg conf} strictly between zero and one.")
  }
  if (!is.null(effect)) measurement_number(effect, "effect", .Machine$double.xmin, .Machine$double.xmax)
  if (!is.null(review_cost)) measurement_number(review_cost, "review_cost", 0, .Machine$double.xmax)
  if (!is.null(annotation_cost)) measurement_number(annotation_cost, "annotation_cost", 0, .Machine$double.xmax)
  collapse <- match.arg(collapse)
  dat <- measurement_data(pilot, human, outcome, collapse, positive, threshold, census = TRUE)
  info <- attr(dat, "foundry_ipd")
  if (!is.null(info$gold) && any(info$gold$method != "simple random")) {
    cli::cli_abort("Use a simple random review pilot for these projections.")
  }
  keep <- !is.na(dat$Y)
  y <- dat$Y[keep]
  f <- dat$f[keep]
  if (length(y) < 2 || anyNA(dat$f)) cli::cli_abort("Need two or more reviews and resolved pilot predictions.")
  hard <- info$binary && all(dat$f %in% 0:1)
  if (!is.null(accuracy)) {
    if (!hard || !is.numeric(accuracy) || !length(accuracy) || !is.null(dim(accuracy)) ||
          any(!is.finite(accuracy) | accuracy < 0 | accuracy >= 1)) {
      cli::cli_abort("Use {.arg accuracy} values from zero to below one with hard binary predictions.")
    }
  }
  notes <- c(
    if (length(y) < 30L) "Small pilot.",
    if (info$binary && min(sum(y == 0), sum(y == 1)) < 10) "Fewer than ten reviews in one class.",
    if (is.null(info$gold)) "Verify that pilot reviews were randomly sampled.",
    if (info$n_incomplete) "Pilot includes incomplete ratings."
  )
  variance <- c(stats::var(y), stats::var(y - f), (1 - accuracy) * population / (population - 1))
  issues <- rep(if (length(notes)) paste(notes, collapse = " ") else NA_character_, length(variance))
  flat <- !is.finite(variance) | variance <= 0
  issues[flat] <- trimws(paste("No usable pilot variation.", paste(notes, collapse = " ")))
  variance[flat] <- NA_real_
  z <- stats::qnorm((1 - conf) / 2, lower.tail = FALSE)
  required <- pmax(2, ceiling(1 / (1 / population + (margin / z)^2 / variance)))
  n <- as.integer(pmin(population, required))
  se <- sqrt(variance * (1 / n - 1 / population))
  power <- rep(NA_real_, length(n))
  if (!is.null(effect)) {
    power <- stats::pnorm(-z - effect / se) + stats::pnorm(effect / se - z)
  }
  model_cost <- rep((annotation_cost %||% NA_real_) * population, length(n))
  model_cost[1] <- 0
  review_usd <- n * (review_cost %||% NA_real_)
  out <- tibble::tibble(
    scenario = c("human", "difference", rep("accuracy bound", length(accuracy))),
    outcome = info$outcome, population = population, pilot_reviews = length(y),
    accuracy = c(NA_real_, if (hard) mean(f == y) else NA_real_, accuracy),
    sd = sqrt(variance), reviews = n, margin = margin, half_width = z * se,
    conf = conf, effect = effect %||% NA_real_, power = power,
    review_usd = review_usd, annotation_usd = model_cost, total_usd = review_usd + model_cost,
    diagnostic = issues
  )
  attr(out, "pilot_sha256") <- digest::digest(list(info$run, info$sample_hash, info$reviews), algo = "sha256")
  attr(out, "settings") <- list(collapse = collapse, positive = positive, threshold = threshold,
                                review_cost = review_cost, annotation_cost = annotation_cost)
  out
}
