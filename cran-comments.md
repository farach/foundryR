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

The updated archive is being rebuilt and checked. Results for the
earlier 1.4.0 candidate do not apply to this revision.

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
