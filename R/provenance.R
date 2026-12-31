annotation_signature <- function(ann) {
  m <- attr(ann, "run_meta")
  fields <- names(attr(ann, "codebook")$schema$properties)
  cols <- c(m$id_col, ".text_hash", ".rep", fields)
  digest::digest(list(m, lapply(cols, function(nm) ann[[nm]])), algo = "sha256")
}


annotation_provenance <- function(ann, rel, gold, estimate = NULL) {
  g <- measurement_groups(ann)
  m <- g$meta
  book <- g$book
  if (nrow(ann) != m$units * m$reps || length(g$rows) != m$units) {
    cli::cli_abort("Supply all original replicate rows for run provenance.")
  }
  reliability <- NULL
  if (!is.null(rel)) {
    if (!inherits(rel, "foundry_reliability") || !identical(rel$run, annotation_signature(ann))) {
      cli::cli_abort("Reliability must describe these same annotation rows.")
    }
    if (!is.null(rel$group_by) || isTRUE(rel$weighted)) {
      cli::cli_abort("Use {.fn foundry_study} for grouped or weighted reliability results.")
    }
    # Free-text and continuous class labels can identify individual responses.
    public <- vapply(book$schema$properties, function(s) {
      s$type == "boolean" || !is.null(s$enum)
    }, logical(1))
    classes <- rel$per_class
    if (nrow(classes)) classes <- classes[classes$field %in% names(public)[public], ]
    reliability <- list(level = rel$level, boot = rel$boot, conf = rel$conf,
                        seed = rel$seed, threshold = rel$threshold,
                        summary = rel$summary, per_class = classes, text = report(rel))
  }
  inference <- estimate_record(estimate, ann, rel)
  design <- gold %||% rel$gold %||% inference$gold %||% attr(ann, "gold_design")
  n_reviewed <- inference$record$n_labeled %||% rel$n_human
  if (inherits(design, "foundry_gold_design")) {
    review_check(design$sample, design$record$id_col[1], ann)
    design <- design$record
  }
  sample_hash <- inference$sample_hash %||% rel$sample_hash
  review_verify(design, sample_hash, ann)
  if (!is.null(rel$sample_hash) && !identical(rel$sample_hash, sample_hash)) {
    cli::cli_abort("Reliability and estimate describe different review samples.")
  }
  if (!is.null(design)) {
    needed <- c("method", "n", "strata", "seed", "stratum", "population", "selected")
    if (!is.data.frame(design) || !all(needed %in% names(design)) ||
          sum(design$population) != m$units || sum(design$selected) != design$n[1] ||
          (!is.null(inference$record$n_labeled) && design$n[1] != n_reviewed)) {
      cli::cli_abort("Supply a gold design record for this population.")
    }
    if (!is.null(inference$record$n_labeled) && !identical(inference$record$method, "difference") &&
          any(design$method != "simple random")) {
      cli::cli_abort("A stratified design cannot be attributed to an unweighted estimate.")
    }
    for (known in list(rel$gold, inference$gold)) {
      if (!is.null(known) && !identical(design_hash(design), design_hash(known))) {
        cli::cli_abort("Review sampling design differs from the analysis.")
      }
    }
    # Do not copy the private per-ID membership attribute to aggregate counts.
    counts <- tibble::tibble(stratum = design$stratum, population = design$population,
                             selected = design$selected)
    if (!is.null(design[["clusters"]])) {
      counts$clusters <- design$clusters
      counts$drawn <- design$drawn
    }
    design <- list(n = design$n[1], design = design$method[1], strata = design$strata[1],
                   design_sha256 = design_hash(design),
                   sample_sha256 = design$sample_sha256[1],
                   seed = design$seed[1], counts = counts)
  } else if (!is.null(n_reviewed)) {
    design <- list(n = n_reviewed, design = "unspecified", strata = NULL, seed = NULL,
                   design_sha256 = NULL, sample_sha256 = sample_hash)
  }
  # Count each issued request once. Do not charge cached or shared rows.
  if (!all(c(".from_cache", ".shared", ".created", ".error") %in% names(ann)) ||
        anyNA(ann$.error) || anyNA(ann$.from_cache) || anyNA(ann$.shared)) {
    cli::cli_abort("Supply the original usage and error columns for provenance.")
  }
  sent <- !ann$.from_cache & !ann$.shared & !is.na(ann$.created)
  tokens <- function(column) {
    if (!column %in% names(ann)) return(NA_real_)
    sum(ann[[column]][sent])
  }
  input <- tokens(".prompt_tokens")
  output <- tokens(".completion_tokens")
  complete <- sum(sent) == m$plan$requests && !anyNA(c(input, output))
  cost <- if (complete && !is.null(m$rates)) {
    input * m$rates[["input"]] + output * m$rates[["output"]]
  }
  projection <- !is.null(inference$record$coefficients) && identical(inference$record$method, "difference")
  structure(list(
    provenance_version = if (!is.null(design$counts[["clusters"]]) || projection) {
      "1.4"
    } else if (!is.null(inference$record$covariate_sha256)) {
      "1.3"
    } else if (identical(inference$record$method, "difference") ||
                 identical(design$design, "custom stratified")) {
      "1.2"
    } else {
      "1.1"
    },
    created = foundry_utc_now(),
    codebook = list(name = book$name, version = book$version, sha256 = book$hash,
                    n_examples = length(book$examples),
                    schema = foundry_preserve_schema_arrays(book$schema)),
    model = list(id = observed_id(m, ".model"), version = observed_id(m, ".model_version"),
                 observed = m$observed_models, deployment = m$model, endpoint_sha256 = m$endpoint_sha256,
                 api = m$api),
    parameters = list(temperature = m$body$temperature, reps = m$reps, seed = m$seed,
                      mode = m$mode, max_output_tokens = m$body$max_output_tokens,
                      reasoning = m$body$reasoning, top_p = m$body$top_p,
                      started = m$started, finished = m$finished),
    data = list(n_units = m$units, id_col = m$id_col, text_col = m$text_col,
                unit_hash_algo = "sha256",
                sha256 = review_hash(ann[[m$id_col]][g$first], ann$.text_hash[g$first])),
    gold = design,
    usage = list(requests = m$plan$requests, cached = m$plan$cached, reused = m$plan$reused,
                 failures = sum(ann$.error), complete = complete,
                 prompt_tokens = if (complete) input, completion_tokens = if (complete) output,
                 rates = if (!is.null(m$rates)) as.list(m$rates), est_cost_usd = cost),
    reliability = reliability, estimate = inference$record,
    session = list(r_version = R.version.string, foundryR_version = m$package_version,
                   os = .Platform$OS.type, locale = Sys.getlocale("LC_CTYPE"))
  ), class = "foundry_provenance")
}


