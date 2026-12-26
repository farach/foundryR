# Exchange blinded labels with human reviewers

Keep the original design and codebook privately. Export sends only the
selected IDs, source text, a review key and, when a codebook is
supplied, blank outcome columns. Each reviewer should edit only the
outcome cells. Import checks every ID and text against the design and
restores the ID type, original order, typed outcomes and sampling
record. Spreadsheet-sensitive IDs and texts are prefixed with an
apostrophe in the CSV. Open as UTF-8 and preserve IDs and text as
literal strings.

## Usage

``` r
foundry_gold_export(design, path, codebook = NULL, overwrite = FALSE)

foundry_gold_import(
  path,
  design,
  codebook,
  reviewer = NULL,
  allow_missing = FALSE
)
```

## Arguments

- design:

  A
  [`foundry_gold_design()`](https://farach.github.io/foundryR/reference/foundry_gold_design.md)
  with ID and text columns.

- path:

  Path to a UTF-8 CSV file.

- codebook:

  A
  [`foundry_codebook()`](https://farach.github.io/foundryR/reference/foundry_codebook.md).
  If omitted on export, add the exact outcome column names in the
  spreadsheet before importing.

- overwrite:

  Replace an existing export.

- reviewer:

  Optional name for the reviewer.

- allow_missing:

  Allow blank responses for later adjudication.

## Value

Export returns the path invisibly. Import returns the verified review
tibble suitable for
[`foundry_gold_join()`](https://farach.github.io/foundryR/reference/foundry_gold_join.md)
or
[`foundry_adjudicate()`](https://farach.github.io/foundryR/reference/foundry_adjudicate.md).

## Examples

``` r
tasks <- data.frame(id = 1:4, text = letters[1:4])
design <- foundry_gold_design(tasks, 2, seed = 42)
book <- foundry_codebook("demo", "1.0.0", "Rate.", foundry_schema(ok = schema_boolean()))
path <- tempfile(fileext = ".csv")
foundry_gold_export(design, path, book)
rows <- utils::read.csv(path)
rows$ok <- c(TRUE, FALSE)
utils::write.csv(rows, path, row.names = FALSE)
foundry_gold_import(path, design, book)
#> # A tibble: 2 × 2
#>      id ok   
#>   <int> <lgl>
#> 1     1 TRUE 
#> 2     4 FALSE
```
