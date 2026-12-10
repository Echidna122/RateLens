report_css <- function() paste(readLines("reports/report.css", warn = FALSE), collapse = "\n")

html_table <- function(x, digits = 3) {
  x <- as.data.frame(x)
  for (name in names(x)) if (is.numeric(x[[name]])) x[[name]] <- format(round(x[[name]], digits), big.mark = ",", trim = TRUE)
  htmltools::HTML(knitr::kable(x, format = "html", row.names = FALSE, escape = TRUE))
}

write_html_document <- function(title, body, path) {
  doc <- paste0('<!doctype html><html lang="en"><head><meta charset="utf-8">',
    '<meta name="viewport" content="width=device-width, initial-scale=1"><title>',
    htmltools::htmlEscape(title), '</title><style>', report_css(), '</style></head><body><main>',
    as.character(htmltools::tagList(body)), '</main></body></html>')
  writeLines(doc, path, useBytes = TRUE)
}

write_audit_report <- function(audit, split, mode, path) {
  t <- htmltools::tags
  write_html_document("RateLens | Data audit", list(t$p(class = "eyebrow", "RATELENS / DATA INTEGRITY"),
    t$h1("The cohort, accounted for."), t$p(class = "badge", mode_label(mode)),
    t$p("Recorded positive amounts are reconciled before any model is fitted. Audit flags may overlap and must not be added together. EUR is the exercise's reporting convention; the retrieved OpenML metadata does not explicitly verify currency."),
    t$h2("Policy and claim checks"), html_table(audit$audit),
    t$p("Known positive euros are not an estimate of missing amounts. Duplicate-policy exposure is counted in raw row audit only; modeling uses one eligible row per ID. No positive loss is capped."),
    t$h2("Mutually exclusive positive-money bridge"), html_table(audit$money),
    t$h2("Locked policy partitions"), html_table(split),
    t$h2("Reported versus linked positive counts"), html_table(audit$mismatch_segments),
    t$p("Missing links establish zero recorded positive amount, not no actual claim or settled liabilities. Invalid claim amounts exclude associated policies.")), path)
}

theme_ratelens <- function(dark = FALSE) {
  if (dark) return(ggplot2::theme_minimal(base_size = 11, base_family = "sans") +
    ggplot2::theme(text = ggplot2::element_text(colour = "#9ba4aa"),
      axis.text = ggplot2::element_text(colour = "#9ba4aa"),
      panel.grid.minor = ggplot2::element_blank(), panel.grid.major.x = ggplot2::element_blank(),
      panel.grid.major.y = ggplot2::element_line(colour = "#2b3034", linewidth = .3),
      plot.background = ggplot2::element_rect(fill = "#101214", colour = NA),
      legend.position = "bottom", legend.title = ggplot2::element_blank(),
      plot.margin = ggplot2::margin(12, 16, 10, 8)))
  ggplot2::theme_minimal(base_size = 12, base_family = "sans") +
    ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", colour = "#132f3c", size = 15),
      plot.subtitle = ggplot2::element_text(colour = "#61717a", margin = ggplot2::margin(b = 15)),
      panel.grid.minor = ggplot2::element_blank(), panel.grid.major.x = ggplot2::element_blank(),
      axis.title = ggplot2::element_text(colour = "#61717a"),
      plot.background = ggplot2::element_rect(fill = "white", colour = NA),
      legend.position = "bottom", legend.title = ggplot2::element_blank(),
      plot.margin = ggplot2::margin(12, 16, 10, 8))
}

plot_calibration <- function(run, model = run$selection$model, dark = FALSE) {
  target_model <- model
  x <- data.table::copy(run$calibration[model == target_model])
  x$band <- as.integer(x$segment)
  long <- data.table::melt(x, id.vars = "band", measure.vars = c("observed_annual", "predicted_annual"),
    variable.name = "series", value.name = "annual")
  long$series <- factor(long$series, c("observed_annual", "predicted_annual"), c("Recorded", "Predicted"))
  ggplot2::ggplot(long, ggplot2::aes(band, annual, colour = series, group = series)) +
    ggplot2::geom_line(linewidth = .9) + ggplot2::geom_point(size = 2.5) +
    ggplot2::scale_colour_manual(values = if (dark) c("#8ba6b5", "#c8f76b") else c("#142f3e", "#008579")) +
    ggplot2::scale_y_continuous(labels = function(x) paste0("EUR ", num(x))) +
    ggplot2::scale_x_continuous(breaks = sort(unique(x$band))) +
    ggplot2::labs(x = if (dark) "Predicted risk band" else "Predicted risk band (training boundaries)", y = NULL) + theme_ratelens(dark)
}

