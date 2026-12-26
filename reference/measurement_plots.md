# Plot agreement, cost and corrected estimates

Plot agreement, cost and corrected estimates

## Usage

``` r
# S3 method for class 'foundry_reliability'
plot(x, type = c("alpha", "confusion", "agreement"), ...)

# S3 method for class 'foundry_comparison'
plot(x, ...)

# S3 method for class 'foundry_estimate'
plot(x, ...)
```

## Arguments

- x:

  A
  [`foundry_reliability()`](https://farach.github.io/foundryR/reference/foundry_reliability.md),
  [`foundry_compare()`](https://farach.github.io/foundryR/reference/foundry_compare.md)
  or
  [`foundry_estimate()`](https://farach.github.io/foundryR/reference/foundry_estimate.md)
  result.

- type:

  Plot within-run alpha and available intervals, a confusion matrix of
  human and predicted labels, or the distribution of modal agreement
  among planned ratings.

- ...:

  Reserved for future use.

## Value

A ggplot2 plot. Print it explicitly inside loops. Only the corrected
interval uses ipd. Other intervals use the sample standard error and a
normal critical value under independent sampling. A model interval
describes prediction variability, ignoring misclassification. A constant
prediction has no displayed interval. Cost comparisons require supplied
rates and observed usage for each run.

## Examples

``` r
# \donttest{
if (requireNamespace("ggplot2", quietly = TRUE) && utils::packageVersion("ggplot2") >= "3.3.0") {
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  rel <- foundry_reliability(demo$a, demo$human, boot = 100, seed = 14)
  withr::with_pdf(tempfile(fileext = ".pdf"), print(plot(rel, type = "confusion")))
}
# }
```
