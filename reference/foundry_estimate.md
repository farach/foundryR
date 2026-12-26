# Estimate a corrected proportion or mean from model ratings and human review

Fits prediction-powered inference using the optional ipd package. The
intercept in an intercept-only linear model estimates the mean. The
correction adds the weighted difference between mean predictions on
unreviewed and reviewed units to the human mean. PPI++ estimates the
weight from the data. PPI fixes it at one.

## Usage

``` r
foundry_estimate(
  ann,
  human,
  outcome = NULL,
  collapse = c("majority", "mean", "unanimous"),
  positive = NULL,
  threshold = 0.8,
  method = c("ppi_plusplus", "ppi"),
  conf = 0.95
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

- method:

  `"ppi_plusplus"` for adaptive weighting or `"ppi"` for a fixed weight
  of one.

- conf:

  Confidence level strictly between zero and one.

## Value

A one-row tibble with model-only and human-only means, corrected
estimate, standard error, two-sided interval, prediction weight
(`lambda`), counts and settings. Supply it as `estimate` to
[`foundry_provenance()`](https://farach.github.io/foundryR/reference/foundry_provenance.md).
Inspect `diagnostic` for small groups (below 30), rare classes (below 10
reviews), incomplete ratings, constant predictions or missing design
metadata. These are screening heuristics. `n_used` counts all units and
`n_incomplete` counts units missing ratings. Known stratified designs
require a separate design-aware analysis.

## Details

Use independent units from one population and a random review sample
held out from prompt tuning. The normal interval is asymptotic and
unweighted. It does not adjust for clustering, complex survey designs,
selection for disagreement or systematic reviewer error. For
proportions, results are left on their original scale even if outside
zero to one.

## References

Angelopoulos, Duchi and Zrnic (2023). PPI++: Efficient
Prediction-Powered Inference.
[doi:10.48550/arXiv.2311.01453](https://doi.org/10.48550/arXiv.2311.01453)
.

## Examples

``` r
# \donttest{
if (requireNamespace("ipd", quietly = TRUE) && utils::packageVersion("ipd") >= "0.4.1") {
  study <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
  fit <- foundry_estimate(study$ann, study$human)
  fit[c("model_mean", "human_mean", "estimate", "conf.low", "conf.high")]
}
#> # A tibble: 1 × 5
#>   model_mean human_mean estimate conf.low conf.high
#>        <dbl>      <dbl>    <dbl>    <dbl>     <dbl>
#> 1      0.548      0.364    0.384    0.335     0.434
# }
```
