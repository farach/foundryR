#' Export a measurement study to a new directory
#'
#' Writes an aggregate `manifest.json`, `methods.md`, CSV tables and
#' `reproduce.R`. Group, field, reviewer and run names are replaced by
#' integer indices. No raw inputs are exported by default. Small cells and
#' aggregates may still be sensitive. Inspect them before sharing.
#'
#' Keep an independent private copy with [saveRDS()]. From the export directory
#' run `Rscript reproduce.R /path/to/trusted-study.rds` with the original
#' package versions. Only read trusted files and scripts. The script checks
#' the tables, reruns the analysis on saved ratings and verifies the results.
#' Aggregate files alone cannot recreate the inputs or call the model again.
#'
#' @inheritParams foundry_study
#' @param path A new directory for the export.
#' @param include_private If true, include `study.rds` containing sensitive
#'   inputs. Protect the whole directory when using this option.
#' @return Invisibly, paths to files written.
#' @seealso [foundry_study()] for a runnable example.
#' @export
foundry_export_study <- function(study, path, include_private = FALSE) {
  foundry_validate_study(study)
  foundry_check_character_scalar(path, "path")
  if (!isTRUE(include_private) && !isFALSE(include_private)) cli::cli_abort("Use TRUE or FALSE for private export.")
  if (file.exists(path) || !dir.create(path, recursive = TRUE, mode = "0700", showWarnings = FALSE)) {
    cli::cli_abort("Use a new directory for the study export.")
  }
  tables <- study_tables(study)
  for (key in names(tables)) {
    utils::write.csv(tables[[key]], file.path(path, paste0(key, ".csv")), na = "", row.names = FALSE)
  }
  writeLines(study_methods(study), file.path(path, "methods.md"))
  writeLines(study_script(), file.path(path, "reproduce.R"))
  files <- c("methods.md", paste0(names(tables), ".csv"))
  hashes <- vapply(files, function(f) digest::digest(file = file.path(path, f), algo = "sha256"), character(1))
  fit <- study$estimate
  rel <- study$reliability
  p <- study$plan
  manifest <- list(
    study_version = study$version, study_sha256 = study$sha256, private = include_private,
    created = study$created, foundryR = study$package, R = study$r_version,
    units = sum(study$design$record$population), reviews = nrow(study$design$sample),
    reps = attr(study$annotations, "run_meta")$reps, codebook_sha256 = study$codebook$hash,
    design = study$design$record$method[1], sampling_seed = study$design$record$seed[1],
    estimate = if (!is.null(fit)) {
      info <- attr(fit, "foundry_ipd")
      list(method = fit$method[1], collapse = fit$collapse[1], conf = fit$conf[1], threshold = fit$threshold[1],
           survey = info$survey_version, ipd = info$ipd_version)
    },
    reliability = if (!is.null(rel)) c(rel[c("level", "seed", "boot", "conf", "threshold")],
                                       list(grouped = !is.null(rel$group_by), weighted = isTRUE(rel$weighted))),
    planning = if (inherits(p, "foundry_allocation")) {
      attr(p, "settings")[c("allocation", "min_reviews", "collapse", "threshold", "effect")]
    } else if (!is.null(p)) {
      attr(p, "settings")[c("collapse", "threshold", "review_cost", "annotation_cost")]
    },
    comparison = if (!is.null(study$comparison)) {
      c(study$comparison[c("boot", "seed", "conf", "threshold")], list(weighted = isTRUE(study$weighted)))
    },
    sha256 = as.list(hashes)
  )
  jsonlite::write_json(manifest, file.path(path, "manifest.json"), pretty = TRUE,
                       auto_unbox = TRUE, digits = NA, null = "null", na = "null")
  if (include_private) saveRDS(study, file.path(path, "study.rds"))
  invisible(list.files(path, full.names = TRUE))
}


