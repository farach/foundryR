annotation_submit <- function(job, inputs, prompt, endpoint, api_key, token) {
  i <- job$pending
  job$batch_id <- NA_character_
  job$input_file_id <- NA_character_
  if (length(i)) {
    path <- tempfile(fileext = ".jsonl")
    on.exit(unlink(path))
    # Include the occurrence index for repeated texts with caching disabled.
    job$custom_id <- vapply(paste(job$keys[i], i), annotation_sha, character(1),
                            USE.NAMES = FALSE)
    info <- foundry_batch_requests(
      data.frame(key = job$custom_id, text = inputs), input = "text", path = path,
      model = job$meta$model, custom_id = "key", schema = job$book$schema,
      instructions = prompt, body = c(list(store = FALSE), job$meta$body)
    )
    file <- foundry_file_upload(path, purpose = "batch", endpoint = endpoint,
                                api_key = api_key, token = token)
    job$input_file_id <- file$file_id
    batch <- foundry_batch_create(file$file_id, endpoint = info$endpoint,
                                  endpoint_url = endpoint, api_key = api_key, token = token)
    job$batch_id <- batch$batch_id
  }
  job$manifest <- annotation_manifest(job)
  structure(job, class = "foundry_annotation_job")
}


# Check the saved mapping before any results can be joined or cached.
annotation_manifest <- function(job) {
  digest::digest(list(job$batch_id, job$ids, job$unit, job$reps, job$hashes,
                      job$keys, job$source, job$pending, job$custom_id,
                      job$book$hash, job$meta$endpoint_sha256),
                 algo = "sha256", serializeVersion = 2L)
}


#' @export
print.foundry_annotation_job <- function(x, ...) {
  cat("Annotation batch", if (is.na(x$batch_id)) "(local)" else x$batch_id, "\n")
  print(x$meta$plan)
  invisible(x)
}


#' Check or collect an annotation batch
#'
#' Save the returned job with `saveRDS()` to resume in another session.
#' It contains IDs, the codebook (including examples), paths and cached labels.
#' Reconnect to the same resource to collect. Collection never resubmits
#' requests. Partial results remain usable after expiration or cancellation.
#' Inspect service files with [foundry_batch_get()] and remove them with
#' [foundry_file_delete()] when your retention policy permits.
#'
#' @param job Result of [foundry_annotate()] with `mode = "batch"`.
#' @param endpoint,api_key,token Resource connection settings.
#' @return A status tibble or, for collection, a `foundry_annotation` tibble.
#' @export
#' @examples
#' \dontrun{
#' job <- foundry_annotate(tasks, text, book, "my-batch", id, mode = "batch")
#' saveRDS(job, "job.rds")
#' foundry_annotate_status(job)
#' ann <- foundry_annotate_collect(readRDS("job.rds"))
#' }
foundry_annotate_status <- function(job, endpoint = NULL, api_key = NULL, token = NULL) {
  if (!inherits(job, "foundry_annotation_job")) cli::cli_abort("Expected an annotation job.")
  if (!identical(job$manifest, annotation_manifest(job))) {
    cli::cli_abort("The saved batch mapping has changed. Reload the original job.")
  }
  if (is.na(job$batch_id)) return(tibble::tibble(status = "completed", batch_id = NA_character_))
  endpoint <- foundry_get_endpoint(endpoint, required = TRUE)
  if (!identical(annotation_sha(endpoint), job$meta$endpoint_sha256)) {
    cli::cli_abort("Use the same resource endpoint as the submitted batch.")
  }
  foundry_batch_get(job$batch_id, api_key = api_key, token = token, endpoint_url = endpoint)
}


#' @rdname foundry_annotate_status
#' @export
foundry_annotate_collect <- function(job, endpoint = NULL, api_key = NULL, token = NULL) {
  status <- foundry_annotate_status(job, endpoint, api_key, token)$status
  if (!status %in% c("completed", "failed", "cancelled", "expired")) {
    cli::cli_abort("Batch is still {.val {status}}. Check again later.")
  }
  on.exit(annotation_maintain(job), add = TRUE)
  if (!length(job$pending)) return(annotation_finish(job))
  annotation_specs(job$book)
  if (!identical(job$book$hash, job$meta$codebook_hash)) {
    cli::cli_abort("The job codebook differs from the submitted codebook.")
  }
  out <- foundry_batch_results(job$batch_id, api_key = api_key, token = token,
                               endpoint_url = endpoint)
  index <- match(out$custom_id, job$custom_id)
  if (anyNA(index) || anyDuplicated(index)) {
    cli::cli_abort("Unexpected or duplicate batch result IDs.")
  }
  job$rows[job$pending] <- list(list(error = paste("Missing batch result. Status", status)))
  for (j in seq_along(index)) {
    i <- job$pending[index[j]]
    raw <- out$raw_response[[j]]
    labels <- out[["structured"]][[j]]
    if (is.null(labels) && !is.na(out[["output_text"]][j] %||% NA_character_)) {
      labels <- foundry_parse_json_output(out$output_text[j])$value
    }
    job$rows[[i]] <- annotation_record(job, i, labels, raw, out$.error[j], out$.error_msg[j])
  }
  job$meta$batch_id <- job$batch_id
  annotation_finish(job)
}
