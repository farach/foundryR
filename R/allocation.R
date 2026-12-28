allocation_frame <- function(data, id, strata) {
  if (!is.data.frame(data) || !nrow(data) || anyDuplicated(names(data)) ||
        identical(id, strata) || !all(c(id, strata) %in% names(data))) {
    cli::cli_abort("Supply a population frame with distinct ID and stratum columns.")
  }
  foundry_check_ids(data[[id]])
  x <- data[[strata]]
  if (!is.atomic(x) || !is.null(dim(x)) || anyNA(x) || any(!nzchar(trimws(as.character(x)))) ||
        anyDuplicated(as.character(unique(x)))) {
    cli::cli_abort("Supply distinct, nonmissing stratum labels.")
  }
  out <- tibble::tibble(key = data[[id]], value = as.character(x))
  names(out) <- c(id, strata)
  out
}


allocation_values <- function(x, groups, arg, scalar = FALSE) {
  if (!is.numeric(x) || !is.null(dim(x)) || any(!is.finite(x) | x <= 0)) {
    cli::cli_abort("Use positive finite values for {.arg {arg}}.")
  }
  if (scalar && length(x) == 1L && is.null(names(x))) return(rep(x, length(groups)))
  if (anyDuplicated(names(x)) || !setequal(names(x), groups)) {
    cli::cli_abort("Supply {.arg {arg}} by name for every stratum.")
  }
  unname(x[groups])
}


allocation_hash <- function(plan) {
  attr(plan, "allocation_sha256") <- NULL
  digest::digest(plan, algo = "sha256", serializeVersion = 2L)
}


verify_allocation <- function(plan, data) {
  if (!inherits(plan, "foundry_allocation") ||
        !identical(attr(plan, "allocation_sha256"), allocation_hash(plan))) {
    cli::cli_abort("Use the intact stratified plan. The allocation has changed.")
  }
  settings <- attr(plan, "settings")
  key <- settings$strata
  id <- settings$id
  current <- allocation_frame(data, id, key)
  aligned <- population_rows(current, id, settings$population[[id]])
  if (!identical(aligned[[key]], settings$population[[key]])) {
    cli::cli_abort("Population stratum membership differs from the planned frame.")
  }
  settings
}


