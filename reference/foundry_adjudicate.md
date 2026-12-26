# Check reviewer agreement and resolve disputed labels

Check reviewer agreement and resolve disputed labels

## Usage

``` r
foundry_adjudicate(..., decisions = NULL)
```

## Arguments

- ...:

  Two or more uniquely named
  [`foundry_gold_import()`](https://farach.github.io/foundryR/reference/foundry_gold_export.md)
  results from the same sample and codebook.

- decisions:

  Optional table containing the original ID column, `field` and
  `decision`. Supply one explicit decision per disputed cell you want to
  resolve. A blank rating requires adjudication.

## Value

A list with pairwise complete-case agreement and Cohen's kappa
(`agreement`), original long-format disputed ratings (`disagreements`),
one row per outstanding decision (`unresolved`) and a typed review table
(`human`). Unresolved cells remain missing. Decisions never change the
agreement statistics.

## Examples

``` r
demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
design <- foundry_gold_design(demo$tasks, 60, seed = 14)
file <- tempfile(fileext = ".csv")
foundry_gold_export(design, file, demo$book)
sheet <- utils::read.csv(file)
sheet$help <- demo$human$help
utils::write.csv(sheet, file, row.names = FALSE)
a <- foundry_gold_import(file, design, demo$book)
sheet$help[1] <- !sheet$help[1]
utils::write.csv(sheet, file, row.names = FALSE)
b <- foundry_gold_import(file, design, demo$book)
foundry_adjudicate(first = a, second = b)$unresolved
#> # A tibble: 1 × 2
#>   id    field
#>   <chr> <chr>
#> 1 T001  help 
```
