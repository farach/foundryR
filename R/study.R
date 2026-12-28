#' Assemble and replay a private measurement study
#'
#' Save the inputs needed to repeat the analysis without calling a deployment.
#' Construction and validation both recheck sample membership and replay the
#' supplied analyses. A checksum detects subsequent edits. It does not
#' authenticate the source of an object or establish the quality of reviews.
#' Keep the object private. It can contain texts, reviewer names and decisions.
#'
#' @param codebook Codebook used for the primary run.
#' @param annotations Original replicate rows from [foundry_annotate()].
#' @param design Saved [foundry_gold_design()] with a unit ID.
#' @param reviews One completed design sample or imported review table, or
#'   a named list of the original imported tables used for adjudication.
#' @param adjudication For multiple reviewers, the corresponding
#'   [foundry_adjudicate()] result, including any decisions.
#' @param estimate Optional [foundry_estimate()] or [foundry_regress()] result.
#' @param reliability Optional [foundry_reliability()] result on these reviews,
#'   possibly grouped. Grouping data are retained privately.
#' @param plan Optional [foundry_plan()] result for a subsequent study.
#' @param pilot Optional named list with `annotations` and `human` for a plan
#'   made on a separate pilot. Otherwise replay it on this study's reviews.
#' @param runs Optional named list of additional annotation runs to compare
#'   with the primary run using [foundry_compare()].
#' @param weighted Use design-weighted comparisons for additional runs.
#'   Defaults to the weighting of the supplied reliability result.
#' @param boot,seed Bootstrap draws and seed for the optional paired comparison.
#' @param study A trusted object from `foundry_study()`.
#' @return A private `foundry_study` list. Validation returns `TRUE` invisibly
#'   or stops on a discrepancy. See [foundry_export_study()] for sharing.
#' @export
#' @examples
#' demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
#' d <- foundry_gold_design(demo$tasks, 60, seed = 14)
#' h <- d$sample
#' h$help <- startsWith(h$text, "Summarize")
#' r <- foundry_reliability(demo$a, h, boot = 20, seed = 14)
#' study <- foundry_study(demo$book, demo$a, d, h, reliability = r)
#' foundry_validate_study(study)
#' foundry_export_study(study, tempfile("results-"))
foundry_study <- function(codebook, annotations, design, reviews, adjudication = NULL,
                          estimate = NULL, reliability = NULL, plan = NULL, pilot = NULL,
                          runs = NULL, boot = 0L, seed = 42L, weighted = isTRUE(reliability$weighted)) {
  foundry_check_logical_scalar(weighted, "weighted")
  x <- list(version = "1.0", created = foundry_utc_now(), codebook = codebook,
            annotations = annotations, design = design, reviews = reviews, adjudication = adjudication,
            estimate = estimate, reliability = reliability, plan = plan, pilot = pilot, runs = runs,
            boot = measurement_integer(boot, "boot", 0), seed = measurement_seed(seed),
            package = as.character(utils::packageVersion("foundryR")), r_version = R.version.string)
  x$weighted <- weighted
  x$comparison <- study_analysis(x)
  x$sha256 <- study_hash(x)
  structure(x, class = "foundry_study")
}


#' @export
print.foundry_study <- function(x, ...) {
  cat("Private measurement study\n")
  cat(sum(x$design$record$population), "units and", nrow(x$design$sample), "sampled reviews\n")
  if (!is.null(x$estimate)) cat("Estimate method", x$estimate$method[1], "\n")
  invisible(x)
}


study_hash <- function(x) {
  x <- unclass(x)
  x$sha256 <- NULL
  digest::digest(x, algo = "sha256", serializeVersion = 2L)
}


#' @rdname foundry_study
#' @export
foundry_validate_study <- function(study) {
  if (!inherits(study, "foundry_study") || !identical(study$version, "1.0") ||
        !identical(study$sha256, study_hash(study))) {
    cli::cli_abort("Invalid or changed study. Rebuild it from trusted inputs.")
  }
  study_match(study$comparison, study_analysis(study), "Comparison")
  invisible(TRUE)
}


study_match <- function(actual, expected, label) {
  if (!isTRUE(all.equal(actual, expected, tolerance = 1e-10))) {
    cli::cli_abort("{label} differs from the analysis replayed on these inputs.")
  }
}


