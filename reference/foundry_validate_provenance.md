# Validate an annotation record against its versioned JSON schema

Checks the structure, counts and interval ordering of a version 1.1
record with the optional jsonvalidate package. The draft-07 schema is
installed at
`system.file("schema", "provenance-1.1.json", package = "foundryR")`.
This checks internal consistency. Keep the original study data to verify
the hashes, analysis and sampling assumptions independently.

## Usage

``` r
foundry_validate_provenance(prov)
```

## Arguments

- prov:

  An annotation
  [`foundry_provenance()`](https://farach.github.io/foundryR/reference/foundry_provenance.md)
  result or the local path of a JSON file written by
  [`write_provenance()`](https://farach.github.io/foundryR/reference/write_provenance.md).

## Value

Invisibly `TRUE` on success. Invalid records raise an error.

## Examples

``` r
# \donttest{
if (requireNamespace("jsonvalidate", quietly = TRUE) &&
    utils::packageVersion("jsonvalidate") >= "1.5.0") {
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  record <- foundry_provenance(demo$a)
  foundry_validate_provenance(record)
}
# }
```
