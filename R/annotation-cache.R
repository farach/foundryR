annotation_sha <- function(x) {
  digest::digest(enc2utf8(x), algo = "sha256", serialize = FALSE)
}


annotation_cache_root <- function(cache_dir) {
  path <- cache_dir %||% getOption("foundryR.cache_dir", tools::R_user_dir("foundryR", "cache"))
  foundry_check_character_scalar(path, "cache_dir")
  file.path(path.expand(path), "annotations-v1")
}


annotation_cache_files <- function(cache_dir, codebook) {
  root <- annotation_cache_root(cache_dir)
  if (is.null(codebook)) {
    dirs <- list.files(root, "^[a-f0-9]{64}$", full.names = TRUE)
  } else {
    foundry_check_codebook(codebook, "codebook")
    if (!grepl("^[a-f0-9]{64}$", codebook$hash)) cli::cli_abort("Invalid codebook hash.")
    dirs <- file.path(root, codebook$hash)
  }
  if (!length(dirs)) return(character())
  list.files(dirs, "^[a-f0-9]{64}[.]json$", full.names = TRUE)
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