study_tables <- function(x) {
  # Project only known statistics. Never forward arbitrary metadata or factor labels.
  fields <- names(x$codebook$schema$properties)
  runs <- c("primary", names(x$runs))
  numeric_table <- function(data, columns) {
    stats <- lapply(columns, function(k) as.numeric(data[[k]]))
    as.data.frame(stats::setNames(stats, columns), optional = TRUE)
  }
  record <- x$design$record
  result <- list(design = data.frame(stratum = seq_len(nrow(record)), population = record$population,
                                     selected = record$selected, probability = sampling_counts(record)$probability))
  if (!is.null(record[["clusters"]])) {
    result$design$clusters <- record$clusters
    result$design$drawn <- record$drawn
  }
  if (inherits(x$estimate, "foundry_regression")) {
    tab <- x$estimate$coefficients
    cols <- c("estimate", "std.error", "conf.low", "conf.high", "human_only", "model_only")
    result$coefficients <- data.frame(term = seq_len(nrow(tab)), numeric_table(tab, cols))
    v <- x$estimate$covariance
    if (!is.null(v)) {
      result$covariance <- data.frame(first = as.vector(row(v)), second = as.vector(col(v)), value = as.vector(v))
    }
  } else if (inherits(x$estimate, "foundry_domains")) {
    cols <- c("units", "reviewed", "model_mean", "estimate", "std.error", "conf.low", "conf.high")
    k <- seq_len(nrow(x$estimate))
    result$groups <- data.frame(group = k, numeric_table(x$estimate, cols))
    v <- attr(x$estimate, "covariance")
    result$covariance <- data.frame(first = as.vector(row(v)), second = as.vector(col(v)), value = as.vector(v))
  } else if (!is.null(x$estimate)) {
    result$estimate <- numeric_table(x$estimate, c("estimate", "std.error", "conf.low", "conf.high",
                                                   "model_mean", "human_mean", "model_se", "human_se",
                                                   "lambda", "n_used", "n_labeled", "n_unstable", "n_incomplete"))
  }
  measures <- c("units", "paired", "alpha", "lower", "upper", "valid_draws", "pct_unanimous", "unstable",
                "unresolved", "reviewed", "missing_reviews", "excluded", "compared", "accuracy", "kappa")
  if (!is.null(x$reliability)) {
    s <- x$reliability$summary
    tab <- numeric_table(s, measures)
    if (isTRUE(x$reliability$weighted)) {
      stats <- c("raw_accuracy", "accuracy_se", "accuracy_low", "accuracy_high", "weighted_compared")
      tab <- cbind(tab, numeric_table(s, stats))
    }
    tab$field <- match(s$field, fields)
    if ("group" %in% names(s)) {
      tab$group <- match(s$group, unique(s$group))
      tab <- cbind(tab, numeric_table(s, c("resolution", "review_coverage", "comparison_coverage")))
    }
    result$reliability <- tab
  }
  if (!is.null(x$adjudication)) {
    a <- x$adjudication$agreement
    result$agreement <- data.frame(field = match(a$field, fields), first = match(a$first, names(x$reviews)),
                                   second = match(a$second, names(x$reviews)),
                                   numeric_table(a, c("compared", "agreement", "kappa")))
  }
  if (!is.null(x$comparison)) {
    s <- x$comparison$summary
    if (isTRUE(x$weighted)) measures <- c(measures, "accuracy_se", "accuracy_low", "accuracy_high")
    result$runs <- data.frame(run = match(s$run, runs), field = match(s$field, fields),
                              numeric_table(s, c("reps", "usd_per_1000", measures)))
    a <- x$comparison$pairs
    result$pairs <- data.frame(field = match(a$field, fields), first = match(a$first, runs),
                               second = match(a$second, runs),
                               numeric_table(a, c("paired", "agreement", "alpha", "alpha_lower", "alpha_upper",
                                                  "compared", "accuracy_diff", "lower", "upper")))
  }
  if (inherits(x$plan, "foundry_allocation")) {
    cols <- c("population", "pilot_reviews", "residual_sd", "assumed_sd", "reviews", "probability",
              "review_usd", "annotation_usd", "total_usd", "margin", "half_width", "conf", "budget_usd")
    result$plan <- data.frame(stratum = seq_len(nrow(x$plan)), numeric_table(x$plan, cols))
    result$sensitivity <- numeric_table(attr(x$plan, "sensitivity"), c("sd_multiplier", "half_width", "power"))
  } else if (!is.null(x$plan)) {
    result$plan <- data.frame(scenario = x$plan$scenario,
                              numeric_table(x$plan, c("population", "pilot_reviews", "accuracy", "sd",
                                                      "reviews", "margin", "half_width", "conf", "effect",
                                                      "power", "review_usd", "annotation_usd", "total_usd")))
  }
  result
}


