testthat::test_that("reconciliation preserves positive records and accounts for invalid totals", {
  p <- data.table::copy(fixture$policies[1:6]); p$IDpol <- letters[1:6]
  p$Exposure <- c(1, 2, .001, 1, 0, 1); p$ClaimNb <- c(2, 1, 0, 1, 0, 0)
  claims <- data.table::data.table(IDpol = c("a", "a", "a", "b", "d", "orphan"), ClaimAmount = c(100, 100, 0, 300, NA, 50))
  r <- reconcile_data(p, claims)
  testthat::expect_equal(r$cohort[IDpol == "a", S], 200)
  testthat::expect_equal(r$cohort[IDpol == "a", N_positive], 2L)
  testthat::expect_equal(sum(r$cohort$Exposure), 4.001)
  testthat::expect_equal(r$audit[issue == "claim_zero", records], 1L)
  testthat::expect_equal(r$audit[issue == "claim_orphan", known_positive_eur], 50)
  testthat::expect_true(all(c("d", "e") %in% r$quarantine$IDpol))
  testthat::expect_equal(sum(r$money$euros), 550)
  dup <- rbind(p, p[1]); d <- reconcile_data(dup, claims)
  testthat::expect_equal(sum(d$cohort$S), sum(r$cohort$S))
  dup$VehAge[7] <- 99
  testthat::expect_false("a" %in% reconcile_data(dup, claims)$cohort$IDpol)
})

testthat::test_that("split membership is stable and claims cannot leak into fitting", {
  ids <- fixture$policies$IDpol
  testthat::expect_identical(assign_split(ids), rev(assign_split(rev(ids))))
  expected <- audit_fixture$ledger[eligible == TRUE & amount_status == "positive" & IDpol %in% train_fixture$IDpol]
  testthat::expect_equal(model_fixture$severity_training_claims, nrow(expected))
  testthat::expect_true(model_fixture$severity_unit_weights)
  testthat::expect_error(fit_models(test_fixture, audit_fixture$ledger, config), "Only training")
  changed <- data.table::copy(audit_fixture$ledger)
  changed[IDpol %in% test_fixture$IDpol, ClaimAmount := ClaimAmount * 10000]
  refit <- fit_models(train_fixture, changed, config)
  testthat::expect_identical(refit$preprocessing, model_fixture$preprocessing)
  testthat::expect_equal(coef(refit$M1$severity), coef(model_fixture$M1$severity))
  va <- cohort_fixture[split == "validation"]
  testthat::expect_equal(select_champion(evaluate_models(refit, va), config),
                        select_champion(evaluate_models(model_fixture, va), config))
})

testthat::test_that("exposure affects period amounts exactly once", {
  a <- data.table::copy(test_fixture[1:8]); b <- data.table::copy(a); b$Exposure <- a$Exposure * 2
  for (id in c("M0", "M1", "M2")) {
    p <- predict_model(model_fixture, a, id); q <- predict_model(model_fixture, b, id)
    testthat::expect_equal(p$annual_loss, q$annual_loss)
    testthat::expect_equal(2 * p$period_loss, q$period_loss)
    if (id != "M2") testthat::expect_equal(2 * p$expected_count, q$expected_count)
    else testthat::expect_true(all(is.na(q$annual_frequency)))
  }
})

testthat::test_that("metrics match hand calculations", {
  testthat::expect_equal(tweedie_deviance(0, 4), 8)
  testthat::expect_equal(tweedie_deviance(4, 4), 0)
  testthat::expect_equal(tweedie_deviance(c(0, 4), c(4, 4), c(1, 3)), 2)
  testthat::expect_equal(poisson_deviance(c(0, 1), c(1, 1)), 1)
  m <- evaluate_models(model_fixture, test_fixture)
  testthat::expect_equal(m$oe, m$observed_eur / m$predicted_eur)
  testthat::expect_true(all(is.finite(m$deviance)))
  testthat::expect_equal(model_fixture$M0$loss, sum(train_fixture$S) / sum(train_fixture$Exposure))
})

testthat::test_that("pricing and stress retain their mathematical meaning", {
  testthat::expect_equal(technical_premium(100, 20, .2, .05), 160)
  testthat::expect_error(technical_premium(100, variable = .8, margin = .2), "less than")
  testthat::expect_error(technical_premium(-1), "nonnegative")
  testthat::expect_equal(stress_loss(c(100, 200)), c(100, 200))
  testthat::expect_equal(stress_loss(100, .05, .1), 115.5)
  testthat::expect_equal(stress_loss(c(100, 100), .05, .1, c(TRUE, FALSE), .1, .2), c(152.46, 115.5))
  testthat::expect_false(portfolio_ratios(0, 0, 1)$available)
  testthat::expect_equal(portfolio_ratios(160, 100, 1, 20, .2)$margin, .05)
})

testthat::test_that("migration handles infeasibility, endpoints and interior targets", {
  x <- migrate_tariff(c(400, 600), c(480, 720), c(1, 1))
  testthat::expect_false(x$feasible)
  testthat::expect_equal(x$shortfall, 50)
  testthat::expect_equal(x$tariff$migrated, c(460, 690))
  y <- migrate_tariff(c(400, 600), c(300, 700), c(.5, 2))
  testthat::expect_true(y$feasible)
  testthat::expect_lte(abs(y$error), y$tolerance_eur)
  testthat::expect_true(all(y$tariff$migrated >= y$tariff$lower & y$tariff$migrated <= y$tariff$upper))
  low <- migrate_tariff(c(400, 600), c(100, 100), c(1, 1))
  testthat::expect_equal(low$excess, 700)
  for (target in c(900, 1150)) testthat::expect_equal(migrate_tariff(c(400, 600), c(450, 650), c(1, 1), target = target)$revenue, target)
  testthat::expect_error(migrate_tariff(0, 100, 1), "positive")
  testthat::expect_error(migrate_tariff(100, 100, 1, decrease = 1), "Decrease")
})

testthat::test_that("persistence rejects incompatible schemas and flags unsupported inputs", {
  path <- tempfile(fileext = ".rds"); on.exit(unlink(path))
  save_model_bundle(model_fixture, path)
  restored <- load_model_bundle(path)
  testthat::expect_equal(predict_model(restored, test_fixture[1:10]), predict_model(model_fixture, test_fixture[1:10]))
  bad <- readRDS(path); bad$schema_version <- "old"; saveRDS(bad, path)
  testthat::expect_error(load_model_bundle(path), "Incompatible")
  x <- data.table::copy(test_fixture[1]); x$VehBrand <- "unseen-brand"
  testthat::expect_match(predict_model(model_fixture, x)$input_flags, "mapped")
  testthat::expect_error(predict_model(model_fixture, x[0]), "Exposure")
  testthat::expect_error(load_run("nonexistent"), "No nonexistent artifacts")
})
