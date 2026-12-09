# Implementation decisions

- The existing `RateLens/` Git repository is the project root. No frontend framework or external service is required.
- R 4.5.2 is the initial verification environment. The generated renv lockfile records the actual installed dependencies.
- OpenML datasets 41214 and 41215, version 1, form one pinned pair. This distribution is independently identified; it is not assumed identical to the current CASdatasets release. Raw files and API responses are immutable after acquisition and verified on reuse.
- The target is recorded positive linked claim cost in historical EUR. Original ClaimNb remains untouched. Missing linked claims imply zero recorded amount, not absence of liability.
- A SHA-256 hash of `2027:IDpol` determines the 60/20/20 policy split. No ordering or outcome enters it.
- Category pooling and median imputation are learned on training only. A supported training category receives unknown levels and each affected prediction carries a flag. Claim support is checked on training only to prevent unestimable severity categories. This choice is recorded in the preprocessing object.
- Natural spline bases are saved from training. Missing indicators are fitted only when both states occur in training; new missingness is flagged regardless.
- Champion selection is fixed before test evaluation: prefer models within 1% of best validation deviance, then reasonable aggregate calibration, then M0, M1, M2 in complexity order. No calibration multiplier is fitted in this release.
- Full mode uses 500 paired policy bootstrap replicates. Demo and quick use 100; neither substitutes for final full-data evidence.
- The frozen reference tariff is M1 with EUR 25 annual fixed expense, 20% variable expenses, and 5% margin. In-app reference resets require a dedicated confirmation action and increment the reference version.
- Reports use R Markdown HTML without requiring LaTeX. A print-styled two-page HTML memo is included; PDF export is optional.
- Full-data Tweedie standard IRLS failed to converge. The same model is retried with glm2's monotone step-halving. If standard IRLS raises a numerical error (observed for quick-mode Gamma), the retry initializes means at the training-weighted mean. This is a numerical solver repair, not model or test-split tuning.
- Independent source-level currency verification remains open: OpenML metadata and reviewed CASdatasets definitions do not explicitly name the currency. EUR is the brief's reporting convention, without conversion. The initial metadata reference to the scikit-learn example was corrected; that example supports linkage, not currency verification. Model coefficients and holdout selection were unchanged by the provenance correction.
