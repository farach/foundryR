#' Annotate text with a versioned codebook
#'
#' Each replicate uses a separate structured Responses request. Only scalar
#' string, enum, integer, number and boolean fields are supported. Examples
#' are appended to the instructions as JSON. Missing or blank texts and
#' unsuccessful requests stay in the table with missing labels.
#'
#' The plan estimates input using UTF-8 bytes for the text, prompt and schema
#' plus 128 for framing. It budgets the full output limit. This planning guard
#' cannot guarantee the provider's bill or account for transport retries.
#' With caching, identical texts within a replicate share one request. Set
#' `cache = FALSE` for independent draws for duplicate texts. Cache files hold
#' labels and usage. Protect them and saved jobs as study data. Change the
#' seed namespace or clear entries if a deployment changes in place.
#'
#' @param data A non-empty data frame.
#' @param text,id Bare or quoted names of a character column and a unique
#'   identifier column. Omitting `id` generates row numbers and warns.
#' @param codebook A [foundry_codebook()].
#' @param model One deployment name. Defaults to `AZURE_FOUNDRY_MODEL`.
#' @param reps Number of repeated labels per unit.
#' @param temperature Optional sampling temperature. Omitted by default.
#' @param seed Optional integer cache namespace recorded for reproducibility.
#'   This does not set a provider random seed or guarantee deterministic output.
#' @param mode Use immediate responses or submit a resource batch and collect
#'   with [foundry_annotate_collect()].
#' @param budget_usd Optional ceiling on the planned cost of new requests.
#' @param max_requests Optional maximum number of new logical requests.
#' @param cache Read and write successful results on disk.
#' @param verbose Print the plan before sending requests.
#' @param rates Named numeric vector `c(input = ..., output = ...)` in USD
#'   per token for the selected mode. Required for a dollar budget.
#' @param max_output_tokens Per-request output limit including reasoning.
#' @param cache_dir Root directory. Defaults to option `foundryR.cache_dir`
#'   or the foundryR user cache. Only the default user cache is trimmed
#'   automatically to 100 MiB. See [foundry_cache_prune()].
#' @param chunk_size Number of requests between cache checkpoints.
#' @param max_active Maximum concurrent realtime requests.
#' @param dry_run Return a plan without sending requests or writing cache entries.
#' @param reasoning Optional list with a single `effort` setting.
#' @param top_p Optional nucleus sampling parameter.
#' @param endpoint,project_endpoint,api_key,token Connection arguments as in
#'   [foundry_extract()]. Batch jobs require a resource endpoint.
#' @details `.deployment` records the requested alias. `.model` and
#'   `.model_version` reflect service metadata when present, otherwise NA.
#'   Reusing an alias after a redeployment can return old cached labels.
#' @return An annotation tibble with one row per unit and replicate, a
#'   serializable batch job, or a one-row dry-run plan. Inspect
#'   `attr(x, "failures")` for errors and `attr(x, "run_meta")` for settings.
#' @export
#' @examples
#' tasks <- data.frame(id = 1:2, text = c("Draft a memo", "Lift a box"))
#' book <- foundry_codebook("tasks", "1.0.0", "Can AI help?",
#'                          foundry_schema(help = schema_boolean()))
#' foundry_annotate(tasks, text, book, "demo", id, reps = 3,
#'   endpoint = "https://example.openai.azure.com", dry_run = TRUE, cache = FALSE)
#' \dontrun{
#' ann <- foundry_annotate(tasks, text, book, id = id, reps = 3)
#' foundry_consensus(ann)
#' }
foundry_annotate <- function(data, text, codebook, model = NULL, id = NULL,
                             reps = 1L, temperature = NULL, seed = NULL,
                             mode = c("realtime", "batch"), budget_usd = NULL,
                             max_requests = NULL, cache = TRUE, verbose = TRUE,
                             rates = NULL, max_output_tokens = 1024L,
                             cache_dir = NULL, chunk_size = 50L, max_active = 2L,
                             dry_run = FALSE, reasoning = NULL, top_p = NULL,
                             endpoint = NULL, project_endpoint = NULL,
                             api_key = NULL, token = NULL) {
  started <- foundry_utc_now()
  mode <- match.arg(mode)
  model <- foundry_resolve_model(model)
  specs <- annotation_specs(codebook)
  text_col <- rlang::as_name(rlang::ensym(text))
  id_expr <- rlang::enexpr(id)
  if (!is.data.frame(data) || !nrow(data) || anyDuplicated(names(data)) ||
        !is.character(data[[text_col]]) || !is.null(dim(data[[text_col]]))) {
    cli::cli_abort("Supply a non-empty data frame with a character text column.")
  }
  if (is.null(id_expr)) {
    cli::cli_warn("No ID supplied. Using row numbers in {.field .id}.")
    id_col <- ".id"
    ids <- seq_len(nrow(data))
  } else {
    id_col <- rlang::as_name(id_expr)
    if (!id_col %in% names(data)) cli::cli_abort("Unknown ID column {.field {id_col}}.")
    ids <- data[[id_col]]
    foundry_check_ids(ids)
  }
  if ((startsWith(id_col, ".") && id_col != ".id") || id_col %in% names(specs)) {
    cli::cli_abort("ID column conflicts with annotation fields.")
  }

  reps <- measurement_integer(reps, "reps")
  chunk_size <- measurement_integer(chunk_size, "chunk_size")
  max_active <- measurement_integer(max_active, "max_active")
  max_output_tokens <- measurement_integer(max_output_tokens, "max_output_tokens")
  if (!is.null(seed)) seed <- measurement_integer(seed, "seed", 0)
  if (!is.null(max_requests)) max_requests <- measurement_integer(max_requests, "max_requests", 0)
  foundry_check_logical_scalar(cache, "cache")
  foundry_check_logical_scalar(verbose, "verbose")
  foundry_check_logical_scalar(dry_run, "dry_run")
  if (!is.null(temperature)) measurement_number(temperature, "temperature", 0, 2)
  if (!is.null(top_p)) measurement_number(top_p, "top_p", 0, 1)
  if (!is.null(reasoning)) {
    if (!is.list(reasoning) || !identical(names(reasoning), "effort")) {
      cli::cli_abort("Supply {.arg reasoning} as a list with one effort level.")
    }
    foundry_check_character_scalar(reasoning$effort, "effort")
  }
  if (!is.null(rates)) {
    if (!is.numeric(rates) || !identical(sort(names(rates)), c("input", "output")) ||
          any(!is.finite(rates) | rates < 0)) {
      cli::cli_abort("Supply nonnegative per-token {.arg rates} named input and output.")
    }
  }
  if (!is.null(budget_usd)) {
    measurement_number(budget_usd, "budget_usd", 0, Inf)
    if (is.null(rates)) cli::cli_abort("A dollar budget requires {.arg rates}.")
  }

  route <- foundry_resolve_route("responses", endpoint, project_endpoint)
  if (route$route == "resource") {
    route$endpoint <- foundry_get_endpoint(route$endpoint, required = TRUE)
    foundry_check_character_scalar(route$endpoint, "endpoint")
  } else if (mode == "batch") {
    cli::cli_abort("Batch annotation requires a resource endpoint.")
  }
  body <- list(max_output_tokens = max_output_tokens)
  body$temperature <- temperature
  body$reasoning <- reasoning
  body$top_p <- top_p
  settings <- list(model = model, mode = mode, api = route$route,
                   endpoint_sha256 = annotation_sha(route$endpoint %||% route$project_endpoint),
                   seed = seed, body = body, codebook_hash = codebook$hash)
  meta <- c(settings, list(reps = reps, id_col = id_col, text_col = text_col,
                           started = started, rates = rates, units = nrow(data),
                           package_version = as.character(utils::packageVersion("foundryR"))))
  prompt <- codebook$instructions
  if (length(codebook$examples)) {
    prompt <- paste(prompt, "Examples", foundry_canonical_json(codebook$examples), sep = "\n")
  }
  texts <- unname(enc2utf8(data[[text_col]]))
  job <- annotation_prepare(texts, ids, codebook, settings, meta, cache, cache_dir)
  i <- job$pending
  inputs <- texts[job$unit[i]]
  overhead <- nchar(enc2utf8(prompt), "bytes") +
    nchar(enc2utf8(foundry_canonical_json(codebook$schema)), "bytes") + 128
  input <- sum(nchar(inputs, "bytes") + overhead)
  output <- length(i) * as.double(max_output_tokens)
  cost <- if (is.null(rates)) NA_real_ else input * rates[["input"]] + output * rates[["output"]]
  plan <- tibble::tibble(units = nrow(data), reps = reps, requests = length(i),
                         cached = sum(job$hits), reused = sum(job$source != seq_along(job$source)),
                         mode = mode, input_tokens = input, output_tokens = output,
                         est_cost_usd = cost)
  job$meta$plan <- plan
  if (verbose) {
    price <- if (is.na(cost)) "" else sprintf(", estimated USD %.6f", cost)
    cli::cli_inform(paste0("{plan$units} units x {reps} reps, {length(i)} {mode} requests, ",
                           "{plan$cached} cached, {plan$reused} shared{price}."))
  }
  if (dry_run) return(plan)
  if (!is.null(max_requests) && length(i) > max_requests) {
    cli::cli_abort("Plan needs {length(i)} requests, exceeding {.arg max_requests} ({max_requests}).")
  }
  if (!is.null(budget_usd) && cost > budget_usd) {
    cli::cli_abort("Planned USD {cost} exceeds {.arg budget_usd} ({budget_usd}).")
  }
  if (interactive() && length(i) > 1000L && is.null(max_requests) && is.null(budget_usd)) {
    if (!isTRUE(utils::askYesNo(sprintf("Send %d annotation requests?", length(i))))) {
      cli::cli_abort("Annotation cancelled.")
    }
  }

  annotate_backend(job, inputs, prompt, route, api_key, token, chunk_size, max_active)
}