plot_comparison <- function(run, dark = FALSE) {
  x <- data.table::copy(run$metrics)
  x$selected <- x$model == run$selection$model
  ggplot2::ggplot(x, ggplot2::aes(model, deviance, fill = selected)) +
    ggplot2::geom_col(width = .52) + ggplot2::geom_text(ggplot2::aes(label = num(deviance, 1)), vjust = -.6, size = 4) +
    ggplot2::scale_fill_manual(values = c("#cbd8dc", "#008579"), guide = "none") +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, .18))) +
    ggplot2::labs(x = NULL, y = "Weighted Tweedie deviance (lower is better)") + theme_ratelens(dark)
}

plot_segments <- function(run, dimension = "driver_age", dark = FALSE) {
  target_dimension <- dimension
  x <- run$segments[dimension == target_dimension]
  ggplot2::ggplot(x, ggplot2::aes(segment, oe, ymin = oe_low, ymax = oe_high, colour = support)) +
    ggplot2::geom_hline(yintercept = 1, linetype = "dashed", colour = "#9babb3") +
    ggplot2::geom_errorbar(width = .12, linewidth = .6) + ggplot2::geom_point(size = 3) +
    ggplot2::scale_colour_manual(values = if (dark) c("Low support" = "#ffb080", "Supported" = "#c8f76b") else c("Low support" = "#ab771a", "Supported" = "#008579")) +
    ggplot2::labs(x = NULL, y = "Recorded / predicted loss (95% interval)") + theme_ratelens(dark) +
    ggplot2::theme(axis.text.x = ggplot2::element_text(angle = if (dimension == "region") 45 else 0, hjust = .5))
}

plot_migration <- function(scenario, dark = FALSE) {
  x <- scenario$table
  ggplot2::ggplot(x, ggplot2::aes(100 * change, weight = Exposure)) +
    ggplot2::geom_histogram(bins = 30, fill = if (dark) "#c8f76b" else "#008579", colour = if (dark) "#101214" else "white") +
    ggplot2::geom_vline(xintercept = c(-100 * scenario$params$decrease, 100 * scenario$params$increase),
      linetype = "dashed", colour = "#aa6c24") +
    ggplot2::labs(x = "Annual premium change (%)", y = "Policy-years") + theme_ratelens(dark)
}

plot_bridge <- function(scenario, dark = FALSE) {
  x <- data.frame(stage = factor(c("Base loss", "Stressed loss", "Indicated premium", "Collectable premium"),
    levels = c("Base loss", "Stressed loss", "Indicated premium", "Collectable premium")),
    euros = c(scenario$base_loss, scenario$stressed_loss, scenario$indicated_revenue, scenario$migration$revenue))
  ggplot2::ggplot(x, ggplot2::aes(stage, euros / 1e6)) +
    ggplot2::geom_col(fill = if (dark) c("#45533b", "#8ba6b5", "#c8f76b", "#e2edda") else c("#b9cbcf", "#5a848a", "#008579", "#142f3e"), width = .55) +
    ggplot2::geom_text(ggplot2::aes(label = paste0("EUR ", num(euros / 1e6, 2), "m")), vjust = -.5, size = 3.7, colour = if (dark) "#edf0ed" else "black") +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, .17))) +
    ggplot2::labs(x = NULL, y = "Period total (EUR millions)") + theme_ratelens(dark) +
    ggplot2::theme(axis.text.x = ggplot2::element_text(size = 10))
}

