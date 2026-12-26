# Correct model-based estimates with human review

Suppose a model labels 55% of job tasks as suitable for help from a
text-only AI. How close is that to the share a reviewer would label
positive? Five calls per task can show whether the model repeats its
answer. Only a comparison with independent judgments can reveal a
systematic difference.

We will work through a simulation where the answer is known. All 2,400
tasks, their model ratings and the review answers are synthetic. You can
run the example without an Azure account. Fitting uses the optional [ipd
package](https://cran.r-project.org/package=ipd).

``` r

install.packages("ipd")
```

## Keep the review sample independent

``` r

library(foundryR)
study <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
ann <- study$ann
human <- study$human
attr(ann, "codebook")
#> foundry codebook: task-assistance
#> version: 1.0.0
#> hash: 7db8803d87b3
#> variables:
#>   - ai_applicable: boolean
#> examples: 0
attr(human, "gold_design")[c("method", "n", "seed", "population")]
#> # A tibble: 1 × 4
#>   method            n  seed population
#>   <chr>         <int> <int>      <int>
#> 1 simple random   250    42       2400
```

Each task has a latent yes or no answer. In the simulation, a typical
model answer is positive for 92% of truly positive tasks and 29% of
truly negative tasks, in expectation. Each of five calls independently
flips that typical answer with probability 0.1. This gives the model a
tendency to overcount positive cases even when its calls agree.

We selected a simple random sample before looking at any predictions. To
repeat that design on your own data, define the codebook before sampling
and hold the selected records out of prompt tuning. The [measurement
pilot](https://farach.github.io/foundryR/articles/measurement.md)
explains how to obtain the original annotation rows. The following
template assumes a table named `tasks` with columns `task_id` and `task`
and a configured deployment.

``` r

review <- foundry_gold_design(tasks, n = 250, seed = 42, id = task_id, text = task)
book <- attr(ann, "codebook")
foundry_gold_export(review, "review.csv", book)
saveRDS(review, "review-design.rds")
ann <- foundry_annotate(tasks, task, book, id = task_id, reps = 5,
                        max_requests = 12000)
human <- foundry_gold_import("reviewed-tasks.csv", readRDS("review-design.rds"), book)
```

## Check the units behind the estimate

``` r

rel <- foundry_reliability(ann, human, boot = 500, seed = 42)
print(rel)
#> Annotation reliability (nominal, 500 bootstrap draws)
#> For ai_applicable, 2400 of 2400 units had paired ratings and 204 fell short of stability criteria. Unanimity was 58.4%. Nominal alpha was 0.631 (95.0% CI 0.613 to 0.649). We compared 250 of 250 reviews with modal labels. Accuracy was 0.780 and kappa was 0.563.
dat <- foundry_to_ipd(ann, human)
head(dat[c("task_id", "Y", "f", "set_label", ".agreement", ".stable")])
#> # A tibble: 6 × 6
#>   task_id     Y     f set_label .agreement .stable
#>     <int> <dbl> <dbl> <chr>          <dbl> <lgl>  
#> 1       1    NA     0 unlabeled        1   TRUE   
#> 2       2     1     1 labeled          0.8 TRUE   
#> 3       3    NA     0 unlabeled        1   TRUE   
#> 4       4    NA     1 unlabeled        1   TRUE   
#> 5       5    NA     1 unlabeled        0.8 TRUE   
#> 6       6    NA     0 unlabeled        0.6 FALSE
table(dat$set_label, dat$.stable)
#>            
#>             FALSE TRUE
#>   labeled      24  226
#>   unlabeled   180 1970
```

The adapter matches IDs and reduces five ratings to one prediction per
task. This leaves 250 reviewed units and 2,150 unreviewed units. The
12,000 calls are repeated measurements on 2,400 units.

- `Y` is the human outcome. It is missing on unreviewed rows.
- `f` is the prediction for every unit. By default it is the unique
  modal label, with true coded as one and false as zero.
- `set_label` tells ipd which units have human outcomes.
- `.stable` records whether the selected field met the agreement
  threshold with all planned ratings present. The fit keeps all 204
  unstable units.

The adapter works without ipd. Inspect this table before fitting. A
missing human rating on a submitted review, duplicate ID, unknown review
ID or invalid code stops the conversion. Reviewers can return the rows
in any order.

## Compare three answers to the same question

``` r

fit <- foundry_estimate(ann, human)
fit[c("model_mean", "human_mean", "estimate", "std.error", "conf.low", "conf.high")]
#> # A tibble: 1 × 6
#>   model_mean human_mean estimate std.error conf.low conf.high
#>        <dbl>      <dbl>    <dbl>     <dbl>    <dbl>     <dbl>
#> 1      0.548      0.364    0.384    0.0253    0.335     0.434
fit[c("lambda", "n_labeled", "n_unlabeled", "n_used", "n_unstable", "n_incomplete")]
#> # A tibble: 1 × 6
#>   lambda n_labeled n_unlabeled n_used n_unstable n_incomplete
#>    <dbl>     <int>       <int>  <int>      <int>        <int>
#> 1  0.512       250        2150   2400        204            0
fit$diagnostic
#> [1] NA
```

The raw model share is **54.8%**. The human sample yields **36.4%**.
PPI++ estimates **38.4%** with a 95% confidence interval of **33.5% to
43.4%**. We can now reveal the share across all simulated tasks.

``` r

study$simulation_mean
#> [1] 0.4045833
```

The population mixes two equally common groups with positive
probabilities of 25% and 55%. The interval targets that population mean
of 40.0%. The realized list of tasks has a share of 40.5%. This example
fixes the group sizes for illustration. One study cannot establish
interval coverage.

### Reconstruct the adjustment

Start at the reviewed sample’s mean answer. Compare average predictions
for the two groups and multiply their difference by the learned weight.
This step uses predictions to account for chance differences between the
review sample and the rest of the data.

``` r

reviewed <- dat$set_label == "labeled"
difference <- mean(dat$f[!reviewed]) - mean(dat$f[reviewed])
adjusted <- mean(dat$Y[reviewed]) + fit$lambda * difference
c(prediction_gap = difference, weight = fit$lambda, adjusted = adjusted)
#> prediction_gap         weight       adjusted 
#>     0.03962791     0.51192331     0.38428645
stopifnot(isTRUE(all.equal(adjusted, fit$estimate)))
```

The prediction gap is about four percentage points. PPI++ uses roughly
half of that gap here. Ordinary PPI uses the full gap. Compare them
using the same review sample and the same prediction rule.

``` r

fixed <- foundry_estimate(ann, human, method = "ppi")
rbind(fit, fixed)[c("method", "lambda", "estimate", "std.error", "conf.low", "conf.high")]
#> # A tibble: 2 × 6
#>   method       lambda estimate std.error conf.low conf.high
#>   <chr>         <dbl>    <dbl>     <dbl>    <dbl>     <dbl>
#> 1 ppi_plusplus  0.512    0.384    0.0253    0.335     0.434
#> 2 ppi           1        0.404    0.0302    0.344     0.463
```

The package uses [ipd’s linear model
interface](https://ipd-tools.github.io/ipd/reference/ipd.html) with the
intercept as the target mean. Both methods use the PPI++ fitting
routine. For ordinary PPI the weight is fixed at one. With constant
predictions the adaptive fit sets it to zero. Standard errors use the
sample covariance of the two independent contributions. Intervals use a
normal approximation. See [Angelopoulos, Duchi and
Zrnic](https://arxiv.org/abs/2311.01453) for the statistical method.

## Decide how to represent a prediction

With two calls, one yes and one no have no unique mode. A tied
prediction remains missing in the adapter, and estimation stops. You can
choose the fraction of positive calls as the prediction instead. Decide
before inspecting the corrected estimate.

``` r

soft <- foundry_estimate(ann, human, collapse = "mean", conf = 0.90)
soft[c("estimate", "conf.low", "conf.high", "conf")]
#> # A tibble: 1 × 4
#>   estimate conf.low conf.high  conf
#>      <dbl>    <dbl>     <dbl> <dbl>
#> 1    0.381    0.338     0.423   0.9
```

The vote fraction is a predictor of the binary answer. It does not have
to be a calibrated probability. A unit with no usable ratings still
needs attention. Inspect `attr(ann, "failures")` and retry the missing
calls.

For a codebook with several fields, identify one outcome by name. Use
`positive` to estimate the share assigned to one enum category. The
default chooses the modal category first. With `collapse = "mean"` each
call contributes one if it selected the target category and zero
otherwise. For numeric outcomes `"mean"` retains the original units.

``` r

foundry_estimate(comment_ratings, reviews, outcome = "sentiment", positive = "positive")
foundry_estimate(score_ratings, scored_reviews, outcome = "score", collapse = "mean")
```

## Estimate a group difference

For a regression, attach covariates to the adapter output by ID. Here
`office` is a simulated binary indicator. The slope compares the two
groups on the probability scale. This descriptive contrast has no causal
interpretation.

``` r

features <- study$features
stopifnot(!anyDuplicated(features$task_id))
dat$office <- features$office[match(dat$task_id, features$task_id)]
stopifnot(!anyNA(dat$office))

regression <- ipd::ipd(
  Y - f ~ office, method = "ppi_plusplus", model = "ols",
  data = dat, label = "set_label"
)
generics::tidy(regression)
#> # A tibble: 2 × 5
#>   term        estimate std.error conf.low conf.high
#>   <chr>          <dbl>     <dbl>    <dbl>     <dbl>
#> 1 (Intercept)    0.255    0.0340    0.188     0.322
#> 2 office         0.255    0.0504    0.156     0.354
```

In the ipd formula, `Y - f` identifies the human outcome and its
prediction. ipd fits the adjustment internally. Separate intervals for
two group means do not give an interval for their difference.

## How much uncertainty is there?

``` r

plot(fit)
```

![The model-only mean exceeds both the review mean and the adjusted
mean.](corrected-inference_files/figure-html/intervals-1.png)

The two uncorrected means use ordinary independent-sample normal
intervals. The narrow model interval describes the average prediction.
It omits classification bias. The corrected interval uses the ipd
standard error.

We also simulated 2,000 independent studies of 1,000 units each. The
model detected 90% of positives in expectation. We varied prevalence (5%
or 40%), false positive probability (5% or 30%) and review size (40 or
250). Each combination had 250 trials. The target was the generating
prevalence.

With 250 reviews, the absolute estimated PPI++ bias was below 0.3
percentage points in each scenario. Nominal 95% intervals covered the
target in 93.6% to 96.4% of trials, with Monte Carlo standard errors of
about 1.2 to 1.6 percentage points. With 40 reviews at 5% prevalence,
both scenarios had 30 trials with no variation in the reviews. Those
trials produced no interval. At the two false positive rates, 211 and
219 of 220 fitted intervals covered the target. Counting all 250
attempts, only 84.4% and 87.6% of studies delivered a covering interval.
The repository includes the simulation code and results for both methods
in `maintainer/simulation-1.4.R` and `maintainer/simulation-1.4.csv`.

## Save the evidence

``` r

prov <- foundry_provenance(ann, reliability = rel, estimate = fit)
cat(methods_paragraph(prov))
#> We used foundryR 1.4.0 and deployment simulation to annotate 2400 units with codebook task-assistance v1.0.0. We planned 5 ratings per unit in realtime mode (temperature model default). 0 ratings failed or were missing. The human review set comprised 250 units (simple random design). For ai_applicable, 2400 of 2400 units had paired ratings and 204 fell short of stability criteria. Unanimity was 58.4%. Nominal alpha was 0.631 (95.0% CI 0.613 to 0.649). We compared 250 of 250 reviews with modal labels. Accuracy was 0.780 and kappa was 0.563. Using PPI++ in ipd 0.4.1 with 250 reviewed and 2150 unreviewed units, we estimated a mean of 0.3843 for ai_applicable (95.0% confidence interval 0.3347 to 0.4339). The prediction weight was 0.512. We retained 204 unstable units.
paths <- write_provenance(prov, tempfile("inference-"))
tools::file_ext(paths)
#> [1] "json" "md"
```

For the regression, pass `estimate = regression`. Keep the input tables,
codebook and sampling record privately. Save the joined covariates,
transformations and regression confidence level with the script. The ipd
fit does not retain the level as a separate setting. Linkage checks
verify IDs, outcomes, predictions and review membership. They cannot
verify external covariates. The JSON file stores aggregate results, the
method, selected outcome and collapse rule. Check variable names, factor
levels and deployment names before sharing it.

## When the correction is appropriate

The target is the mean judgment under the review protocol in the
population from which the tasks were sampled. Systematic reviewer errors
still matter. Independent units and a common population for reviewed and
unreviewed data are central assumptions. Do not select only likely
mistakes, tune the prompt on the same reviews, or count repeated tasks
as independent observations.

The wrapper fits an unweighted model. It does not calculate survey
weights, stratified or cluster-robust variances, or finite-population
corrections. A saved stratified design stops the unweighted fit. Use
[`foundry_to_ipd()`](https://farach.github.io/foundryR/reference/foundry_to_ipd.md)
with a design-aware analysis. A plain table of labels without design
metadata cannot establish random sampling. The diagnostic flags this
case. Prefer [verified
import](https://farach.github.io/foundryR/articles/review-and-compare.md)
over raw CSV input.

For a stratified sample, inspect the sampling fractions and obtain an
analysis that reflects the sampling design. With a small review sample
or a rare category, the normal approximation can be poor. A proportion
or interval can extend beyond zero or one. The package leaves these
values visible.
