annotation_sha <- function(x) {
  digest::digest(enc2utf8(x), algo = "sha256", serialize = FALSE)
}


annotation_default_dir <- function() tools::R_user_dir("foundryR", "cache")


annotation_cache_root <- function(cache_dir) {
  path <- cache_dir %||% getOption("foundryR.cache_dir", annotation_default_dir())
  foundry_check_character_scalar(path, "cache_dir")
  file.path(path.expand(path), "annotations-v1")
}


annotation_cache_files <- function(cache_dir, codebook) {
  root <- annotation_cache_root(cache_dir)
  if (!is.null(codebook)) {
    foundry_check_codebook(codebook, "codebook")
    if (!grepl("^[a-f0-9]{64}$", codebook$hash)) cli::cli_abort("Invalid codebook hash.")
  }
  # Never follow links when enumerating records for automatic removal.
  if (!dir.exists(root) || !isTRUE(Sys.readlink(root) == "")) return(character())
  dirs <- if (is.null(codebook)) {
    list.files(root, "^[a-f0-9]{64}$", full.names = TRUE)
  } else {
    file.path(root, codebook$hash)
  }
  dirs <- dirs[which(dir.exists(dirs) & Sys.readlink(dirs) == "")]
  if (!length(dirs)) return(character())
  files <- list.files(dirs, "^[a-f0-9]{64}[.]json$", full.names = TRUE)
  files[which(!dir.exists(files) & Sys.readlink(files) == "")]
}


#' Inspect the annotation cache
#'
#' Counts JSON records, including unreadable ones. Use
#' `foundry_cache_clear(type = "annotations")` to remove annotation entries.
#' @param cache_dir Optional root directory used by [foundry_annotate()].
#' @param codebook Optional [foundry_codebook()] restricting the count to one hash.
#' @return A one-row tibble with entry and byte counts.
#' @export
#' @examples
#' foundry_cache_status(tempdir())
foundry_cache_status <- function(cache_dir = NULL, codebook = NULL) {
  files <- annotation_cache_files(cache_dir, codebook)
  tibble::tibble(entries = length(files), bytes = sum(file.size(files), na.rm = TRUE))
}


#' Preview or prune cached annotations
#'
#' Retain the newest records by file modification time, breaking ties by
#' file name. The size limit covers all codebooks together unless you specify
#' one. Embeddings, unrelated files and saved batch jobs are left alone.
#'
#' After realtime annotation or batch collection, foundryR automatically
#' trims its default user cache to 100 MiB. Directories supplied through
#' `cache_dir` or the `foundryR.cache_dir` option are managed by the caller.
#' Save study results separately. Removed ratings may incur new charges on
#' a subsequent run. Use `max_requests = 0` to require a cache hit.
#'
#' @param cache_dir Optional root directory used by [foundry_annotate()].
#' @param codebook Optional [foundry_codebook()] limiting the files considered.
#' @param max_bytes Nonnegative byte limit. Zero selects all records.
#' @param dry_run Preview the selection. Set to `FALSE` to remove files.
#' @return A one-row tibble giving the original entry and byte counts,
#'   selected entries and bytes, and actual removals and failures.
#' @seealso [foundry_cache_status()], [foundry_cache_clear()]
#' @export
#' @examples
#' cache <- tempfile("study-")
#' foundry_cache_prune(cache, max_bytes = 10 * 1024^2)
#' foundry_cache_prune(cache, max_bytes = 10 * 1024^2, dry_run = FALSE)
foundry_cache_prune <- function(cache_dir = NULL, codebook = NULL,
                                max_bytes = 100 * 1024^2, dry_run = TRUE) {
  foundry_check_logical_scalar(dry_run, "dry_run")
  measurement_number(max_bytes, "max_bytes", 0, .Machine$double.xmax)
  files <- annotation_cache_files(cache_dir, codebook)
  info <- file.info(files, extra_cols = FALSE)
  available <- which(!is.na(info$size) & !is.na(info$mtime) & !info$isdir)
  newest <- available[order(-as.numeric(info$mtime[available]), files[available], method = "radix")]
  sizes <- info$size[newest]
  drop <- cumsum(sizes) > max_bytes | max_bytes == 0
  deleted <- logical()
  if (!dry_run && any(drop)) deleted <- file.remove(files[newest[drop]])
  tibble::tibble(entries = length(newest), bytes = sum(sizes),
                 selected = sum(drop), selected_bytes = sum(sizes[drop]),
                 removed = sum(deleted), failed = sum(!deleted))
}


annotation_maintain <- function(job) {
  if (!isTRUE(job$managed)) return(invisible(NULL))
  # A saved batch can be collected with different options or on another host.
  root <- annotation_default_dir()
  first <- file.path(annotation_cache_root(root), job$book$hash, paste0(job$keys[1], ".json"))
  if (identical(job$paths[1], first)) {
    foundry_cache_prune(root, dry_run = FALSE)
  }
  invisible(NULL)
}


annotation_read <- function(path, key, specs) {
  if (!file.exists(path)) return(NULL)
  tryCatch({
    text <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "")
    # Parse only literal JSON. A corrupt entry must never resolve as a URL or path.
    hit <- jsonlite::parse_json(text, simplifyVector = FALSE)
    if (!identical(hit$key, key) || !annotation_valid(hit$labels, specs) ||
          !is.numeric(hit$created) || length(hit$created) != 1L ||
          !is.finite(hit$created)) return(NULL)
    hit$model <- service_identity(hit[["model"]])
    hit$version <- service_identity(hit[["version"]])
    hit$input <- annotation_tokens(hit$input)
    hit$output <- annotation_tokens(hit$output)
    hit
  }, error = function(e) NULL)
}


annotation_write <- function(path, key, row) {
  folder <- dirname(path)
  if (!dir.exists(folder)) dir.create(folder, recursive = TRUE, showWarnings = FALSE, mode = "0700")
  tmp <- tempfile(tmpdir = folder)
  on.exit(unlink(tmp))
  payload <- list(key = key, labels = row$labels, model = row$model,
                  version = row$version, input = row$input,
                  output = row$output, created = row$created)
  tryCatch({
    jsonlite::write_json(payload, tmp, auto_unbox = TRUE, digits = NA, na = "null")
    if (!file.rename(tmp, path)) cli::cli_warn("Could not replace annotation cache entry.")
  }, error = function(e) {
    cli::cli_warn("Could not write annotation cache entry: {conditionMessage(e)}")
  })
}
