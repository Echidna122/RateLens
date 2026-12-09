fit_checked_glm <- function(formula, data, family, weights = NULL, offset = NULL) {
  message("  Fitting ", family$family, " / ", all.vars(formula)[1L])
  warnings <- character()
  fit <- tryCatch(withCallingHandlers(do.call(stats::glm, list(formula = formula, data = data, family = family,
    weights = weights, offset = offset, control = stats::glm.control(maxit = 200),
    model = FALSE, x = FALSE, y = FALSE)), warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w)); invokeRestart("muffleWarning")
    }), error = identity)
  if (inherits(fit, "error") || !isTRUE(fit$converged)) {
    message("  Standard IRLS did not converge; retrying the same model with monotone step-halving.")
    fit <- do.call(stats::glm, list(formula = formula, data = data, family = family,
      weights = weights, offset = offset, method = glm2::glm.fit2,
      mustart = if (inherits(fit, "error")) rep(weighted.mean(data[[all.vars(formula)[1L]]],
        weights %||% rep(1, nrow(data))), nrow(data)) else NULL,
      control = stats::glm.control(maxit = 200), model = FALSE, x = FALSE, y = FALSE))
    warnings <- c(warnings, "Standard IRLS did not converge; glm2 monotone step-halving used.")
  }
  assert(isTRUE(fit$converged), paste(family$family, "GLM did not converge; release blocked."))
  assert(all(is.finite(stats::coef(fit))), "Aliased or nonfinite GLM coefficients; release blocked.")
  fit$ratelens_warnings <- unique(warnings)
  environment(fit$formula) <- asNamespace("stats")
  attr(fit$terms, ".Environment") <- asNamespace("stats")
  fit$call <- NULL
  fit
}

fit_models <- function(training, ledger, config, bonus = TRUE) {
  assert(nrow(training) > 0 && sum(training$N_positive) > 20, "Insufficient training claims.")
  assert(all(training$split == "training"), "Only training policies may fit models.")
  pp <- fit_preprocessor(training, config, bonus)
  x <- transform_features(pp, training)$data
  design <- model.matrix(~ ., x)
  diagnostics <- list(design_columns = ncol(design), design_rank = qr(design)$rank,
    condition_number = kappa(crossprod(design), exact = FALSE),
    geographic_density_r2 = summary(lm(Density ~ Area + Region, data = transform(
      as.data.frame(training), Density = log1p(Density))))$r.squared,
    repeated_training_profiles = sum(duplicated(training[, pp$input_names, with = FALSE])))
  assert(diagnostics$design_rank == diagnostics$design_columns, "Training design is rank deficient.")
  features <- names(x)
  x$count <- training$N_positive
  x$annual <- training$y
  x$log_exposure <- log(training$Exposure)
  x$exposure_weight <- training$Exposure
  frequency <- fit_checked_glm(reformulate(c(features, "offset(log_exposure)"), "count"), x, poisson())
  positive <- ledger[eligible & amount_status == "positive" & IDpol %in% training$IDpol]
  index <- match(positive$IDpol, training$IDpol)
  assert(!anyNA(index), "Training claim linkage failed.")
  severity_data <- x[index, features, drop = FALSE]
  severity_data$amount <- positive$ClaimAmount
  severity <- fit_checked_glm(reformulate(features, "amount"), severity_data, Gamma(link = "log"))
  direct <- fit_checked_glm(reformulate(features, "annual"), x,
    statmod::tweedie(var.power = config$models$tweedie_power, link.power = 0), weights = x$exposure_weight)
  period_counts <- predict(frequency, x, type = "response")
  diagnostics$poisson_dispersion <- sum((training$N_positive - period_counts)^2 / period_counts) /
    frequency$df.residual
  residual_frame <- data.table::data.table(predicted = period_counts, count = training$N_positive,
    residual = (training$N_positive - period_counts) / sqrt(period_counts),
    band = cut(rank(period_counts, ties.method = "first"), breaks = 10, labels = FALSE))
  diagnostics$residual_bands <- residual_frame[, .(policies = .N, mean_predicted = mean(predicted),
    mean_observed = mean(count), mean_pearson = mean(residual), pearson_variance = var(residual)), by = band]
  m0 <- list(frequency = sum(training$N_positive) / sum(training$Exposure),
             severity = sum(training$S) / sum(training$N_positive), loss = sum(training$S) / sum(training$Exposure))
  list(schema_version = config$schema_version, preprocessing = pp, M0 = m0,
    M1 = list(frequency = frequency, severity = severity), M2 = direct,
    diagnostics = diagnostics, training_ids_hash = hash_object(sort(training$IDpol)),
    severity_training_claims = nrow(positive), severity_training_ids_hash = hash_object(sort(positive$IDpol)),
    severity_unit_weights = TRUE, calibration_factor = 1,
    formulas = list(frequency = deparse(formula(frequency)), severity = deparse(formula(severity)),
                    direct = deparse(formula(direct))),
    target = "Linked positive recorded amount / exposure; historical EUR/policy-year",
    version = paste0("rl1-", substr(hash_object(list(pp$fingerprint, coef(frequency), coef(severity), coef(direct))), 1, 12)))
}

predict_model <- function(models, data, model = "M1") {
  assert(model %in% c("M0", "M1", "M2"), "Unknown model.")
  assert(identical(models$schema_version, "ratelens-1"), "Incompatible model schema; regenerate artifacts.")
  assert(all(c("IDpol", "Exposure") %in% names(data)), "Policy ID and exposure are required.")
  assert(nrow(data) > 0 && all(is.finite(data$Exposure) & data$Exposure > 0), "Exposure must be finite and positive.")
  prepared <- transform_features(models$preprocessing, data)
  x <- prepared$data
  x$log_exposure <- 0
  n <- nrow(data)
  if (model == "M0") {
    frequency <- rep(models$M0$frequency, n); severity <- rep(models$M0$severity, n)
    loss <- rep(models$M0$loss, n)
  } else if (model == "M1") {
    frequency <- as.numeric(predict(models$M1$frequency, x, type = "response"))
    severity <- as.numeric(predict(models$M1$severity, x, type = "response"))
    loss <- frequency * severity
  } else {
    frequency <- severity <- rep(NA_real_, n)
    loss <- as.numeric(predict(models$M2, x, type = "response"))
  }
  assert(all(is.finite(loss) & loss > 0), "Model produced invalid annual loss predictions.")
  data.table::data.table(IDpol = as.character(data$IDpol), Exposure = data$Exposure,
    annual_frequency = frequency, mean_severity = severity, annual_loss = loss,
    expected_count = frequency * data$Exposure, period_loss = loss * data$Exposure,
    model = model, model_version = models$version, input_flags = prepared$flags)
}

save_model_bundle <- function(models, path) {
  saveRDS(list(schema_version = "ratelens-1", feature_hash = models$preprocessing$fingerprint,
               models = models), path, version = 3)
}

load_model_bundle <- function(path) {
  assert(file.exists(path), "Model artifacts are missing. Run scripts/run_pipeline.R --mode demo first.")
  bundle <- readRDS(path)
  assert(identical(bundle$schema_version, "ratelens-1"), "Incompatible artifact schema.")
  pp <- bundle$models$preprocessing
  fingerprint <- pp$fingerprint; pp$fingerprint <- NULL
  assert(identical(fingerprint, hash_object(pp)) && identical(bundle$feature_hash, fingerprint),
         "Saved feature schema changed or is corrupt.")
  bundle$models
}
