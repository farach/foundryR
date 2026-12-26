# Runs only against a configured, existing deployment. No files are uploaded.
stopifnot(identical(Sys.getenv("FOUNDRYR_TEST_MEASUREMENT"), "yes"))
library(foundryR)
tasks <- read.csv(system.file("extdata", "tasks.csv", package = "foundryR"))
book <- foundry_codebook(
  "task-assistance", "1.0.0",
  "Could a text-only AI materially assist with this task? Exclude incidental advice.",
  foundry_schema(ai_applicable = schema_boolean()),
  examples = list(list(text = "Summarize a note.", ai_applicable = TRUE))
)
review <- foundry_gold_design(tasks, 6, strata = group, seed = 42)
answers <- read.csv(system.file("extdata", "task-review.csv", package = "foundryR"))
sheet <- tempfile(fileext = ".csv")
foundry_gold_export(review, sheet, book)
labels <- read.csv(sheet, colClasses = "character", na.strings = character())
labels$ai_applicable <- answers$ai_applicable[match(labels$task_id, answers$task_id)]
write.csv(labels, sheet, row.names = FALSE)
human <- foundry_gold_import(sheet, review, book)
stopifnot(packageVersion("foundryR") >= "1.4.0")
cache <- tempfile("measurement-")
run_study <- function(dry_run = FALSE, max_requests = 36L) {
  foundry_annotate(
    tasks, task, book, model = "gpt-5-nano", id = task_id, reps = 3,
    reasoning = list(effort = "minimal"), max_output_tokens = 256,
    cache_dir = cache, dry_run = dry_run, max_requests = max_requests,
    rates = c(input = 0.000001, output = 0.000002), budget_usd = 0.10
  )
}
plan <- run_study(dry_run = TRUE)
stopifnot(plan$requests == 36, plan$est_cost_usd <= 0.1)
ann <- run_study()
if (any(ann$.error)) {
  cat(sum(ann$.error), "failed records. First error (redacted)\n")
  cat(substr(gsub("https?://[^[:space:]]+", "<endpoint>", ann$.error_msg[ann$.error][1]), 1, 220))
  stop("Incomplete run")
}
stopifnot(nrow(ann) == 36L, !anyNA(ann$ai_applicable),
          all(!ann$.from_cache), !anyNA(ann$.response_id))
again <- run_study(max_requests = 0L)
stopifnot(all(again$.from_cache), identical(ann$ai_applicable, again$ai_applicable),
          identical(ann$.model, again$.model), identical(ann$.model_version, again$.model_version),
          all(ann$.deployment == "gpt-5-nano"))
print(unique(ann[c(".deployment", ".model", ".model_version")]))
votes <- foundry_consensus(ann)
joined <- foundry_gold_join(votes, human)
rel <- foundry_reliability(ann, human, boot = 1000, seed = 42)
print(rel)
prov <- foundry_provenance(ann, rel, gold = review)
paths <- write_provenance(prov, tempfile())
stopifnot(foundry_validate_provenance(prov), foundry_validate_provenance(paths[1]))
stopifnot(sum(!is.na(joined$ai_applicable_human)) == 6, prov$usage$complete,
          all(file.exists(paths)), prov$usage$requests == 36,
          foundry_provenance(again)$usage$est_cost_usd == 0,
          foundry_cache_clear(cache, book) == 36L)
print(prov$usage)
# Only share labels and token counts for the synthetic teaching example.
file <- commandArgs(trailingOnly = TRUE)
if (length(file)) {
  utils::write.csv(ann[c("task_id", ".rep", "ai_applicable", ".prompt_tokens",
                         ".completion_tokens")], file[1], row.names = FALSE)
}
