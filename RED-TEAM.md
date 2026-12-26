# Measurement review for foundryR 1.4.0

Three independent, fresh-context Codex sessions reviewed the work in sequence
under [M7](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/maintainer/SPEC-measurement-layer.md#119-m7-red-team-pre-mortem-after-m6-before-cran-submission).
These are internal adversarial reviews. They do not represent endorsement
by CRAN, rOpenSci or an external referee. Each reviewer had the package
source, tests, vignettes and local pkgdown output. The implementing session
ran the release tests and refreshed the articles after revisions.

Each row has one disposition. **A** identifies a test that addresses the
concern. **B** identifies an implementation or documentation change.
Every finding has a concrete resolution. None is deferred or closed solely
by acknowledging a limitation.

## P1. Statistical software and CRAN review

| Finding | Disposition | Resolution |
| --- | --- | --- |
| A same-size regression from another study could be attributed to this run. | A | [Regression linkage tests](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-ipd-fit.R) reject missing adapter metadata and altered partitions. IDs, responses, predictions and label assignment are checked. External fits can be described with manual metadata. |
| Unrestricted class labels could disclose a unique human response. | A | [Privacy canary](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-measurement-output.R) checks JSON and Markdown. Only booleans and predefined categories retain public class breakdowns. |
| The validator accepted inverted reliability and coefficient intervals. | B | [Validator](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/R/validate-provenance.R) checks alpha limits, numbers of valid draws and coefficient interval ordering and standard errors. |
| The pilot hid its estimated spend in truncated tibble output. Installed articles linked to website-only guides. | B | [Measurement guide](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/vignettes/measurement.Rmd) prints the full dry run and uses website URLs for guides excluded from the archive. |
| Dependency floors were too low for mocking and plotting. | B | [DESCRIPTION](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/DESCRIPTION) sets the testthat and ggplot2 minimums. Optional calculation, validation and plotting paths check availability and version. |

## P2. Quantitative methods review

| Finding | Disposition | Resolution |
| --- | --- | --- |
| Constant paired contrasts could look perfectly precise. A pooled bootstrap could ignore stratification. | A | [Comparison tests](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-comparison.R) check constant contrasts and stratified samples. Only descriptive accuracy is available for these cases. |
| One bootstrap draw cannot support a percentile interval. | B | [Reliability](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/R/reliability.R) rejects a single requested draw and suppresses intervals with fewer than two finite draws. |
| The small pilot comparison could suggest superiority without adequate evidence. | B | [Paired comparison](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/vignettes/review-and-compare.Rmd) interprets the sign and interval spanning zero, specifies the denominator and advises holding out a new review sample after selection. |
| The simulated population target and the realized list differ. Failed fits can distort apparent coverage. | B | [Inference guide](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/vignettes/corrected-inference.Rmd) distinguishes the 40% target from the 40.5% realization and reports estimated bias, Monte Carlo error and failed fits. The [script](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/maintainer/simulation-1.4.R) and [results](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/maintainer/simulation-1.4.csv) cover 2,000 trials. |
| Regression formulas alone hide the outcome and conversion rules. | B | [Regression records](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/R/provenance.R) preserve the field, positive class, collapse rule and threshold. The [guide](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/vignettes/corrected-inference.Rmd) explains which external covariates, transformations and confidence settings to archive. |
| Identical cached ratings can induce dependence. | B | [Pilot](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/vignettes/measurement.Rmd) explains shared requests, separate draws, repeated observational units and the independence assumption. |

## P3. R workflow and usability review

| Finding | Disposition | Resolution |
| --- | --- | --- |
| Removing token columns could report zero cost. | A | [Tidy transformation tests](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-comparison.R) check missing prices and incomplete provenance when token columns are absent. |
| A recoded boolean column could silently change accuracy and expose labels. | B | [Shared input validation](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/R/consensus.R) checks values against the original schema before any measurement summary. |
| Reordering fields assigned resolution counts to the wrong label. | A | [Reversed-schema test](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-comparison.R) checks counts with a tie and two prompt versions. |
| Default printing hid the difference and interval explanation. | A | [Print tests](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-comparison.R) require both columns at an 80-column console width. |
| Quoted programming inputs and the two uses of `by` were unclear. Figure alternative text miscounted groups. | B | [Programming example](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/vignettes/review-and-compare.Rmd) demonstrates string injection and explains ID versus field selection. [Pilot](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/vignettes/measurement.Rmd) describes four tasks per group. |

## Cross-cutting challenges from the specification

| Challenge | Disposition | Evidence |
| --- | --- | --- |
| Is the reliability mathematics reproducible? | A | [Reference examples](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-reliability.R) cover published nominal alpha and kappa values, hand-computed ordinal distances, missingness and degeneracy. [Estimator tests](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-ipd-fit.R) reconstruct weights, standard errors and intervals. |
| Can repeatability be mistaken for validity? | B | [Live pilot replay](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/vignettes/measurement.Rmd) shows a second run with higher alpha and lower accuracy against the same synthetic reference. |
| Can a seed or deployment alias guarantee reproducibility? | A | [Identity and sample tests](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-integrity14.R) distinguish service identity, deployment, cache replay and substituted samples. |
| What does this add to general chat or row classification tools? | B | [README](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/README.Rmd) and the [review workflow](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/vignettes/review-and-compare.Rmd) connect blind review, adjudication, matched comparisons and inference in R. |
| Is statistical analysis tied to live Azure access? | A | [Backend substitution test](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-integrity14.R) replaces the internal Foundry driver and runs downstream checks without transport. Saved runs also work offline. Only Foundry ships as a live provider. |
| Do tests, examples and the adapter work offline? | A | [Example isolation](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/.github/scripts/check-examples.R) blocks service requests and checks side effects. [Adapter tests](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-ipd.R) check behavior without ipd. |
| Can the user inspect and constrain costs? | A | [Planning tests](https://github.com/farach/foundryR/blob/b55921072883c0b8c25dd1fc5c6a5f9698060bee/tests/testthat/test-annotate.R) check price inputs, request limits, duplicate reuse and budget stops before transport. |
