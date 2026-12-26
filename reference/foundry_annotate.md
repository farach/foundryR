# Annotate text with a versioned codebook

Each replicate uses a separate structured Responses request. Only scalar
string, enum, integer, number and boolean fields are supported. Examples
are appended to the instructions as JSON. Missing or blank texts and
unsuccessful requests stay in the table with missing labels.

## Usage

``` r
foundry_annotate(
  data,
  text,
  codebook,
  model = NULL,
  id = NULL,
  reps = 1L,
  temperature = NULL,
  seed = NULL,
  mode = c("realtime", "batch"),
  budget_usd = NULL,
  max_requests = NULL,
  cache = TRUE,
  verbose = TRUE,
  rates = NULL,
  max_output_tokens = 1024L,
  cache_dir = NULL,
  chunk_size = 50L,
  max_active = 2L,
  dry_run = FALSE,
  reasoning = NULL,
  top_p = NULL,
  endpoint = NULL,
  project_endpoint = NULL,
  api_key = NULL,
  token = NULL
)
```

## Arguments

- data:

  A non-empty data frame.

- text, id:

  Bare or quoted names of a character column and a unique identifier
  column. Omitting `id` generates row numbers and warns.

- codebook:

  A
  [`foundry_codebook()`](https://farach.github.io/foundryR/reference/foundry_codebook.md).

- model:

  One deployment name. Defaults to `AZURE_FOUNDRY_MODEL`.

- reps:

  Number of repeated labels per unit.

- temperature:

  Optional sampling temperature. Omitted by default.

- seed:

  Optional integer cache namespace recorded for reproducibility. This
  does not set a provider random seed or guarantee deterministic output.

- mode:

  Use immediate responses or submit a resource batch and collect with
  [`foundry_annotate_collect()`](https://farach.github.io/foundryR/reference/foundry_annotate_status.md).

- budget_usd:

  Optional ceiling on the planned cost of new requests.

- max_requests:

  Optional maximum number of new logical requests.

- cache:

  Read and write successful results on disk.

- verbose:

  Print the plan before sending requests.

- rates:

  Named numeric vector `c(input = ..., output = ...)` in USD per token
  for the selected mode. Required for a dollar budget.

- max_output_tokens:

  Per-request output limit including reasoning.

- cache_dir:

  Root directory. Defaults to option `foundryR.cache_dir` or the
  foundryR user cache. Only the default user cache is trimmed
  automatically to 100 MiB. See
  [`foundry_cache_prune()`](https://farach.github.io/foundryR/reference/foundry_cache_prune.md).

- chunk_size:

  Number of requests between cache checkpoints.

- max_active:

  Maximum concurrent realtime requests.

- dry_run:

  Return a plan without sending requests or writing cache entries.

- reasoning:

  Optional list with a single `effort` setting.

- top_p:

  Optional nucleus sampling parameter.

- endpoint, project_endpoint, api_key, token:

  Connection arguments as in
  [`foundry_extract()`](https://farach.github.io/foundryR/reference/foundry_extract.md).
  Batch jobs require a resource endpoint.

## Value

An annotation tibble with one row per unit and replicate, a serializable
batch job, or a one-row dry-run plan. Inspect `attr(x, "failures")` for
errors and `attr(x, "run_meta")` for settings.

## Details

The plan estimates input using UTF-8 bytes for the text, prompt and
schema plus 128 for framing. It budgets the full output limit. This
planning guard cannot guarantee the provider's bill or account for
transport retries. With caching, identical texts within a replicate
share one request. Set `cache = FALSE` for independent draws for
duplicate texts. Cache files hold labels and usage. Protect them and
saved jobs as study data. Change the seed namespace or clear entries if
a deployment changes in place.

`.deployment` records the requested alias. `.model` and `.model_version`
reflect service metadata when present, otherwise NA. Reusing an alias
after a redeployment can return old cached labels.

## Examples

``` r
tasks <- data.frame(id = 1:2, text = c("Draft a memo", "Lift a box"))
book <- foundry_codebook("tasks", "1.0.0", "Can AI help?",
                         foundry_schema(help = schema_boolean()))
foundry_annotate(tasks, text, book, "demo", id, reps = 3,
  endpoint = "https://example.openai.azure.com", dry_run = TRUE, cache = FALSE)
#> 2 units x 3 reps, 6 realtime requests, 0 cached, 0 shared.
#> # A tibble: 1 × 9
#>   units  reps requests cached reused mode     input_tokens output_tokens
#>   <int> <int>    <int>  <int>  <int> <chr>           <dbl>         <dbl>
#> 1     2     3        6      0      0 realtime         1548          6144
#> # ℹ 1 more variable: est_cost_usd <dbl>
if (FALSE) { # \dontrun{
ann <- foundry_annotate(tasks, text, book, id = id, reps = 3)
foundry_consensus(ann)
} # }
```
