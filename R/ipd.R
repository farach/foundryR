#' Prepare reviewed and unreviewed units for prediction-powered inference
#'
#' Converts the original replicate table into one observation per unit.
#' Human ratings are matched by ID. Only the selected field determines the
#' agreement flag. Split votes stay in the analysis. An unresolved vote
#' produces a missing prediction, which [foundry_estimate()] rejects.
#'
#' @param ann Complete replicate rows from [foundry_annotate()].
#' @param human A data frame with one row per reviewed ID and a complete
#'   human label for the chosen field. Omit unreviewed IDs.
#' @param outcome Character name of a codebook field. Optional for a single field.
#' @param collapse Use the unique modal label, the mean of observed numeric
#'   ratings or indicators, or require unanimity across all planned ratings.
#'   For an enum the mode is selected before conversion to an indicator.
#' @param positive For an enum, the category whose proportion is of interest.
#'   Logical labels always target `TRUE`. Numeric labels retain their scale.
#' @param threshold Stability threshold, as in [foundry_consensus()].
#' @param data Optional table of predictors with the original ID exactly once
#'   per unit. Register predictors here before fitting an external ipd
#'   regression so [foundry_provenance()] can verify both partitions.
#' @return A tibble with the original ID, numeric human outcome `Y` (missing
#'   for unreviewed units), numeric prediction `f`, `set_label` (`"labeled"`
#'   or `"unlabeled"`), agreement, stability and source metadata. Use
#'   `label = "set_label"` and a formula such as `Y - f ~ x` in `ipd::ipd()`
#'   after registering covariates by ID. No ipd installation is needed here.
#' @export
#' @examples
#' study <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
#' dat <- foundry_to_ipd(study$ann, study$human)
#' table(dat$set_label, dat$.stable)
foundry_to_ipd <- function(ann, human, outcome = NULL,
                           collapse = c("majority", "mean", "unanimous"),
                           positive = NULL, threshold = 0.8, data = NULL) {
  out <- measurement_data(ann, human, outcome, match.arg(collapse), positive, threshold)
  if (is.null(data)) return(out)
  info <- attr(out, "foundry_ipd")
  id <- info$id_col
  data <- population_rows(data, id, out[[id]])
  fields <- setdiff(names(data), id)
  if (!length(fields) || any(fields %in% names(out))) {
    cli::cli_abort("Supply covariates with distinct names separate from adapter columns.")
  }
  out[fields] <- data[fields]
  info$covariates <- fields
  info$partitions <- list(labeled = ipd_partition(out[!is.na(out$Y), ], id, fields),
                          unlabeled = ipd_partition(out[is.na(out$Y), ], id, fields))
  attr(out, "foundry_ipd") <- info
  out
}


