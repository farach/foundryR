#' Validate an annotation record against its versioned JSON schema
#'
#' Checks the structure, counts and intervals of a version 1.1 through 1.4
#' record with the optional jsonvalidate package. The draft-07 schemas
#' are installed under `system.file("schema", package = "foundryR")`.
#' This checks internal consistency. Keep the original study data to verify
#' the hashes, analysis and sampling assumptions independently.
#'
#' @param prov An annotation [foundry_provenance()] result or the local path
#'   of a JSON file written by [write_provenance()].
#' @return Invisibly `TRUE` on success. Invalid records raise an error.
#' @export
#' @examples
#' \donttest{
#' if (requireNamespace("jsonvalidate", quietly = TRUE) &&
#'     utils::packageVersion("jsonvalidate") >= "1.5.0") {
#'   demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
#'   record <- foundry_provenance(demo$a)
#'   foundry_validate_provenance(record)
#' }
#' }
foundry_validate_provenance <- function(prov) {
  has_jsonvalidate <- requireNamespace("jsonvalidate", quietly = TRUE) &&
    utils::packageVersion("jsonvalidate") >= "1.5.0"
  if (!has_jsonvalidate) {
    cli::cli_abort("Install {.pkg jsonvalidate} 1.5.0 or later to validate provenance.")
  }
  if (inherits(prov, "foundry_provenance")) {
    json <- as.character(jsonlite::toJSON(unclass(prov), digits = NA, auto_unbox = TRUE,
                                          na = "null", null = "null", POSIXt = "ISO8601"))
  } else {
    foundry_check_character_scalar(prov, "prov")
    if (!file.exists(prov)) cli::cli_abort("Supply a local JSON file or an annotation record.")
    json <- paste(readLines(prov, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  }
  x <- jsonlite::parse_json(json, simplifyVector = FALSE)
  if (!is.list(x) || !any(vapply(c("1.1", "1.2", "1.3", "1.4"), identical, logical(1), x$provenance_version))) {
    cli::cli_abort("Expected an annotation record with provenance version 1.1 through 1.4.")
  }
  file <- paste0("provenance-", x$provenance_version, ".json")
  schema <- system.file("schema", file, package = "foundryR", mustWork = TRUE)
  valid <- jsonvalidate::json_validate(json, schema, engine = "ajv", verbose = TRUE)
  if (!isTRUE(valid)) {
    errors <- attr(valid, "errors")
    path <- errors$instancePath %||% errors$dataPath
    detail <- paste(utils::head(paste(path, errors$message), 3L), collapse = ", ")
    cli::cli_abort("Record fails the provenance schema. {detail}")
  }
  n <- x$data$n_units
  planned <- as.double(n) * x$parameters$reps
  u <- x$usage
  if (u$failures > planned || u$requests + u$cached + u$reused > planned ||
        u$complete != (!is.null(u$prompt_tokens) && !is.null(u$completion_tokens))) {
    cli::cli_abort("Inconsistent usage counts.")
  }
  g <- x$gold
  df <- Inf
  if (!is.null(g)) {
    missing <- is.null(g$counts) || is.null(g$design_sha256) || is.null(g$sample_sha256)
    if (g$n > n || (g$design != "unspecified" && missing)) {
      cli::cli_abort("Inconsistent review design.")
    }
    if (!is.null(g$counts)) {
      sizes <- vapply(g$counts, function(z) z$population, numeric(1))
      selected <- vapply(g$counts, function(z) z$selected, numeric(1))
      if (sum(sizes) != n || sum(selected) != g$n || any(selected > sizes)) {
        cli::cli_abort("Inconsistent stratum counts.")
      }
      if (grepl("cluster", g$design)) {
        count <- function(key) vapply(g$counts, function(z) z[[key]] %||% NA_real_, numeric(1))
        total <- count("clusters")
        draw <- count("drawn")
        invalid <- total > sizes | draw > selected | draw > total | total - draw > sizes - selected |
          (draw == total) != (selected == sizes) | (draw == 0) != (selected == 0)
        if (anyNA(c(total, draw)) || any(invalid)) {
          cli::cli_abort("Inconsistent cluster counts.")
        }
        sizes <- total
        selected <- draw
        df <- cluster_df(list(clusters = total, drawn = draw))
      } else if (any(vapply(g$counts, function(z) !is.null(z$clusters) || !is.null(z$drawn), logical(1)))) {
        cli::cli_abort("Unexpected cluster counts.")
      }
    }
  }
  for (s in x$reliability$summary) {
    bounds <- c(s$lower, s$upper)
    if ((s$valid_draws < 2 && length(bounds)) ||
          (s$valid_draws >= 2 && (length(bounds) != 2L || s$lower > s$upper))) {
      cli::cli_abort("Inconsistent reliability interval.")
    }
    if (s$units != n || s$paired > n || s$compared > s$reviewed || s$reviewed > (g$n %||% 0) ||
          s$excluded != s$reviewed - s$compared || s$missing_reviews + s$reviewed > (g$n %||% 0) ||
          s$unresolved > n || s$excluded > s$unresolved || s$valid_draws > x$reliability$boot ||
          (s$unstable %||% 0) > n ||
          (x$parameters$reps == 1 && (!is.null(s$unstable) || !is.null(s$pct_unanimous)))) {
      cli::cli_abort("Inconsistent reliability counts.")
    }
  }
  e <- x$estimate
  complex <- !is.null(g) && grepl("stratified|cluster", g$design)
  difference <- identical(e$method, "difference")
  if (!is.null(e$coefficients) && complex && !difference) {
    cli::cli_abort("Unweighted regression records cannot use stratified reviews.")
  }
  if (!is.null(e$coefficients)) {
    column <- function(key) vapply(e$coefficients, `[[`, numeric(1), key)
    terms <- vapply(e$coefficients, `[[`, character(1), "term")
    if (difference && (x$provenance_version != "1.4" || is.null(g$counts) ||
                         any(selected == 0 | (selected < 2 & selected < sizes)) ||
                         any((e$n_unlabeled == 0) != (column("std.error") == 0)))) {
      cli::cli_abort("Inconsistent finite-population regression.")
    }
    check_coefficients(column("estimate"), column("std.error"), column("conf.low"),
                       column("conf.high"), terms, e$conf, df)
    if (is.null(e$covariate_sha256)) external_terms(e$formula, terms)
  }
  if (!is.null(e$n_labeled) && (e$n_labeled + e$n_unlabeled != n || !identical(e$n_labeled, g$n))) {
    cli::cli_abort("Inconsistent estimate counts.")
  }
  if (!is.null(e$estimate) && (e$conf.low > e$estimate || e$conf.high < e$estimate ||
                                 e$n_used != n || e$n_incomplete > n || (e$n_unstable %||% 0) > n ||
                                 (complex && !difference))) {
    cli::cli_abort("Inconsistent estimate or interval.")
  }
  if (identical(e$method, "difference") && !is.null(e$estimate)) {
    if (is.null(g$counts) || any(selected == 0 | (selected < 2 & selected < sizes)) ||
          (e$n_unlabeled == 0) != (e$std.error == 0) || e$model_se != 0 || e$lambda != 1) {
      cli::cli_abort("Inconsistent finite-population design or interval.")
    }
  }
  invisible(TRUE)
}
