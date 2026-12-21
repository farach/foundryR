# Turn Document Intelligence Results into Analysis Rows

**\[experimental\]**

## Usage

``` r
foundry_document_pages(result, document_id)

foundry_document_cells(result, document_id)
```

## Arguments

- result:

  A parsed REST `analyzeResult` list, or the successful polling response
  containing it. Read saved JSON with
  `jsonlite::fromJSON(path, simplifyVector = FALSE)`. SDK-specific
  objects and simplified data frames are not supported.

- document_id:

  A single non-empty string identifying the source document. Supply a
  stable identifier from your own document inventory, not a secret
  download URL.

## Value

`foundry_document_pages()` returns one row per page, with `document_id`,
`page_number`, `text`, `spans`, and `words`. The `words` list-column
retains word-level confidence and polygons exactly as supplied by the
service. `foundry_document_cells()` returns one row per layout table
cell, with `table_index` (one-based), `row_index` and `column_index`
(zero-based, as in the service), `row_span`, `column_span`, `kind`,
`text`, `service_confidence` (`NA` when absent), `spans`, and
`bounding_regions`. Both include `model_id`, `api_version`,
`string_index_type`, `content_format`, `extraction_method`, and
`review_status = "unreviewed"`. Empty arrays return zero-row tibbles
with the same column types.

## Details

Import a completed Azure AI Document Intelligence REST result without
making network requests. Page text can be passed to
[`foundry_extract()`](https://farach.github.io/foundryR/reference/foundry_extract.md)
while keeping document identifiers and source locations. Table cells
remain in long form so merged cells and cross-page tables are not
silently flattened.

These functions do not upload documents, perform OCR locally, or submit
or poll Document Intelligence jobs. They import the REST response from
an existing workflow. They do not import custom-model fields under
`documents`. Keep the original document and full JSON result alongside
your analysis.

Page text is sliced from the result's top-level `content` using page
spans. Disjoint spans are joined without an added separator. All three
service index conventions are supported: `unicodeCodePoint`,
`utf16CodeUnit`, and `textElements` (Unicode grapheme clusters, using
R's PCRE library). Invalid page offsets, including UTF-16 offsets
splitting a surrogate pair, are errors. Spans are kept unchanged and
always refer to the original top-level content, not the returned page or
cell text. `content_format` records whether that content is text or
Markdown.

Service confidence is not human validation or evidence that a downstream
annotation is correct. No confidence threshold marks a row as reviewed.
Compare a human-reviewed sample using
[`foundry_agreement()`](https://farach.github.io/foundryR/reference/foundry_agreement.md)
before treating model-produced fields as analytical variables.

## See also

[`foundry_extract()`](https://farach.github.io/foundryR/reference/foundry_extract.md),
[`foundry_provenance()`](https://farach.github.io/foundryR/reference/foundry_provenance.md),
<https://learn.microsoft.com/azure/ai-services/document-intelligence/concept/analyze-document-response>

## Examples

``` r
result <- list(
  modelId = "prebuilt-read", apiVersion = "2024-11-30",
  stringIndexType = "unicodeCodePoint", contentFormat = "text",
  content = "A short document.",
  pages = list(list(
    pageNumber = 1L,
    spans = list(list(offset = 0L, length = 17L))
  ))
)
foundry_document_pages(result, document_id = "document-001")
#> # A tibble: 1 × 11
#>   document_id  page_number text              spans  words  model_id  api_version
#>   <chr>              <int> <chr>             <list> <list> <chr>     <chr>      
#> 1 document-001           1 A short document. <list> <list> prebuilt… 2024-11-30 
#> # ℹ 4 more variables: string_index_type <chr>, content_format <chr>,
#> #   extraction_method <chr>, review_status <chr>
foundry_document_cells(result, document_id = "document-001")
#> # A tibble: 0 × 17
#> # ℹ 17 variables: document_id <chr>, table_index <int>, row_index <int>,
#> #   column_index <int>, row_span <int>, column_span <int>, kind <chr>,
#> #   text <chr>, service_confidence <dbl>, spans <list>,
#> #   bounding_regions <list>, model_id <chr>, api_version <chr>,
#> #   string_index_type <chr>, content_format <chr>, extraction_method <chr>,
#> #   review_status <chr>
```