stratified_plan <- function(pilot, human, population, margin, conf, outcome, collapse,
                            positive, threshold, effect, review_cost, annotation_cost, strata,
                            pilot_data, allocation, min_reviews, budget_usd, residual_sd, sensitivity) {
  measurement_number(conf, "conf", 0, 1)
  if (conf == 0 || conf == 1) cli::cli_abort("Use a confidence level strictly between zero and one.")
  if (is.null(margin) == is.null(budget_usd)) cli::cli_abort("Specify exactly one of margin and budget_usd.")
  if (!is.null(margin)) measurement_number(margin, "margin", .Machine$double.xmin, .Machine$double.xmax)
  if (!is.null(effect)) measurement_number(effect, "effect", .Machine$double.xmin, .Machine$double.xmax)
  if (!is.null(annotation_cost)) measurement_number(annotation_cost, "annotation_cost", 0, .Machine$double.xmax)
  if (!is.null(budget_usd)) {
    measurement_number(budget_usd, "budget_usd", 0, .Machine$double.xmax)
    if (is.null(review_cost) || is.null(annotation_cost)) cli::cli_abort("A budget requires both unit costs.")
  }
  if (allocation == "cost" && is.null(review_cost)) cli::cli_abort("Cost allocation requires review_cost.")
  min_reviews <- measurement_integer(min_reviews, "min_reviews", 2)
  if (!is.numeric(sensitivity) || !length(sensitivity) || !is.null(dim(sensitivity)) ||
        any(!is.finite(sensitivity) | sensitivity <= 0)) {
    cli::cli_abort("Use positive SD multipliers for {.arg sensitivity}.")
  }
  dat <- measurement_data(pilot, human, outcome, collapse, positive, threshold, census = TRUE)
  info <- attr(dat, "foundry_ipd")
  id <- info$id_col
  population <- allocation_frame(population, id, strata)
  if (is.null(pilot_data)) {
    pilot_data <- population[as.character(population[[id]]) %in% as.character(dat[[id]]), ]
  }
  pilot_data <- allocation_frame(pilot_data, id, strata)
  pilot_data <- population_rows(pilot_data, id, dat[[id]])
  if (anyNA(dat$f)) cli::cli_abort("Supply resolved pilot predictions.")
  keep <- !is.na(dat$Y)
  labels <- pilot_data[[strata]][keep]
  if (!is.null(info$gold) && any(info$gold$method != "simple random")) {
    frame <- review_weights(info$gold, dat[[id]][keep])
    if (!identical(info$gold$strata[1], strata) || !identical(frame$stratum, labels)) {
      cli::cli_abort("Use the original pilot sampling strata.")
    }
  }
  groups <- unique(population[[strata]])
  size <- tabulate(match(population[[strata]], groups), length(groups))
  errors <- dat$Y[keep] - dat$f[keep]
  n <- tabulate(match(labels, groups), length(groups))
  sd <- if (is.null(residual_sd)) {
    vapply(groups, function(g) stats::sd(errors[labels == g]), numeric(1), USE.NAMES = FALSE)
  } else {
    allocation_values(residual_sd, groups, "residual_sd")
  }
  if (any(!is.finite(sd) | sd <= 0)) {
    cli::cli_abort("Insufficient pilot variation. Collect more reviews or supply named {.arg residual_sd} assumptions.")
  }
  price <- if (is.null(review_cost)) {
    rep(NA_real_, length(groups))
  } else {
    allocation_values(review_cost, groups, "review_cost", scalar = TRUE)
  }
  fixed <- (annotation_cost %||% NA_real_) * sum(size)
  z <- stats::qnorm((1 - conf) / 2, lower.tail = FALSE)
  se <- function(count) sqrt(sum((size / sum(size) * sd)^2 * (1 / count - 1 / size)))
  shape <- switch(allocation, equal = rep(1, length(size)), proportional = size,
                  cost = size * sd / sqrt(price), size * sd)
  if (any(!is.finite(shape) | shape <= 0)) cli::cli_abort("Check stratum SDs and costs.")
  counts <- allocate_counts(shape, pmin(size, min_reviews), size, price, fixed, budget_usd,
                            function(count) z * se(count) <= margin)
  error <- se(counts)
  scenarios <- tibble::tibble(
    sd_multiplier = sensitivity, half_width = z * error * sensitivity,
    power = if (is.null(effect)) {
      NA_real_
    } else {
      stats::pnorm(-z - effect / (error * sensitivity)) + stats::pnorm(effect / (error * sensitivity) - z)
    }
  )
  issues <- ifelse(n < 30, "Fewer than 30 pilot reviews.", NA_character_)
  if (is.null(info$gold)) issues <- ifelse(is.na(issues), "Verify random pilot sampling.",
                                           paste(issues, "Verify random pilot sampling."))
  out <- tibble::tibble(
    stratum = groups, population = size, pilot_reviews = n, residual_sd = sd, reviews = counts,
    probability = counts / size, review_usd = counts * price, annotation_usd = size * (annotation_cost %||% NA_real_),
    total_usd = fixed + sum(counts * price), half_width = z * error, conf = conf,
    margin = margin %||% NA_real_, budget_usd = budget_usd %||% NA_real_, allocation = allocation,
    assumed_sd = !is.null(residual_sd), diagnostic = issues
  )
  attr(out, "settings") <- list(
    id = id, population = population, margin = margin, conf = conf, outcome = info$outcome, collapse = collapse,
    positive = positive, threshold = threshold, effect = effect, review_cost = review_cost,
    annotation_cost = annotation_cost, strata = strata, pilot_data = pilot_data, allocation = allocation,
    min_reviews = min_reviews, budget_usd = budget_usd, residual_sd = residual_sd, sensitivity = sensitivity
  )
  attr(out, "pilot_sha256") <- digest::digest(list(info$run, info$sample_hash, info$reviews), algo = "sha256")
  attr(out, "sensitivity") <- scenarios
  class(out) <- c("foundry_allocation", class(out))
  attr(out, "allocation_sha256") <- allocation_hash(out)
  out
}


allocate_counts <- function(shape, minimum, size, price, fixed, budget, precise) {
  # Scale the chosen continuous rule, clipping at the minimum and census.
  # Resolve integer ties by marginal gain, then first appearance.
  if (!is.null(budget) && fixed + sum(minimum * price) > budget) {
    cli::cli_abort("Budget cannot cover annotation and minimum reviews.")
  }
  lo <- 0
  hi <- max(size / shape)
  if (!is.finite(hi)) cli::cli_abort("Check allocation scales.")
  if (is.null(budget) && precise(minimum)) return(minimum)
  if (!is.null(budget) && fixed + sum(size * price) <= budget) return(size)
  counts <- minimum
  for (step in seq_len(64)) {
    mid <- lo + (hi - lo) / 2
    proposed <- pmin(size, pmax(minimum, floor(mid * shape + .5)))
    over <- if (is.null(budget)) precise(proposed) else fixed + sum(proposed * price) > budget
    if (over) {
      hi <- mid
    } else {
      lo <- mid
      counts <- proposed
    }
  }
  while (any(counts < size)) {
    active <- counts < size
    if (is.null(budget)) {
      if (precise(counts)) break
    } else {
      active <- active & (fixed + sum(counts * price) + price <= budget)
      if (!any(active)) break
    }
    priority <- shape / sqrt(as.numeric(counts) * (counts + 1))
    j <- which.max(ifelse(active, priority, -Inf))
    counts[j] <- counts[j] + 1
  }
  as.integer(counts)
}
