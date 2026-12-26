# Measure repeatability and check labels against human review

Can a text-only AI materially help with a job task? A single yes or no
can hide disagreement. We will rate twelve synthetic tasks three times
each, inspect split votes and compare the resulting labels with six
reference answers.

The rendered example replays 36 labels and token counts from a live
Azure run on synthetic text. The bundled review answers are synthetic
too. They illustrate the mechanics of validation. Six examples cannot
establish the model’s accuracy in a workforce study. You can read the
results offline. Running the displayed inference call yourself requires
credentials and may incur charges.

## Decide what counts before drawing the sample

``` r

library(foundryR)
tasks <- read.csv(system.file("extdata", "tasks.csv", package = "foundryR"))
book <- foundry_codebook(
  "task-assistance", "1.0.0",
  "Could a text-only AI materially assist with this task? Exclude incidental advice.",
  foundry_schema(ai_applicable = schema_boolean()),
  examples = list(list(text = "Summarize a note.", ai_applicable = TRUE))
)
```

The hash identifies the instructions, schema, examples and version. If
you change the rule after reading the results, make a new codebook and
rerun the pilot. Keep a separate review set for evaluating the revised
rule.

## Pick records for review before looking at predictions

``` r

review <- foundry_gold_design(tasks, 6, strata = group, seed = 42)
review$record[c("stratum", "population", "selected", "seed")]
#> # A tibble: 3 × 4
#>   stratum population selected  seed
#>   <chr>        <int>    <int> <int>
#> 1 office           4        2    42
#> 2 field            4        2    42
#> 3 service          4        2    42
review$sample[c("task_id", "task")]
#> # A tibble: 6 × 2
#>   task_id task                                            
#>     <int> <chr>                                           
#> 1       1 Draft a reminder about an overdue invoice.      
#> 2       4 Explain why support requests rose last month.   
#> 3       5 Replace a cracked window.                       
#> 4       8 Choose a safe location for the next soil sample.
#> 5      10 Refill empty water glasses.                     
#> 6      12 Help a visitor choose the right transit pass.
```

Give the selected texts and coding rules to reviewers. Ask them to
return an ID and one column per judgment. In this example the teaching
answers stand in for that returned file. We match by ID so a different
row order is safe.

``` r

answers <- read.csv(system.file("extdata", "task-review.csv", package = "foundryR"))
human <- review$sample
human$ai_applicable <- answers$ai_applicable[match(human$task_id, answers$task_id)]
```

Proportional allocation can leave a small group unrepresented. Check the
counts above. A separate list of split votes is useful for debugging.
Selecting only those cases for validation would change the question the
accuracy answers.

## Plan the run and limit spending

Use one deployment per run. Replace the name with a deployment available
to you. The example uses a reasoning setting supported by this
deployment. Omit it for models that do not support it. The temperature
is left at the model default. The two prices below are illustrative USD
**per token**. Enter the rates for your deployment and mode.

``` r

cache <- tempfile("task-pilot-")
run_study <- function(dry_run = FALSE, max_requests = 36L) {
  foundry_annotate(
    tasks, task, book, model = "gpt-5-nano", id = task_id, reps = 3,
    reasoning = list(effort = "minimal"), max_output_tokens = 256,
    cache_dir = cache, dry_run = dry_run, max_requests = max_requests,
    rates = c(input = 0.000001, output = 0.000002), budget_usd = 0.10
  )
}
```

``` r

run_study(dry_run = TRUE)
```

    #> # A tibble: 1 × 9
    #>   units  reps requests cached reused mode     input_tokens output_tokens
    #>   <int> <int>    <int>  <int>  <int> <chr>           <dbl>         <dbl>
    #> 1    12     3       36      0      0 realtime        15645          9216
    #> # ℹ 1 more variable: est_cost_usd <dbl>

