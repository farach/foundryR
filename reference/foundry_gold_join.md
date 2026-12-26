# Validate and attach human labels by ID

Validate and attach human labels by ID

## Usage

``` r
foundry_gold_join(ann, human, by = NULL, suffix = "_human")
```

## Arguments

- ann:

  Replicates from
  [`foundry_annotate()`](https://farach.github.io/foundryR/reference/foundry_annotate.md)
  or
  [`foundry_consensus()`](https://farach.github.io/foundryR/reference/foundry_consensus.md).

- human:

  Data frame with one row per reviewed ID and one or more codebook
  fields. Missing ratings are allowed. Use logical values for booleans,
  numeric values for numbers and character or factor for enums.

- by:

  Optional string naming the ID column in `human`. Defaults to the
  annotation ID.

- suffix:

  Suffix to add to human label columns.

## Value

The original annotation with aligned human columns. Unreviewed IDs have
missing human labels.

## Examples

``` r
if (FALSE) { # \dontrun{
reviewed <- foundry_gold_join(ann, human)
} # }
```
