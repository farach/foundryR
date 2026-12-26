# Compare completed annotation runs on the same units

Compares unique modes on the same IDs and text hashes. Each run may use
a different deployment, prompt or replication count. Check that all
codebooks measure the same construct. An imported review can be reused
across prompts with matching label definitions here. Keep the evaluation
sample separate from any prompt selection or tuning.

## Usage

``` r
foundry_compare(
  ...,
  human = NULL,
  by = NULL,
  boot = 1000L,
  conf = 0.95,
  seed = NULL,
  threshold = 0.8
)
```

## Arguments

- ...:

  At least two uniquely named
  [`foundry_annotate()`](https://farach.github.io/foundryR/reference/foundry_annotate.md)
  results.

- human:

  Optional human labels keyed by the same ID as `ann`, as in
  [`foundry_gold_join()`](https://farach.github.io/foundryR/reference/foundry_gold_join.md).

- by:

  Optional character name of one codebook field to analyze.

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

A `foundry_comparison` list. `summary` includes within-run alpha,
accuracy on available reviews, stability and estimated USD per 1,000
units at each run's supplied rates. Cost assumes all planned ratings are
purchased afresh using observed token counts, including cached or shared
ratings. It is missing for incomplete usage or failed ratings. `pairs`
reports nominal alpha and agreement between runs and the first minus
second accuracy on jointly resolved reviews. Percentile limits resample
those reviews in pairs, conditional on these runs. No adjustment is made
for multiple comparisons. See `interval_note` when limits are missing.
Paired intervals require independent simple random reviews and variation
in paired differences. Known stratified samples give unweighted
descriptions only. Verify sampling for unmarked data.

## Examples

``` r
demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
cmp <- foundry_compare(first = demo$a, second = demo$b, human = demo$human,
                       boot = 100, seed = 14)
cmp$pairs
#> # A tibble: 1 × 13
#>   field first second paired agreement alpha alpha_lower alpha_upper compared
#>   <chr> <chr> <chr>   <int>     <dbl> <dbl>       <dbl>       <dbl>    <int>
#> 1 help  first second    120     0.758 0.519       0.366       0.681       60
#> # ℹ 4 more variables: accuracy_diff <dbl>, lower <dbl>, upper <dbl>,
#> #   interval_note <chr>
```
