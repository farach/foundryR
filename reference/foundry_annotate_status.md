# Check or collect an annotation batch

Save the returned job with
[`saveRDS()`](https://rdrr.io/r/base/readRDS.html) to resume in another
session. It contains IDs, the codebook (including examples), paths and
cached labels. Reconnect to the same resource to collect. Collection
never resubmits requests. Partial results remain usable after expiration
or cancellation. Inspect service files with
[`foundry_batch_get()`](https://farach.github.io/foundryR/reference/foundry_batch_get.md)
and remove them with
[`foundry_file_delete()`](https://farach.github.io/foundryR/reference/foundry_file_delete.md)
when your retention policy permits.

## Usage

``` r
foundry_annotate_status(job, endpoint = NULL, api_key = NULL, token = NULL)

foundry_annotate_collect(job, endpoint = NULL, api_key = NULL, token = NULL)
```

## Arguments

- job:

  Result of
  [`foundry_annotate()`](https://farach.github.io/foundryR/reference/foundry_annotate.md)
  with `mode = "batch"`.

- endpoint, api_key, token:

  Resource connection settings.

## Value

A status tibble or, for collection, a `foundry_annotation` tibble.

## Examples

``` r
if (FALSE) { # \dontrun{
job <- foundry_annotate(tasks, text, book, "my-batch", id, mode = "batch")
saveRDS(job, "job.rds")
foundry_annotate_status(job)
ann <- foundry_annotate_collect(readRDS("job.rds"))
} # }
```
