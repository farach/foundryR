# Blind human review and compare annotation runs

Would you pay more for the second deployment? To answer that question,
compare both runs on the same tasks with the same independently reviewed
answers. This example uses simulated ratings, prices and reviewer
decisions throughout. It runs offline. No service calls are made.

``` r

library(foundryR)
demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
design <- foundry_gold_design(demo$tasks, 60, seed = 14, id = id, text = text)
book <- demo$book
book
```

    ## foundry codebook: tasks
    ## version: 1.0.0
    ## hash: 44f7e2b7dcc1
    ## variables:
    ##   - help: boolean
    ## examples: 0

``` r

head(design$sample)
```

    ## # A tibble: 6 × 3
    ##   id    text             .gold
    ##   <chr> <chr>            <lgl>
    ## 1 T001  Summarize memo 1 TRUE 
    ## 2 T002  Summarize memo 2 TRUE 
    ## 3 T003  Summarize memo 3 TRUE 
    ## 4 T005  Summarize memo 5 TRUE 
    ## 5 T006  Repair desk 6    TRUE 
    ## 6 T008  Repair desk 8    TRUE

``` r

has_plots <- requireNamespace("ggplot2", quietly = TRUE) && utils::packageVersion("ggplot2") >= "3.3.0"
```

When programming with column names, inject the strings with `!!`. Use
`{{ column }}` in a wrapper that accepts a bare column name.

``` r

key <- "id"
body <- "text"
again <- foundry_gold_design(demo$tasks, 60, id = !!key, text = !!body, seed = 14)
stopifnot(identical(again$sample$id, design$sample$id))
```

