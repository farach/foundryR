#' Fit a corrected linear regression using a probability sample
#'
#' Estimate associations, including linear probability models for binary
#' outcomes. The optional ipd package fits OLS with a fixed (PPI) or learned
#' (PPI++) prediction weight. Use an independent simple random review and
#' a predictor fixed before review for these methods. Each PPI partition
#' must have full rank and more rows than coefficients.
#' PPI intervals are pointwise normal approximations.
#'
#' For `method = "difference"`, target the OLS projection of the human
#' outcomes on the whole fixed frame. Add the estimated total of the
#' rows of \eqn{X (X'X)^{-1}} multiplied by the reviewed prediction errors
#' to the model-only coefficients. The optional survey package computes
#' their joint design covariance under simple, stratified or one-stage
#' cluster sampling without replacement. The full frame must have full
#' rank. Human-only coefficients use the same known population matrix.
#' Cluster intervals use a t critical value with the number of drawn
#' clusters minus one per stratum, excluding fully sampled strata.
#' Other intervals use normal critical values.
#'
#' @inheritParams foundry_to_ipd
#' @param data Population covariates with a unique row per annotation ID.
#'   The fit retains these inputs privately for replay.
#' @param formula A codebook field on the left and explicit covariates on
#'   the right. Keep an intercept. Arithmetic, interactions, `I()`, `log()`,
#'   `log1p()` and `sqrt()` are supported. Factors use treatment coding with
#'   the first level as reference. Encode other transformations beforehand.
#' @param method Estimate the prediction weight, fix it at one or use a
#'   finite-population difference estimator.
#' @param design Optional original [foundry_gold_design()] to verify against
#'   the design retained on the human labels.
#' @param conf Confidence level strictly between zero and one.
#' @return A private `foundry_regression`. `generics::tidy()` and `summary()`
#'   give corrected coefficients, standard errors, limits and unadjusted
#'   human-only (reviewed) and model-only (full frame) slopes. See
#'   [foundry_study()] for replay. [foundry_provenance()] includes term
#'   names and the formula. Inspect these before sharing. Check `diagnostic`
#'   for fewer than ten reviews in a binary class, small review samples,
#'   and incomplete replicates. Very sparse outcomes can give unreliable
#'   intervals even when the regression succeeds.
#' @export
#' @examples
#' if (requireNamespace("ipd", quietly = TRUE) && utils::packageVersion("ipd") >= "0.4.1") {
#'   s <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
#'   fit <- foundry_regress(s$ann, s$human, s$features, ai_applicable ~ office)
#'   generics::tidy(fit)
#'   stats::confint(fit)
#' }
foundry_regress <- function(ann, human, data, formula, method = c("ppi_plusplus", "ppi", "difference"),
                            collapse = c("majority", "mean", "unanimous"), positive = NULL,
                            threshold = 0.8, conf = 0.95, design = NULL) {
  method <- match.arg(method)
  collapse <- match.arg(collapse)
  measurement_number(conf, "conf", 0, 1)
  if (conf == 0 || conf == 1) cli::cli_abort("Use a confidence level strictly between zero and one.")
  if (!inherits(formula, "formula") || length(formula) != 3L || !is.symbol(formula[[2]])) {
    cli::cli_abort("Give a formula with one outcome field and explicit predictors.")
  }
  outcome <- as.character(formula[[2]])
  predictors <- all.vars(formula[[3]])
  finite <- method == "difference"
  dat <- measurement_data(ann, human, outcome, collapse, positive, threshold, census = finite)
  info <- attr(dat, "foundry_ipd")
  if (!is.null(design)) {
    foundry_review_weights(design)
    if (is.null(info$gold) || !identical(design_hash(info$gold), design_hash(design$record))) {
      cli::cli_abort("The supplied design differs from the human review sample.")
    }
  }
  if (!finite && (is.null(info$gold) || any(info$gold$method != "simple random"))) {
    cli::cli_abort("Regression requires a recorded simple random review.")
  }
  if (any(!is.finite(dat$f)) || any(!is.finite(stats::na.omit(dat$Y)))) {
    cli::cli_abort("Supply complete finite outcomes and predictions.")
  }
  id <- info$id_col
  data <- population_rows(data, id, dat[[id]])
  if (!length(predictors) || any(predictors %in% c(id, outcome, ".")) ||
        !all(predictors %in% names(data)) || !regression_terms(formula[[3]])) {
    cli::cli_abort("Use explicit predictors from {.arg data} and supported formula terms.")
  }
  data <- data[c(id, predictors)]
  for (key in predictors) {
    x <- data[[key]]
    if (anyNA(x) || !is.null(dim(x)) ||
          !(is.numeric(x) || is.logical(x) || is.character(x) || is.factor(x))) {
      cli::cli_abort("Missing or unsupported covariate {.field {key}}.")
    }
    if (is.character(x)) x <- factor(x, levels = sort(unique(x), method = "radix"))
    if (is.factor(x)) {
      if (nlevels(x) < 2L) cli::cli_abort("Factor {.field {key}} has fewer than two levels.")
      x <- factor(as.character(x), levels = levels(x))
    }
    data[[key]] <- x
  }
  withr::local_options(list(contrasts = c("contr.treatment", "contr.treatment")))
  environment(formula) <- baseenv()
  rhs <- stats::delete.response(stats::terms(formula))
  if (!attr(rhs, "intercept")) cli::cli_abort("Keep the intercept in {.arg formula}.")
  x <- stats::model.matrix(rhs, stats::model.frame(rhs, data = data, na.action = stats::na.fail))
  labeled <- !is.na(dat$Y)
  observed <- dat$Y[labeled]
  if (!finite && length(unique(observed)) < 2L) {
    cli::cli_abort("Human outcomes have no variation. Collect more reviews before regression.")
  }
  issues <- c(
    if (info$binary && min(sum(observed == 0), sum(observed == 1)) < 10) {
      "Fewer than ten reviews in one class. Approximate intervals can be unreliable."
    },
    if (sum(labeled) < 30) "Small review sample.",
    if (info$n_incomplete) "Predictions include incomplete ratings."
  )
  if (nrow(x) != nrow(dat) || any(!is.finite(x))) cli::cli_abort("Use finite covariates and transformations.")
  if (finite) {
    result <- difference_regression(dat, info, x, labeled)
    info$survey_version <- as.character(utils::packageVersion("survey"))
    issues <- c(issues, result$diagnostic)
  } else {
    result <- ipd_regression(dat, x, labeled, method, conf)
    info$ipd_version <- as.character(utils::packageVersion("ipd"))
  }
  b <- result$b
  se <- result$se
  width <- review_critical(conf, cluster_df(info$gold)) * se
  tab <- tibble::tibble(
    term = colnames(x), estimate = b, std.error = se, conf.low = b - width, conf.high = b + width,
    human_only = result$human, model_only = unname(stats::lm.fit(x, dat$f)$coefficients)
  )
  info$covariate_sha256 <- digest::digest(list(data, x), algo = "sha256", serializeVersion = 2L)
  out <- list(coefficients = tab, method = method, lambda = result$lambda, conf = conf, threshold = threshold,
              collapse = collapse, outcome = outcome, formula = deparse1(formula), data = data,
              n_labeled = sum(labeled), n_unlabeled = sum(!labeled),
              diagnostic = if (length(issues)) paste(issues, collapse = " ") else NA_character_)
  if (finite) out$covariance <- result$covariance
  attr(out, "foundry_ipd") <- info
  out$sha256 <- study_hash(out)
  structure(out, class = "foundry_regression")
}