measurement_data <- function(ann, human, outcome, collapse, positive, threshold, census = FALSE) {
  measurement_number(threshold, "threshold", 0, 1)
  g <- measurement_groups(ann)
  if (length(g$rows) != g$meta$units || any(lengths(g$rows) != g$meta$reps)) {
    cli::cli_abort("Supply the full annotation run, including failed replicate rows.")
  }
  if (is.null(outcome) && length(g$fields) == 1L) outcome <- g$fields
  if (is.null(outcome)) cli::cli_abort("Choose one codebook field with {.arg outcome}.")
  foundry_check_character_scalar(outcome, "outcome")
  if (!outcome %in% g$fields) cli::cli_abort("Unknown outcome {.field {outcome}}.")
  id <- g$meta$id_col
  if (id %in% c("Y", "f", "set_label")) {
    cli::cli_abort("The ID name {.field {id}} conflicts with an ipd column. Rename it before annotation.")
  }
  spec <- g$book$schema$properties[[outcome]]
  if (spec$type == "string") {
    if (is.null(spec$enum)) cli::cli_abort("Use a fixed enum instead of free text for inference.")
    if (!is.character(positive) || !annotation_scalar(positive, spec)) {
      cli::cli_abort("Set {.arg positive} to one of the codebook categories for {.field {outcome}}.")
    }
  } else if (!is.null(positive)) {
    cli::cli_abort("Use {.arg positive} only with an enum.")
  }
  if (!is.data.frame(human) || !outcome %in% names(human) || !id %in% names(human) ||
        anyDuplicated(names(human))) {
    cli::cli_abort("Human data must contain {.field {id}} and {.field {outcome}}.")
  }
  if (!nrow(human) || anyNA(human[[outcome]])) {
    cli::cli_abort("Supply complete human labels for reviewed IDs only.")
  }
  review_check(human, id, ann)
  joined <- foundry_gold_join(ann, human[c(id, outcome)])
  values <- ann[[outcome]]
  vote <- measurement_vote(values, g, threshold, collapse == "unanimous")
  encode <- function(x) {
    if (is.null(positive)) as.numeric(x) else as.numeric(x == positive)
  }
  prediction <- encode(vote$values)
  if (collapse == "mean") {
    scores <- encode(values)
    prediction <- vapply(g$rows, function(i) {
      x <- scores[i]
      if (all(is.na(x))) NA_real_ else mean(x, na.rm = TRUE)
    }, numeric(1))
  }
  truth <- encode(joined[[paste0(outcome, "_human")]][g$first])
  if (sum(!is.na(truth)) != nrow(human) || (!census && !anyNA(truth))) {
    cli::cli_abort("Provide a review subset with both labeled and unlabeled units.")
  }
  out <- tibble::tibble(
    id = ann[[id]][g$first], Y = truth, f = prediction,
    set_label = ifelse(is.na(truth), "unlabeled", "labeled"),
    .agreement = vote$agreement, .stable = vote$stable, .model = observed_id(g$meta, ".model") %||% NA_character_,
    .deployment = g$meta$model,
    .codebook_hash = g$book$hash
  )
  names(out)[1] <- id
  attr(out, "foundry_ipd") <- list(
    run = annotation_signature(ann), id_col = id, outcome = outcome,
    positive = positive, collapse = collapse, threshold = threshold,
    n_incomplete = sum(tabulate(g$index[is.na(values)], nbins = length(g$rows)) > 0L),
    binary = spec$type %in% c("boolean", "string"),
    sample_hash = review_hash(human[[id]]), gold = attr(human, "gold_design"),
    reviews = review_signatures(human, id, outcome),
    partitions = list(labeled = ipd_partition(out[!is.na(truth), ], id),
                      unlabeled = ipd_partition(out[is.na(truth), ], id))
  )
  out
}