In
[`foundry_gold_join()`](https://farach.github.io/foundryR/reference/foundry_gold_join.md),
`by` names the ID column of the review table. In
[`foundry_reliability()`](https://farach.github.io/foundryR/reference/foundry_reliability.md)
and
[`foundry_compare()`](https://farach.github.io/foundryR/reference/foundry_compare.md)
it selects a single outcome, for example `by = "help"`.

## Give each reviewer a clean copy

Draw the review sample before looking at model output. Store the design
and codebook privately, for example with
[`saveRDS()`](https://rdrr.io/r/base/readRDS.html). Send reviewers the
coding rules and separate copies of the blank CSV. Use the same rules
for both runs. The file omits predictions and unrelated columns. It
still contains IDs and source text. Use an approved location and remove
sensitive information first.

``` r

one <- tempfile(fileext = ".csv")
two <- tempfile(fileext = ".csv")
foundry_gold_export(design, one, book)
foundry_gold_export(design, two, book)
sheet <- read.csv(one, colClasses = "character", na.strings = character())
names(sheet)
```

    ## [1] "id"          "text"        ".review_key" "help"

Import all columns as text in the spreadsheet. Preserve the UTF-8
encoding, leading apostrophes and `.review_key`. Only fill the label
columns. A boolean accepts TRUE or FALSE. Enum labels must match
exactly. Here we simulate two returned sheets, including three
disagreements and a different row order.

``` r

sheet$help <- startsWith(sheet$text, "Summarize")
write.csv(sheet, one, row.names = FALSE)
sheet$help[1:3] <- !sheet$help[1:3]
write.csv(sheet[nrow(sheet):1, ], two, row.names = FALSE)
```

## Resolve disagreements without consulting predictions

``` r

a <- foundry_gold_import(one, design, book)
b <- foundry_gold_import(two, design, book)
audit <- foundry_adjudicate(first = a, second = b)
audit$agreement
```

    ## # A tibble: 1 × 6
    ##   field first second compared agreement kappa
    ##   <chr> <chr> <chr>     <int>     <dbl> <dbl>
    ## 1 help  first second       60      0.95 0.899

``` r

audit$disagreements
```

    ## # A tibble: 6 × 4
    ##   id    field reviewer rating
    ##   <chr> <chr> <chr>    <chr> 
    ## 1 T001  help  first    TRUE  
    ## 2 T002  help  first    TRUE  
    ## 3 T003  help  first    TRUE  
    ## 4 T001  help  second   FALSE 
    ## 5 T002  help  second   FALSE 
    ## 6 T003  help  second   FALSE

``` r

cases <- merge(audit$unresolved, design$sample[c("id", "text")], by = "id")
cases
```

    ##     id field             text
    ## 1 T001  help Summarize memo 1
    ## 2 T002  help Summarize memo 2
    ## 3 T003  help Summarize memo 3

The agreement table uses pairs of observed ratings. If a reviewer left a
blank, import with `allow_missing = TRUE` to place it in the
adjudication queue. The consensus table leaves every disputed cell
missing until a decision is supplied. Keep the original sheets, decision
log and rationale. A real adjudicator would read the texts and apply the
written rule. Here the synthetic answer is known from the task prefix.

``` r

cases$decision <- startsWith(cases$text, "Summarize")
final <- foundry_adjudicate(first = a, second = b, decisions = cases)
stopifnot(nrow(final$unresolved) == 0, identical(audit$agreement, final$agreement))
human <- final$human
head(human)
```

    ## # A tibble: 6 × 2
    ##   id    help 
    ##   <chr> <lgl>
    ## 1 T001  TRUE 
    ## 2 T002  TRUE 
    ## 3 T003  TRUE 
    ## 4 T005  TRUE 
    ## 5 T006  FALSE
    ## 6 T008  FALSE

## Compare cost, repeatability and validity

The two runs each contain three ratings per task. In a live study, call
[`foundry_annotate()`](https://farach.github.io/foundryR/reference/foundry_annotate.md)
separately for each deployment, supplying the applicable per-token
rates. See the
[pilot](https://farach.github.io/foundryR/articles/measurement.md) for
spending limits.

``` r

cmp <- foundry_compare(quick = demo$a, deep = demo$b, human = human,
                       boot = 500, seed = 14)
cmp$summary[c("run", "model", "usd_per_1000", "alpha", "unstable", "compared", "accuracy")]
```

    ## # A tibble: 2 × 7
    ##   run   model     usd_per_1000 alpha unstable compared accuracy
    ##   <chr> <chr>            <dbl> <dbl>    <int>    <int>    <dbl>
    ## 1 quick sim-quick         0.42 0.589       37       60    0.85 
    ## 2 deep  sim-deep          1.68 0.611       35       60    0.933

``` r

cmp$pairs[c("first", "second", "paired", "agreement", "alpha")]
```

    ## # A tibble: 1 × 5
    ##   first second paired agreement alpha
    ##   <chr> <chr>   <int>     <dbl> <dbl>
    ## 1 quick deep      120     0.758 0.519

``` r

cmp$pairs[c("compared", "accuracy_diff", "lower", "upper")]
```

    ## # A tibble: 1 × 4
    ##   compared accuracy_diff  lower  upper
    ##      <int>         <dbl>  <dbl>  <dbl>
    ## 1       60       -0.0833 -0.217 0.0254

The first alpha measures repeatability *within* a deployment. The pairs
table measures agreement *between* their modal labels. Both can be high
when both models get the same cases wrong.

The accuracy difference subtracts the second run’s accuracy from the
first on reviews with two resolved labels. Negative differences favor
the second run. The 95% percentile interval resamples matched review
IDs, keeping the two predictions and the review together. Check
`compared` against the sample size. Missing predictions can change which
cases enter each comparison.

Here the first run trails by 8.3 percentage points. The interval spans
zero, so these 60 reviews do not establish which deployment is more
accurate. Use `cmp$pairs$interval_note` when there are too few pairs or
no variation in paired differences. Stratified review samples give
unweighted descriptions only, with no accuracy interval. The within-run
alpha uses the full study.

``` r

plot(cmp)
```

![The simulated deep deployment costs more and agrees more often with
reviewers.](review-and-compare_files/figure-html/cost-1.png)

The cost axis prices all ratings afresh, including cache hits. It
answers a planning question. For estimated new request charges on the
recorded run, inspect `foundry_provenance(demo$a)$usage`. Missing usage
or prices leave the comparison cost unknown. The numbers here are
illustrative.

``` r

rel <- foundry_reliability(demo$a, human, boot = 500, seed = 14)
rel$per_class
```

    ## # A tibble: 2 × 7
    ##   field label support precision recall sensitivity specificity
    ##   <chr> <chr>   <int>     <dbl>  <dbl>       <dbl>       <dbl>
    ## 1 help  FALSE      32     0.795  0.969       0.969       0.714
    ## 2 help  TRUE       28     0.952  0.714       0.714       0.969

``` r

plot(rel, "confusion")
```

![Counts of true and false predictions by human judgment for the quick
run.](review-and-compare_files/figure-html/confusion-1.png)

``` r

plot(rel, "agreement")
```

![Distribution of modal shares across three ratings per
task.](review-and-compare_files/figure-html/agreement-1.png)

## Save and check the record

``` r

record <- foundry_provenance(demo$a, rel, gold = design)
files <- write_provenance(record, tempfile("quick-run-"))
if (requireNamespace("jsonvalidate", quietly = TRUE) && utils::packageVersion("jsonvalidate") >= "1.5.0") {
  stopifnot(foundry_validate_provenance(files[1]))
}
record$model
```

    ## $id
    ## [1] "sim-quick"
    ## 
    ## $version
    ## [1] "example"
    ## 
    ## $observed
    ## # A tibble: 1 × 2
    ##   .model    .model_version
    ##   <chr>     <chr>         
    ## 1 sim-quick example       
    ## 
    ## $deployment
    ## [1] "quick"
    ## 
    ## $endpoint_sha256
    ## [1] "50d7a905e3046b88638362cc34a31a1ae534766ca55e3aa397951efe653b062b"
    ## 
    ## $api
    ## [1] "resource"

The versioned JSON schema checks the record structure. The R validator
also checks totals and interval ordering. Hashes help detect accidental
substitutions. Neither a hash nor a successful check establishes the
quality of the labels. Keep the actual inputs, saved outputs and
analysis code securely.

## Limitations

The comparison conditions on these fitted prompts and observed runs. It
does not account for repeated model selection, clustered observations or
reviewer bias. When choosing among prompts on this sample, reserve a
fresh random sample for [corrected
inference](https://farach.github.io/foundryR/articles/corrected-inference.md).
Matching field types and categories cannot establish that two prompts
measure the same concept. Read both codebooks before interpreting any
difference.