difference_regression <- function(dat, info, x, labeled) {
  sampling <- review_survey(info$gold, dat[[info$id_col]][labeled], nrow(dat))
  q <- qr(x)
  if (q$rank != ncol(x)) cli::cli_abort("The population design matrix must have full rank.")
  # The sampled columns of the left inverse are enough. Avoid an N by N
  # projection, and avoid squaring the condition number via crossprod(X).
  inverse <- backsolve(qr.R(q), t(qr.Q(q)[labeled, , drop = FALSE]))
  basis <- t(inverse[order(q$pivot), , drop = FALSE])
  scores <- basis * (dat$Y[labeled] - dat$f[labeled])
  cov <- review_covariance(sampling, scores)
  dimnames(cov) <- list(colnames(x), colnames(x))
  se <- sqrt(pmax(0, diag(cov)))
  b <- qr.coef(q, dat$f) + colSums(scores * sampling$weights)
  if (any(!is.finite(c(b, cov))) || (!all(labeled) && any(se <= 0))) {
    cli::cli_abort("Undefined coefficient or residual variance. Increase reviews or check predictors.")
  }
  counts <- sampling_counts(info$gold)
  note <- if (all(labeled)) {
    "Full census. No sampling uncertainty."
  } else if (any(counts$drawn < 30 & counts$drawn < counts$size)) {
    "Small non-census stratum. Approximate intervals can be unreliable."
  }
  list(b = unname(b), se = unname(se), lambda = 1, covariance = cov, diagnostic = note,
       human = unname(colSums(basis * dat$Y[labeled] * sampling$weights)))
}


