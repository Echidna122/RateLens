# RateLens model card

Intended use: educational actuarial analysis of historical recorded motor claim costs and illustrative rate constraints. Excluded uses: binding quotes, current insurer tariffs, reserve adequacy, regulatory capital, customer retention, and fairness certification.

The full release is `rl1-6343adb9c0db`. It uses OpenML 41214/41215 version 1: 678,013 unique policies and 26,639 claim rows, of which 195 rows are orphans. The primary cohort preserves all valid policies, original reported counts, unusual positive exposures, and uncapped positive linked amounts. See [full report](../reports/full/research_report.html).

Features: driver/vehicle ages with training-defined natural splines, vehicle power, brand, fuel, region, area, log1p density, and BonusMalus. All are assumed available before the modeled period; BonusMalus timing is uncertain. Its exclusion sensitivity is mandatory. Identifiers, counts, amounts, and reconciliation outcomes are excluded from the prediction features.

Median imputation, missing indicators where supported, and category pooling are trained only on the training partition. Unsupported categories map to a supported training fallback and are flagged. Extrapolated numeric values are flagged. Positive-claim support is used only in training to avoid empty severity levels.

SHA-256 ID split, seed 2027: 406,921 training, 135,952 validation, 135,140 test policies. Claims inherit policy membership. Random holdout cannot measure temporal transport or guarantee independent households. Release fitting remains training-only.

Validation selected M1, the Poisson-offset × Gamma severity model. Test deviance 78.738 versus constant baseline 80.455; paired difference interval [-3.938, 1.079] includes zero. Test O/E 0.888 [0.777, 1.010]. M2's slightly lower test score did not trigger reselection. Full mode uses 500 policy bootstrap replicates conditional on fitted models.

Standard Tweedie IRLS failed to converge. Monotone step-halving (`glm2::glm.fit2`) converged for the unchanged model. This numerical failure and resolution are part of the project evidence.

Limitations include missing claim-development information, mismatch selection bias, tail concentration, correlated geographic features, unknown expenses and incumbent premium, and unverified explicit currency metadata. EUR is the brief's reporting convention, not an independently verified source field.

Future monitoring should examine dated O/E, frequency/severity drift, unseen-category and missing-input rates, exposure reconciliation, loss maturation, and segment support. Refitting requires new dated and reconciled data, an independently defined evaluation period, and quote-date predictor verification. No automated retraining or production use is implemented.
