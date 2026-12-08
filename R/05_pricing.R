technical_premium <- function(loss, fixed = 25, variable = .2, margin = .05) {
  assert(length(loss) > 0 && all(is.finite(loss) & loss >= 0), "Expected loss must be finite and nonnegative.")
  assert(length(fixed) == 1L && is.finite(fixed) && fixed >= 0, "Fixed expense must be nonnegative.")
  assert(length(variable) == 1L && length(margin) == 1L &&
    all(is.finite(c(variable, margin))) && variable >= 0 && margin >= 0 && variable + margin < 1,
    "Variable expense and margin must be nonnegative and sum to less than 100%.")
  (loss + fixed) / (1 - variable - margin)
}

stress_loss <- function(loss, frequency = 0, severity = 0, segment = rep(FALSE, length(loss)),
                        segment_frequency = 0, segment_severity = 0) {
  shocks <- c(frequency, severity, segment_frequency, segment_severity)
  assert(length(shocks) == 4L && all(is.finite(shocks) & shocks > -1), "Each shock must be finite and greater than -100%.")
  assert(length(segment) == length(loss) && !anyNA(segment), "Invalid segment selection.")
  assert(all(is.finite(loss) & loss >= 0), "Invalid loss input.")
  loss * (1 + frequency) * (1 + severity) *
    ifelse(segment, (1 + segment_frequency) * (1 + segment_severity), 1)
}

portfolio_ratios <- function(revenue, loss, exposure, fixed = 25, variable = .2) {
  assert(all(is.finite(c(revenue, loss, exposure, fixed, variable))) &&
    all(c(revenue, loss, exposure, fixed, variable) >= 0), "Invalid portfolio totals.")
  if (revenue == 0) return(list(loss_ratio = NA_real_, expense_ratio = NA_real_,
    combined_ratio = NA_real_, margin = NA_real_, available = FALSE))
  expense <- fixed * exposure + variable * revenue
  list(loss_ratio = loss / revenue, expense_ratio = expense / revenue,
    combined_ratio = (loss + expense) / revenue, margin = (revenue - loss - expense) / revenue, available = TRUE)
}

migrate_tariff <- function(reference, candidate, exposure, decrease = .1, increase = .15,
                           target = sum(exposure * candidate), tolerance = 1e-8) {
  assert(length(reference) > 0 && length(reference) == length(candidate) && length(candidate) == length(exposure),
         "Tariff vectors must have equal nonzero lengths.")
  assert(all(is.finite(reference) & reference > 0 & is.finite(candidate) & candidate > 0 &
    is.finite(exposure) & exposure > 0), "Reference, candidate premiums, and exposures must be finite and positive.")
  assert(length(decrease) == 1L && length(increase) == 1L && all(is.finite(c(decrease, increase))) &&
    decrease >= 0 && decrease < 1 && increase >= 0, "Decrease must be in [0, 1); increase must be nonnegative.")
  assert(length(target) == 1L && is.finite(target) && target >= 0 && is.finite(tolerance) && tolerance > 0,
         "Invalid target or tolerance.")
  lower <- (1 - decrease) * reference; upper <- (1 + increase) * reference
  minimum <- sum(exposure * lower); maximum <- sum(exposure * upper)
  epsilon <- tolerance * max(1, target)
  iterations <- 0L
  if (target < minimum) {
    migrated <- lower; status <- "Below feasible range"; k <- 0
  } else if (target > maximum) {
    migrated <- upper; status <- "Above feasible range"; k <- max(upper / candidate)
  } else if (target == minimum) {
    migrated <- lower; status <- "Feasible"; k <- 0
  } else if (target == maximum) {
    migrated <- upper; status <- "Feasible"; k <- max(upper / candidate)
  } else {
    lo <- 0; hi <- max(upper / candidate); status <- "Feasible"
    for (iteration in seq_len(200L)) {
      iterations <- iteration; k <- (lo + hi) / 2
      migrated <- pmin(upper, pmax(lower, k * candidate))
      revenue <- sum(exposure * migrated)
      if (abs(revenue - target) <= epsilon) break
      if (revenue < target) lo <- k else hi <- k
    }
    assert(abs(sum(exposure * migrated) - target) <= epsilon, "Bisection failed revenue tolerance.")
  }
  revenue <- sum(exposure * migrated)
  at_lower <- abs(migrated - lower) <= 1e-8 * pmax(1, lower)
  at_upper <- abs(migrated - upper) <= 1e-8 * pmax(1, upper)
  list(status = status, feasible = status == "Feasible", target = target, minimum = minimum,
    maximum = maximum, revenue = revenue, shortfall = max(0, target - revenue),
    excess = max(0, revenue - target), error = revenue - target, tolerance_eur = epsilon,
    k = k, iterations = iterations, lower_policy_share = mean(at_lower), upper_policy_share = mean(at_upper),
    lower_exposure_share = weighted.mean(at_lower, exposure), upper_exposure_share = weighted.mean(at_upper, exposure),
    annual_total = sum(migrated), indicated_annual_total = sum(candidate),
    tariff = data.table::data.table(Exposure = exposure, reference = reference, indicated = candidate,
      lower = lower, upper = upper, migrated = migrated, period_reference = exposure * reference,
      period_indicated = exposure * candidate, period_migrated = exposure * migrated,
      change = migrated / reference - 1, adequacy_gap = exposure * (migrated - candidate),
      at_lower = at_lower, at_upper = at_upper))
}

