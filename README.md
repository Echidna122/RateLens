# RateLens

**Motor insurance pricing & stress lab**

An interactive motor insurance pricing platform for modeling claims, estimating technical premiums, and testing rate-change constraints. Built around a reproducible analysis of 678,013 source policies, with a synthetic demo for local exploration.

![Portfolio overview](docs/screenshots/overview.png)

## What it does

RateLens connects statistical modeling to pricing decisions. Start with a portfolio, inspect the model evidence, estimate a policy premium, then test how claims shocks and rate limits affect revenue.

| Screen | Task |
|---|---|
| Portfolio | Compare recorded and predicted losses across risk bands |
| Models | Compare GLMs, calibration, uncertainty, and segment support |
| Pricing | Edit a policy profile and inspect its technical premium |
| Stress test | Apply frequency, severity, expense, and segment assumptions |
| Migration | Limit individual rate changes and quantify revenue shortfalls |
| Methodology | Inspect source reconciliation, holdout splits, and model metadata |

Built with **R, Shiny, bslib, data.table, and ggplot2**, with **renv** for dependencies and **testthat** for numerical and server checks. The interface uses a responsive charcoal layout with lime accents. Charts and calculations use saved model artifacts.

<details>
<summary>View pricing and stress-test screens</summary>

![Policy pricing and premium breakdown](docs/screenshots/policy.png)

![Scenario assumptions and stress results](docs/screenshots/stress.png)

</details>

All screenshots use **synthetic demo data**. The findings below come from the separate full real-data run.

## Run locally

### Requirements

- **R** — tested with 4.5.2. Make `Rscript` available on your terminal's PATH.
- **Internet access for initial setup** — bootstrap restores the packages pinned in `renv.lock`. Demo data itself requires no download.
- **Pandoc for research-report rendering** — a standalone installation or the copy bundled with RStudio or Quarto. It is not required to launch the app.

Run these commands from the repository root, the folder containing `README.md`, `R/`, and `scripts/`:

```sh
Rscript scripts/bootstrap.R
Rscript scripts/run_pipeline.R --mode demo
Rscript scripts/run_app.R --mode demo
```

Open [localhost:3838](http://127.0.0.1:3838). Keep the terminal running; press **Ctrl+C** to stop the app. Once artifacts exist, later launches only need the final command. Opening the app does not download data or fit models.

To run the checks and generate the demo research report:

```sh
Rscript scripts/run_tests.R
Rscript scripts/render_report.R --mode demo
```

### Windows PowerShell

The included wrapper handles spaces in Windows temporary paths. It uses `.tools/R/bin/Rscript.exe` when available, otherwise the `Rscript` installation on PATH:

```powershell
.\scripts\r.ps1 scripts/bootstrap.R
.\scripts\r.ps1 scripts/run_pipeline.R --mode demo
.\scripts\r.ps1 scripts/run_app.R --mode demo
```

The wrapper accepts the test and report scripts too. The local R runtime and installed libraries are **not included in Git**; install R before setting up a fresh checkout.

### Execution modes

| Mode | Data | Bootstrap replicates |
|---|---|---:|
| `demo` | Deterministic synthetic fixture, configured for 16,000 policies | 100 |
| `quick` | Deterministic 50,000-policy real-data development sample | 100 |
| `full` | Entire eligible cohort from 678,013 source policy rows | 500 |

Each mode has separate artifacts, reports, and a visible label in the app. The source policy count includes records subject to reconciliation; it is not the number of training policies.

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

## Modeling and pricing

- Immutable raw downloads, stable claim-row IDs, quarantine reasons, monetary reconciliation, and stable policy splits.
- Constant baseline, Poisson count model with exposure offset, claim-level Gamma severity, and exposure-weighted direct Tweedie GLM at power 1.5.
- Training-only transformations, fixed validation selection, held-out calibration and segment support, paired bootstrap intervals, tail diagnostics, and required sensitivities.
- Annual technical pricing, global and segment shocks, aggregate adequacy ratios, and a bisection-based bounded tariff migration engine.
- Six responsive Shiny screens, explicit scenario application, confirmed session reference resets, validated policy examples, and exact policy-level CSV exports.
- Research reports, model card, automated numerical/server tests, and a GitHub Actions workflow configured to run the synthetic pipeline, tests, and report rendering.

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

Raw data, policy-level exports, and model bundles are excluded from Git. Aggregate reports and synthetic screenshots are included. Rebuild local artifacts with `run_pipeline.R` after cloning.

## Method and limits

The target is **linked positive recorded claim cost**, not all reported incidence or ultimate losses. The audit found 9,117 reported/linked-count mismatches and 195 orphan claim records; neither is concealed by overwriting ClaimNb. Positive losses are uncapped and unusual valid exposures are retained.

The random policy holdout is not temporal validation and cannot establish independent households. BonusMalus availability at quote time is uncertain. Segment results are descriptive, with uncertainty and support flags; they do not certify legal fairness. Bootstrapping measures evaluation-sample variability conditional on fitted models. Expenses, margins, scenarios, and rate caps are assumptions. Retention and elasticity are not modeled.

See [model card](docs/model_card.md), [evaluation plan](docs/evaluation_plan.md), [decisions](docs/decisions.md), [verification status](docs/build_status.md), [three-minute demo](docs/demo_guide.md), [interview notes](docs/interview_notes.md), and [evidence-based resume wording](docs/resume_bullets.md).

## Troubleshooting

| Symptom | Resolution |
|---|---|
| `Rscript` is not recognized | Add your R installation's `bin` directory to PATH and reopen the terminal |
| App reports missing artifacts | Run `scripts/run_pipeline.R` with the same `--mode` used to launch the app |
| Package is missing | Run `scripts/bootstrap.R` from the repository root |
| Temporary-path errors on Windows | Use `scripts/r.ps1` instead of invoking `Rscript` directly |
| Research report cannot find Pandoc | Put Pandoc on PATH, or set `RSTUDIO_PANDOC` to its containing directory |
| Port 3838 is in use | Stop the existing app, or set the `PORT` environment variable before launching |

## License

Code is available under the [MIT License](LICENSE). Source datasets retain their own terms; downloaded source metadata and attribution are recorded in the data manifest.
