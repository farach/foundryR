# Preview or prune cached annotations

Retain the newest records by file modification time, breaking ties by
file name. The size limit covers all codebooks together unless you
specify one. Embeddings, unrelated files and saved batch jobs are left
alone.

## Usage

``` r
foundry_cache_prune(
  cache_dir = NULL,
  codebook = NULL,
  max_bytes = 100 * 1024^2,
  dry_run = TRUE
)
```

## Arguments

- cache_dir:

  Optional root directory used by
  [`foundry_annotate()`](https://farach.github.io/foundryR/reference/foundry_annotate.md).

- codebook:

  Optional
  [`foundry_codebook()`](https://farach.github.io/foundryR/reference/foundry_codebook.md)
  limiting the files considered.

- max_bytes:

  Nonnegative byte limit. Zero selects all records.

- dry_run:

  Preview the selection. Set to `FALSE` to remove files.

## Value

A one-row tibble giving the original entry and byte counts, selected
entries and bytes, and actual removals and failures.

## Details

After realtime annotation or batch collection, foundryR automatically
trims its default user cache to 100 MiB. Directories supplied through
`cache_dir` or the `foundryR.cache_dir` option are managed by the
caller. Save study results separately. Removed ratings may incur new
charges on a subsequent run. Use `max_requests = 0` to require a cache
hit.

## See also

[`foundry_cache_status()`](https://farach.github.io/foundryR/reference/foundry_cache_status.md),
[`foundry_cache_clear()`](https://farach.github.io/foundryR/reference/foundry_cache_clear.md)

## Examples

``` r
cache <- tempfile("study-")
foundry_cache_prune(cache, max_bytes = 10 * 1024^2)
#> # A tibble: 1 × 6
#>   entries bytes selected selected_bytes removed failed
#>     <int> <dbl>    <int>          <dbl>   <int>  <int>
#> 1       0     0        0              0       0      0
foundry_cache_prune(cache, max_bytes = 10 * 1024^2, dry_run = FALSE)
#> # A tibble: 1 × 6
#>   entries bytes selected selected_bytes removed failed
#>     <int> <dbl>    <int>          <dbl>   <int>  <int>
#> 1       0     0        0              0       0      0
```
