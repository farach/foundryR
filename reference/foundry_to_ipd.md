# Prepare reviewed and unreviewed units for prediction-powered inference

Converts the original replicate table into one observation per unit.
Human ratings are matched by ID. Only the selected field determines the
agreement flag. Split votes stay in the analysis. An unresolved vote
produces a missing prediction, which
[`foundry_estimate()`](https://farach.github.io/foundryR/reference/foundry_estimate.md)
rejects.

## Usage

``` r
foundry_to_ipd(
  ann,
  human,
  outcome = NULL,
  collapse = c("majority", "mean", "unanimous"),
  positive = NULL,
  threshold = 0.8
)
```

## Arguments

- ann:

  Complete replicate rows from
  [`foundry_annotate()`](https://farach.github.io/foundryR/reference/foundry_annotate.md).

- human:

  A data frame with one row per reviewed ID and a complete human label
  for the chosen field. Omit unreviewed IDs.

- outcome:

  Character name of a codebook field. Optional for a single field.

- collapse:

  Use the unique modal label, the mean of observed numeric ratings or
  indicators, or require unanimity across all planned ratings. For an
  enum the mode is selected before conversion to an indicator.

- positive:

  For an enum, the category whose proportion is of interest. Logical
  labels always target `TRUE`. Numeric labels retain their scale.

- threshold:

  Stability threshold, as in
  [`foundry_consensus()`](https://farach.github.io/foundryR/reference/foundry_consensus.md).

## Value

A tibble with the original ID, numeric human outcome `Y` (missing for
unreviewed units), numeric prediction `f`, `set_label` (`"labeled"` or
`"unlabeled"`), agreement, stability and source metadata. Use
`label = "set_label"` and a formula such as `Y - f ~ x` in
[`ipd::ipd()`](https://ipd-tools.github.io/ipd/reference/ipd.html) after
joining any covariates by ID. No ipd installation is needed here.

## Examples

``` r
study <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
dat <- foundry_to_ipd(study$ann, study$human)
table(dat$set_label, dat$.stable)
#>            
#>             FALSE TRUE
#>   labeled      24  226
#>   unlabeled   180 1970
```
