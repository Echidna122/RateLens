# Frozen evaluation plan

This plan is implemented before inspecting final test outcomes. Editing modeling choices after seeing test results requires a new, independently justified evaluation design; changing the hash seed to obtain favorable results is prohibited.

1. Construct linked positive recorded amounts, counts, and exposure. Preserve original counts and all positive tail amounts. Audit exclusions and reconciliation before fitting.
2. Assign SHA-256(seed + ':' + IDpol) uniforms using the first seven hex digits divided by 16^7: training below 0.60, validation below 0.80, test otherwise. Seed 2027 is fixed. Claims inherit policy membership.
3. Learn medians, supported categories, natural spline bases (3 degrees of freedom for both ages), and feature columns on training alone. Fit M0, M1, and M2 to the same target. Fit the no-BonusMalus and count-consistent sensitivities before testing.
4. Select on validation: within 1% of minimum exposure-weighted Tweedie deviance at p=1.5, prefer O/E in [0.8,1.2] if available, then choose M0, M1, M2 in order. This is a prespecified pragmatic tie rule, not a significance test. No calibration factor is estimated. No train-plus-validation refit.
5. Save model bundles and release_freeze.json before reading test outcomes for evaluation. Training prediction deciles define calibration bands; duplicate cutpoints merge.
6. Evaluate all three models on the identical uncapped test target. Compute weighted Tweedie deviance, ratio-of-sums O/E, annual observed and predicted costs, weighted MAE, count Poisson deviance, and positive-claim Gamma deviance where meaningful.
7. Bootstrap paired policies, including each policy's aggregate linked claims. Use 500 replicates in full mode, 100 in demo/quick. Report percentile 95% intervals for O/E and paired score differences against M0, conditional on fitted models. No parameter, reserve, capital, or individual predictive uncertainty is estimated.
8. Show predefined driver-age, vehicle-age, region, and BonusMalus groups with exposure, claims, O/E intervals, and support flags (<50 claims or <500 policy-years). These flags are reporting choices.
9. Compare no-BonusMalus models on the original test population and count-consistent models on the explicitly smaller test subset. Describe selection bias. Show largest-claim concentration and O/E with selected losses removed only as a diagnostic; do not replace the primary target.
10. Freeze M1's original technical premium reference and calculate four illustrative stresses and capped migrations on the test portfolio. Explain that this is a sample portfolio exercise with no verified incumbent tariff or observed premium.

The random split is not out-of-time validation. Repeated profiles do not establish driver or household identity. Segment associations are not causal or legal-fairness findings.