#' Describe an annotation run in reproducible text
#'
#' @param prov A [foundry_provenance()] record made from annotation rows.
#' @param style Use plain text or an APA-style sample size.
#' @return One paragraph generated locally from the record.
#' @export
#' @examples
#' \dontrun{
#' prov <- foundry_provenance(ann, reliability = rel)
#' methods_paragraph(prov)
#' }
methods_paragraph <- function(prov, style = c("generic", "apa")) {
  if (!inherits(prov, "foundry_provenance")) cli::cli_abort("Expected annotation provenance.")
  style <- match.arg(style)
  n <- prov$data$n_units
  sample <- if (style == "apa") sprintf("units (N = %d)", n) else sprintf("%d units", n)
  settings <- prov$parameters
  temp <- settings$temperature %||% "model default"
  text <- sprintf(paste("We used foundryR %s and deployment %s to annotate %s with codebook %s v%s.",
                        "We planned %d ratings per unit in %s mode (temperature %s).",
                        "%d ratings failed or were missing."),
                  prov$session$foundryR_version, prov$model$deployment, sample,
                  prov$codebook$name, prov$codebook$version, settings$reps,
                  settings$mode, temp, prov$usage$failures)
  if (!is.null(prov$gold)) {
    text <- paste(text, sprintf("The human review set comprised %d units (%s design).",
                                prov$gold$n, prov$gold$design))
    counts <- prov$gold$counts
    if (!is.null(counts[["clusters"]])) {
      text <- paste(text, sprintf("We reviewed all rows from %d of %d clusters.",
                                  sum(counts$drawn), sum(counts$clusters)))
    }
  }
  if (!is.null(prov$reliability)) text <- paste(text, prov$reliability$text)
  if (!is.null(prov$estimate)) text <- paste(text, estimate_paragraph(prov$estimate))
  text
}


