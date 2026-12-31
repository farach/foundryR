#' Plot agreement, cost and corrected estimates
#'
#' @param x A [foundry_reliability()], [foundry_compare()], [foundry_regress()]
#'   or [foundry_estimate()] result, including grouped estimates.
#' @param type Plot within-run alpha and available intervals, a confusion
#'   matrix of human and predicted labels, or the distribution of modal
#'   agreement among planned ratings.
#' @param ... Reserved for future use.
#' @return A ggplot2 plot. Print it explicitly inside loops. The difference
#'   method uses design standard errors and treats the model mean as fixed.
#'   For ipd fits the two unadjusted intervals use the sample standard
#'   error and a normal critical value under independent sampling. A model
#'   interval describes prediction variability, ignoring misclassification.
#'   A constant prediction has no displayed interval. Cost comparisons
#'   require supplied rates and observed usage for each run.
#' @name measurement_plots
#' @examples
#' \donttest{
#' if (requireNamespace("ggplot2", quietly = TRUE) && utils::packageVersion("ggplot2") >= "3.3.0") {
#'   demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
#'   rel <- foundry_reliability(demo$a, demo$human, boot = 100, seed = 14)
#'   withr::with_pdf(tempfile(fileext = ".pdf"), print(plot(rel, type = "confusion")))
#' }
#' }
NULL


measurement_theme <- function() {
  has_ggplot2 <- requireNamespace("ggplot2", quietly = TRUE) && utils::packageVersion("ggplot2") >= "3.3.0"
  if (!has_ggplot2) cli::cli_abort("Install {.pkg ggplot2} 3.3.0 or later to plot results.")
  ggplot2::theme_minimal(base_size = 12) +
    ggplot2::theme(panel.grid.minor = ggplot2::element_blank(),
                   plot.title = ggplot2::element_text(face = "bold", colour = "#152C46"),
                   axis.text = ggplot2::element_text(colour = "#243951"),
                   strip.text = ggplot2::element_text(face = "bold"))
}


#' @rdname measurement_plots
#' @export
plot.foundry_reliability <- function(x, type = c("alpha", "confusion", "agreement"), ...) {
  type <- match.arg(type)
  theme <- measurement_theme()
  if (type == "confusion") {
    data <- x$confusion
    if (!is.null(x$group_by)) {
      data <- data[data$n > 0, ]
      data$field <- paste(data$group, data$field, sep = " / ")
    }
    if (!nrow(data)) cli::cli_abort("Compare resolved labels with human ratings first.")
    if (isTRUE(x$weighted)) data$n <- round(data$weighted_n, 2)
    return(ggplot2::ggplot(data, ggplot2::aes(.data$predicted, .data$human)) +
             ggplot2::geom_tile(ggplot2::aes(fill = .data$n), colour = "white") +
             ggplot2::geom_text(ggplot2::aes(label = .data$n), colour = "#102B42", fontface = "bold") +
             ggplot2::scale_fill_gradient(low = "#ECF6F8", high = "#64BBBF", guide = "none") +
             ggplot2::facet_wrap(~field, scales = "free") +
             ggplot2::labs(title = "Where reviewers and models agree", x = "Modal prediction",
                           y = "Human label",
                           caption = if (isTRUE(x$weighted)) "Weighted totals among resolved reviews."
                           else "Counts among resolved reviews. Blank cells indicate zero.") +
             theme)
  }
  if (type == "agreement") {
    data <- utils::stack(x$agreement)
    if (all(is.na(data$values))) cli::cli_abort("Repeatability requires multiple ratings.")
    return(ggplot2::ggplot(data, ggplot2::aes(.data$values)) +
             ggplot2::geom_bar(fill = "#117875", width = 0.045) +
             ggplot2::geom_vline(xintercept = x$threshold, colour = "#B34719", linetype = 2) +
             ggplot2::facet_wrap(~ind) + ggplot2::expand_limits(x = c(0, 1)) +
             ggplot2::labs(title = "How often did ratings agree?", x = "Modal share of planned ratings",
                           y = "Units", caption = "Dashed line marks the stability threshold.") + theme)
  }
  data <- x$summary
  if (!is.null(x$group_by)) data$field <- paste(data$group, data$field, sep = " / ")
  if (all(is.na(data$alpha))) cli::cli_abort("No field has a defined alpha.")
  ggplot2::ggplot(data, ggplot2::aes(.data$alpha, .data$field)) +
    ggplot2::geom_segment(ggplot2::aes(x = .data$lower, xend = .data$upper, yend = .data$field),
                          colour = "#117875", na.rm = TRUE) +
    ggplot2::geom_point(colour = "#152C46", size = 3, na.rm = TRUE) +
    ggplot2::expand_limits(x = c(0, 1)) +
    ggplot2::labs(title = "Repeatability across ratings", x = "Krippendorff's alpha", y = NULL,
                  caption = if (any(data$valid_draws >= 2)) sprintf("%.1f%% bootstrap intervals", 100 * x$conf)) +
    theme
}


