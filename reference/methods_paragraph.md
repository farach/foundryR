# Describe an annotation run in reproducible text

Describe an annotation run in reproducible text

## Usage

``` r
methods_paragraph(prov, style = c("generic", "apa"))
```

## Arguments

- prov:

  A
  [`foundry_provenance()`](https://farach.github.io/foundryR/reference/foundry_provenance.md)
  record made from annotation rows.

- style:

  Use plain text or an APA-style sample size.

## Value

One paragraph generated locally from the record.

## Examples

``` r
if (FALSE) { # \dontrun{
prov <- foundry_provenance(ann, reliability = rel)
methods_paragraph(prov)
} # }
```
