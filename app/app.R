source(if (file.exists("scripts/_init.R")) "scripts/_init.R" else "../scripts/_init.R")
mode <- Sys.getenv("RATELENS_MODE", "demo")
loaded <- tryCatch({
  run <- load_run(mode)
  models <- load_model_bundle(file.path("artifacts", mode, "models.rds"))
  list(run = run, models = models)
}, error = identity)
if (inherits(loaded, "error")) {
  shiny::shinyApp(shiny::fluidPage(theme = bslib::bs_theme(), shiny::div(style = "max-width:680px;margin:10vh auto",
    shiny::h1("RateLens"), shiny::h2("Build the evidence first."), shiny::p(conditionMessage(loaded)),
    shiny::pre(paste("Rscript scripts/bootstrap.R", paste("Rscript scripts/run_pipeline.R --mode", mode),
      paste("Rscript scripts/render_report.R --mode", mode), sep = "\n")))), function(input, output, session) {})
} else {
  shiny::addResourcePath("assets", normalizePath("app/www"))
  shiny::shinyApp(make_app_ui(loaded$run, loaded$models), make_app_server(loaded$run, loaded$models))
}