calculate_scenario <- function(run, model, frequency = 0, severity = 0, fixed = 25,
                               variable = .2, margin = .05, segment_field = "None", segment_value = "",
                               segment_frequency = 0, segment_severity = 0,
                               decrease = .1, increase = .15, reference = run$reference$premium,
                               reference_version = run$reference$version) {
  p <- run$portfolio
  pred <- run$portfolio_predictions[[model]]
  segment <- if (segment_field == "None") rep(FALSE, nrow(p)) else as.character(p[[segment_field]]) == segment_value
  segment[is.na(segment)] <- FALSE
  stressed <- stress_loss(pred$annual_loss, frequency, severity, segment, segment_frequency, segment_severity)
  base <- technical_premium(pred$annual_loss, fixed, variable, margin)
  indicated <- technical_premium(stressed, fixed, variable, margin)
  migration <- migrate_tariff(reference, indicated, p$Exposure, decrease, increase)
  table <- cbind(p[, .(IDpol, Region)], migration$tariff)
  table[, `:=`(base_loss = pred$annual_loss, stressed_loss = stressed, base_premium = base)]
  params <- list(model = model, frequency = frequency, severity = severity, fixed = fixed,
    variable = variable, margin = margin, segment_field = segment_field, segment_value = segment_value,
    segment_frequency = segment_frequency, segment_severity = segment_severity,
    decrease = decrease, increase = increase, reference_version = reference_version)
  context <- c(export_context(run, "Applied scenario"), params)
  table <- annotate_export(table, context)
  segments <- table[, .(policies = .N, exposure = sum(Exposure),
    indicated_eur = sum(period_indicated), collected_eur = sum(period_migrated),
    cross_subsidy_eur = sum(adequacy_gap)), by = Region]
  list(params = params, table = table, segments = segments, migration = migration,
    base_loss = sum(p$Exposure * pred$annual_loss), stressed_loss = sum(p$Exposure * stressed),
    base_premium = sum(p$Exposure * base), indicated_revenue = sum(p$Exposure * indicated),
    reference_revenue = sum(p$Exposure * reference),
    ratios = portfolio_ratios(migration$revenue, sum(p$Exposure * stressed), sum(p$Exposure), fixed, variable),
    reference_ratios = portfolio_ratios(sum(p$Exposure * reference), sum(p$Exposure * stressed), sum(p$Exposure), fixed, variable))
}
