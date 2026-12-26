# Draw a blinded human review sample

Sample before inspecting predictions. Stratified samples allocate places
proportionally by largest remainder, breaking ties in first-seen order.
A small stratum can receive zero places. Save the record and preserve
the original row order for reproducible sampling.

## Usage

``` r
foundry_gold_design(data, n, strata = NULL, seed = NULL)
```

## Arguments

- data:

  Input data frame containing the original IDs and texts.

- n:

  Number of rows to sample without replacement.

- strata:

  Optional bare or quoted name of a non-missing stratum column.

- seed:

  Optional nonnegative integer. A generated seed is recorded if omitted.

## Value

A list containing `sample` with a `.gold` flag and a `record` tibble.

## Examples

``` r
tasks <- data.frame(id = 1:6, group = rep(c("office", "field"), each = 3))
review <- foundry_gold_design(tasks, 4, strata = group, seed = 42)
review$record
#> # A tibble: 2 × 8
#>   method          n strata  seed stratum population selected created            
#>   <chr>       <int> <chr>  <int> <chr>        <int>    <int> <dttm>             
#> 1 proportion…     4 group     42 office           3        2 2026-12-26 01:23:15
#> 2 proportion…     4 group     42 field            3        2 2026-12-26 01:23:15
```
