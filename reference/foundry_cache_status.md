# Inspect the annotation cache

Counts JSON records, including unreadable ones. Use
`foundry_cache_clear(type = "annotations")` to remove annotation
entries.

## Usage

``` r
foundry_cache_status(cache_dir = NULL, codebook = NULL)
```

## Arguments

- cache_dir:

  Optional root directory used by
  [`foundry_annotate()`](https://farach.github.io/foundryR/reference/foundry_annotate.md).

- codebook:

  Optional
  [`foundry_codebook()`](https://farach.github.io/foundryR/reference/foundry_codebook.md)
  restricting the count to one hash.

## Value

A one-row tibble with entry and byte counts.

## Examples

``` r
foundry_cache_status(tempdir())
#> # A tibble: 1 × 2
#>   entries bytes
#>     <int> <dbl>
#> 1       0     0
```
