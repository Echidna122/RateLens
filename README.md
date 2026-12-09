# RateLens

**Motor insurance pricing & stress lab**

A local R/Shiny workbench that follows an indicated premium from recorded claim frequency and severity through expenses, stress, and individual rate-change limits.

![Portfolio overview](docs/screenshots/overview.png)

## Start here

**Demo mode** generates deterministic synthetic data without external data downloads. **Quick mode** uses a deterministic 50,000-policy real-data development sample. **Full mode** uses the entire eligible OpenML cohort. They have separate artifact folders and visible labels. Screenshots above use synthetic data; findings below use the full real-data run.

Install R (tested with 4.5.2) and Pandoc, Quarto, or RStudio for HTML reports. From this repository:

```sh
Rscript scripts/bootstrap.R
Rscript scripts/run_pipeline.R --mode demo
Rscript scripts/run_tests.R
Rscript scripts/render_report.R --mode demo
Rscript scripts/run_app.R --mode demo
```

Open http://127.0.0.1:3838. The app reads cached artifacts; opening it does not download data or fit models. Missing artifacts produce setup instructions.

On this Windows workspace, a local R runtime is already installed under `.tools/R`. Use the included wrapper to handle spaces in the Windows temporary path:

```powershell
.\scripts\r.ps1 scripts/run_app.R --mode demo
```

The wrapper also accepts each other script above. `.tools` and installed libraries are local dependencies, excluded from Git. On another machine, install R normally and run bootstrap. If Pandoc is not on PATH, set `RSTUDIO_PANDOC` to the directory containing `pandoc.exe`.

## Full-data findings

Generated run **rl1-6343adb9c0db**, evaluated on **135,140 test policies** and **71,649.9 policy-years**:

| Model | Test Tweedie deviance ↓ | Recorded / predicted loss |
|---|---:|---:|
| M0 constant | 80.455 | 0.881 |
| M1 frequency × severity | 78.738 | 0.888 |
| M2 direct Tweedie | 78.651 | 0.879 |

Validation selected **M1 before test evaluation**. Its paired deviance difference versus M0 has a 95% interval of **[-3.938, 1.079]**: improvement is inconclusive. Its O/E interval is **[0.777, 1.010]**. M2's slightly lower test score did not cause reselection.

With a frozen unstressed M1 reference, assumed expenses of EUR 25 + 20% of premium, and a 5% target margin, the **+20% severity shock** requires EUR 21,028,789 of period revenue. A **+15% individual increase cap** permits EUR 20,610,352, leaving an illustrative **EUR 418,436 shortfall**. The combined +5% frequency / +10% severity scenario remains feasible under the default caps.

These are historical research results, not observed insurer profitability. **Currency limitation:** retrieved OpenML metadata and reviewed CASdatasets definitions do not explicitly verify currency. EUR is retained as the brief's reporting convention without conversion; independent source verification remains open.

Read the generated [research report](reports/full/research_report.html), [two-page decision memo](reports/full/decision_memo.html), [data audit](reports/full/data_audit.html), and [machine-readable results](reports/full/results.json). The memo is print-styled for two A4 pages and requires no LaTeX.

## Real-data execution

```sh
Rscript scripts/run_pipeline.R --mode quick
Rscript scripts/run_pipeline.R --mode full
Rscript scripts/render_report.R --mode full
Rscript scripts/run_app.R --mode full
```

The initial download uses the pinned OpenML pair [41214](https://www.openml.org/d/41214) and [41215](https://www.openml.org/d/41215), version 1. Raw checksums, source URLs, schemas, counts, retrieval time, and CC0 metadata are captured in `data/raw/openml-v1/manifest.json`. Subsequent runs verify SHA-256. The two distributions are never mixed with current CASdatasets tables.

The actual full run took **965.6 seconds** on this workspace, including reconciliation, nine GLM fits, 500 paired bootstrap replicates, segment intervals, and artifacts. This is a measured run, not a general hardware benchmark. Standard Tweedie IRLS did not converge; monotone step-halving converged for the same formula and uncapped target. Two data.table threads are used; models run sequentially.

## What is included

- Immutable raw downloads, stable claim-row IDs, quarantine reasons, monetary reconciliation, and stable policy splits.
- Constant baseline, Poisson count model with exposure offset, claim-level Gamma severity, and exposure-weighted direct Tweedie GLM at power 1.5.
- Training-only transformations, fixed validation selection, held-out calibration and segment support, paired bootstrap intervals, tail diagnostics, and required sensitivities.
- Annual technical pricing, global and segment shocks, aggregate adequacy ratios, and a bisection-based bounded tariff migration engine.
- Six responsive Shiny screens, explicit scenario application, confirmed session reference resets, validated policy examples, and exact policy-level CSV exports.
- Generated research outputs, model card, demo guide, interview notes, automated numerical/server tests, and synthetic-only CI.

## Project map

| Path | Purpose |
|---|---|
| `R/01_data.R` | Acquisition, fixture, audit, splitting |
| `R/02_features.R`, `R/03_models.R` | Saved preprocessing and prediction contract |
| `R/04_evaluation.R` | Scores, intervals, calibration, sensitivities |
| `R/05_pricing.R` | Premiums, shocks, ratios, constrained migration |
| `R/06_pipeline.R`, `R/07_reporting.R` | Frozen release and generated reports |
| `R/08_app.R`, `app/www/` | Analyst workflow and styling |
| `config/default.yml` | Seeds, support thresholds, compute modes, assumptions |
| `artifacts/{demo,quick,full}/` | Local model bundles, split manifests, tables, exports |
| `reports/` | Shareable aggregate HTML evidence and charts |
| `tests/testthat/` | Numerical identities, leakage, persistence, server behavior |

Raw data, policy-level exports, and model bundles are excluded from Git. Aggregate reports and synthetic screenshots are included. Do not add real policy samples when publishing the repository.

## Method and limits

The target is **linked positive recorded claim cost**, not all reported incidence or ultimate losses. The audit found 9,117 reported/linked-count mismatches and 195 orphan claim records; neither is concealed by overwriting ClaimNb. Positive losses are uncapped and unusual valid exposures are retained.

The random policy holdout is not temporal validation and cannot establish independent households. BonusMalus availability at quote time is uncertain. Segment results are descriptive, with uncertainty and support flags; they do not certify legal fairness. Bootstrapping measures evaluation-sample variability conditional on fitted models. Expenses, margins, scenarios, and rate caps are assumptions. Retention and elasticity are not modeled.

See [model card](docs/model_card.md), [evaluation plan](docs/evaluation_plan.md), [decisions](docs/decisions.md), [verification status](docs/build_status.md), [three-minute demo](docs/demo_guide.md), [interview notes](docs/interview_notes.md), and [evidence-based resume wording](docs/resume_bullets.md).

Code is MIT licensed. Source datasets retain their own terms. No publishing or deployment is performed by the project.