#' Estimate a corrected proportion or mean from model ratings and human review
#'
#' The default fits prediction-powered inference using the optional ipd
#' package. For a fixed population see the difference method below. The
#' intercept in an intercept-only linear model estimates the mean. The
#' correction adds the weighted difference between mean predictions on
#' unreviewed and reviewed units to the human mean. PPI++ estimates the
#' weight from the data. PPI fixes it at one.
#'
#' Use independent units from one population and a random review sample
#' held out from prompt tuning. The ipd interval is asymptotic and
#' unweighted. It does not adjust for clustering, complex survey designs,
#' selection for disagreement or systematic reviewer error. For proportions,
#' results are left on their original scale even if outside zero to one.
#'
#' @inheritParams foundry_to_ipd
#' @param method `"ppi_plusplus"` for adaptive weighting or `"ppi"` for
#'   a fixed weight of one, or `"difference"` for finite-population inference.
#' @param conf Confidence level strictly between zero and one.
#' @param group_by Optional bare or quoted grouping column for the
#'   difference method. Supply one label per unit in `data` or `ann`.
#' @param data Population table with the ID and group for every unit.
#'   Each group uses its known size and the original sampling strata.
#'   Use [foundry_contrast()] for differences and [foundry_study()] to
#'   save grouped analyses. No interval is reported for unsupported groups.
#' @return One row per group when grouped. Otherwise a one-row tibble
#'   with model-only and human-only means, corrected
#'   estimate, standard error, two-sided interval, prediction weight
#'   (`lambda`), counts and settings. Supply it as `estimate` to
#'   [foundry_provenance()]. Inspect `diagnostic` for small groups (below 30),
#'   rare classes (below 10 reviews), incomplete ratings, constant predictions
#'   or missing design metadata. These are screening heuristics. `n_used`
#'   counts all units and `n_incomplete` counts units missing ratings.
#'   For `"difference"` the model mean is fixed and `model_se` is zero.
#' @details For `method = "difference"` the target is the mean in the
#'   annotated finite population. Add the design-weighted total of Y minus f
#'   divided by population size to the fixed prediction mean. The optional
#'   survey package estimates standard errors under simple random,
#'   stratified or one-stage cluster sampling
#'   without replacement, with finite population corrections. The interval
#'   uses a normal critical value, or a t critical value for clusters
#'   with degrees of freedom equal to sampled clusters minus strata,
#'   counting only non-census strata. Each non-census stratum needs at least
#'   two reviews (two clusters for cluster samples). Use a predictor fixed before
#'   selection. Only a full census warrants a zero-width interval.
#'   See [foundry_review_weights()] and [foundry_plan()].
#' @references Angelopoulos, Duchi and Zrnic (2023). PPI++: Efficient
#'   Prediction-Powered Inference. \doi{10.48550/arXiv.2311.01453}.
#' @export
#' @examples
#' \donttest{
#' if (requireNamespace("ipd", quietly = TRUE) && utils::packageVersion("ipd") >= "0.4.1") {
#'   study <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
#'   fit <- foundry_estimate(study$ann, study$human)
#'   fit[c("model_mean", "human_mean", "estimate", "conf.low", "conf.high")]
#' }
#' }
foundry_estimate <- function(ann, human, outcome = NULL,
                             collapse = c("majority", "mean", "unanimous"),
                             positive = NULL, threshold = 0.8,
                             method = c("ppi_plusplus", "ppi", "difference"), conf = 0.95,
                             group_by = NULL, data = NULL) {
  group <- rlang::enexpr(group_by)
  if (is.null(group) && !is.null(data)) cli::cli_abort("Specify {.arg group_by} with {.arg data}.")
  method <- match.arg(method)
  collapse <- match.arg(collapse)
  measurement_number(conf, "conf", 0, 1)
  if (conf == 0 || conf == 1) cli::cli_abort("Use a confidence level strictly between 0 and 1.")
  dat <- measurement_data(ann, human, outcome, collapse, positive, threshold, census = method == "difference")
  info <- attr(dat, "foundry_ipd")
  reviewed <- dat$set_label == "labeled"
  n <- sum(reviewed)
  m <- sum(!reviewed)
  if (method != "difference" && min(n, m) < 2L) {
    cli::cli_abort("Need at least two reviewed and two unreviewed units.")
  }
  if (any(!is.finite(dat$f))) {
    missing <- sum(!is.finite(dat$f))
    cli::cli_abort(c(
      "{missing} unit{?s} lack a resolved prediction. No units have been dropped.",
      "i" = "Inspect {.fn foundry_to_ipd}, retry failed ratings or use {.code collapse = 'mean'} for ties."
    ))
  }
  if (!is.null(group)) {
    if (method != "difference") cli::cli_abort("Grouped estimates require {.code method = 'difference'}.")
    key <- rlang::as_name(group)
    frame <- group_frame(ann, measurement_groups(ann), key, data)
    return(domain_estimate(dat, info, reviewed, conf, frame, key))
  }
  if (method == "difference") return(difference_estimate(dat, info, reviewed, conf))
  if (length(unique(dat$Y[reviewed])) == 1L) {
    cli::cli_abort("Human labels have no variation. Collect more reviews before fitting an interval.")
  }
  if (!is.null(info$gold)) {
    design <- info$gold
    if (sum(design$population) != nrow(dat) || sum(design$selected) != n) {
      cli::cli_abort("The review sample does not match its recorded design.")
    }
    if (any(design$method != "simple random")) {
      cli::cli_abort(c(
        "Unweighted inference does not support a stratified design or a cluster sample.",
        "i" = "For a fixed population use {.code method = 'difference'} with a recorded design."
      ))
    }
  }
  if (!ipd_available()) {
    cli::cli_abort(c(
      "Corrected estimation requires the optional {.pkg ipd} package (>= 0.4.1).",
      "i" = "Install it with {.code install.packages('ipd')} or export with {.fn foundry_to_ipd}."
    ))
  }

  fitted <- measurement_fit(dat, method, conf)
  result <- fitted$result
  lambda <- fitted$lambda
  out <- tibble::tibble(
    outcome = info$outcome, method = method, estimate = unname(result$estimate),
    std.error = unname(result$std.error), conf.low = unname(result$conf.low), conf.high = unname(result$conf.high),
    conf = conf, lambda = lambda, model_mean = mean(dat$f), human_mean = mean(dat$Y[reviewed]),
    model_se = stats::sd(dat$f) / sqrt(n + m), human_se = stats::sd(dat$Y[reviewed]) / sqrt(n),
    n_labeled = n, n_unlabeled = m, n_unstable = sum(!dat$.stable),
    n_incomplete = info$n_incomplete, n_used = n + m,
    collapse = collapse, positive = positive %||% NA_character_, threshold = threshold
  )
  notes <- c(
    if (min(n, m) < 30L) "Small group. Check the normal approximation.",
    if (info$binary && min(table(dat$Y[reviewed])) < 10L) "Fewer than ten reviews in one class.",
    if (length(unique(dat$f)) < 2L) "Constant predictions provide no precision gain.",
    if (info$n_incomplete) "Predictions include units with missing ratings.",
    if (is.null(info$gold)) "Review design unspecified. Verify random sampling."
  )
  out$diagnostic <- if (length(notes)) paste(notes, collapse = " ") else NA_character_
  info$ipd_version <- as.character(utils::packageVersion("ipd"))
  attr(out, "foundry_ipd") <- info
  class(out) <- c("foundry_estimate", class(out))
  out
}


