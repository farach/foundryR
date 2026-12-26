# Draw a blinded human review sample

Sample before inspecting predictions. Stratified samples allocate places
proportionally by largest remainder, breaking ties in first-seen order.
A small stratum can receive zero places. Save the record and preserve
the original row order for reproducible sampling.

## Usage

``` r
foundry_gold_design(
  data,
  n,
  strata = NULL,
  seed = NULL,
  id = NULL,
  text = NULL
)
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

- id, text:

  Bare or quoted names of the unique ID and source text columns. When
  omitted, a single conventional ID (id, unit, key or a name ending in
  \_id) and text (text, task, comment or note) are detected. Specify
  both explicitly for export and import when names are ambiguous.

## Value

A list containing `sample` with a `.gold` flag and a `record` tibble.

## Examples

``` r
tasks <- data.frame(id = 1:6, group = rep(c("office", "field"), each = 3))
review <- foundry_gold_design(tasks, 4, strata = group, seed = 42)
review$record
#> # A tibble: 2 × 12
#>   method          n strata  seed stratum population selected created            
#>   <chr>       <int> <chr>  <int> <chr>        <int>    <int> <dttm>             
#> 1 proportion…     4 group     42 office           3        2 2026-12-26 02:29:23
#> 2 proportion…     4 group     42 field            3        2 2026-12-26 02:29:23
#> # ℹ 4 more variables: id_col <chr>, text_col <chr>, sample_sha256 <chr>,
#> #   population_sha256 <chr>
```