write_decision_memo <- function(run, path) {
  t <- htmltools::tags; m <- run$metrics[model == run$selection$model]
  s <- run$scenario_summary[3L]
  page1 <- t$section(class = "memo-page", t$p(class = "eyebrow", "RATELENS / DECISION NOTE / 01"),
    t$h1("A price is only useful if its assumptions are visible."),
    t$p(class = "badge", mode_label(run$mode)),
    t$h2(paste("Validation-selected model:", run$selection$model)),
    t$p(paste("The fixed validation rule selected", run$selection$model,
      "before the test partition was evaluated. Held-out weighted Tweedie deviance is", num(m$deviance, 3),
      "and recorded-to-predicted loss is", num(m$oe, 3),
      "with a conditional 95% interval of", num(m$oe_low, 3), "to", num(m$oe_high, 3), ".")),
    html_table(run$metrics[, .(model, deviance, oe, oe_low, oe_high, difference_low, difference_high)]),
    t$p("Score differences are paired differences from M0. An interval crossing zero is inconclusive evidence of better held-out deviance. Selection is a development decision, not a claim that the test winner was chosen."),
    t$h2("What the model estimates"),
    t$p("Historical recorded positive linked amounts per policy-year in EUR. It does not estimate ultimate liabilities, current market prices, or observed profitability."),
    t$p(paste("Test portfolio:", num(nrow(run$portfolio)), "policies;", num(sum(run$portfolio$Exposure), 1),
      "policy-years;", num(sum(run$portfolio$N_positive)), "positive recorded claims.")),
    t$p(class = "footnote", paste("Run", run$version, "| cohort", substr(run$cohort_hash, 1, 16),
      "| evidence: research_report.html and results.json | page 1 of 2")))
  page2 <- t$section(class = "memo-page", t$p(class = "eyebrow", "RATELENS / DECISION NOTE / 02"),
    t$h1("Can the indicated revenue be collected?"),
    t$h2("Illustrative combined shock"),
    t$p("Assume frequency +5%, severity +10%, EUR 25 annual fixed expense, 20% variable expense, and a 5% margin share of premium. Loss cost increases by 15.5%. The reference is the original M1 tariff; individual changes are limited to -10% / +15%."),
    t$p(class = "callout", paste("Indicated revenue:", eur(s$indicated_revenue),
      ". Collectable revenue:", eur(s$collected_revenue), ". Shortfall:", eur(s$shortfall),
      ". Excess:", eur(s$excess), ". Feasible:", ifelse(s$feasible, "yes", "no"), ".")),
    t$p(paste("At those constrained rates the expected combined ratio is", pct(s$combined_ratio),
      "and the assumed underwriting margin is", pct(s$expected_margin), ". These are model-based quantities.")),
    t$h2("Decision and remaining validation"),
    t$p("Use the selected model as an educational analytical baseline. A binding insurer tariff needs verified quote-date predictors, dated validation, actual expenses and premium, loss development, underwriting review, and operational controls."),
    t$p("BonusMalus timing is uncertain. Review the exclusion sensitivity. The count-consistent cohort changes the population, so its results do not identify a causal reconciliation effect. Tail losses can dominate aggregate calibration."),
    t$p("The bootstrap captures evaluation-sample variability conditional on fitted models. It omits parameter uncertainty and customer behavior. Rate caps constrain changes; they do not guarantee fairness or retention."),
    t$p(class = "footnote", paste(mode_label(run$mode), "|", run$version, "| page 2 of 2")))
  write_html_document("RateLens | Decision memo", list(page1, page2), path)
}

render_outputs <- function(mode) {
  run <- load_run(mode)
  destination <- file.path("reports", mode)
  write_audit_report(list(audit = run$audit, money = run$money,
    mismatch_segments = run$mismatch_segments), run$split, mode, file.path(destination, "data_audit.html"))
  dir.create(file.path(destination, "figures"), recursive = TRUE, showWarnings = FALSE)
  combined <- calculate_scenario(run, run$selection$model, .05, .1)
  plots <- list(calibration = plot_calibration(run), comparison = plot_comparison(run),
    segments = plot_segments(run), migration = plot_migration(combined), bridge = plot_bridge(combined))
  for (name in names(plots)) ggplot2::ggsave(file.path(destination, "figures", paste0(name, ".png")),
    plots[[name]], width = 9, height = 4.3, dpi = 160, bg = "white")
  write_decision_memo(run, file.path(destination, "decision_memo.html"))
  assert(rmarkdown::pandoc_available(), "Pandoc is required to render the research report. Install Quarto, RStudio, or Pandoc.")
  rmarkdown::render("reports/research_report.Rmd", output_file = "research_report.html",
    output_dir = normalizePath(destination), params = list(mode = mode),
    envir = new.env(parent = globalenv()), quiet = TRUE, knit_root_dir = getwd())
  invisible(run)
}
