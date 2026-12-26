# Collapse replicate labels to one row per unit

Collapse replicate labels to one row per unit

## Usage

``` r
foundry_consensus(
  ann,
  method = c("majority", "unanimous"),
  ties = "na",
  threshold = 0.8
)
```

## Arguments

- ann:

  Original replicate rows from
  [`foundry_annotate()`](https://farach.github.io/foundryR/reference/foundry_annotate.md).

- method:

  Choose the unique mode or require every planned replicate to return
  the same value. Tied modes are missing.

- ties:

  Only `"na"` is supported.

- threshold:

  Minimum share of planned replicates in agreement.

## Value

An annotation tibble with one row per unit. The lowest agreement across
fields determines `.agreement`. Any missing replicate, unresolved vote
or share below the threshold sets `.stable` to false. All units stay in
the result. Agreement on one draw does not establish repeatability.

## Examples

``` r
if (FALSE) { # \dontrun{
votes <- foundry_consensus(ann, threshold = 0.8)
votes[!votes$.stable, ]
} # }
```