#' Save an annotation record and a methods paragraph
#'
#' @param prov A [foundry_provenance()] record made from annotation rows.
#' @param path Output path without an extension. Existing files are protected.
#' @return Paths of the JSON and Markdown files, invisibly.
#' @export
#' @examples
#' \dontrun{
#' write_provenance(prov, "task-study")
#' }
write_provenance <- function(prov, path) {
  foundry_check_character_scalar(path, "path")
  paragraph <- methods_paragraph(prov)
  paths <- paste0(path, c(".json", ".md"))
  if (any(file.exists(paths))) cli::cli_abort("Provenance output already exists.")
  jsonlite::write_json(unclass(prov), paths[1], pretty = TRUE, digits = NA,
                       auto_unbox = TRUE, na = "null", null = "null", POSIXt = "ISO8601")
  writeLines(enc2utf8(paragraph), paths[2], useBytes = TRUE)
  invisible(paths)
}


# Keep the linkage check private. Sidecars contain only aggregate estimates.
review_signatures <- function(human, id, fields) {
  if (is.null(human)) return(NULL)
  fields <- intersect(fields, names(human))
  ids <- as.character(human[[id]])
  index <- order(ids, method = "radix")
  stats::setNames(lapply(fields, function(field) {
    digest::digest(list(ids[index], as.character(human[[field]])[index]), algo = "sha256")
  }), fields)
}


estimate_record <- function(estimate, ann, rel) {
  if (is.null(estimate)) return(NULL)
  if (inherits(estimate, "foundry_regression")) {
    if (!identical(study_hash(estimate), estimate$sha256)) cli::cli_abort("Regression inputs or results changed.")
    info <- attr(estimate, "foundry_ipd")
    record <- list(
      method = estimate$method, model = "ols", outcome = info$outcome, positive = info$positive,
      collapse = info$collapse, threshold = info$threshold, formula = estimate$formula,
      n_labeled = estimate$n_labeled, n_unlabeled = estimate$n_unlabeled,
      package_versions = if (estimate$method == "difference") {
        list(survey = info$survey_version)
      } else {
        list(ipd = info$ipd_version)
      },
      conf = estimate$conf,
      covariate_sha256 = info$covariate_sha256,
      coefficients = estimate$coefficients[c("term", "estimate", "std.error", "conf.low", "conf.high")]
    )
  } else if (inherits(estimate, "foundry_estimate")) {
    info <- attr(estimate, "foundry_ipd")
    keys <- c("outcome", "positive", "collapse", "threshold", "method", "estimate",
              "std.error", "conf.low", "conf.high", "conf", "lambda", "model_mean",
              "human_mean", "model_se", "human_se", "n_labeled", "n_unlabeled", "n_unstable",
              "n_incomplete", "n_used", "diagnostic")
    if (is.null(info) || nrow(estimate) != 1L || !all(keys %in% names(estimate))) {
      cli::cli_abort("Supply one complete {.fn foundry_estimate} result.")
    }
    record <- stats::setNames(lapply(keys, function(key) estimate[[key]]), keys)
    if (identical(record$method, "difference")) {
      record$formula <- "mean(f) + svytotal(Y - f) / N"
      record$model <- "finite population"
      record$package_versions <- list(survey = info$survey_version)
    } else {
      record$formula <- "Y - f ~ 1"
      record$model <- "ols"
      record$package_versions <- list(ipd = info$ipd_version)
    }
  } else if (isS4(estimate) && inherits(estimate, "ipd")) {
    fit <- estimate
    info <- attr(fit@data_l, "foundry_ipd")
    if (!is.null(info$gold) && any(info$gold$method != "simple random")) {
      cli::cli_abort("Cannot attribute an unweighted ipd regression to stratified or clustered reviews.")
    }
    fields <- info$covariates
    if (is.null(info$partitions) || !identical(info, attr(fit@data_u, "foundry_ipd")) ||
          !identical(info$partitions$labeled, ipd_partition(fit@data_l, info$id_col, fields)) ||
          !identical(info$partitions$unlabeled, ipd_partition(fit@data_u, info$id_col, fields))) {
      cli::cli_abort(c(
        "Cannot verify ipd fit against original rows and covariates from {.fn foundry_to_ipd}.",
        "i" = "For an external fit, supply a list of method and formula metadata instead."
      ))
    }
    if (!all(all.vars(fit@formula[[3]]) %in% fields) ||
          !identical(all.vars(fit@formula[[2]]), c("Y", "f"))) {
      cli::cli_abort("Register regression covariates with {.fn foundry_to_ipd} using {.arg data} before fitting.")
    }
    check_external_fit(fit)
    record <- list(
      method = fit@method, model = fit@model, outcome = info$outcome,
      positive = info$positive, collapse = info$collapse, threshold = info$threshold,
      formula = deparse1(fit@formula),
      n_labeled = nrow(fit@data_l), n_unlabeled = nrow(fit@data_u),
      package_versions = list(ipd = as.character(utils::packageVersion("ipd"))),
      coefficients = tibble::tibble(
        term = names(fit@coefficients), estimate = as.numeric(fit@coefficients),
        std.error = as.numeric(fit@se), conf.low = unname(fit@ci[, 1]),
        conf.high = unname(fit@ci[, 2])
      )
    )
  } else if (is.list(estimate) && !is.data.frame(estimate)) {
    foundry_check_character_scalar(estimate$method, "method")
    formula <- estimate$formula
    if (inherits(formula, "formula")) formula <- deparse1(formula)
    foundry_check_character_scalar(formula, "formula")
    versions <- estimate$package_versions
    if (!is.null(versions)) {
      if (is.null(names(versions)) || any(!nzchar(names(versions))) || anyDuplicated(names(versions))) {
        cli::cli_abort("Supply named {.arg package_versions}.")
      }
      versions <- lapply(versions, function(x) {
        foundry_check_character_scalar(x, "version")
        x
      })
    }
    record <- list(method = estimate$method, formula = formula, package_versions = versions)
    return(list(record = record))
  } else {
    cli::cli_abort("Supply a foundry estimate, an ipd fit or a list of estimate metadata.")
  }

  if (record$n_labeled + record$n_unlabeled != attr(ann, "run_meta")$units ||
        (!is.null(info) && !identical(info$run, annotation_signature(ann)))) {
    cli::cli_abort("Estimate must describe these same annotation rows.")
  }
  if (!is.null(rel$n_human) && rel$n_human != record$n_labeled) {
    cli::cli_abort("Reliability and estimate have different review counts.")
  }
  for (field in intersect(names(rel$reviews), names(info$reviews))) {
    if (!identical(rel$reviews[[field]], info$reviews[[field]])) {
      cli::cli_abort("Reliability and estimate use different human ratings.")
    }
  }
  list(record = record, gold = info$gold, sample_hash = info$sample_hash)
}


