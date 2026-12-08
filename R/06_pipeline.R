run_pipeline <- function(mode, config) {
  started <- proc.time()[3L]
  path <- file.path("artifacts", mode)
  reports <- file.path("reports", mode)
  dir.create(path, recursive = TRUE, showWarnings = FALSE)
  dir.create(reports, recursive = TRUE, showWarnings = FALSE)
  message("Acquiring ", mode_label(mode))
  raw <- if (mode == "demo") synthetic_data(config$modes$demo$policies, config$seed) else acquire_data(config)
  if (mode == "quick") {
    rank <- order(stable_fraction(as.character(raw$policies$IDpol), config$seed + 17L))
    ids <- unique(raw$policies$IDpol[head(rank, config$modes$quick$policies)])
    raw$policies <- raw$policies[IDpol %in% ids]
    raw$claims <- raw$claims[IDpol %in% ids]
    raw$provenance$sample <- list(method = "Smallest SHA-256 uniforms with seed 2044", n = length(ids))
  }
  message("Reconciling policies and claim ledger")
  audit <- reconcile_data(raw$policies, raw$claims)
  p <- audit$cohort
  p[, split := assign_split(IDpol, config$seed)]
  audit$ledger[, split := p$split[match(IDpol, p$IDpol)]]
  split <- p[, .(policies = .N, exposure = sum(Exposure), positive_claims = sum(N_positive),
                 recorded_eur = sum(S)), by = split]
  write_table(p[, .(IDpol, split)], file.path(path, "split_manifest.csv"))
  for (name in c("audit", "money", "mismatch_segments")) write_table(audit[[name]], file.path(path, paste0(name, ".csv")))
  write_table(audit$quarantine, file.path(path, "quarantine.csv"))
  write_table(split, file.path(path, "split_summary.csv"))
  write_json(raw$provenance, file.path(path, "provenance.json"))
  write_audit_report(audit, split, mode, file.path(reports, "data_audit.html"))
  train <- p[split == "training"]; validation <- p[split == "validation"]; test <- p[split == "test"]
  message("Fitting primary training models")
  models <- fit_models(train, audit$ledger, config)
  validation_scores <- evaluate_models(models, validation, audit$ledger)
  selection <- select_champion(validation_scores, config)
  sensitivity_models <- list()
  for (variant in c("without_bonus_malus", "count_consistent")) {
    message("Development sensitivity: ", variant)
    tr <- if (variant == "count_consistent") train[mismatch == FALSE] else train
    va <- if (variant == "count_consistent") validation[mismatch == FALSE] else validation
    m <- fit_models(tr, audit$ledger, config, bonus = variant != "without_bonus_malus")
    vs <- evaluate_models(m, va, audit$ledger)
    sensitivity_models[[variant]] <- list(models = m, selection = select_champion(vs, config))
  }
  cohort_hash <- hash_object(p[, .(IDpol, Exposure, N_positive, S, split)])
  split_hash <- hash_object(p[, .(IDpol, split)])
  metadata <- list(mode = mode, cohort_hash = cohort_hash, split_hash = split_hash,
    source_hash = hash_object(raw$provenance), seed = config$seed, R_version = R.version.string,
    package_versions = package_versions(), source = raw$provenance,
    evaluation_plan = "docs/evaluation_plan.md", selection = selection,
    frozen_at_utc = format(Sys.time(), tz = "UTC", usetz = TRUE))
  models$metadata <- metadata
  save_model_bundle(models, file.path(path, "models.rds"))
  for (variant in names(sensitivity_models)) {
    sensitivity_models[[variant]]$models$metadata <- metadata
    save_model_bundle(sensitivity_models[[variant]]$models, file.path(path, paste0(variant, ".rds")))
  }
  write_json(metadata, file.path(path, "release_freeze.json"))
  message("Release frozen: ", selection$model, ". Evaluating locked test partition.")
  metrics <- evaluate_models(models, test, audit$ledger)
  intervals <- bootstrap_evaluation(models, test, config$modes[[mode]]$bootstrap, config$seed)
  metrics <- merge(metrics, intervals, by = "model", sort = FALSE)
  bands <- lapply(c("M0", "M1", "M2"), function(m) fit_bands(predict_model(models, train, m)$annual_loss))
  names(bands) <- c("M0", "M1", "M2")
  calibration <- data.table::rbindlist(lapply(names(bands), function(m) {
    pred <- predict_model(models, test, m)
    table <- calibration_table(test, pred, cut(pred$annual_loss, bands[[m]], labels = FALSE), config)
    table$model <- m; table
  }))
  chosen <- predict_model(models, test, selection$model)
  segments <- data.table::rbindlist(lapply(names(segment_groups(test)), function(name) {
    group <- segment_groups(test)[[name]]
    table <- calibration_table(test, chosen, group, config)
    ci <- segment_bootstrap(test, chosen, group, config$modes[[mode]]$bootstrap, config$seed)
    table <- merge(table, ci, by = "segment", all.x = TRUE)
    table$dimension <- name; table
  }))
  sensitivities <- data.table::rbindlist(lapply(names(sensitivity_models), function(name) {
    pop <- if (name == "count_consistent") test[mismatch == FALSE] else test
    table <- evaluate_models(sensitivity_models[[name]]$models, pop, audit$ledger)
    table$variant <- name; table$validation_champion <- sensitivity_models[[name]]$selection$model; table
  }))
  tail <- tail_diagnostics(test, audit$ledger, chosen)
  portfolio_predictions <- lapply(c("M0", "M1", "M2"), function(m) predict_model(models, test, m))
  names(portfolio_predictions) <- c("M0", "M1", "M2")
  run <- list(schema_version = config$schema_version, mode = mode, version = models$version,
    cohort_hash = cohort_hash, metadata = metadata, config = config, audit = audit$audit,
    money = audit$money, mismatch_segments = audit$mismatch_segments, split = split,
    raw_policies = audit$raw_policies, excluded_policy_rows = nrow(audit$quarantine),
    eligible_policies = nrow(p), portfolio = test, portfolio_predictions = portfolio_predictions,
    validation = validation_scores, selection = selection, metrics = metrics, calibration = calibration,
    segments = segments, sensitivities = sensitivities, tail = tail, bands = bands,
    diagnostics = models$diagnostics, provenance = raw$provenance,
    reference = list(version = "reference-1", model = "M1", expenses = config$expenses,
      premium = do.call(technical_premium, c(list(loss = portfolio_predictions$M1$annual_loss), config$expenses))))
  scenarios <- lapply(config$scenarios, function(s) calculate_scenario(run, selection$model, s$frequency, s$severity))
  run$scenario_summary <- data.table::rbindlist(lapply(seq_along(scenarios), function(i) {
    s <- scenarios[[i]]; m <- s$migration
    data.table::data.table(scenario = config$scenarios[[i]]$name, base_loss = s$base_loss,
      stressed_loss = s$stressed_loss, indicated_revenue = s$indicated_revenue,
      collected_revenue = m$revenue, shortfall = m$shortfall, excess = m$excess,
      feasible = m$feasible, upper_exposure_share = m$upper_exposure_share,
      combined_ratio = s$ratios$combined_ratio, expected_margin = s$ratios$margin)
  }))
  run$runtime_seconds <- unname(proc.time()[3L] - started)
  run$artifact_megabytes <- as.numeric(object.size(run)) / 1024^2
  for (name in c("metrics", "validation", "calibration", "segments", "sensitivities", "tail", "scenario_summary")) {
    write_table(annotate_export(run[[name]], export_context(run)), file.path(path, paste0(name, ".csv")))
  }
  write_table(scenarios[[3L]]$table, file.path(path, "combined_scenario_migration.csv"))
  saveRDS(run, file.path(path, "run.rds"), version = 3)
  write_json(list(mode = mode_label(mode), version = run$version, cohort_hash = cohort_hash,
    runtime_seconds = run$runtime_seconds, run_object_mb = run$artifact_megabytes,
    champion = selection$model, metrics = as.data.frame(metrics), scenarios = as.data.frame(run$scenario_summary)),
    file.path(reports, "results.json"))
  message("Completed in ", round(run$runtime_seconds, 1), " seconds. Artifacts: ", path)
  invisible(run)
}

load_run <- function(mode = "demo") {
  path <- file.path("artifacts", mode, "run.rds")
  assert(file.exists(path), paste("No", mode, "artifacts. Run: Rscript scripts/run_pipeline.R --mode", mode))
  run <- readRDS(path)
  assert(identical(run$schema_version, "ratelens-1") && identical(run$mode, mode), "Artifact mode or schema mismatch.")
  model <- load_model_bundle(file.path("artifacts", mode, "models.rds"))
  assert(identical(run$version, model$version) && identical(run$cohort_hash, model$metadata$cohort_hash),
    "Run and model artifacts belong to different releases.")
  run
}