The dry run makes no requests. The input allowance uses bytes plus
framing overhead and the output allowance uses the full per-request
limit. The budget check happens before sending a request. Actual billing
can differ, especially if a transport retry is needed. Configure
provider spending controls separately.

``` r

ann <- run_study()
again <- run_study(max_requests = 0)
```

``` r

ann[1:6, c("task_id", ".rep", "ai_applicable", ".error")]
#> # A tibble: 6 × 4
#>   task_id  .rep ai_applicable .error
#>     <int> <int> <lgl>         <lgl> 
#> 1       1     1 TRUE          FALSE 
#> 2       1     2 TRUE          FALSE 
#> 3       1     3 TRUE          FALSE 
#> 4       2     1 FALSE         FALSE 
#> 5       2     2 FALSE         FALSE 
#> 6       2     3 FALSE         FALSE
attr(ann, "failures")
#> # A tibble: 0 × 3
#> # ℹ 3 variables: task_id <int>, .rep <int>, .error_msg <chr>
foundry_cache_status(cache, book)
#> # A tibble: 1 × 2
#>   entries bytes
#>     <int> <dbl>
#> 1      36  5667
table(again$.from_cache)
#> 
#> TRUE 
#>   36
```

Use a persistent directory for a longer study. Each completed chunk
writes successful labels and usage to disk. A rerun retries only missing
entries. The cache key includes the deployment, endpoint hash, codebook,
settings, text hash and replicate number. Identical texts share a
request within each replicate. Use `cache = FALSE` when duplicate texts
should be independent. Changing `seed` starts a new cache namespace. It
does not control model randomness. Sensitive labels still require
protection. Clear just this codebook with
`foundry_cache_clear(cache, codebook = book)`.

## See where the model changes its mind

``` r

votes <- foundry_consensus(ann)
unstable <- votes[!votes$.stable, c("task_id", "ai_applicable", ".agreement")]
merge(tasks[c("task_id", "task")], unstable, by = "task_id")
#>   task_id                                             task ai_applicable
#> 1       5                        Replace a cracked window.         FALSE
#> 2       6           Unload supplies from a delivery truck.         FALSE
#> 3       8 Choose a safe location for the next soil sample.         FALSE
#> 4      11                  Arrange chairs for a reception.          TRUE
#>   .agreement
#> 1  0.6666667
#> 2  0.6666667
#> 3  0.6666667
#> 4  0.6666667
```

For “Arrange chairs for a reception”, two calls returned yes and one
returned no. With three draws, a two-to-one vote falls below the default
80% threshold. The label stays in the table with `.stable = FALSE`. Ties
have no winning label. Missing ratings count against agreement and
always flag the unit. For several fields, the lowest share determines
the row flag.

## Compare repeatability with human agreement

``` r

joined <- foundry_gold_join(votes, human)
joined[!is.na(joined$ai_applicable_human),
       c("task_id", "ai_applicable", "ai_applicable_human", ".stable")]
#> # A tibble: 6 × 4
#>   task_id ai_applicable ai_applicable_human .stable
#>     <int> <lgl>         <lgl>               <lgl>  
#> 1       1 TRUE          TRUE                TRUE   
#> 2       4 FALSE         TRUE                TRUE   
#> 3       5 FALSE         FALSE               FALSE  
#> 4       8 FALSE         FALSE               FALSE  
#> 5      10 FALSE         FALSE               TRUE   
#> 6      12 TRUE          TRUE                TRUE
rel <- foundry_reliability(ann, human, boot = 1000, seed = 42)
print(rel)
#> Annotation reliability (nominal, 1000 bootstrap draws)
#> For ai_applicable, 12 of 12 units had paired ratings and 4 fell short of stability criteria. Unanimity was 66.7%. Nominal alpha was 0.567 (95.0% CI 0.136 to 0.891). We compared 6 of 6 reviews with modal labels. Accuracy was 0.833 and kappa was 0.667.
rel$confusion
#> # A tibble: 3 × 4
#>   field         predicted human     n
#>   <chr>         <chr>     <chr> <int>
#> 1 ai_applicable FALSE     FALSE     3
#> 2 ai_applicable FALSE     TRUE      1
#> 3 ai_applicable TRUE      TRUE      2
rel$per_class
#> # A tibble: 2 × 7
#>   field         label support precision recall sensitivity specificity
#>   <chr>         <chr>   <int>     <dbl>  <dbl>       <dbl>       <dbl>
#> 1 ai_applicable FALSE       3      0.75  1           1           0.667
#> 2 ai_applicable TRUE        3      1     0.667       0.667       1
```