population_rows <- function(data, id, ids) {
  if (!is.data.frame(data) || !id %in% names(data) || anyDuplicated(names(data))) {
    cli::cli_abort("Supply {.arg data} with a unique population ID column {.field {id}}.")
  }
  foundry_check_ids(data[[id]])
  keys <- as.character(data[[id]])
  if (!setequal(keys, as.character(ids))) cli::cli_abort("Covariates must match all population IDs.")
  tibble::as_tibble(data)[match(as.character(ids), keys), , drop = FALSE]
}


ipd_partition <- function(data, id, predictors = NULL) {
  fields <- c(id, "Y", "f", "set_label", predictors)
  if (!all(fields %in% names(data))) return(NULL)
  rows <- order(as.character(data[[id]]), method = "radix")
  digest::digest(lapply(fields, function(nm) unname(data[[nm]][rows])), algo = "sha256")
}


ipd_available <- function() {
  requireNamespace("ipd", quietly = TRUE) && utils::packageVersion("ipd") >= "0.4.1"
}


measurement_fit <- function(dat, method, conf) {
  # ipd 0.4.1's mean dispatcher passes the two design matrices as extra
  # arguments. Its intercept-only OLS path supports both learned and fixed
  # weights, unequal sample sizes and the requested confidence level.
  weight <- if (method == "ppi") 1 else if (length(unique(dat$f)) == 1L) 0 else NULL
  fit <- ipd::ipd(
    Y - f ~ 1, method = "ppi_plusplus", model = "ols",
    data = dat[c("Y", "f", "set_label")], label = "set_label",
    alpha = 1 - conf, lhat = weight
  )
  result <- generics::tidy(fit)
  lambda <- fit@fit$lambda
  if (nrow(result) != 1L || length(lambda) != 1L ||
        !all(is.finite(c(lambda, result$estimate, result$std.error, result$conf.low, result$conf.high))) ||
        result$std.error <= 0) {
    cli::cli_abort("ipd could not estimate a finite, positive standard error. Check the sample and ratings.")
  }
  list(result = result, lambda = lambda)
}