ipd_regression <- function(dat, x, labeled, method, conf) {
  for (rows in list(labeled, !labeled)) {
    if (sum(rows) <= ncol(x) || qr(x[rows, , drop = FALSE])$rank != ncol(x)) {
      cli::cli_abort("Need full rank and more rows than coefficients in both review partitions.")
    }
  }
  if (!ipd_available()) cli::cli_abort("Install the optional ipd package (>= 0.4.1) for corrected regression.")
  # Encode the complete design once. Pass numeric columns to ipd so that
  # transformations and interaction terms survive its formula processing.
  matrix_data <- as.data.frame(x[, -1, drop = FALSE])
  names(matrix_data) <- paste0("predictor", seq_len(ncol(matrix_data)))
  stacked <- cbind(as.data.frame(dat[c("Y", "f", "set_label")]), matrix_data)
  form <- stats::reformulate(names(matrix_data), response = quote(Y - f))
  weight <- if (method == "ppi") 1 else if (length(unique(dat$f)) == 1L) 0 else NULL
  fit <- ipd::ipd(form, method = "ppi_plusplus", model = "ols", data = stacked,
                  label = "set_label", alpha = 1 - conf, lhat = weight)
  b <- as.numeric(fit@coefficients)
  se <- as.numeric(fit@se)
  lambda <- fit@fit$lambda
  if (length(b) != ncol(x) || length(lambda) != 1L ||
        any(!is.finite(c(b, se, lambda))) || any(se <= 0)) {
    cli::cli_abort("Regression yielded undefined coefficients or uncertainty. Check variation and sample sizes.")
  }
  list(b = b, se = se, lambda = lambda,
       human = unname(stats::lm.fit(x[labeled, , drop = FALSE], dat$Y[labeled])$coefficients))
}


regression_terms <- function(x) {
  if (!is.call(x)) return(is.symbol(x) || is.numeric(x))
  allowed <- c("+", "-", "*", ":", "/", "^", "(", "I", "log", "log1p", "sqrt")
  is.symbol(x[[1]]) && as.character(x[[1]]) %in% allowed &&
    all(vapply(as.list(x)[-1], regression_terms, logical(1)))
}


#' @export
print.foundry_regression <- function(x, ...) {
  cat("Corrected linear regression using", x$method, "with", x$n_labeled, "reviews\n")
  print(x$coefficients, ...)
  if (!is.na(x$diagnostic)) cat(x$diagnostic, "\n")
  invisible(x)
}


#' @export
summary.foundry_regression <- function(object, ...) {
  if (!is.na(object$diagnostic)) cli::cli_inform(object$diagnostic)
  object$coefficients
}


#' @exportS3Method generics::tidy
tidy.foundry_regression <- function(x, ...) x$coefficients


#' @importFrom stats coef
#' @export
coef.foundry_regression <- function(object, ...) {
  stats::setNames(object$coefficients$estimate, object$coefficients$term)
}


#' @importFrom stats confint
#' @export
confint.foundry_regression <- function(object, parm, level = object$conf, ...) {
  measurement_number(level, "level", 0, 1)
  if (level == 0 || level == 1) cli::cli_abort("Use a confidence level strictly between zero and one.")
  b <- stats::coef(object)
  df <- cluster_df(attr(object, "foundry_ipd")$gold)
  width <- review_critical(level, df) * object$coefficients$std.error
  out <- cbind(lower = b - width, upper = b + width)
  if (missing(parm)) out else out[parm, , drop = FALSE]
}


#' @rdname measurement_plots
#' @export
plot.foundry_regression <- function(x, ...) {
  theme <- measurement_theme()
  tab <- x$coefficients
  ggplot2::ggplot(tab, ggplot2::aes(.data$estimate, .data$term)) +
    ggplot2::geom_segment(ggplot2::aes(x = .data$conf.low, xend = .data$conf.high, yend = .data$term)) +
    ggplot2::geom_point(colour = "#117875", size = 3) +
    ggplot2::labs(x = "Corrected coefficient", y = NULL,
                  caption = sprintf("%.1f%% pointwise intervals", 100 * x$conf)) +
    theme
}
