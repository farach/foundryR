## Update from 1.0.0

foundryR 1.4.0 adds data-frame workflows for annotation, human review,
model comparisons and prediction-powered estimates. It also includes the
service client updates and batch fixes since 1.0.0. NEWS.md lists changes
for each intervening version.

The package uses the optional ipd package for inference. Its intercept-only
OLS implementation estimates the corrected mean. Estimation requires an
ipd-compatible R version. Review, comparison and data preparation work
without ipd. ggplot2 and jsonvalidate are optional.

## Local R CMD check results

Windows x86_64, R 4.6.1, source archive built with compact vignettes.
R CMD check --run-donttest --timings --no-manual completed with
0 errors, 0 warnings and 0 notes. The source audit included the three
measurement vignettes and excluded development and private files.

## Validation

The package checks and examples run without Microsoft Foundry credentials.
The measurement guide replays recorded ratings for synthetic text. The
other measurement studies and human labels are synthetic. No resource
names, authentication data or live service requests are needed to build
the vignettes.

The maintainer ran the full offline test suite on Windows with R 4.6.1.
2,024 expectations passed with no failures or warnings. Ten opt-in live
tests were skipped offline and passed in a separate Azure run. All 126
example topics passed the isolated example check, including extended
examples. All standard examples completed in under five seconds per topic.

## Reverse dependencies

The CRAN source index listed version 1.0.0 and no reverse dependencies
in Depends, Imports, LinkingTo, Suggests or Enhances on 2026-12-25.
