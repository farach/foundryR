review_survey <- function(record, ids, units) {
  frame <- review_weights(record, ids)
  check_review_variance(record, units)
  design <- if (nrow(frame) < units) {
    if ("psu" %in% names(frame)) {
      survey::svydesign(ids = ~psu, strata = ~stratum, weights = ~weight,
                        fpc = ~clusters, data = as.data.frame(frame))
    } else {
      survey::svydesign(ids = ~1, strata = ~stratum, weights = ~weight,
                        fpc = ~population, data = as.data.frame(frame))
    }
  }
  list(design = design, weights = frame$weight, psu = frame[["psu"]] %||% seq_along(ids),
       df = cluster_df(record))
}


review_covariance <- function(sampling, scores) {
  x <- as.matrix(scores)
  if (is.null(sampling$design)) return(matrix(0, ncol(x), ncol(x)))
  colnames(x) <- paste0("score", seq_len(ncol(x)))
  unname(as.matrix(stats::vcov(survey::svytotal(x, sampling$design))))
}


domain_estimate <- function(dat, info, reviewed, conf, frame, key) {
  labels <- frame[[key]]
  groups <- unique(labels)
  k <- match(labels, groups)
  sampling <- review_survey(info$gold, dat[[info$id_col]][reviewed], nrow(dat))
  membership <- outer(k[reviewed], seq_along(groups), "==")
  units <- tabulate(k, length(groups))
  n <- colSums(membership)
  census <- n == units & colSums(membership * (sampling$weights != 1)) == 0
  # Zero outside each domain, retaining all sampled units in the design.
  residual <- (dat$Y - dat$f)[reviewed]
  scores <- sweep(membership * residual, 2, units, "/")
  covariance <- review_covariance(sampling, scores)
  model <- as.numeric(rowsum(dat$f, k)) / units
  corrected <- model + colSums(scores * sampling$weights)
  corrected[n == 0] <- NA_real_
  error <- sqrt(pmax(0, diag(covariance)))
  independent <- apply(membership, 2, function(rows) length(unique(sampling$psu[rows])))
  sparse <- !census & (independent < 2 | error <= 0)
  error[sparse] <- NA_real_
  covariance[sparse, ] <- covariance[, sparse] <- NA_real_
  width <- review_critical(conf, sampling$df) * error
  diagnostic <- rep(NA_character_, length(n))
  diagnostic[n < 30] <- "Fewer than 30 reviews."
  diagnostic[sparse] <- "Insufficient reviews or residual variation for an interval."
  diagnostic[n == 0] <- "No reviews in this group."
  diagnostic[census] <- "Census group."
  out <- tibble::tibble(group = groups, units = units, reviewed = n, model_mean = model,
                        estimate = corrected, std.error = error, conf.low = corrected - width,
                        conf.high = corrected + width, diagnostic = diagnostic, outcome = info$outcome,
                        method = "difference", conf = conf, threshold = info$threshold, collapse = info$collapse)
  info$group_by <- key
  info$group_data <- frame
  info$survey_version <- as.character(utils::packageVersion("survey"))
  dimnames(covariance) <- list(groups, groups)
  attr(out, "covariance") <- covariance
  attr(out, "foundry_ipd") <- info
  class(out) <- c("foundry_domains", class(out))
  attr(out, "domain_sha256") <- domain_hash(out)
  out
}


domain_hash <- function(x) {
  digest::digest(list(x$group, x$estimate, x$reviewed, x$units, x$conf, attr(x, "covariance")),
                 algo = "sha256", serializeVersion = 2L)
}


#' Compare two corrected group means from the same sample
#'
#' Subtract the second estimate from the first. The pointwise design
#' interval uses both sampling variances and their covariance. A missing
#' interval indicates inadequate reviews or variation. The comparison
#' describes a fixed population and has no causal interpretation.
#' @param estimates Original grouped result of [foundry_estimate()].
#' @param first,second Distinct group labels supplied as strings.
#' @param conf Confidence level, defaulting to that used for the means.
#' @return A one-row tibble with the contrast, standard error and limits.
#' @export
#' @examples
#' if (requireNamespace("survey", quietly = TRUE)) {
#'   s <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
#'   means <- foundry_estimate(s$ann, s$human, method = "difference",
#'                             group_by = office, data = s$features)
#'   foundry_contrast(means, "1", "0")
#' }
foundry_contrast <- function(estimates, first, second, conf = estimates$conf[1]) {
  foundry_check_character_scalar(first, "first")
  foundry_check_character_scalar(second, "second")
  covariance <- attr(estimates, "covariance")
  if (!inherits(estimates, "foundry_domains") || is.null(covariance) ||
        !identical(attr(estimates, "domain_sha256"), domain_hash(estimates)) ||
        !identical(rownames(covariance), estimates$group) || identical(first, second) ||
        !all(c(first, second) %in% estimates$group)) {
    cli::cli_abort("Supply intact group estimates and two distinct group labels.")
  }
  measurement_number(conf, "conf", 0, 1)
  if (conf == 0 || conf == 1) cli::cli_abort("Use a confidence level strictly between zero and one.")
  i <- match(c(first, second), estimates$group)
  delta <- estimates$estimate[i[1]] - estimates$estimate[i[2]]
  v <- covariance[i, i]
  se <- sqrt(max(0, sum(diag(v)) - 2 * v[1, 2]))
  if (isTRUE(se == 0) && !all(estimates$reviewed[i] == estimates$units[i])) se <- NA_real_
  width <- review_critical(conf, cluster_df(attr(estimates, "foundry_ipd")$gold)) * se
  tibble::tibble(first = first, second = second, estimate = delta, std.error = se,
                 conf.low = delta - width, conf.high = delta + width, conf = conf)
}


#' @rdname measurement_plots
#' @export
plot.foundry_domains <- function(x, ...) {
  theme <- measurement_theme()
  ggplot2::ggplot(x, ggplot2::aes(.data$estimate, .data$group)) +
    ggplot2::geom_segment(ggplot2::aes(x = .data$conf.low, xend = .data$conf.high, yend = .data$group),
                          na.rm = TRUE) +
    ggplot2::geom_point(colour = "#117875", size = 3, na.rm = TRUE) +
    ggplot2::labs(x = "Corrected group mean", y = NULL,
                  caption = sprintf("%.1f%% pointwise design intervals", 100 * x$conf[1])) + theme
}
