testthat::test_that("server applies scenarios explicitly and exports reconcile", {
  withr::local_dir(root)
  testthat::skip_if_not(file.exists("artifacts/demo/run.rds"), "Generate demo artifacts first")
  run <- load_run("demo")
  models <- load_model_bundle("artifacts/demo/models.rds")
  shiny::testServer(make_app_server(run, models), {
    base <- applied()
    session$setInputs(scenario_model = "M1", frequency_shock = 5, severity_shock = 10,
      fixed_expense = 25, variable_expense = 20, target_margin = 5, shock_segment = "None",
      segment_frequency = 0, segment_severity = 0)
    testthat::expect_equal(applied()$stressed_loss, base$stressed_loss)
    session$setInputs(apply_scenario = 1)
    testthat::expect_equal(applied()$stressed_loss / applied()$base_loss, 1.155)
    testthat::expect_equal(sum(applied()$table$period_migrated), applied()$migration$revenue)
    testthat::expect_equal(sum(applied()$segments$collected_eur), applied()$migration$revenue)
    testthat::expect_true(all(applied()$table$data_mode == "SYNTHETIC DEMO"))
    testthat::expect_identical(reference()$version, "reference-1")
    prior <- applied()
    session$setInputs(variable_expense = 99, apply_scenario = 2)
    testthat::expect_match(failure(), "less than")
    testthat::expect_equal(applied(), prior)
  })
})
