app_metric <- function(label, output, note = NULL, accent = FALSE) {
  shiny::div(class = paste("metric", if (accent) "metric-accent"),
    shiny::div(class = "metric-label", label), shiny::div(class = "metric-value", shiny::textOutput(output, inline = TRUE)),
    shiny::div(class = "metric-note", note))
}

app_panel <- function(title, subtitle = NULL, ..., class = "") {
  shiny::div(class = paste("panel", class), shiny::div(class = "panel-heading", shiny::h3(title),
    if (!is.null(subtitle)) shiny::p(subtitle)), ...)
}

page_heading <- function(title, subtitle) shiny::div(class = "page-heading",
  shiny::h1(title), shiny::p(class = "page-subtitle", subtitle))

make_app_ui <- function(run, models) {
  nav <- function(id, label) shiny::actionLink(paste0("go_", id),
    shiny::span(label), class = "nav-item")
  groups <- names(models$preprocessing$categories)
  profile <- run$portfolio[1L]
  theme <- bslib::bs_theme(version = 5, bg = "#0c100b", fg = "#e8ece5", primary = "#c3ff59",
    base_font = "Segoe UI, Arial, sans-serif", border_radius = "0px")
  shiny::fluidPage(theme = theme,
    shiny::tags$head(shiny::tags$title("RateLens | Pricing & stress lab"),
      shiny::tags$link(rel = "stylesheet", type = "text/css", href = "styles.css?v=3"),
      shiny::tags$script(src = "app.js")),
    shiny::div(class = "app-shell",
      shiny::tags$aside(class = "sidebar", `aria-label` = "Main navigation",
        shiny::div(class = "brand", shiny::strong("RateLens"),
          shiny::span(class = "brand-caption", "Motor pricing")),
        shiny::tags$nav(nav("overview", "Portfolio"), nav("evidence", "Models"),
          nav("policy", "Pricing"), nav("stress", "Stress test"),
          nav("migration", "Migration"), nav("method", "Methodology")),
        shiny::div(class = "sidebar-bottom", "Research edition", shiny::p("French motor liability"))),
      shiny::div(class = "main-shell",
        shiny::tags$header(class = "topbar", shiny::div(class = "breadcrumb", "Motor insurance", shiny::span("/"), "French MTPL"),
          shiny::div(class = "topbar-right", shiny::span(class = if (run$mode == "demo") "mode-badge demo" else "mode-badge", mode_label(run$mode)),
            shiny::downloadButton("report_download", "Research report", class = "report-download"))),
        shiny::tags$main(class = "main-content", id = "main-content",
          shiny::uiOutput("scenario_error"),
          shiny::tabsetPanel(id = "screen", type = "hidden",
            shiny::tabPanel("Overview", value = "overview",
              page_heading("Portfolio overview",
                "Recorded claims and model estimates for the test portfolio."),
              shiny::div(class = "metrics-grid",
                app_metric("Policies", "n_policies", "Locked test portfolio"),
                app_metric("Exposure", "exposure", "Policy-years of observed exposure"),
                app_metric("Recorded losses", "losses", "Positive linked amounts · historical EUR"),
                app_metric("Observed / expected", "oe", "Selected model · ratio of portfolio sums", TRUE)),
              shiny::div(class = "overview-grid",
                app_panel("Calibration", "Annual recorded and predicted cost by risk band",
                  shiny::plotOutput("overview_calibration", height = "285px"),
                  shiny::p(class = "chart-footnote", "Recorded losses are noisy. Read calibration alongside exposure, claims, and uncertainty.")),
                shiny::div(class = "decision-panel", shiny::span(class = "pill", "Selected model"),
                  shiny::h2(shiny::textOutput("champion_name")), shiny::p(shiny::textOutput("champion_description")),
                  shiny::div(class = "decision-stat", shiny::span("Expected period losses"), shiny::strong(shiny::textOutput("expected_losses"))),
                  shiny::div(class = "decision-stat", shiny::span("95% O/E interval"), shiny::strong(shiny::textOutput("oe_interval"))),
                  shiny::actionLink("view_evidence", "View model comparison", class = "light-link"),
                  shiny::p(class = "decision-note", "Selected before test evaluation. No test-driven refit."))),
              shiny::tags$details(class = "cohort-details", shiny::tags$summary("Cohort reconciliation"),
                shiny::uiOutput("cohort_bridge")),
              shiny::p(class = "chart-footnote", "Recorded amounts are historical. Premiums use illustrative expense and margin assumptions.")),
            shiny::tabPanel("Evidence", value = "evidence",
              page_heading("Model evidence",
                "Compare estimates on the same holdout, with uncertainty and segment support."),
              app_panel("Holdout comparison", "Common Tweedie power 1.5 · lower deviance is better · intervals conditional on fitted models",
                shiny::div(class = "table-wrap", shiny::tableOutput("model_table"))),
              shiny::div(class = "two-columns",
                app_panel("Calibration by predicted risk", NULL,
                  shiny::selectInput("evidence_model", "Model", c("M0 · Constant" = "M0", "M1 · Frequency–severity" = "M1", "M2 · Direct Tweedie" = "M2"), run$selection$model),
                  shiny::plotOutput("evidence_calibration", height = "280px")),
                app_panel("Segment calibration", NULL,
                  shiny::selectInput("segment_dimension", "Segment", c("Driver age" = "driver_age", "Vehicle age" = "vehicle_age", "Region" = "region", "BonusMalus" = "bonus_malus")),
                  shiny::plotOutput("segment_plot", height = "280px"))),
              app_panel("Segment evidence", "Low support: fewer than 50 positive claims or 500 policy-years", shiny::div(class = "table-wrap", shiny::tableOutput("segment_table"))),
              shiny::tags$details(shiny::tags$summary("Sensitivity evidence and model limitations"),
                shiny::p("The count-consistent subset changes the population. Removing BonusMalus tests uncertain quote-date availability. Tail losses are uncapped in every primary score."),
                shiny::div(class = "table-wrap", shiny::tableOutput("sensitivity_table")),
                shiny::div(class = "table-wrap", shiny::tableOutput("tail_table")))),
            shiny::tabPanel("Policy", value = "policy",
              page_heading("Policy pricing", "Estimate a technical premium and inspect its components."),
              shiny::div(class = "controls-layout",
                app_panel("Profile inputs", "Start from an observed valid combination; edits are flagged against training support.",
                  shiny::selectInput("policy_model", "Pricing model", c("M0 · Constant" = "M0", "M1 · Frequency–severity" = "M1", "M2 · Direct Tweedie" = "M2"), run$selection$model),
                  shiny::div(class = "input-pair", shiny::numericInput("driver_age", "Driver age", profile$DrivAge, min = 18, max = 100),
                    shiny::numericInput("vehicle_age", "Vehicle age", profile$VehAge, min = 0, max = 100)),
                  shiny::div(class = "input-pair", shiny::numericInput("vehicle_power", "Vehicle power", profile$VehPower, min = 1, max = 30),
                    shiny::numericInput("bonus", "BonusMalus", profile$BonusMalus, min = 0, max = 350)),
                  shiny::tags$details(shiny::tags$summary("Vehicle & location details"),
                  shiny::numericInput("density", "Density (inhabitants / km²)", profile$Density, min = 0),
                  lapply(groups, function(g) shiny::selectInput(paste0("profile_", g), g,
                    sort(unique(as.character(run$portfolio[[g]]))), as.character(profile[[g]])))),
                  shiny::numericInput("policy_exposure", "Exposure (years; both profiles)", 1, min = .001, max = 5, step = .1),
                  shiny::actionButton("reset_profile", "Reset profile", class = "btn-outline-secondary")),
                shiny::div(app_panel("Premium calculation", "Assumed expenses: EUR 25 fixed · 20% variable · 5% margin", shiny::uiOutput("policy_breakdown")),
                  app_panel("Profile comparison", "Both profiles use the same exposure and model.", shiny::tableOutput("policy_comparison"),
                    shiny::p(class = "chart-footnote", "Differences are fitted associations, not causal effects. This is not a binding quote."))))),
            shiny::tabPanel("Stress", value = "stress",
              page_heading("Stress & adequacy", "Apply a scenario to the selected model. The reference tariff stays fixed."),
              shiny::div(class = "controls-layout",
                app_panel("Scenario assumptions", "Results change only when you apply the scenario.",
                  shiny::selectInput("scenario_model", "Candidate model", c("M0", "M1", "M2"), run$selection$model),
                  shiny::selectInput("preset", "Scenario", setNames(seq_along(run$config$scenarios), vapply(run$config$scenarios, `[[`, "", "name"))),
                  shiny::sliderInput("frequency_shock", "Frequency shock (%)", min = -50, max = 100, value = 0, step = 1),
                  shiny::sliderInput("severity_shock", "Severity shock (%)", min = -50, max = 100, value = 0, step = 1),
                  shiny::tags$details(shiny::tags$summary("Expenses & margin"),
                  shiny::div(class = "input-pair", shiny::numericInput("fixed_expense", "Fixed expense (EUR)", 25, min = 0),
                    shiny::numericInput("variable_expense", "Variable expense (%)", 20, min = 0, max = 100)),
                  shiny::numericInput("target_margin", "Target margin (%)", 5, min = 0, max = 100)),
                  shiny::tags$details(shiny::tags$summary("Additional segment shock"),
                    shiny::selectInput("shock_segment", "Segment field", c("None", "Region", "VehGas", "Area")),
                    shiny::uiOutput("shock_segment_value"),
                    shiny::numericInput("segment_frequency", "Additional frequency (%)", 0, min = -99, max = 200),
                    shiny::numericInput("segment_severity", "Additional severity (%)", 0, min = -99, max = 200),
                    shiny::p(class = "chart-footnote", "Segment shocks multiply after global shocks; each applies once.")),
                  shiny::actionButton("apply_scenario", "Apply scenario", class = "btn-primary full-width"),
                  shiny::actionButton("reset_scenario", "Reset to base", class = "btn-link full-width")),
                shiny::div(shiny::uiOutput("applied_label"),
                  shiny::div(class = "metrics-grid compact", app_metric("Loss change", "loss_change", "Applied scenario vs base"),
                    app_metric("Premium change", "premium_change", "Before individual rate caps", TRUE)),
                  app_panel("Loss and premium bridge", "Exposure-weighted period totals", shiny::plotOutput("stress_bridge", height = "295px")),
                  app_panel("Adequacy at reference rates", "Stressed expected claims against frozen reference revenue", shiny::uiOutput("stress_ratios")),
                  shiny::actionLink("view_migration", "Review rate limits →", class = "text-link")))),
            shiny::tabPanel("Migration", value = "migration",
              page_heading("Rate migration", "Compare indicated revenue with what individual rate limits allow."),
              shiny::uiOutput("migration_status"),
              shiny::div(class = "metrics-grid", app_metric("Indicated revenue", "indicated", "Exposure-weighted candidate tariff"),
                app_metric("Collectable revenue", "collected", "Within every policy's bounds"),
                app_metric("Shortfall", "shortfall", "Unmet indicated revenue", TRUE),
                app_metric("At upper bound", "at_upper", "Share of portfolio exposure")),
              shiny::div(class = "controls-layout",
                app_panel("Individual change limits", "Relative to the saved M1 reference tariff.",
                  shiny::numericInput("decrease_cap", "Maximum decrease (%)", 10, min = 0, max = 99),
                  shiny::numericInput("increase_cap", "Maximum increase (%)", 15, min = 0, max = 500),
                  shiny::actionButton("apply_caps", "Apply limits", class = "btn-primary full-width"),
                  shiny::downloadButton("migration_download", "Export policy-level CSV", class = "btn-outline-secondary full-width"),
                  shiny::p(class = "chart-footnote", "The export includes the exact displayed scenario, mode, reference version, and totals."),
                  shiny::tags$details(shiny::tags$summary("Reference tariff"), shiny::textOutput("reference_info"),
                    shiny::p("Reset creates a new unstressed M1 reference using the last applied expense assumptions. It changes the interpretation of the caps."),
                    shiny::actionButton("request_reference_reset", "Reset reference…", class = "btn-outline-secondary"))),
                shiny::div(app_panel("Rate changes", "Exposure-weighted rate-change distribution", shiny::plotOutput("migration_plot", height = "275px")),
                  app_panel("Feasibility and adequacy", NULL, shiny::uiOutput("migration_details")))),
              app_panel("Revenue relative to indicated cost", "Positive values indicate a surplus; negative values a deficit. No retention model is assumed.",
                shiny::div(class = "table-wrap", shiny::tableOutput("migration_segments")))),
            shiny::tabPanel("Methodology", value = "method",
              page_heading("Data & methodology", "Source records, reconciliation, and the saved evaluation design."),
              shiny::div(class = "two-columns",
                app_panel("Source and scope", NULL, shiny::uiOutput("source_info")),
                app_panel("What the target means", NULL,
                  shiny::p("Annual recorded cost = sum of linked positive claim amounts / exposure."),
                  shiny::p("Reported counts remain untouched. Invalid claim totals are quarantined. Valid unusual exposures and extreme positive amounts are retained."),
                  shiny::p("No usable dates, current tariff, expense observations, or loss-development history are available."))),
              app_panel("Reconciliation audit", "Overlapping issue flags; exposure and known positive euros affected", shiny::div(class = "table-wrap", shiny::tableOutput("audit_table"))),
              app_panel("Policy-level holdout", "Stable SHA-256 ID hash · seed 2027 · all claims follow their policy", shiny::tableOutput("split_table")),
              shiny::tags$details(shiny::tags$summary("Model card and run information"), shiny::uiOutput("run_info")),
              shiny::div(class = "notice", "Intended for educational actuarial research. Segment comparisons are descriptive and do not certify legal fairness."))),
          shiny::tags$footer(class = "app-footer", shiny::span("Illustrative research · Not a binding quote"),
            shiny::span(paste("EUR ·", mode_label(run$mode), "· fixed holdout")))))))
}

