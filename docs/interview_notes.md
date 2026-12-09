# Interview notes

**What is the business question?** How do recorded claim costs translate into illustrative premiums, and can those premiums be collected within individual rate-change limits?

**Offsets versus weights.** For counts, log exposure is an offset with coefficient one. Doubling exposure doubles expected count; annual frequency stays fixed. Do not also exposure-weight that likelihood. For annual loss in the Tweedie model, exposure is the case weight and there is no second offset.

**Why keep zero losses?** The portfolio target includes every eligible policy. Tweedie handles the mass at zero and continuous positive amounts. Gamma severity uses positive claim records only, with each claim weighted once.

**Why not overwrite reported counts?** Linked positive counts are a different recorded target. Original counts expose missing links and reconciliation problems. Multiplying reported incidence by an incompatible linked severity mean obscures that difference.

**How is leakage prevented?** Stable policy splits precede fitting; claims stay with their policy. All transforms and supported fallback levels come from training. Champion selection uses validation, is frozen before test evaluation, and is not followed by a train-plus-validation refit. Tests perturb held-out amounts and check unchanged model fitting and selection.

**Calibration versus ranking.** A model can order risk well while overestimating aggregate euros. O/E is a ratio of totals; calibration bands reveal where the error occurs. Weighted deviance, not separately optimized powers, compares all three models.

**What does the bootstrap cover?** Policy-level evaluation-sample uncertainty conditional on fixed fitted models. It does not cover coefficient uncertainty, future regime changes, individual claims, reserves, or capital.

**Why examine tails?** A handful of claims can dominate recorded euros. The primary target stays uncapped. Removing top claims is labeled a diagnostic with a changed numerator and unchanged prediction denominator.

**What did not work?** Standard Tweedie IRLS failed on full data. A monotone step-halving solver converged on the unchanged model. The selected M1's paired test improvement interval still crosses zero. Reporting that uncertainty is more defensible than selecting M2 after seeing test results.

**How does the cap solver work?** Compute the weighted lower and upper revenue endpoints first. Inside them, clipped scaled indications form a monotone continuous function solved by bisection. Outside them, the bound tariff is the answer and the difference is a shortfall or excess. No repeated renormalization may violate individual bounds.

**What would deployment need?** Verified currency and quote-date inputs, dated independent validation, mature target definitions, actual expenses and premium, underwriting review, operational controls, and monitoring. This project demonstrates methodology, not readiness to issue insurer quotations.
