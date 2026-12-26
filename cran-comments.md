## Update from CRAN 1.0.0 to 1.4.0

This submission combines the changes developed on GitHub since the last
CRAN release, 1.0.0. Versions 1.1.0 through 1.3.0 were development
milestones on GitHub.

- 1.1.0 and 1.1.1 updated the service clients and fixed batch result matching.
- 1.2.0 introduced repeated annotations, reliability measures and review sampling.
- 1.3.0 added prediction-powered estimates using the optional ipd package.
- 1.4.0 adds blinded review, adjudication, paired comparisons, plots and
  provenance validation. It also bounds the default annotation cache.

NEWS.md details each version. Estimation uses an intercept-only model in
ipd and requires R 4.4 or later. Data preparation, review and comparison
work without ipd. Plotting and schema validation use optional packages.

The default annotation cache under tools::R_user_dir() is trimmed to
100 MiB after realtime annotation or batch collection. Explicit study
directories are managed by the caller. foundry_cache_prune() previews
removals by default.

## Release archive checks

GitHub Actions built foundryR_1.4.0.tar.gz from
`8342d4327ef8b8e0d8e566e4b6c96f2290f1b314`.
The archive size is 2,101,387 bytes. Its SHA-256 is
`40411371bd1e107d1d4bedf02ec25cfde89acab067807d57530827c60483fade`.

All five GitHub jobs verified this checksum and completed R CMD check
--as-cran --run-donttest with 0 errors, 0 warnings and 0 notes.

- Ubuntu 26.04.1 x86_64, R 4.6.2 including the PDF manual.
- Ubuntu 26.04.1 x86_64, R-devel (2026-12-23 r91149) and R 4.5.3.
- Windows Server 2025 x86_64, R 4.6.2.
- macOS 26.7.3 ARM64, R 4.6.2.

[Source archive and check logs](https://github.com/farach/foundryR/actions/runs/51888757143)
and [package tests and examples](https://github.com/farach/foundryR/actions/runs/51888739205).

The same archive passed R CMD check --run-donttest --timings --no-manual
locally on Windows x86_64 using R 4.6.1. There were 0 errors, 0 warnings
and 0 notes. The archive audit verified the vignettes and excluded development
files and private test fixtures.

## Win-builder

R-release accepted the archive above on 2026-12-26 at 03:15 UTC.
The emailed report is pending verification. R-devel still has an
earlier candidate with the same filename in its queue. Only results
for the 2,101,387-byte archive above apply to this submission.

## Tests and examples

Checks and examples run without Microsoft Foundry credentials. The
measurement guide replays recorded ratings for synthetic text. The
remaining studies and human labels are synthetic. Building the vignettes
requires no resource names, authentication data or live requests.

On Windows with R 4.6.1, 2,068 offline expectations passed with no
failures or warnings. Ten opt-in tests skipped offline passed in a
separate Azure run. All 127 example topics passed the isolated check,
including extended examples. Every standard example ran in under five
seconds per topic. URL checks reported no issues.

## Reverse dependencies

The CRAN source index listed version 1.0.0 and no reverse dependencies
in Depends, Imports, LinkingTo, Suggests or Enhances on 2026-12-25.
