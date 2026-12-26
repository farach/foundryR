# Capture model and schema provenance

Create a one-row tibble that records the model, schema hash, package
version, and UTC timestamp for a reproducible annotation run. The schema
hash is a SHA-256 digest of the same canonical JSON serialization used
by
[`foundry_codebook()`](https://farach.github.io/foundryR/reference/foundry_codebook.md).

## Usage

``` r
foundry_provenance(
  model = NULL,
  schema = NULL,
  metadata = NULL,
  ann = NULL,
  reliability = NULL,
  gold = NULL,
  estimate = NULL
)
```

## Arguments

- model:

  Character deployment name or the original annotation as the first
  argument.

- schema:

  List. JSON Schema object for the model-only form.

- metadata:

  List. Optional additional metadata for the model-only form.

- ann:

  Original
  [`foundry_annotate()`](https://farach.github.io/foundryR/reference/foundry_annotate.md)
  result with all rows.

- reliability:

  Optional
  [`foundry_reliability()`](https://farach.github.io/foundryR/reference/foundry_reliability.md)
  result for the same run.

- gold:

  Optional
  [`foundry_gold_design()`](https://farach.github.io/foundryR/reference/foundry_gold_design.md)
  or its record.

- estimate:

  Optional
  [`foundry_estimate()`](https://farach.github.io/foundryR/reference/foundry_estimate.md)
  result, ipd fit, or a list with `method`, `formula` and optional named
  `package_versions`. Supply this argument by name. Raw fits and
  manually supplied metadata are summarized without storing training
  rows or formula environments. A raw fit must retain the original
  [`foundry_to_ipd()`](https://farach.github.io/foundryR/reference/foundry_to_ipd.md)
  identifiers, outcomes, predictions, partition membership and metadata.
  Class summaries are shared only for booleans and predefined
  categories. Review variable names and factor levels in regression
  terms before sharing.

## Value

With an annotation, an aggregate record for
[`write_provenance()`](https://farach.github.io/foundryR/reference/write_provenance.md).
Otherwise a one-row model and schema tibble. Review schema descriptions,
deployment names and strata before sharing a record.

## Examples

``` r
schema <- foundry_schema(label = schema_string())
foundry_provenance(
  model = "gpt-5-nano",
  schema = schema,
  metadata = list(run = "pilot")
)
#> # A tibble: 1 × 5
#>   model      schema_hash        package_version captured_at         metadata    
#>   <chr>      <chr>              <chr>           <dttm>              <list>      
#> 1 gpt-5-nano 931e4a749545c6ad5… 1.4.0           2026-12-26 02:42:12 <named list>
```