study_methods <- function(x) {
  r <- x$design$record
  fit <- x$estimate
  rel <- x$reliability
  c("# Measurement study", "",
    sprintf("We sampled %d of %d units by %s sampling without replacement.",
            sum(r$selected), sum(r$population), r$method[1]),
    if (!is.null(r[["clusters"]])) {
      sprintf("We reviewed every row in %d of %d clusters.", sum(r$drawn), sum(r$clusters))
    },
    if (!is.null(x$adjudication)) {
      sprintf("After adjudication, %d review cells remained unresolved.", nrow(x$adjudication$unresolved))
    },
    if (!is.null(fit)) {
      if (inherits(fit, "foundry_regression")) {
        if (fit$method == "difference") {
          "We corrected the fixed population regression using design-weighted residual totals."
        } else {
          sprintf("We fitted a corrected linear regression with %s using a simple random review.", fit$method)
        }
      } else if (fit$method[1] == "difference") {
        paste("We added the design-weighted mean review residual to the fixed population prediction mean.",
              "Standard errors include finite population corrections.")
      } else {
        sprintf("We fitted %s with ipd on a simple random review sample.", fit$method)
      }
    },
    if (!is.null(fit)) unique(stats::na.omit(fit$diagnostic)),
    if (!is.null(rel)) {
      sprintf("We used %s alpha with %d unit bootstrap draws. Accuracy describes resolved reviews only.",
              rel$level, rel$boot)
    },
    if (isTRUE(rel$weighted)) "Validation estimates use inverse selection weights.",
    if (!is.null(x$comparison)) "The paired comparisons use the same units across runs.",
    if (isTRUE(x$comparison$weighted)) "Paired accuracy differences use inverse selection weights.",
    if (inherits(x$plan, "foundry_allocation")) {
      "Planned reviews assume independent sampling within strata and stable residual variation."
    } else if (!is.null(x$plan)) {
      "Planned reviews assume simple random sampling and stable pilot variation."
    },
    "", "Check small cells before sharing. Numeric indices replace names within each table.",
    "Keep private inputs secure. To replay offline, run the following from this directory",
    "", "    Rscript reproduce.R /path/to/trusted-study.rds")
}


study_script <- function() {
  c("args <- commandArgs(trailingOnly = TRUE)",
    "if (length(args) != 1L) stop(\"Supply the path to a trusted private study RDS.\")",
    "m <- jsonlite::read_json(\"manifest.json\")",
    "x <- readRDS(args[1])",
    "stopifnot(identical(x$sha256, m$study_sha256), foundryR::foundry_validate_study(x))",
    "tmp <- tempfile(\"replay-\")",
    "foundryR::foundry_export_study(x, tmp)",
    "check <- jsonlite::read_json(file.path(tmp, \"manifest.json\"))",
    "metadata <- setdiff(names(check), c(\"private\", \"sha256\"))",
    "stopifnot(identical(names(m), names(check)), identical(m[metadata], check[metadata]))",
    "stopifnot(identical(names(m$sha256), names(check$sha256)))",
    "for (f in names(check$sha256)) {",
    "  stopifnot(identical(digest::digest(file = f, algo = \"sha256\"), m$sha256[[f]]))",
    "  if (endsWith(f, \".csv\")) {",
    "    stopifnot(isTRUE(all.equal(read.csv(f), read.csv(file.path(tmp, f)), tolerance = 1e-10)))",
    "  }",
    "}",
    "message(\"Replayed the study and verified the exported tables.\")")
}
