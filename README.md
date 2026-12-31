
<!-- README.md is generated from README.Rmd. Please edit that file. -->

<!-- Executable chunks replay recorded, credential-free API fixtures.        -->

<!-- Regenerate with: source("data-raw/record-doc-outputs.R")               -->

# foundryR <a href="https://farach.github.io/foundryR/"><img src="https://raw.githubusercontent.com/farach/foundryR/main/man/figures/logo.svg" align="right" height="138" alt="foundryR website" /></a>

<!-- badges: start -->

[![CRAN
status](https://www.r-pkg.org/badges/version/foundryR)](https://CRAN.R-project.org/package=foundryR)
[![Lifecycle:
stable](https://img.shields.io/badge/lifecycle-stable-brightgreen.svg)](https://lifecycle.r-lib.org/articles/stages.html#stable)
[![R-CMD-check](https://github.com/farach/foundryR/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/farach/foundryR/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

foundryR is a tibble-native R client for research and measurement work
with Microsoft Foundry from data frames: structured extraction,
agreement checks, batch annotation, embeddings, cloud evaluations, and
content safety.

Calls to Azure in the examples show output recorded from a live run, and
setup code is shown but not run.

## Check labels before using them in an analysis

How often does the same model change its answer, and how often does it
agree with a reviewer? foundryR keeps the individual ratings, flags
split votes and compares the winning labels with a review sample. The
[measurement
walkthrough](https://farach.github.io/foundryR/articles/measurement.html)
runs offline with the 36 ratings from a live pilot on 12 synthetic
tasks.

``` r
library(foundryR)
tasks <- read.csv(system.file("extdata", "tasks.csv", package = "foundryR"))
book <- foundry_codebook(
  "task-assistance", "1.0.0",
  "Could a text-only AI materially assist with this task? Exclude incidental advice.",
  foundry_schema(ai_applicable = schema_boolean()),
  examples = list(list(text = "Summarize a note.", ai_applicable = TRUE))
)
review <- foundry_gold_design(tasks, 6, strata = group, seed = 42)
```

Give the sample to reviewers before showing them model predictions. For
this example, the package includes synthetic review answers. Use your
own deployment name and per-token rates for a live run. The prices below
illustrate how the spending check works.

``` r
answers <- read.csv(system.file("extdata", "task-review.csv", package = "foundryR"))
human <- review$sample
human$ai_applicable <- answers$ai_applicable[match(human$task_id, answers$task_id)]
cache <- tempfile("task-pilot-")
run_study <- function(dry_run = FALSE, max_requests = 36L) {
  foundry_annotate(
    tasks, task, book, model = "gpt-5-nano", id = task_id, reps = 3,
    reasoning = list(effort = "minimal"), max_output_tokens = 256,
    cache_dir = cache, dry_run = dry_run, max_requests = max_requests,
    rates = c(input = 0.000001, output = 0.000002), budget_usd = 0.10
  )
}

run_study(dry_run = TRUE)
ann <- run_study()
votes <- foundry_consensus(ann)
votes[!votes$.stable, c("task_id", "ai_applicable", ".agreement")]

rel <- foundry_reliability(ann, human, boot = 1000, seed = 42)
print(rel)
prov <- foundry_provenance(ann, reliability = rel, gold = review)
write_provenance(prov, "task-study")
```

In the pilot, four tasks split two votes to one. For example, two calls
judged that a text-only AI could help arrange chairs for a reception.
The third disagreed. With the default 80% threshold, the winning label
stays in the data and `.stable` is false. Across tasks, nominal alpha
was 0.567. The majority label matched five of six synthetic review
answers. This small example illustrates the difference between
repeatability and agreement with a reference.

The second run read all 36 ratings from disk with
`run_study(max_requests = 0)`. The default annotation cache keeps up to
100 MiB of the newest records. For longer studies, set `cache_dir` to a
protected project directory. These directories are never pruned
automatically. Preview removals with
`foundry_cache_prune(cache, max_bytes = 50 * 1024^2)`. The dollar cap
checks estimated spend before requests. It cannot guarantee the final
bill.

## Compare deployments on the same reviewed tasks

How much accuracy does a more expensive deployment buy? This offline
example compares two simulated runs using the same 60 reviews. The
prices, labels and usage counts are synthetic. Positive differences
favor the first run.

``` r
library(foundryR)
demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
cmp <- foundry_compare(quick = demo$a, deep = demo$b, human = demo$human,
                       boot = 500, seed = 14)
cmp$summary[c("run", "usd_per_1000", "alpha", "unstable", "accuracy")]
#> # A tibble: 2 × 5
#>   run   usd_per_1000 alpha unstable accuracy
#>   <chr>        <dbl> <dbl>    <int>    <dbl>
#> 1 quick         0.42 0.589       37    0.85
#> 2 deep          1.68 0.611       35    0.933
cmp$pairs[c("compared", "accuracy_diff", "lower", "upper")]
#> # A tibble: 1 × 4
#>   compared accuracy_diff  lower  upper
#>      <int>         <dbl>  <dbl>  <dbl>
#> 1       60       -0.0833 -0.217 0.0254
```

The interval resamples matched reviews. The cost prices every rating
afresh using the rates supplied for each run. To try the review process
yourself, start with a blinded file and keep the private sampling
record.

``` r
design <- foundry_gold_design(demo$tasks, 60, seed = 14)
path <- tempfile(fileext = ".csv")
foundry_gold_export(design, path, demo$book)
sheet <- read.csv(path, colClasses = "character", na.strings = character())
sheet$help <- demo$human$help  # simulate returned decisions
write.csv(sheet, path, row.names = FALSE)
human <- foundry_gold_import(path, design, demo$book)
rel <- foundry_reliability(demo$a, human, boot = 200, seed = 14)
prov <- foundry_provenance(demo$a, rel, gold = design)
if (requireNamespace("jsonvalidate", quietly = TRUE) &&
    packageVersion("jsonvalidate") >= "1.5.0") {
  foundry_validate_provenance(prov)
}
```

The [review and comparison
guide](https://farach.github.io/foundryR/articles/review-and-compare.html)
shows how to adjudicate two reviewers’ disagreements and plot costs,
accuracy and confusion counts with optional ggplot2. With one rating per
task, stability is unknown. Keep an independent review sample if you use
these results to tune a prompt.

## Compare groups after correcting model errors

Do office tasks and other tasks differ in how often a reviewer would say
AI can help? These 2,400 simulated tasks have five ratings each. A
simple random sample of 250 also has human judgments. With optional ipd,
the office coefficient estimates the difference in probability. The
model-only and human-only columns show what each source suggests on its
own.

``` r
jobs <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
```

``` r
reg <- foundry_regress(jobs$ann, jobs$human, jobs$features,
                        ai_applicable ~ office)
generics::tidy(reg)
#> # A tibble: 2 × 7
#>   term        estimate std.error conf.low conf.high human_only model_only
#>   <chr>          <dbl>     <dbl>    <dbl>     <dbl>      <dbl>      <dbl>
#> 1 (Intercept)    0.255    0.0340    0.188     0.322      0.252      0.471
#> 2 office         0.255    0.0504    0.156     0.354      0.228      0.153
```

For these exact 2,400 tasks, use the optional survey package to estimate
group means and their difference. This interval accounts for covariance
between the estimates. Both analyses describe associations.

``` r
means <- foundry_estimate(jobs$ann, jobs$human, method = "difference",
                          group_by = office, data = jobs$features)
means[c("group", "units", "reviewed", "model_mean", "estimate", "std.error")]
#> # A tibble: 2 × 6
#>   group units reviewed model_mean estimate std.error
#>   <chr> <int>    <dbl>      <dbl>    <dbl>     <dbl>
#> 1 0      1200      127      0.471    0.255    0.0402
#> 2 1      1200      123      0.624    0.544    0.0369
foundry_contrast(means, first = "1", second = "0")
#> # A tibble: 1 × 7
#>   first second estimate std.error conf.low conf.high  conf
#>   <chr> <chr>     <dbl>     <dbl>    <dbl>     <dbl> <dbl>
#> 1 1     0         0.289    0.0557    0.180     0.398  0.95
```

## Plan a review and estimate a fixed population mean

How many reviews would a new study need for a margin of three percentage
points? Use the synthetic random pilot above to compare human review
alone with reviewing model errors. The prices below are illustrative USD
per unit. The plan assumes a new simple random sample. Check sensitivity
to poorer model accuracy before committing to a budget.

``` r
plan <- foundry_plan(demo$a, human, population = 10000, margin = .03,
                     review_cost = 2, annotation_cost = .01,
                     accuracy = c(.80, .95), effect = .04)
plan[c("scenario", "accuracy", "reviews", "half_width", "power", "total_usd")]
#> # A tibble: 4 × 6
#>   scenario       accuracy reviews half_width power total_usd
#>   <chr>             <dbl>   <int>      <dbl> <dbl>     <dbl>
#> 1 human             NA        976     0.0300 0.744      1952
#> 2 difference         0.85     559     0.0300 0.743      1218
#> 3 accuracy bound     0.8      787     0.0300 0.743      1674
#> 4 accuracy bound     0.95     209     0.0300 0.743       518
```

Suppose we also want enough reviews in a small sector to inspect its
errors. Here we choose 20 of 30 field tasks and 40 of 90 office tasks.
For this separate example we simulate reviews from the known task
descriptions. The coverage table describes each sector. The optional
survey package accounts for unequal sampling fractions in the overall
estimate.

``` r
tasks <- demo$tasks
tasks$sector <- rep(c("office", "field"), c(90, 30))
draw <- foundry_gold_design(tasks, 60, strata = sector, seed = 14,
                            allocation = c(office = 40, field = 20))
labels <- draw$sample
labels$help <- startsWith(labels$text, "Summarize")
check <- foundry_reliability(demo$a, labels, group_by = sector, data = tasks,
                             boot = 200, seed = 14)
check$summary[c("group", "units", "compared", "comparison_coverage", "alpha", "accuracy")]
#> # A tibble: 2 × 6
#>   group  units compared comparison_coverage alpha accuracy
#>   <chr>  <int>    <int>               <dbl> <dbl>    <dbl>
#> 1 office    90       40               0.444 0.542    0.825
#> 2 field     30       20               0.667 0.733    0.65
```

``` r
validation <- foundry_reliability(demo$a, labels, design = draw,
                                  weighted = TRUE, boot = 0)
validation$summary[c("raw_accuracy", "accuracy", "accuracy_low", "accuracy_high")]
#> # A tibble: 1 × 4
#>   raw_accuracy accuracy accuracy_low accuracy_high
#>          <dbl>    <dbl>        <dbl>         <dbl>
#> 1        0.767    0.781        0.708         0.855
fixed <- foundry_estimate(demo$a, labels, method = "difference")
fixed[c("human_mean", "estimate", "std.error", "conf.low", "conf.high")]
#> # A tibble: 1 × 5
#>   human_mean estimate std.error conf.low conf.high
#>        <dbl>    <dbl>     <dbl>    <dbl>     <dbl>
#> 1      0.475    0.481    0.0422    0.399     0.564
record <- foundry_study(demo$book, demo$a, draw, labels,
                        reliability = check, estimate = fixed)
stopifnot(foundry_validate_study(record))
basename(foundry_export_study(record, tempfile("results-")))
#> [1] "design.csv"      "estimate.csv"    "manifest.json"   "methods.md"
#> [5] "reliability.csv" "reproduce.R"
```

The raw accuracy describes the 60 reviews. The weighted estimate
accounts for how often each sector was sampled. To plan a fresh
stratified review with unequal costs and compare two deployments on the
same review IDs, see `vignette("group-analysis", package = "foundryR")`.

Keep the study object private. The default export contains aggregate
tables and a replay script. Check small cells before sharing. Run
`vignette("study-design", package = "foundryR")` for the sampling
weights, assumptions and instructions for offline replay.

## What if reviews come from a few employers?

Suppose the 120 tasks come from 30 employers. Some employers contribute
two tasks and others six. We draw 15 employers and review all their
tasks. Here `n` counts employers. The regression describes tasks across
the full list. The optional survey package accounts for the
employer-level draw.

``` r
jobs <- demo$tasks
jobs$employer <- rep(1:30, rep(c(2, 6), 15))
jobs$sector <- rep(c("A", "B"), c(80, 40))
jobs$office <- rep(0:1, 60)
sampled <- foundry_gold_design(jobs, 15, strata = sector, cluster = employer,
                               allocation = c(A = 9, B = 6), seed = 23)
returned <- sampled$sample
returned$help <- startsWith(returned$text, "Summarize")
foundry_diagnose(sampled, returned, "help", group_by = sector, data = jobs)
#> # A tibble: 3 × 10
#>   group sampled completed missing events nonevents independent effective_n
#>   <chr>   <int>     <int>   <int>  <int>     <int>       <int>       <dbl>
#> 1 <NA>       50        50       0     21        29          15        49.0
#> 2 A          26        26       0     10        16           9        26.0
#> 3 B          24        24       0     11        13           6        24
#> # ℹ 2 more variables: max_weight_ratio <dbl>, diagnostic <chr>
```

``` r
fit <- foundry_regress(demo$a, returned, jobs, help ~ office,
                        method = "difference", design = sampled)
generics::tidy(fit)
#> # A tibble: 2 × 7
#>   term        estimate std.error conf.low conf.high human_only model_only
#>   <chr>          <dbl>     <dbl>    <dbl>     <dbl>      <dbl>      <dbl>
#> 1 (Intercept)   0.481     0.0651    0.341     0.622     0.352      0.417
#> 2 office       -0.0352    0.0838   -0.216     0.146    -0.0278     0.0667
```

With only 15 employers, treat the approximate interval cautiously. If
one review never arrives and another lacks a label, check how much those
outcomes could change the weighted sample mean.

``` r
partial <- returned[-1, ]
partial$help[1] <- NA
response <- foundry_nonresponse(sampled, partial, "help", adjust_by = "sector")
response$summary
#> # A tibble: 1 × 11
#>   sampled completed absent unresolved response_rate respondent_mean lower upper
#>     <int>     <int>  <int>      <int>         <dbl>           <dbl> <dbl> <dbl>
#> 1      50        48      1          1         0.955           0.387 0.369 0.415
#> # ℹ 3 more variables: overlap <lgl>, adjusted_mean <dbl>, diagnostic <chr>
```

The lower and upper values assign both missing outcomes zero or one. The
adjusted mean assumes respondents represent missing reviews within each
sector. These descriptive results omit sampling uncertainty.

## Correct a model-based estimate with human review

A model can agree with itself and still label too many tasks positive.
How much does that change the estimate? The package includes an offline
simulation of 2,400 tasks, five ratings per task and a random review
sample of 250. The simulation lets us check the answer against the full
set of known outcomes.

Install the optional [ipd
package](https://cran.r-project.org/package=ipd) to fit the correction.
The example runs locally without Azure credentials.

``` r
library(foundryR)
study <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
fit <- foundry_estimate(study$ann, study$human)
fit[c("model_mean", "human_mean", "estimate", "conf.low", "conf.high")]
#> # A tibble: 1 × 5
#>   model_mean human_mean estimate conf.low conf.high
#>        <dbl>      <dbl>    <dbl>    <dbl>     <dbl>
#> 1      0.548      0.364    0.384    0.335     0.434
study$simulation_mean
#> [1] 0.4045833
```

The model alone put the share at 54.8%. The reviewers’ sample gave
36.4%. Prediction-powered inference (PPI++) estimated **38.4%**, with a
95% interval from **33.5% to 43.4%**. Across all simulated tasks the
known share was 40.5%. Only the 250 sampled answers entered the fit.

In your own study, use independent units, a random review sample and a
fixed coding rule. Reviewing only disagreements would bias the
comparison. The [corrected inference
walkthrough](https://farach.github.io/foundryR/articles/corrected-inference.html)
shows how to handle category shares, vote fractions and numeric means,
fit a regression and save a methods record.

## Check one set of labels

The package is built for workflows where model output becomes data you
have to inspect, join, and defend. This example codes a few course
comments, then compares the model labels with hand labels.

``` r
comments <- data.frame(
  comment = c(
    "The examples made the statistics much easier to understand.",
    "The labs moved too fast and the instructions were unclear.",
    "The course was fine, but I wanted more feedback."
  ),
  hand_label = c("positive", "negative", "neutral")
)

schema <- foundry_schema(
  sentiment = schema_enum(c("positive", "negative", "neutral")),
  theme = schema_string("A short theme label.")
)

coded <- foundry_extract(comments, text_col = "comment", schema = schema)
coded[, c("hand_label", "sentiment", "theme")]
#> # A tibble: 3 × 3
#>   hand_label sentiment theme
#>   <chr>      <chr>     <chr>
#> 1 positive   positive  clarity
#> 2 negative   negative  instruction_clarity
#> 3 neutral    neutral   need for more feedback

foundry_agreement(coded, estimate = "sentiment", truth = "hand_label")
#> # A tibble: 6 × 3
#>   metric             value     n
#>   <chr>              <dbl> <int>
#> 1 accuracy               1     3
#> 2 precision_macro        1     3
#> 3 recall_macro           1     3
#> 4 f1_macro               1     3
#> 5 cohen_kappa            1     3
#> 6 krippendorff_alpha     1     3
```

The free-text `theme` field has no fixed label set, so its values can
vary in form from row to row. Give any field you plan to count an enum,
as `sentiment` has.

Agreement metrics describe how the model labels compare with the
reference labels. They do not prove the reference labels are correct.
Three comments are enough to show the output but not to validate the
model. A real check codes a random sample of your data, large enough to
put an interval on agreement, as in [From text to defensible
estimates](https://farach.github.io/foundryR/articles/annotation-workflow.html).

## Features

- Strict JSON Schema extraction with one row per input and metadata
  columns for audit trails.
- Local import of completed Document Intelligence results, with page
  text, table cells, and source locations (experimental). See [Document
  results as analysis
  data](https://farach.github.io/foundryR/articles/documents.html).
- Agreement, repeatability and prediction-powered estimates of
  proportions and means using human review.
- Batch annotation through Azure Files and Batch APIs when you need
  lower-cost asynchronous runs.
- Embeddings and pairwise similarity for search, semantic groups,
  duplicate checks, and tidymodels recipes.
- Microsoft Foundry evaluation runs for models, agents, stored
  responses, and built-in evaluators.
- Azure AI Content Safety helpers for moderation, groundedness, prompt
  shields, blocklists, and protected material checks.
- Responses API support for stateful turns, tool calls, web search,
  token accounting, and raw response capture.
- Audio, image, and other modality helpers where the Microsoft Foundry
  service exposes them.

## Installation

Install the released version from CRAN:

``` r
install.packages("foundryR")
```

The optional `ipd` dependency for corrected estimates requires R 4.4 or
later.

``` r
install.packages("ipd")
```

## Quick start

``` r
library(foundryR)
foundry_set_endpoint(Sys.getenv("AZURE_FOUNDRY_ENDPOINT"), store = TRUE)
foundry_set_key("your-api-key", store = TRUE)
foundry_check_setup()
```

For Microsoft Entra ID, replace the key line with a refreshable token
provider:

``` r
foundry_set_token_provider(foundry_token_azure_cli(), scope = "resource")
```

Set `AZURE_FOUNDRY_MODEL` and `AZURE_FOUNDRY_EMBED_MODEL` to your
deployment names, or pass deployment names through `model =`. A
deployment can be named `course-coder` even when it runs base model
`gpt-5-nano`.

### Find a deployment and stream a reply

With a project endpoint configured, use `foundry_deployments()` to find
the name to pass to `model`. Check the SKU too. A batch deployment
cannot serve an interactive request.

``` r
deployed <- foundry_deployments()
deployed[, c("name", "model_name", "model_version", "sku")]
```

This example uses your configured text deployment. The callback prints
the answer as it arrives. The final tibble keeps the text and token
counts for analysis.

``` r
answer <- foundry_response(
  "Give one reason to pilot a survey.",
  store = FALSE, verbosity = "low",
  on_event = function(event) {
    if (identical(event$type, "response.output_text.delta")) cat(event$delta)
  }
)
answer[, c("output_text", "input_tokens", "output_tokens")]
```

### Transfer embeddings as binary data

For large collections, a deployment that supports
`encoding_format = "base64"` can return compact float32 vectors. The
result still works with `foundry_similarity()`.

``` r
vectors <- foundry_embed_batch(
  c("geometry", "poetry", "trigonometry"),
  dimensions = 256, encoding_format = "base64"
)
foundry_similarity(vectors, top_k = 1)
```

For other examples, see [custom image
sizes](https://farach.github.io/foundryR/articles/media-generation.html)
and [compacting a
conversation](https://farach.github.io/foundryR/articles/responses-api.html).

Local embedding-response processing is optimized without changing its
output. HTTP transfers and similarity-matrix calculations already use
compiled libraries. See [Performance and C
comparisons](https://farach.github.io/foundryR/articles/performance.html)
for measured improvements and why they do not guarantee C-level speed
for every workload.

## When to use foundryR

Use foundryR when you need to show how the labels behind an estimate
were produced and checked. Start with a versioned codebook, collect
repeated predictions, compare them with blinded reviews and carry the
sample record through to the corrected estimate. Live annotation
requires Microsoft Foundry. Review, comparison, estimation and reporting
work offline on saved runs.

The ellmer reference index lists provider chat constructors, stream
helpers, tool definitions, structured-data type specifications, and
batch chat helpers. It does not list embedding helpers, Azure Content
Safety helpers, tidymodels recipe steps, or Microsoft Foundry cloud
evaluation helpers.

| Need | foundryR | ellmer |
|----|----|----|
| Work tied to Microsoft Foundry resource and project APIs | Broad data-frame client for Foundry APIs | Azure OpenAI chat provider, without the broader Foundry data-plane coverage |
| Structured extraction into analysis rows | `foundry_extract()` returns tibbles with schema fields and metadata | Chat objects can extract structured data with ellmer type specifications |
| Reuse ellmer type specifications | `as_foundry_schema()` converts `ellmer::type_object()` specifications | Defines the type specifications |
| Agreement checks for model labels | `foundry_agreement()` and related measurement helpers | No agreement metrics in the reference index |
| Batch annotation on Azure | Uses Azure Files and Batch APIs | Batch chat helpers where the selected provider supports them, not Azure Files and Batch APIs |
| Embeddings in data frames | `foundry_embed()`, `foundry_embed_batch()`, and `foundry_similarity()` | No embedding helper in the reference index |
| Embeddings in tidymodels recipes | `step_foundry_embed()` | No recipe step in the reference index |
| Azure AI Content Safety | Moderation, groundedness, shields, blocklists, image checks, and protected material | No Content Safety helpers in the reference index |
| Foundry cloud evaluations | Model, agent, stored-response, and built-in evaluator workflows | No Microsoft Foundry evaluation helpers in the reference index |
| Provider-portable chat | No | Yes, through `chat_*()` providers |
| Streaming | Responses API event callback and final tibble | Yes, through streaming helpers and Chat methods |
| Chat-first tool calling | Basic Responses API tool loop | Yes, through chat tools |

Use foundryR when the result needs to live in a data frame, use
Microsoft Foundry APIs, or feed a measurement workflow. Use ellmer when
provider-portable chat, interactive streaming, or a chat-first agent
interface is the main need.

For retrieval-augmented generation, look at
[ragnar](https://ragnar.tidyverse.org/), from the ellmer team. It has
`embed_azure_openai()`, document stores, and retrieval functions.
foundryR’s embedding functions return tibbles for analysis, similarity
checks, and tidymodels recipes.

## Articles

- [Get started with
  foundryR](https://farach.github.io/foundryR/articles/getting-started.html)
- [Correct model-based estimates with human
  review](https://farach.github.io/foundryR/articles/corrected-inference.html)
- [Measure repeatability and check labels against human
  review](https://farach.github.io/foundryR/articles/measurement.html)
- [From text to defensible
  estimates](https://farach.github.io/foundryR/articles/annotation-workflow.html)
- [Annotate at scale with the Batch
  API](https://farach.github.io/foundryR/articles/files-batches.html)
- [Embeddings for
  research](https://farach.github.io/foundryR/articles/embeddings.html)
- [Embeddings in tidymodels
  recipes](https://farach.github.io/foundryR/articles/tidymodels.html)
- [Evaluate models and agents in Microsoft
  Foundry](https://farach.github.io/foundryR/articles/evaluations.html)
- [Analyze evaluation results with
  uncertainty](https://farach.github.io/foundryR/articles/evaluation-analysis.html)
- [Content Safety gates in a research
  pipeline](https://farach.github.io/foundryR/articles/content-safety.html)
- [Responses
  API](https://farach.github.io/foundryR/articles/responses-api.html)
- [API support
  matrix](https://farach.github.io/foundryR/articles/api-support.html)
- [Transcribe and translate
  audio](https://farach.github.io/foundryR/articles/audio.html)
- [Generate
  images](https://farach.github.io/foundryR/articles/media-generation.html)

## License

MIT