# Internal dispatch keeps the planner and downstream measurement independent
# of the code that issues requests. Never include credentials in the saved job.
annotate_backend <- function(job, ...) {
  UseMethod("annotate_backend")
}


#' @export
annotate_backend.default <- function(job, inputs, prompt, route, api_key, token, chunk_size, max_active, ...) {
  if (job$meta$mode == "batch") {
    return(annotation_submit(job, inputs, prompt, route$endpoint, api_key, token))
  }
  on.exit(annotation_maintain(job), add = TRUE)
  i <- job$pending
  codebook <- job$book
  model <- job$meta$model
  body <- job$meta$body
  for (group in split(seq_along(i), ceiling(seq_along(i) / chunk_size))) {
    rows <- do.call(foundry_extract, c(list(
      text = inputs[group], schema = codebook$schema, instructions = prompt,
      model = model, flatten = FALSE, store = FALSE, max_active = max_active,
      progress = FALSE, api_key = api_key, token = token,
      endpoint = route$endpoint, project_endpoint = route$project_endpoint
    ), body))
    for (j in seq_along(group)) {
      k <- i[group[j]]
      job$rows[[k]] <- annotation_record(job, k, rows$.data[[j]], rows$raw_response[[j]],
                                         rows$.error[j], rows$.error_msg[j])
    }
  }
  annotation_finish(job)
}


measurement_number <- function(x, arg, min, max) {
  if (!is.numeric(x) || length(x) != 1L || !is.finite(x) || x < min || x > max) {
    cli::cli_abort("{.arg {arg}} must be a finite number between {min} and {max}.")
  }
}


measurement_integer <- function(x, arg, min = 1L) {
  measurement_number(x, arg, min, .Machine$integer.max)
  if (x != trunc(x)) cli::cli_abort("{.arg {arg}} must be a whole number.")
  as.integer(x)
}