#' @rdname measurement_plots
#' @export
plot.foundry_comparison <- function(x, ...) {
  theme <- measurement_theme()
  data <- x$summary
  if (anyNA(data$usd_per_1000) || anyNA(data$accuracy)) {
    cli::cli_abort("Each run needs human comparisons, complete token counts and rates.")
  }
  ggplot2::ggplot(data, ggplot2::aes(.data$usd_per_1000, .data$accuracy)) +
    ggplot2::geom_point(colour = "#117875", size = 3.5) +
    ggplot2::geom_text(ggplot2::aes(label = .data$run), vjust = -1, colour = "#152C46") +
    ggplot2::facet_wrap(~field) +
    ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = 0.2)) +
    ggplot2::scale_y_continuous(limits = c(0, 1), expand = ggplot2::expansion(mult = c(0.02, 0.14))) +
    ggplot2::labs(title = "Cost and agreement with reviewers", x = "Estimated USD per 1,000 units",
                  y = if (isTRUE(x$weighted)) "Design-weighted accuracy" else "Accuracy",
                  caption = "Each run uses its resolved reviews and assumes fresh ratings.") +
    theme
}


#' @rdname measurement_plots
#' @export
plot.foundry_estimate <- function(x, ...) {
  theme <- measurement_theme()
  if (nrow(x) != 1L || !all(c("model_mean", "human_mean", "estimate", "conf.low", "conf.high",
                              "model_se", "human_se", "conf", "outcome") %in% names(x))) {
    cli::cli_abort("Plot the complete one-row estimate.")
  }
  labels <- c("Corrected", "Human only", "Model only")
  data <- data.frame(source = factor(labels, levels = labels),
                     value = c(x$estimate, x$human_mean, x$model_mean))
  df <- cluster_df(attr(x, "foundry_ipd")$gold)
  margin <- review_critical(x$conf, df) * c(x$human_se, x$model_se)
  data$low <- c(x$conf.low, data$value[2:3] - margin)
  data$high <- c(x$conf.high, data$value[2:3] + margin)
  finite <- identical(x$method, "difference")
  caption <- if (finite) {
    sprintf("%.1f%% design intervals. The model mean is fixed.", 100 * x$conf)
  } else {
    sprintf("%.1f%% intervals. Model uncertainty excludes labeling bias.", 100 * x$conf)
  }
  ggplot2::ggplot(data, ggplot2::aes(.data$value, .data$source)) +
    ggplot2::geom_segment(ggplot2::aes(x = .data$low, xend = .data$high,
                                       yend = .data$source, colour = .data$source)) +
    ggplot2::geom_point(ggplot2::aes(colour = .data$source), size = 3.5) +
    ggplot2::scale_colour_manual(values = c("#117875", "#152C46", "#B34719"), guide = "none") +
    ggplot2::labs(title = paste("Estimated mean for", x$outcome), x = "Mean", y = NULL,
                  caption = caption) +
    theme
}
