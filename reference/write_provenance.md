# Save an annotation record and a methods paragraph

Save an annotation record and a methods paragraph

## Usage

``` r
write_provenance(prov, path)
```

## Arguments

- prov:

  A
  [`foundry_provenance()`](https://farach.github.io/foundryR/reference/foundry_provenance.md)
  record made from annotation rows.

- path:

  Output path without an extension. Existing files are protected.

## Value

Paths of the JSON and Markdown files, invisibly.

## Examples

``` r
if (FALSE) { # \dontrun{
write_provenance(prov, "task-study")
} # }
```
