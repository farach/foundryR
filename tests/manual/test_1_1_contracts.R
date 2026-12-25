# Explicit opt-in only. Uses existing deployments, sends synthetic data, and
# incurs inference charges. No files, agents, batch jobs or deployments are created.
stopifnot(identical(Sys.getenv("FOUNDRYR_TEST_1_1"), "yes"))
suppressPackageStartupMessages(library(foundryR))
stopifnot(packageVersion("foundryR") == "1.1.0")
checks <- commandArgs(trailingOnly = TRUE)
stopifnot(length(checks) > 0L)
failed <- character()
check <- function(name, code) {
  if (!name %in% checks) return(invisible(NULL))
  tryCatch({
    force(code)
    cat(name, "OK\n")
  }, error = function(e) {
    failed <<- c(failed, name)
    msg <- gsub("https?://[^[:space:]]+", "<endpoint>", conditionMessage(e))
    cat(name, "FAILED", substr(msg, 1L, 320L), "\n")
  })
}

check("discovery", {
  catalog <- foundry_models()
  deployments <- foundry_deployments()
  stopifnot(nrow(catalog) > 0, nrow(deployments) > 0,
            any(!is.na(catalog$inference_retirement)))
  one <- foundry_deployments(name = deployments$name[[1]])
  same <- foundry_deployments(model_name = one$model_name)
  stopifnot(identical(one$name, deployments$name[[1]]),
            one$name %in% same$name, all(same$model_name == one$model_name))
  cat(nrow(catalog), "models,", nrow(deployments), "deployments\n")
})

check("stream", {
  chunks <- character()
  out <- foundry_response(
    "Reply with only the word blue.", store = FALSE,
    reasoning_effort = "minimal", verbosity = "low", max_output_tokens = 128L,
    on_event = function(event) {
      if (identical(event$type, "response.output_text.delta")) {
        chunks <<- c(chunks, event$delta)
      }
    }
  )
  stopifnot(length(chunks) > 0, out$status == "completed",
            identical(paste(chunks, collapse = ""), out$output_text),
            grepl("blue", out$output_text, ignore.case = TRUE), out$total_tokens > 0)
})

check("extract", {
  x <- foundry_extract(
    c("The box is blue.", NA, "The box is red."),
    schema = foundry_schema(color = schema_enum(c("red", "blue"))),
    project_endpoint = foundry_get_project_endpoint(required = TRUE),
    verbosity = "low", reasoning = list(effort = "minimal"), max_output_tokens = 128L
  )
  if (any(x$.error[c(1, 3)])) stop(x$.error_msg[which(x$.error & !is.na(x$.input_text))[1]])
  stopifnot(identical(x$color, c("blue", NA_character_, "red")))
})

check("embeddings", {
  labels <- c("geometry", "poetry", "trigonometry")
  a <- foundry_embed(labels, dimensions = 256, encoding_format = "float")
  b <- foundry_embed_batch(labels, batch_size = 2L, dimensions = 256,
                           encoding_format = "base64")
  if (any(a$.error)) stop(a$.error_msg[which(a$.error)[1]])
  if (any(b$.error)) stop(b$.error_msg[which(b$.error)[1]])
  stopifnot(all(b$n_dims == 256L), max(abs(unlist(a$embedding) - unlist(b$embedding))) < 1e-5)
})

check("compact", {
  compact <- foundry_response_compact(input = "We are comparing two courses.")
  items <- c(compact$output[[1]], list(list(role = "user", content = "What is the topic?")))
  reply <- foundry_response(items, store = FALSE, max_output_tokens = 512L,
                            reasoning_effort = "minimal", verbosity = "low")
  cat("compacted items", length(compact$output[[1]]), "follow-up status",
      reply$status, reply$incomplete_reason, "\n")
  stopifnot(length(compact$output[[1]]) > 0L, reply$status == "completed")
})

check("image", {
  result <- foundry_image("A single blue circle centered on white, no text.",
                          size = "1280x720", quality = "low", output_format = "png")
  path <- tempfile(fileext = ".png")
  suppressMessages(foundry_save_image(result, path))
  con <- file(path, "rb")
  header <- readBin(con, "raw", n = 16L)
  size <- readBin(con, integer(), n = 2L, endian = "big")
  close(con)
  stopifnot(identical(size, c(1280L, 720L)))
  edit <- foundry_image_edit(path, "Change the circle to green.", size = "1280x720",
                             quality = "low", output_format = "jpeg", output_compression = 70L)
  jpeg <- tempfile(fileext = ".jpeg")
  suppressMessages(foundry_save_image(edit, jpeg))
  stopifnot(identical(readBin(jpeg, "raw", 2L), as.raw(c(255, 216))))
  unlink(c(path, jpeg))
})

if (length(failed)) stop("Failed checks: ", paste(failed, collapse = ", "))