estimate_paragraph <- function(x) {
  if (is.null(x$estimate)) {
    return(sprintf("We used %s with the formula %s.", x$method, x$formula))
  }
  method <- if (x$method == "ppi_plusplus") "PPI++" else "PPI"
  outcome <- x$outcome
  if (!is.na(x$positive)) outcome <- paste(outcome, "=", x$positive)
  details <- if (is.na(x$n_unstable)) {
    "Stability was not assessed."
  } else {
    sprintf("We retained %d unstable units.", x$n_unstable)
  }
  if (!is.na(x$diagnostic)) details <- paste(details, x$diagnostic)
  if (identical(x$method, "difference")) {
    return(sprintf(paste("Using the finite-population difference estimator with survey %s,",
                         "we adjusted the prediction mean using %d reviews.",
                         "The estimated mean for %s was %.4f (%.1f%% interval %.4f to %.4f). %s"),
                   x$package_versions$survey, x$n_labeled, outcome, x$estimate,
                   100 * x$conf, x$conf.low, x$conf.high, details))
  }
  sprintf(
    paste("Using %s in ipd %s with %d reviewed and %d unreviewed units,",
          "we estimated a mean of %.4f for %s (%.1f%% confidence interval %.4f to %.4f).",
          "The prediction weight was %.3f. %s"),
    method, x$package_versions$ipd, x$n_labeled, x$n_unlabeled, x$estimate, outcome,
    100 * x$conf, x$conf.low, x$conf.high, x$lambda, details
  )
}


observed_id <- function(meta, field) {
  values <- unique(stats::na.omit(meta$observed_models[[field]]))
  if (length(values) == 1L) values[[1]] else NULL
}
