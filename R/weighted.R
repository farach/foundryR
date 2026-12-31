validation_sample <- function(ann, human, design, weighted) {
  foundry_check_logical_scalar(weighted, "weighted")
  if (!weighted) {
    if (!is.null(design)) cli::cli_abort("Use {.arg design} with {.code weighted = TRUE}.")
    return(NULL)
  }
  record <- attr(human, "gold_design")
  if (is.null(record)) cli::cli_abort("Weighted validation requires reviews with the original sampling design.")
  if (!is.null(design)) {
    foundry_review_weights(design)
    if (!identical(design_hash(design$record), design_hash(record))) {
      cli::cli_abort("The supplied design differs from the human review sample.")
    }
  }
  m <- attr(ann, "run_meta")
  review_check(human, m$id_col, ann)
  review_survey(record, human[[m$id_col]], m$units)
}


# Linearize the ratio on the complete draw. Zero contributions outside a
# domain preserve the sampling fractions of the original strata.
review_ratio <- function(sample, value, keep, conf, missing = FALSE) {
  w <- sample$weights
  size <- sum(w[keep])
  point <- if (size > 0) sum(w[keep] * value[keep]) / size else NA_real_
  se <- NA_real_
  if (!missing && size > 0) {
    if (is.null(sample$design)) {
      se <- 0
    } else if (length(unique(sample$psu[keep])) >= 2 && length(unique(value[keep])) > 1L) {
      influence <- numeric(length(w))
      influence[keep] <- (value[keep] - point) / size
      variance <- review_covariance(sample, influence)[1, 1]
      if (is.finite(variance) && variance > 0) se <- sqrt(variance)
    }
  }
  width <- review_critical(conf, sample$df) * se
  c(point = point, se = se, low = point - width, high = point + width)
}


weighted_validation <- function(tables, ann, human, g, sampling, conf, threshold) {
  id <- g$meta$id_col
  index <- match(as.character(human[[id]]), as.character(ann[[id]][g$first]))
  s <- tables$summary
  s$raw_accuracy <- s$accuracy
  s$raw_kappa <- s$kappa
  s$accuracy_se <- s$accuracy_low <- s$accuracy_high <- s$weighted_compared <- NA_real_
  classes <- tables$per_class
  cells <- tables$confusion
  cells$weighted_n <- numeric(nrow(cells))
  classes$weighted_support <- numeric(nrow(classes))
  for (rate in c("precision", "recall", "specificity", "npv", "sensitivity")) {
    for (suffix in c("", "_se", "_low", "_high")) {
      classes[[paste0(rate, suffix)]] <- rep(NA_real_, nrow(classes))
    }
  }
  votes <- foundry_consensus(ann, threshold = threshold)
  w <- sampling$weights
  for (i in seq_len(nrow(s))) {
    field <- s$field[i]
    if (!field %in% names(human)) cli::cli_abort("Missing human field {.field {field}}.")
    y <- as.character(human[[field]])
    p <- as.character(votes[[field]][index])
    members <- rep(TRUE, length(w))
    rows <- classes[["field"]] == field
    active <- cells[["field"]] == field
    if (!is.null(tables$group_by)) {
      members <- tables$group_data[[tables$group_by]][index] == s$group[i]
      rows <- rows & classes$group == s$group[i]
      active <- active & cells$group == s$group[i]
    }
    ok <- members & !is.na(y) & !is.na(p)
    missing <- any(members & is.na(y))
    a <- review_ratio(sampling, p == y, ok, conf, missing)
    s$accuracy[i] <- a[1]
    s$accuracy_se[i] <- a[2]
    s$accuracy_low[i] <- a[3]
    s$accuracy_high[i] <- a[4]
    s$weighted_compared[i] <- sum(w[ok])
    if (!any(ok)) next
    for (j in which(active)) {
      cells$weighted_n[j] <- sum(w[ok & y == cells$human[j] & p == cells$predicted[j]])
    }
    expected <- 0
    for (j in which(rows)) {
      actual <- y == classes$label[j]
      predicted <- p == classes$label[j]
      support <- sum(w[ok & actual])
      classes$weighted_support[j] <- support
      expected <- expected + support * sum(w[ok & predicted]) / sum(w[ok])^2
      rates <- list(
        precision = review_ratio(sampling, actual, ok & predicted, conf, missing),
        recall = review_ratio(sampling, predicted, ok & actual, conf, missing),
        specificity = review_ratio(sampling, !predicted, ok & !actual, conf, missing),
        npv = review_ratio(sampling, !actual, ok & !predicted, conf, missing)
      )
      rates$sensitivity <- rates$recall
      for (name in names(rates)) {
        for (k in seq_len(4)) {
          column <- paste0(name, c("", "_se", "_low", "_high")[k])
          classes[[column]][j] <- rates[[name]][k]
        }
      }
    }
    s$kappa[i] <- if (expected < 1) (a[1] - expected) / (1 - expected) else NA_real_
  }
  tables$summary <- s
  tables$per_class <- classes
  tables$confusion <- cells
  tables$weighted <- TRUE
  tables
}