make_app_server <- function(run, models) {
  report_path <- file.path(root, "reports", run$mode, "research_report.html")
  function(input, output, session) {
    for (id in c("overview", "evidence", "policy", "stress", "migration", "method")) local({
      page <- id
      shiny::observeEvent(input[[paste0("go_", page)]], shiny::updateTabsetPanel(session, "screen", selected = page))
    })
    shiny::observeEvent(input$view_evidence, shiny::updateTabsetPanel(session, "screen", selected = "evidence"))
    shiny::observeEvent(input$view_migration, shiny::updateTabsetPanel(session, "screen", selected = "migration"))
    reference <- shiny::reactiveVal(run$reference)
    applied <- shiny::reactiveVal(calculate_scenario(run, run$selection$model))
    failure <- shiny::reactiveVal(NULL)
    apply_params <- function(params) {
      params$reference_version <- reference()$version
      result <- tryCatch(do.call(calculate_scenario, c(list(run = run, reference = reference()$premium), params)), error = identity)
      if (inherits(result, "error")) { failure(conditionMessage(result)); return(invisible(FALSE)) }
      failure(NULL); applied(result); invisible(TRUE)
    }
    output$scenario_error <- shiny::renderUI({
      if (!is.null(failure())) shiny::div(class = "error-banner", role = "alert", "Scenario not applied: ", failure(), " Previous results remain displayed.")
    })
    output$n_policies <- shiny::renderText(num(nrow(run$portfolio)))
    output$exposure <- shiny::renderText(num(sum(run$portfolio$Exposure), 1))
    output$losses <- shiny::renderText(eur(sum(run$portfolio$S)))
    selected <- run$metrics[model == run$selection$model]
    output$oe <- shiny::renderText(paste0(num(selected$oe, 2), "×"))
    output$expected_losses <- shiny::renderText(eur(selected$predicted_eur))
    output$oe_interval <- shiny::renderText(paste0(num(selected$oe_low, 2), "–", num(selected$oe_high, 2), "×"))
    output$champion_name <- shiny::renderText(switch(run$selection$model, M0 = "The constant benchmark", M1 = "Frequency × severity", M2 = "Direct Tweedie"))
    output$champion_description <- shiny::renderText(paste(run$selection$model, "was selected on validation data. Test results were not used to change that choice."))
    output$overview_calibration <- shiny::renderPlot(plot_calibration(run, dark = TRUE), res = 110, bg = "#0c100b")
    output$cohort_bridge <- shiny::renderUI(shiny::div(class = "cohort-rows",
      shiny::div(shiny::span("Source policy rows"), shiny::strong(num(run$raw_policies))),
      shiny::div(shiny::span("Excluded or duplicate rows"), shiny::strong(num(run$excluded_policy_rows))),
      shiny::div(shiny::span("Eligible unique policies"), shiny::strong(num(run$eligible_policies))),
      shiny::div(shiny::span("Held out for final evaluation"), shiny::strong(num(nrow(run$portfolio))))))
    output$model_table <- shiny::renderTable({
      x <- run$metrics
      data.frame(Model = paste0(x$model, ifelse(x$model == run$selection$model, " · selected", "")),
        `Tweedie deviance` = num(x$deviance, 3), `Observed / expected` = num(x$oe, 3),
        `95% O/E interval` = paste(num(x$oe_low, 3), "to", num(x$oe_high, 3)),
        `Paired difference vs M0` = paste(num(x$difference_low, 3), "to", num(x$difference_high, 3)), check.names = FALSE)
    }, striped = FALSE, bordered = FALSE, spacing = "m")
    output$evidence_calibration <- shiny::renderPlot(plot_calibration(run, input$evidence_model, dark = TRUE), res = 110, bg = "#0c100b")
    output$segment_plot <- shiny::renderPlot(plot_segments(run, input$segment_dimension, dark = TRUE), res = 110, bg = "#0c100b")
    output$segment_table <- shiny::renderTable({
      x <- run$segments[dimension == input$segment_dimension]
      data.frame(Segment = x$segment, Exposure = num(x$exposure, 1), Claims = x$positive_claims,
        `O/E` = num(x$oe, 2), `95% interval` = paste(num(x$oe_low, 2), "to", num(x$oe_high, 2)),
        Support = x$support, check.names = FALSE)
    })
    output$sensitivity_table <- shiny::renderTable(run$sensitivities[, .(variant, model, policies, exposure, deviance, oe)], digits = 3)
    output$tail_table <- shiny::renderTable(run$tail, digits = 3)
    starting_profile <- data.table::copy(run$portfolio[1L])
    policy_result <- shiny::reactive({
      p <- data.table::copy(starting_profile)
      p$DrivAge <- input$driver_age; p$VehAge <- input$vehicle_age; p$VehPower <- input$vehicle_power
      p$BonusMalus <- input$bonus; p$Density <- input$density; p$Exposure <- input$policy_exposure
      for (g in names(models$preprocessing$categories)) p[[g]] <- input[[paste0("profile_", g)]]
      tryCatch({
        assert(all(is.finite(c(p$DrivAge, p$VehAge, p$VehPower, p$BonusMalus, p$Density, p$Exposure))), "All profile inputs must be finite numbers.")
        assert(p$DrivAge >= 18 && p$VehAge >= 0 && p$VehPower > 0 && p$BonusMalus >= 0 && p$Density >= 0, "Enter a valid adult driver and nonnegative vehicle and density values.")
        a <- predict_model(models, p, input$policy_model)
        b <- data.table::copy(starting_profile); b$Exposure <- p$Exposure
        list(pred = a, original = predict_model(models, b, input$policy_model),
             premium = technical_premium(a$annual_loss), exposure = p$Exposure)
      }, error = identity)
    })
    output$policy_breakdown <- shiny::renderUI({
      r <- policy_result()
      if (inherits(r, "error")) return(shiny::div(class = "error-banner", role = "alert", conditionMessage(r)))
      row <- function(label, value) shiny::div(class = "price-row", shiny::span(label), shiny::strong(value))
      shiny::tagList(shiny::div(class = "price-hero", shiny::span("Annual technical premium"), shiny::h2(eur(r$premium, 2)),
        shiny::p(paste(eur(r$premium * r$exposure, 2), "for", num(r$exposure, 3), "years of exposure"))),
        row("Annual positive-claim frequency", if (is.na(r$pred$annual_frequency)) "Not decomposed (direct model)" else num(r$pred$annual_frequency, 4)),
        row("Mean positive claim severity", if (is.na(r$pred$mean_severity)) "Not decomposed (direct model)" else eur(r$pred$mean_severity, 2)),
        row("Annual expected loss", eur(r$pred$annual_loss, 2)), row("Assumed fixed expense", eur(25, 2)),
        row("Variable expense + margin", "20% + 5% of premium"),
        shiny::div(class = "formula", paste0("(", eur(r$pred$annual_loss, 2), " + €25) ÷ (1 − 0.20 − 0.05)")),
        shiny::div(class = "notice", if (nzchar(r$pred$input_flags)) r$pred$input_flags else "All inputs are within saved training support."))
    })
    output$policy_comparison <- shiny::renderTable({
      r <- policy_result(); shiny::validate(shiny::need(!inherits(r, "error"), "Correct profile inputs to compare."))
      data.frame(Profile = c("Edited profile", "Starting profile"), Exposure = r$exposure,
        `Annual loss` = eur(c(r$pred$annual_loss, r$original$annual_loss), 2),
        `Annual premium` = eur(technical_premium(c(r$pred$annual_loss, r$original$annual_loss)), 2), check.names = FALSE)
    })
    shiny::observeEvent(input$reset_profile, {
      for (pair in list(c("driver_age", "DrivAge"), c("vehicle_age", "VehAge"), c("vehicle_power", "VehPower"), c("bonus", "BonusMalus"), c("density", "Density")))
        shiny::updateNumericInput(session, pair[1L], value = starting_profile[[pair[2L]]])
      for (g in names(models$preprocessing$categories)) shiny::updateSelectInput(session, paste0("profile_", g), selected = as.character(starting_profile[[g]]))
      shiny::updateNumericInput(session, "policy_exposure", value = 1)
    })
    shiny::observeEvent(input$preset, {
      s <- run$config$scenarios[[as.integer(input$preset)]]
      shiny::updateSliderInput(session, "frequency_shock", value = 100 * s$frequency)
      shiny::updateSliderInput(session, "severity_shock", value = 100 * s$severity)
    })
    output$shock_segment_value <- shiny::renderUI({
      shiny::req(input$shock_segment)
      if (input$shock_segment != "None") shiny::selectInput("segment_value", "Segment value", sort(unique(run$portfolio[[input$shock_segment]])))
    })
    shiny::observeEvent(input$apply_scenario, {
      apply_params(list(model = input$scenario_model, frequency = input$frequency_shock / 100,
        severity = input$severity_shock / 100, fixed = input$fixed_expense, variable = input$variable_expense / 100,
        margin = input$target_margin / 100, segment_field = input$shock_segment,
        segment_value = if (input$shock_segment == "None") "" else input$segment_value,
        segment_frequency = input$segment_frequency / 100, segment_severity = input$segment_severity / 100,
        decrease = applied()$params$decrease, increase = applied()$params$increase))
    })
    shiny::observeEvent(input$reset_scenario, {
      shiny::updateSelectInput(session, "preset", selected = "1")
      shiny::updateSelectInput(session, "scenario_model", selected = run$selection$model)
      shiny::updateSelectInput(session, "shock_segment", selected = "None")
      shiny::updateNumericInput(session, "fixed_expense", value = 25)
      shiny::updateNumericInput(session, "variable_expense", value = 20)
      shiny::updateNumericInput(session, "target_margin", value = 5)
      shiny::updateNumericInput(session, "segment_frequency", value = 0)
      shiny::updateNumericInput(session, "segment_severity", value = 0)
      apply_params(list(model = run$selection$model, decrease = applied()$params$decrease, increase = applied()$params$increase))
    })
    output$applied_label <- shiny::renderUI({
      p <- applied()$params
      shiny::div(class = "applied-label", paste("Applied ·", p$model, "· frequency", pct(p$frequency),
        "· severity", pct(p$severity), "·", p$reference_version))
    })
    output$loss_change <- shiny::renderText(pct(applied()$stressed_loss / applied()$base_loss - 1))
    output$premium_change <- shiny::renderText(pct(applied()$indicated_revenue / applied()$base_premium - 1))
    output$stress_bridge <- shiny::renderPlot(plot_bridge(applied(), dark = TRUE), res = 110, bg = "#0c100b")
    ratio_ui <- function(r) shiny::div(class = "ratio-grid",
      shiny::div(shiny::tags$small("Expected loss ratio"), shiny::strong(if (r$available) pct(r$loss_ratio) else "Unavailable")),
      shiny::div(shiny::tags$small("Assumed expense ratio"), shiny::strong(if (r$available) pct(r$expense_ratio) else "Unavailable")),
      shiny::div(shiny::tags$small("Combined ratio"), shiny::strong(if (r$available) pct(r$combined_ratio) else "Unavailable")),
      shiny::div(shiny::tags$small("Expected margin"), shiny::strong(if (r$available) pct(r$margin) else "Unavailable")))
    output$stress_ratios <- shiny::renderUI(ratio_ui(applied()$reference_ratios))
    shiny::observeEvent(input$apply_caps, {
      p <- applied()$params; p$decrease <- input$decrease_cap / 100; p$increase <- input$increase_cap / 100
      apply_params(p)
    })
    output$migration_status <- shiny::renderUI({
      m <- applied()$migration
      shiny::div(class = paste("feasibility", if (m$feasible) "feasible" else "infeasible"),
        shiny::strong(if (m$feasible) "FEASIBLE · The target fits within the individual limits." else
          if (m$shortfall > 0) "SHORTFALL · The indication exceeds the maximum collectable revenue." else "EXCESS · The lower bounds exceed the indicated target."),
        shiny::span(paste("Applied:", applied()$params$model, "· frequency", pct(applied()$params$frequency),
          "· severity", pct(applied()$params$severity), "· caps", pct(-applied()$params$decrease), "/", pct(applied()$params$increase))))
    })
    output$indicated <- shiny::renderText(eur(applied()$migration$target))
    output$collected <- shiny::renderText(eur(applied()$migration$revenue))
    output$shortfall <- shiny::renderText(eur(applied()$migration$shortfall))
    output$at_upper <- shiny::renderText(pct(applied()$migration$upper_exposure_share))
    output$migration_plot <- shiny::renderPlot(plot_migration(applied(), dark = TRUE), res = 110, bg = "#0c100b")
    output$migration_details <- shiny::renderUI({
      m <- applied()$migration
      shiny::tagList(shiny::p(paste("Feasible period revenue:", eur(m$minimum), "to", eur(m$maximum))),
        ratio_ui(applied()$ratios), shiny::p(class = "chart-footnote", paste("Policies at lower / upper bound:",
          pct(m$lower_policy_share), "/", pct(m$upper_policy_share), "· Exposure at lower bound:", pct(m$lower_exposure_share),
          "· Excess:", eur(m$excess), "· Revenue error:", eur(m$error, 4), "· Tolerance:", eur(m$tolerance_eur, 4))),
        shiny::p(class = "chart-footnote", paste("Sum of annual migrated premiums:", eur(m$annual_total),
          "· Exposure-weighted period total:", eur(m$revenue))))
    })
    output$migration_segments <- shiny::renderTable({
      x <- applied()$segments
      data.frame(Region = x$Region, Policies = num(x$policies), Exposure = num(x$exposure, 1),
        Indicated = eur(x$indicated_eur), Collected = eur(x$collected_eur),
        `Surplus / deficit` = eur(x$cross_subsidy_eur), check.names = FALSE)
    })
    output$reference_info <- shiny::renderText(paste(reference()$version, "· M1 · fixed EUR", reference()$expenses$fixed,
      "· variable", pct(reference()$expenses$variable), "· margin", pct(reference()$expenses$margin)))
    shiny::observeEvent(input$request_reference_reset, shiny::showModal(shiny::modalDialog(
      title = "Create a new reference tariff?", "This replaces the session's reference with unstressed M1 prices using the last applied expenses. Existing rate limits will be measured from the new reference.",
      footer = shiny::tagList(shiny::modalButton("Cancel"), shiny::actionButton("confirm_reference_reset", "Confirm reset", class = "btn-primary")))))
    shiny::observeEvent(input$confirm_reference_reset, {
      p <- applied()$params; old <- reference()
      expenses <- p[c("fixed", "variable", "margin")]
      reference(list(version = paste0("reference-", as.integer(sub("reference-", "", old$version)) + 1L),
        model = "M1", expenses = expenses, premium = do.call(technical_premium,
          c(list(loss = run$portfolio_predictions$M1$annual_loss), expenses))))
      apply_params(p); shiny::removeModal()
    })
    output$migration_download <- shiny::downloadHandler(filename = function() paste0("ratelens-", run$mode, "-migration.csv"),
      content = function(file) write_table(applied()$table, file), contentType = "text/csv")
    output$report_download <- shiny::downloadHandler(filename = function() paste0("ratelens-", run$mode, "-research.html"),
      content = function(file) {
        path <- report_path
        assert(file.exists(path), "Render the research report first: Rscript scripts/render_report.R --mode demo")
        file.copy(path, file)
      }, contentType = "text/html")
    output$source_info <- shiny::renderUI(shiny::tagList(shiny::span(class = "mode-badge", mode_label(run$mode)),
      shiny::p(run$provenance$provider), shiny::p("EUR is the brief's historical reporting convention; retrieved source metadata does not explicitly verify currency. No conversion is applied. Data versions and hashes are saved with this run."),
      shiny::p(shiny::a("CASdatasets definitions ↗", href = "https://dutangc.github.io/CASdatasets/reference/freMTPL.html", target = "_blank", rel = "noopener")),
      shiny::p(shiny::a("OpenML policy source ↗", href = "https://www.openml.org/d/41214", target = "_blank", rel = "noopener")),
      shiny::p(shiny::a("OpenML severity source ↗", href = "https://www.openml.org/d/41215", target = "_blank", rel = "noopener"))))
    output$audit_table <- shiny::renderTable(run$audit, digits = 2)
    output$split_table <- shiny::renderTable(run$split, digits = 2)
    output$run_info <- shiny::renderUI(shiny::tagList(
      shiny::p(paste("Model version:", run$version)), shiny::p(paste("Cohort SHA-256:", run$cohort_hash)),
      shiny::p(paste("Runtime:", num(run$runtime_seconds, 1), "seconds ·", run$metadata$R_version)),
      shiny::p("Training-only spline bases, supported category fallback, and median imputation. Models are saved before test evaluation. No calibration refit. All primary losses are uncapped."),
      shiny::p("Quote-date predictor availability is assumed; BonusMalus exclusion is reported. Random policy splitting cannot establish temporal stability or independent households."),
      shiny::p("Intended use: actuarial research and sensitivity analysis. Excluded uses: binding quotations, regulatory capital, causal or fairness certification. Future retraining requires new dated and reconciled data.")))
  }
}
