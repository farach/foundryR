annotation_specs <- function(book) {
  foundry_check_codebook(book, "codebook")
  hash <- foundry_codebook_hash(book$instructions, book$schema, book$examples, book$version)
  if (!identical(hash, book$hash)) {
    cli::cli_abort("Codebook changed. Rebuild it with {.fn foundry_codebook}.")
  }
  specs <- book$schema$properties
  if (!length(specs) || is.null(names(specs)) || anyDuplicated(names(specs)) ||
        any(!nzchar(names(specs)) | startsWith(names(specs), "."))) {
    cli::cli_abort("Use unique label names without leading dots.")
  }
  for (field in specs) {
    if (!is.character(field$type) || length(field$type) != 1L ||
          !field$type %in% c("boolean", "number", "integer", "string")) {
      cli::cli_abort("Use scalar labels for annotation and {.fn foundry_extract} for nested data.")
    }
  }
  specs
}


annotation_scalar <- function(x, field) {
  if (length(x) != 1L || !is.atomic(x) || is.na(x)) return(FALSE)
  ok <- switch(field$type,
    boolean = is.logical(x),
    string = is.character(x),
    integer = is.numeric(x) && is.finite(x) && x == trunc(x) && abs(x) <= .Machine$integer.max,
    number = is.numeric(x) && is.finite(x)
  )
  ok && (is.null(field$enum) || x %in% unlist(field$enum, use.names = FALSE))
}


annotation_valid <- function(labels, specs) {
  is.list(labels) && length(labels) == length(specs) &&
    setequal(names(labels), names(specs)) &&
    all(vapply(names(specs), function(nm) annotation_scalar(labels[[nm]], specs[[nm]]), logical(1)))
}


annotation_prepare <- function(texts, ids, book, settings, meta, cache, cache_dir) {
  unit <- rep(seq_along(ids), each = meta$reps)
  reps <- rep(seq_len(meta$reps), times = length(ids))
  hashes <- vapply(texts, function(x) if (is.na(x)) NA_character_ else annotation_sha(x),
                   character(1), USE.NAMES = FALSE)
  prefix <- annotation_sha(foundry_canonical_json(settings))
  keys <- vapply(paste(prefix, hashes[unit], reps), annotation_sha, character(1), USE.NAMES = FALSE)
  rows <- vector("list", length(unit))
  valid <- (!is.na(texts) & nzchar(trimws(texts)))[unit]
  rows[!valid] <- list(list(error = "Missing or blank input."))
  source <- seq_along(unit)
  hits <- rep(FALSE, length(unit))
  paths <- NULL
  managed <- cache && is.null(cache_dir) && is.null(getOption("foundryR.cache_dir"))
  if (cache) {
    source[valid] <- match(keys[valid], keys)
    paths <- file.path(annotation_cache_root(cache_dir), book$hash, paste0(keys, ".json"))
    for (i in which(valid & source == seq_along(unit) & file.exists(paths))) {
      hit <- annotation_read(paths[i], keys[i], book$schema$properties)
      if (!is.null(hit)) {
        rows[[i]] <- hit
        hits[i] <- TRUE
      }
    }
  }
  list(ids = ids, unit = unit, reps = reps, hashes = hashes, keys = keys,
       rows = rows, source = source, hits = hits, paths = paths, managed = managed,
       pending = which(valid & !hits & source == seq_along(unit)),
       book = book, meta = meta)
}


annotation_tokens <- function(x) {
  if (!is.numeric(x) || length(x) != 1L || !is.finite(x) || x < 0 ||
        x > .Machine$integer.max || x != trunc(x)) return(NA_integer_)
  as.integer(x)
}


annotation_record <- function(job, i, labels, raw, failed, message) {
  valid <- !isTRUE(failed) && (is.null(raw$status) || identical(raw$status, "completed")) &&
    annotation_valid(labels, job$book$schema$properties)
  row <- list(model = service_identity(raw[["model"]]),
              version = service_identity(raw[["model_version"]]),
              input = annotation_tokens(raw$usage$input_tokens),
              output = annotation_tokens(raw$usage$output_tokens),
              response = raw$id, created = as.numeric(foundry_utc_now()))
  if (!valid) {
    row$error <- if (length(message) && !is.na(message) && nzchar(message)) {
      message
    } else {
      "Missing or invalid structured label."
    }
    return(row)
  }
  row$labels <- labels
  if (!is.null(job$paths)) annotation_write(job$paths[i], job$keys[i], row)
  row
}


annotation_finish <- function(job) {
  meta <- job$meta
  book <- job$book
  rows <- job$rows[job$source]
  shared <- job$source != seq_along(rows)
  hits <- job$hits[job$source]
  get <- function(field, default) {
    vapply(rows, function(x) x[[field]] %||% default, default, USE.NAMES = FALSE)
  }
  result <- tibble::tibble(id = job$ids[job$unit], .text_hash = job$hashes[job$unit],
                           .rep = job$reps)
  names(result)[1] <- meta$id_col
  for (name in names(book$schema$properties)) {
    type <- book$schema$properties[[name]]$type
    default <- switch(type, string = NA_character_, integer = NA_integer_,
                      boolean = NA, number = NA_real_)
    result[[name]] <- vapply(rows, function(x) {
      value <- x$labels[[name]] %||% default
      if (type == "integer") as.integer(value) else value
    }, default, USE.NAMES = FALSE)
  }
  result$.model <- get("model", NA_character_)
  result$.model_version <- get("version", NA_character_)
  meta$observed_models <- unique(result[c(".model", ".model_version")])
  if (nrow(unique(meta$observed_models[!is.na(meta$observed_models$.model), ])) > 1L) {
    cli::cli_warn("Multiple service model identities detected. Check deployment changes and cached ratings.")
  }
  result$.deployment <- meta$model
  result$.temperature <- as.double(meta$body$temperature %||% NA_real_)
  result$.codebook <- book$name
  result$.codebook_version <- book$version
  result$.codebook_hash <- book$hash
  result$.response_id <- get("response", NA_character_)
  result$.prompt_tokens <- get("input", NA_integer_)
  result$.completion_tokens <- get("output", NA_integer_)
  result$.created <- as.POSIXct(get("created", NA_real_), origin = "1970-01-01", tz = "UTC")
  result$.from_cache <- hits
  result$.shared <- shared
  result$.error_msg <- get("error", NA_character_)
  result$.error <- !is.na(result$.error_msg)
  meta$finished <- foundry_utc_now()
  attr(result, "failures") <- result[result$.error, c(meta$id_col, ".rep", ".error_msg")]
  attr(result, "codebook") <- book
  attr(result, "run_meta") <- meta
  class(result) <- c("foundry_annotation", class(result))
  result
}


service_identity <- function(x) {
  if (is.character(x) && length(x) == 1L && !is.na(x) && nzchar(x)) x else NA_character_
}
