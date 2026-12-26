# Measure repeatability and compare consensus with human labels

Krippendorff's alpha uses all units with at least two observed ratings.
Ordinal distances use cumulative category frequencies in codebook order,
or increasing numeric order. Percentile confidence limits resample whole
units, recomputing distances in each draw. The interval excludes
undefined draws. Unanimity and stability use *all* planned units as the
denominator.

## Usage

``` r
foundry_reliability(
  ann,
  human = NULL,
  by = NULL,
  level = c("nominal", "ordinal"),
  boot = 1000L,
  conf = 0.95,
  seed = NULL,
  threshold = 0.8
)
```

## Arguments

- ann:

  Original replicate rows from
  [`foundry_annotate()`](https://farach.github.io/foundryR/reference/foundry_annotate.md).

- human:

  Optional human labels keyed by the same ID as `ann`, as in
  [`foundry_gold_join()`](https://farach.github.io/foundryR/reference/foundry_gold_join.md).

- by:

  Optional character name of one codebook field to analyze.

- level:

  Nominal or ordinal measurement.

- boot:

  Number of bootstrap draws. Use zero to skip intervals or at least two.
  Inspect `valid_draws`. An alpha interval requires at least two finite
  draws. Use many more for a stable percentile interval.

- conf:

  Confidence level strictly between zero and one.

- seed:

  Optional integer seed for resampling units.

- threshold:

  Stability threshold as in
  [`foundry_consensus()`](https://farach.github.io/foundryR/reference/foundry_consensus.md).

## Value

A `foundry_reliability` list with `summary`, `per_class` and `confusion`
tibbles and resampling metadata. Undefined statistics are NA. The
summary counts unresolved modal predictions across all units, missing
reviews within the review set, and observed reviews excluded from
comparisons because the prediction was unresolved.

## Details

Human comparisons use the unique modal label, including unstable modes.
Unresolved labels and missing reviews are excluded from the comparison,
with denominators reported. Kappa is unweighted. Class metrics use
one-versus-rest counts. Repeated model agreement alone cannot establish
validity against human judgments.

## References

Krippendorff, K. (2011). Computing Krippendorff's Alpha-Reliability.
Cohen, J. (1960). A coefficient of agreement for nominal scales.
Educational and Psychological Measurement, 20, 37-46.

## Examples

``` r
if (FALSE) { # \dontrun{
rel <- foundry_reliability(ann, human = human, boot = 500, seed = 12)
rel$confusion
report(rel)
} # }
```
