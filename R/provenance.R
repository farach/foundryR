annotation_signature <- function(ann) {
  m <- attr(ann, "run_meta")
  fields <- names(attr(ann, "codebook")$schema$properties)
  cols <- c(m$id_col, ".text_hash", ".rep", fields)
  digest::digest(list(m, lapply(cols, function(nm) ann[[nm]])), algo = "sha256")
}


annotation_provenance <- function(ann, rel, gold) {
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
    reliability <- list(level = rel$level, boot = rel$boot, conf = rel$conf,
                        seed = rel$seed, threshold = rel$threshold,
                        summary = rel$summary, per_class = rel$per_class, text = report(rel))
  }
  design <- gold %||% rel$gold %||% attr(ann, "gold_design")
  if (inherits(design, "foundry_gold_design")) design <- design$record
  if (!is.null(design)) {
    needed <- c("method", "n", "strata", "seed", "stratum", "population", "selected")
    if (!is.data.frame(design) || !all(needed %in% names(design)) ||
        sum(design$population) != m$units || sum(design$selected) != design$n[1]) {
      cli::cli_abort("Supply a gold design record for this population.")
    }
    design <- list(n = design$n[1], design = design$method[1], strata = design$strata[1],
                   seed = design$seed[1], counts = design[c("stratum", "population", "selected")])
  } else if (!is.null(rel$n_human)) {
    design <- list(n = rel$n_human, design = "unspecified", strata = NULL, seed = NULL)
  }
  # Count each issued request once. Do not charge cached or shared rows.
  sent <- !ann$.from_cache & !ann$.shared & !is.na(ann$.created)
  input <- sum(ann$.prompt_tokens[sent])
  output <- sum(ann$.completion_tokens[sent])
  complete <- sum(sent) == m$plan$requests && !anyNA(c(input, output))
  cost <- if (complete && !is.null(m$rates)) {
    input * m$rates[["input"]] + output * m$rates[["output"]]
  }
  structure(list(
    provenance_version = "1.0", created = foundry_utc_now(),
    codebook = list(name = book$name, version = book$version, sha256 = book$hash,
                    n_examples = length(book$examples),
                    schema = foundry_preserve_schema_arrays(book$schema)),
    model = list(id = m$model, deployment = m$model, endpoint_sha256 = m$endpoint_sha256,
                 api = m$api),
    parameters = list(temperature = m$body$temperature, reps = m$reps, seed = m$seed,
                      mode = m$mode, max_output_tokens = m$body$max_output_tokens,
                      reasoning = m$body$reasoning, top_p = m$body$top_p,
                      started = m$started, finished = m$finished),
    data = list(n_units = m$units, id_col = m$id_col, text_col = m$text_col,
                unit_hash_algo = "sha256"),
    gold = design,
    usage = list(requests = m$plan$requests, cached = m$plan$cached, reused = m$plan$reused,
                 failures = sum(ann$.error), complete = complete,
                 prompt_tokens = if (complete) input, completion_tokens = if (complete) output,
                 rates = if (!is.null(m$rates)) as.list(m$rates), est_cost_usd = cost),
    reliability = reliability, estimate = NULL,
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
  }
  if (!is.null(prov$reliability)) text <- paste(text, prov$reliability$text)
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