study_analysis <- function(x) {
  ann <- x$annotations
  g <- measurement_groups(ann)
  annotation_specs(x$codebook)
  if (!identical(x$codebook$hash, g$book$hash)) cli::cli_abort("Study codebook differs from annotations.")
  foundry_review_weights(x$design)
  record <- x$design$record
  if (!identical(record$id_col[1], g$meta$id_col)) cli::cli_abort("Review and annotation IDs differ.")
  human <- x$reviews
  if (is.data.frame(human)) {
    if (!is.null(x$adjudication)) cli::cli_abort("Supply the original named reviews for adjudication.")
  } else {
    if (!is.list(human) || is.null(x$adjudication) || "decisions" %in% names(human)) {
      cli::cli_abort("Supply imported reviews and the corresponding adjudication.")
    }
    audit <- do.call(foundry_adjudicate, c(human, list(decisions = attr(x$adjudication, "decisions"))))
    study_match(x$adjudication, audit, "Adjudication")
    human <- audit$human
  }
  known <- attr(human, "gold_design")
  if (is.null(known) || !identical(design_hash(known), design_hash(record))) {
    cli::cli_abort("Reviews must retain the same sampling design.")
  }
  foundry_gold_join(ann, human)
  fit <- x$estimate
  if (inherits(fit, "foundry_regression")) {
    info <- attr(fit, "foundry_ipd")
    replay <- foundry_regress(ann, human, fit$data, stats::as.formula(fit$formula, env = baseenv()),
                              method = fit$method, collapse = info$collapse, positive = info$positive,
                              threshold = info$threshold, conf = fit$conf)
    study_match(fit, replay, "Regression")
  } else if (inherits(fit, "foundry_domains")) {
    info <- attr(fit, "foundry_ipd")
    args <- list(ann = ann, human = human, outcome = info$outcome, collapse = info$collapse,
                 positive = info$positive, threshold = info$threshold, conf = fit$conf[1],
                 method = "difference", group_by = info$group_by, data = info$group_data)
    study_match(fit, do.call(foundry_estimate, args), "Group estimates")
  } else if (!is.null(fit)) {
    if (!inherits(fit, "foundry_estimate")) cli::cli_abort("Supply a {.fn foundry_estimate} result.")
    info <- attr(fit, "foundry_ipd")
    estimate <- foundry_estimate(ann, human, outcome = info$outcome, collapse = info$collapse,
                                 positive = info$positive, threshold = info$threshold,
                                 method = fit$method, conf = fit$conf)
    study_match(fit, estimate, "Estimate")
  }
  foundry_provenance(ann, gold = x$design, estimate = if (!inherits(fit, "foundry_domains")) fit)
  rel <- x$reliability
  if (!is.null(rel)) {
    if (!inherits(rel, "foundry_reliability")) cli::cli_abort("Supply a reliability result.")
    fields <- unique(rel$summary$field)
    args <- list(ann = ann, human = human, by = if (length(fields) == 1L) fields,
                 level = rel$level, boot = rel$boot, conf = rel$conf, seed = rel$seed,
                 threshold = rel$threshold, group_by = rel$group_by, data = rel$group_data,
                 weighted = isTRUE(rel$weighted))
    study_match(rel, do.call(foundry_reliability, args), "Reliability")
  }
  if (!is.null(x$pilot) && is.null(x$plan)) cli::cli_abort("Supply a plan with the pilot.")
  if (!is.null(x$plan)) study_replay_plan(x, human)
  if (is.null(x$runs)) return(NULL)
  reserved <- c("primary", "human", "by", "boot", "conf", "seed", "threshold", "weighted", "design")
  if (!is.list(x$runs) || !length(x$runs) || is.null(names(x$runs)) || any(names(x$runs) %in% reserved)) {
    cli::cli_abort("Supply named additional runs with unique names separate from comparison arguments.")
  }
  settings <- list(human = human, boot = x$boot, seed = x$seed, weighted = isTRUE(x$weighted))
  do.call(foundry_compare, c(list(primary = ann), x$runs, settings))
}


study_replay_plan <- function(x, human) {
  p <- x$plan
  inputs <- x$pilot %||% list(annotations = x$annotations, human = human)
  settings <- attr(p, "settings")
  if (!is.data.frame(p) || is.null(settings) || !is.list(inputs) ||
        !all(c("annotations", "human") %in% names(inputs))) {
    cli::cli_abort("Supply a complete plan and its pilot annotations and human reviews.")
  }
  if (inherits(p, "foundry_allocation")) {
    verify_allocation(p, settings$population)
    settings$id <- NULL
    args <- c(list(pilot = inputs$annotations, human = inputs$human), settings)
    return(study_match(p, do.call(foundry_plan, args), "Stratified plan"))
  }
  accuracy <- p$accuracy[p$scenario == "accuracy bound"]
  args <- list(pilot = inputs$annotations, human = inputs$human, population = p$population[1],
               margin = p$margin[1], conf = p$conf[1], outcome = p$outcome[1],
               accuracy = if (length(accuracy)) accuracy, effect = if (!is.na(p$effect[1])) p$effect[1])
  study_match(p, do.call(foundry_plan, c(args, settings)), "Plan")
}
