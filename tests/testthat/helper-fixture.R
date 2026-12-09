fixture <- synthetic_data(5000, 2027)
audit_fixture <- reconcile_data(fixture$policies, fixture$claims)
cohort_fixture <- audit_fixture$cohort
cohort_fixture[, split := assign_split(IDpol)]
train_fixture <- cohort_fixture[split == "training"]
model_fixture <- fit_models(train_fixture, audit_fixture$ledger, config)
test_fixture <- cohort_fixture[split == "test"]
