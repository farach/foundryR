# From the repository root, run Rscript --vanilla maintainer/benchmark-1.1.R
# The baseline is the last main commit before 1.1.0. No Azure traffic.
suppressPackageStartupMessages(pkgload::load_all(quiet = TRUE))
options(foundryR.config_file = tempfile(), foundryR.progress = FALSE)
Sys.setenv(AZURE_FOUNDRY_ENDPOINT = "https://bench.openai.azure.com")
code_at <- function(ref = NULL) {
  env <- new.env(parent = asNamespace("foundryR"))
  for (name in c("responses.R", "models.R", "embed-batch.R")) {
    path <- paste0("R/", name)
    code <- if (is.null(ref)) readLines(path) else {
      lines <- system2("git", c("show", paste0(ref, ":", path)), stdout = TRUE)
      stopifnot(is.null(attr(lines, "status")))
      lines
    }
    eval(parse(text = code), env)
  }
  env
}
old <- code_at("cc954d4")
new <- code_at()

pair <- function(label, before, after, check = identical, n = 5L) {
  stopifnot(check(before(), after()))
  elapsed <- function(f) {
    gc()
    start <- Sys.time()
    f()
    1000 * as.numeric(difftime(Sys.time(), start, units = "secs"))
  }
  times <- vapply(seq_len(n), function(i) {
    if (i %% 2L) c(elapsed(before), elapsed(after)) else rev(c(elapsed(after), elapsed(before)))
  }, numeric(2))
  med <- apply(times, 1, median)
  cat(sprintf("%s: %.1f ms -> %.1f ms (%.2fx)\n", label, med[1], med[2], med[1] / med[2]))
}

models <- list(data = lapply(seq_len(500), function(i) {
  list(id = paste0("m", i), created = 1700000000L + i, object = "model",
       owned_by = "azure", deprecation = list(inference = 1800000000L))
}))
pair("Parse 500 models", function() old$foundry_parse_models(models),
     function() new$foundry_parse_models(models),
     function(x, y) identical(x, y[names(x)]))

schema <- foundry_schema(label = schema_enum(c("A", "B")))
run_extract <- function(env, n) {
  env$foundry_extract(paste("text", seq_len(n)), schema = schema,
                      model = "test", api_key = "offline", progress = FALSE)
}
# Stop immediately before transport, retaining bodies for equivalence checks.
capture_requests <- function(reqs, ...) {
  stop(structure(list(message = "captured", requests = reqs),
                 class = c("captured", "error", "condition")))
}
old$foundry_req_perform_many <- new$foundry_req_perform_many <- capture_requests
prepare <- function(env) {
  tryCatch(run_extract(env, 1000L), captured = function(e) e$requests)
}
pair("Prepare 1,000 extraction requests", function() prepare(old), function() prepare(new),
     function(x, y) {
       fields <- function(req) list(req$url, req$headers, req$method, req$body$data)
       length(x) == 1000L && identical(lapply(x, fields), lapply(y, fields))
     })

mock_json <- function(body) {
  httr2::response(200L, headers = list("content-type" = "application/json"),
                  body = charToRaw(body))
}
payload <- jsonlite::toJSON(list(id = "test", status = "completed",
  output = list(list(type = "message", content = list(
    list(type = "output_text", text = '{"label":"A"}')
  )))), auto_unbox = TRUE)
respond <- function(reqs, ...) lapply(reqs, function(req) mock_json(payload))
old$foundry_req_perform_many <- new$foundry_req_perform_many <- respond
pair("Extract 200 rows including local parsing", function() run_extract(old, 200L),
     function() run_extract(new, 200L))

# Compare different encodings of exactly representable numbers, including
# fresh JSON parsing. Payload creation is outside the timed region.
values <- rep(c(0.25, -0.125, 0.75), 512L)
binary <- gsub("[[:space:]]", "", jsonlite::base64_enc(
  writeBin(values, raw(), size = 4L, endian = "little")
))
payload_for <- function(vector) {
  jsonlite::toJSON(list(data = lapply(0:99, function(i) {
    list(index = i, embedding = vector)
  })), auto_unbox = TRUE, digits = NA)
}
floats <- payload_for(values)
encoded <- payload_for(binary)
embed <- function(env, payload, ...) {
  env$foundry_req_perform_many <- function(...) list(mock_json(payload))
  env$foundry_embed_batch(rep("text", 100), model = "test", api_key = "offline", ...)
}
pair("Decode 100 x 1,536 embeddings, float vs base64",
     function() embed(old, floats), function() embed(new, encoded, encoding_format = "base64"))
