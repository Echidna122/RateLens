# Build and verification status

Completed locally on 9 December 2026. No publishing, deployment, or data upload was performed.

## Data and modeling

Demo, quick, and full pipelines completed in separate folders. Full run: 965.6 seconds. Quick development run: 86.6 seconds. Clean-library demo: 5.0 seconds. These are local measurements, not hardware benchmarks.

The full source has 678,013 policy rows and 26,639 claim rows. Reconciliation identifies 195 orphan claims and 9,117 count mismatches. Positive-money totals reconcile; positive tails and valid unusual exposures remain. Audit and split manifests were written before fitting.

Training-only transforms, M0/M1/M2, no-BonusMalus and count-consistent sensitivities, validation selection, frozen release, and final holdout evaluation are implemented. M1 was selected before test evaluation. Full test deviance is 78.738; O/E is 0.888 [0.777, 1.010]. The paired deviance improvement interval includes zero. Full mode uses 500 bootstrap replicates.

Standard Tweedie IRLS failed convergence; monotone step-halving converged for the same model. Quick-mode Gamma also needed stable mean initialization after numerical failure. No test-informed model reselection was performed.

## Calculations and application

Numerical and Shiny server tests pass with no skipped tests. They cover exposure scaling, policy/claim leakage, reconciliation, metric identities, pricing, multiplicative stress, aggregate ratios, migration feasibility and endpoints, persistence, schema rejection, explicit scenario application, and export reconciliation.

Browser smoke checks exercised all six screens, policy inference, combined stress, infeasible caps, invalid expenses, reference reset confirmation, migration CSV and report downloads. Desktop: 1366 by 768. Narrow viewport: 390 by 844. Screenshots are in docs/screenshots. Full-data app startup and populated overview were separately checked.

Reports, audits, figures, results JSON, and print-styled decision memos were generated for all three modes. The full memo was printed to a temporary PDF, confirmed as exactly two A4 pages, and visually inspected. Research-report images loaded correctly. The repository includes the HTML memo, so no LaTeX is needed.

## Executed workflow

The Windows scripts/r.ps1 wrapper invoked the project-local R 4.5.2 runtime and worked around spaces in the temporary path.

- scripts/bootstrap.R
- scripts/run_pipeline.R --mode demo
- scripts/run_pipeline.R --mode quick
- scripts/run_pipeline.R --mode full
- scripts/run_tests.R
- scripts/render_report.R for demo, quick, and full
- scripts/run_app.R for demo and full
- renv::restore into an empty .R/clean-library, followed by demo pipeline and tests using that library
- renv::status: consistent environment
- git diff --check

The clean-library restore verifies dependencies in this checkout, not a separate operating system or newly cloned checkout. GitHub Actions is configured but has not run on GitHub.

Some CRAN binaries identify R 4.5.3 while the runtime is 4.5.2; executed checks passed. Restricted-host sass cache warnings fell back to the temporary directory successfully. Solver step-halving warnings remain numerical diagnostics.

## Remaining source limitation

Explicit currency verification is unresolved. Retrieved OpenML metadata and reviewed CASdatasets definitions do not name currency. EUR is the brief's reporting convention, without conversion. Reports, model card, app, and corrected provenance disclose this. No software or data-download capability remains blocked.

## Evidence locations

- artifacts/{demo,quick,full}: model bundles, preprocessing, frozen metadata, split manifests, evaluation tables, and migration exports; local and Git-ignored.
- data/raw/openml-v1: original downloads and metadata, checksums, and corrected provenance; Git-ignored.
- reports/{demo,quick,full}: generated aggregate evidence.
- docs/screenshots: synthetic UI screenshots, avoiding real-record redistribution.

Metadata and presentation repairs did not change full-data fitted coefficients or champion selection. Code comments are minimal; methodological explanations live in the documentation.

## Interface revision

Simplified navigation, typography, metrics, and panel styling. Secondary policy and expense controls are expandable. All six screens were checked at 1366px and 390px widths with no page overflow or Shiny output errors; wide tables scroll within their containers. Existing app and core tests passed. Updated demo screenshots are in docs/screenshots.


The subsequent dark revision uses a near-black green palette, lime accents, monospaced figures, and dark chart rendering in the app. Report charts retain their light defaults. All six screens passed desktop and mobile overflow/error checks; the existing app and core suite passed.

## Layout revision — 11 December 2026

Replaced the side rail with top navigation, expanded the calibration chart, and introduced a neutral charcoal palette with restrained lime accents. Pricing and scenario controls use a dedicated input panel. All six screens passed overflow and output-error checks at desktop, 768px, and 390px widths. Policy edits, expandable controls, and the combined 5% frequency / 10% severity scenario were checked in the browser. Existing app and core tests passed. Screenshots were refreshed.