Krippendorff’s alpha measures repeatability across the three calls. Its
interval resamples tasks with all their ratings together. Only units
with two or more observed ratings contribute to alpha. For ordered
categories, define the enum in rank order and use `level = "ordinal"`.

Accuracy and Cohen’s kappa compare the modal label with the review
answer. The comparison includes split votes that have a unique winner.
Check `rel$summary$reviewed` and `rel$summary$compared` for exclusions.
The long confusion table shows observed pairs. Omitted cells have zero
counts. High repeatability can coexist with consistently wrong labels.

## Prepare for a corrected estimate

[`foundry_to_ipd()`](https://farach.github.io/foundryR/reference/foundry_to_ipd.md)
matches the review file by ID and keeps one row per task. Inspect the
split between reviewed and unreviewed tasks before fitting.

``` r

pilot <- foundry_to_ipd(ann, human)
table(pilot$set_label, pilot$.stable)
#>            
#>             FALSE TRUE
#>   labeled       2    4
#>   unlabeled     2    4
```

This pilot has just six synthetic review answers selected by stratum.
Use it to check the data layout. For a complete analysis with a larger
random review sample, follow [Correct model-based estimates with human
review](https://farach.github.io/foundryR/articles/corrected-inference.md).

## Save what someone else needs to audit the run

``` r

prov <- foundry_provenance(ann, reliability = rel, gold = review)
prov$usage
#> $requests
#> [1] 36
#> 
#> $cached
#> [1] 0
#> 
#> $reused
#> [1] 0
#> 
#> $failures
#> [1] 0
#> 
#> $complete
#> [1] TRUE
#> 
#> $prompt_tokens
#> [1] 2757
#> 
#> $completion_tokens
#> [1] 1080
#> 
#> $rates
#> $rates$input
#> [1] 1e-06
#> 
#> $rates$output
#> [1] 2e-06
#> 
#> 
#> $est_cost_usd
#> [1] 0.004917
cat(methods_paragraph(prov))
#> We used foundryR 1.3.0 and deployment gpt-5-nano to annotate 12 units with codebook task-assistance v1.0.0. We planned 3 ratings per unit in realtime mode (temperature model default). 0 ratings failed or were missing. The human review set comprised 6 units (proportional stratified design). For ai_applicable, 12 of 12 units had paired ratings and 4 fell short of stability criteria. Unanimity was 66.7%. Nominal alpha was 0.567 (95.0% CI 0.136 to 0.891). We compared 6 of 6 reviews with modal labels. Accuracy was 0.833 and kappa was 0.667.
paths <- write_provenance(prov, tempfile("task-study-"))
tools::file_ext(paths)
#> [1] "json" "md"
```

Choose a permanent path such as `"study-01"` to keep the JSON record and
Markdown paragraph. The record contains aggregate results, a schema and
a hash of the endpoint. Check deployment names, schema descriptions and
strata before sharing. Save the codebook, review file and annotation
rows securely alongside the record so you can reproduce the analysis.

For delayed processing, see [Batch
annotation](https://farach.github.io/foundryR/articles/files-batches.md).
To compare a single set of labels with a reference, see [From text to
defensible
estimates](https://farach.github.io/foundryR/articles/annotation-workflow.md).
