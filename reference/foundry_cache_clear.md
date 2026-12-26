# Clear the foundryR embedding cache

By default delete cached embeddings written by
[`step_foundry_embed()`](https://farach.github.io/foundryR/reference/step_foundry_embed.md).
For persistent annotation entries, explicitly pass a codebook or
`type = "annotations"`. Unrelated files are left alone.

## Usage

``` r
foundry_cache_clear(
  cache_dir = NULL,
  codebook = NULL,
  type = if (is.null(codebook)) "embeddings" else "annotations"
)
```

## Arguments

- cache_dir:

  Character. Cache directory. Defaults to the session's temporary
  embedding cache. Supply the same explicit directory used by
  [`step_foundry_embed()`](https://farach.github.io/foundryR/reference/step_foundry_embed.md)
  to clear a persistent cache.

- codebook:

  Optional
  [`foundry_codebook()`](https://farach.github.io/foundryR/reference/foundry_codebook.md)
  to clear by hash.

- type:

  Either `"embeddings"` (the default without a codebook) or
  `"annotations"`.

## Value

Invisibly, the number of cache files removed.

## Examples

``` r
local({
  cache_dir <- tempfile("foundryR-cache-")
  dir.create(cache_dir)
  on.exit(unlink(cache_dir, recursive = TRUE))
  saveRDS(c(1, 0, 0), file.path(cache_dir, "example.rds"))
  foundry_cache_clear(cache_dir)
})
#> Removed 1 cached embedding from /tmp/RtmpUVFiFs/foundryR-cache-190e4214cc2f.
```
