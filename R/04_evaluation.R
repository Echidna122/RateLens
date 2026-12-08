tweedie_deviance <- function(y, mu, weight = rep(1, length(y)), power = 1.5) {
  assert(length(y) == length(mu) && length(weight) == length(y), "Metric vector lengths differ.")
  assert(power > 1 && power < 2, "Tweedie power must lie between one and two.")
  assert(all(is.finite(y) & y >= 0 & is.finite(mu) & mu > 0 & is.finite(weight) & weight >= 0) && sum(weight) > 0,
         "Invalid values for Tweedie deviance.")
  unit <- 2 * (y^(2 - power) / ((1 - power) * (2 - power)) -
    y * mu^(1 - power) / (1 - power) + mu^(2 - power) / (2 - power))
  sum(weight * pmax(unit, 0)) / sum(weight)
}

poisson_deviance <- function(y, mu) {
  term <- numeric(length(y)); positive <- y > 0
  term[positive] <- y[positive] * log(y[positive] / mu[positive])
  mean(2 * (term - y + mu))
}

evaluate_models <- function(models, policies, ledger = NULL) {
  data.table::rbindlist(lapply(c("M0", "M1", "M2"), function(id) {
    pred <- predict_model(models, policies, id)
    gamma <- NA_real_
    if (id != "M2" && !is.null(ledger)) {
      claims <- ledger[eligible & amount_status == "positive" & IDpol %in% policies$IDpol]
      mu <- pred$mean_severity[match(claims$IDpol, pred$IDpol)]
      if (length(mu)) gamma <- mean(2 * (claims$ClaimAmount / mu - 1 - log(claims$ClaimAmount / mu)))
    }
    data.table::data.table(model = id, policies = nrow(policies), exposure = sum(policies$Exposure),
      positive_claims = sum(policies$N_positive), observed_eur = sum(policies$S), predicted_eur = sum(pred$period_loss),
      observed_annual = sum(policies$S) / sum(policies$Exposure),
      predicted_annual = sum(pred$period_loss) / sum(policies$Exposure),
      oe = sum(policies$S) / sum(pred$period_loss),
      deviance = tweedie_deviance(policies$y, pred$annual_loss, policies$Exposure),
      weighted_mae = weighted.mean(abs(policies$y - pred$annual_loss), policies$Exposure),
      count_deviance = if (id == "M2") NA_real_ else poisson_deviance(policies$N_positive, pred$expected_count),
      gamma_deviance = gamma)
  }))
}

select_champion <- function(validation, config) {
  best <- min(validation$deviance)
  candidates <- validation[deviance <= best * (1 + config$models$selection_relative_tolerance)]
  calibrated <- candidates[abs(oe - 1) <= config$models$selection_calibration_tolerance]
  if (nrow(calibrated)) candidates <- calibrated
  selected <- candidates$model[order(match(candidates$model, c("M0", "M1", "M2")))][1L]
  list(model = selected, rule = "Within 1% of minimum validation deviance; prefer O/E within 20% when available; then M0, M1, M2.",
       calibration = "None; multiplier fixed at 1", selection_partition = "validation",
       validation = validation)
}

fit_bands <- function(prediction) {
  inner <- unique(as.numeric(quantile(prediction, seq(.1, .9, .1), names = FALSE)))
  if (length(unique(prediction)) == 1L) inner <- numeric()
  c(-Inf, inner, Inf)
}

calibration_table <- function(policies, prediction, group, config) {
  x <- data.table::data.table(segment = as.character(group), exposure = policies$Exposure,
    claims = policies$N_positive, loss = policies$S, expected = prediction$period_loss)
  x[, .(policies = .N, exposure = sum(exposure), positive_claims = sum(claims),
         observed_eur = sum(loss), predicted_eur = sum(expected)), by = segment][,
    `:=`(observed_annual = observed_eur / exposure, predicted_annual = predicted_eur / exposure,
         oe = observed_eur / predicted_eur,
         support = ifelse(positive_claims < config$reporting$min_claims | exposure < config$reporting$min_exposure,
                          "Low support", "Supported"))][]
}

segment_groups <- function(policies) {
  list(driver_age = cut(policies$DrivAge, c(-Inf, 24, 39, 59, Inf), labels = c("18-24", "25-39", "40-59", "60+")),
    vehicle_age = cut(policies$VehAge, c(-Inf, 4, 9, 19, Inf), labels = c("0-4", "5-9", "10-19", "20+")),
    region = policies$Region,
    bonus_malus = cut(policies$BonusMalus, c(-Inf, 50, 75, 100, Inf), labels = c("50 or less", "51-75", "76-100", "Above 100")))
}

bootstrap_evaluation <- function(models, test, replicates = 500L, seed = 2027L) {
  predictions <- lapply(c("M0", "M1", "M2"), function(id) predict_model(models, test, id))
  names(predictions) <- c("M0", "M1", "M2")
  set.seed(seed + 101L)
  draws <- data.table::rbindlist(lapply(seq_len(replicates), function(b) {
    index <- sample.int(nrow(test), replace = TRUE)
    scores <- vapply(predictions, function(p) tweedie_deviance(test$y[index], p$annual_loss[index], test$Exposure[index]), 0)
    data.table::data.table(replicate = b, model = names(predictions), deviance = scores,
      difference_vs_M0 = scores - scores[1L],
      oe = vapply(predictions, function(p) sum(test$S[index]) / sum(p$period_loss[index]), 0))
  }))
  draws[, .(oe_low = quantile(oe, .025), oe_high = quantile(oe, .975),
    difference_low = quantile(difference_vs_M0, .025), difference_high = quantile(difference_vs_M0, .975),
    replicates = replicates), by = model]
}

segment_bootstrap <- function(policies, pred, groups, replicates, seed) {
  set.seed(seed + 231L)
  data.table::rbindlist(lapply(unique(as.character(groups)), function(g) {
    index <- which(as.character(groups) == g)
    if (!length(index)) return(NULL)
    draws <- replicate(replicates, {
      s <- sample(index, length(index), replace = TRUE)
      sum(policies$S[s]) / sum(pred$period_loss[s])
    })
    data.table::data.table(segment = g, oe_low = quantile(draws, .025), oe_high = quantile(draws, .975))
  }))
}

tail_diagnostics <- function(policies, ledger, prediction) {
  losses <- sort(ledger[eligible & amount_status == "positive" & IDpol %in% policies$IDpol, ClaimAmount], decreasing = TRUE)
  assert(length(losses) > 0, "No held-out positive claims for tail analysis.")
  data.table::rbindlist(lapply(unique(c(0L, 1L, 10L, ceiling(length(losses) * .01))), function(k) {
    k <- min(k, length(losses)); removed <- if (k) sum(losses[seq_len(k)]) else 0
    data.table::data.table(largest_claims_removed = k, removed_eur = removed,
      share_of_recorded_loss = removed / sum(policies$S),
      oe_with_losses_removed = (sum(policies$S) - removed) / sum(prediction$period_loss),
      note = if (k == 0) "Primary uncapped evaluation" else "Diagnostic only; same denominator, incomplete loss target")
  }))
}
