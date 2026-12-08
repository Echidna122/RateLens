options(repos = c(CRAN = "https://cloud.r-project.org"), timeout = 600)
dir.create(".R/library", recursive = TRUE, showWarnings = FALSE)
.libPaths(c(normalizePath(".R/library"), .libPaths()))
if (!requireNamespace("renv", quietly = TRUE)) install.packages("renv")
if (file.exists("renv.lock")) {
  renv::restore(prompt = FALSE)
} else {
  packages <- c("data.table", "digest", "jsonlite", "yaml", "statmod", "glm2", "ggplot2",
                "shiny", "bslib", "htmltools", "rmarkdown", "knitr", "testthat")
  missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) install.packages(missing, Ncpus = 2L)
  renv::init(bare = TRUE, restart = FALSE)
  renv::settings$snapshot.type("explicit")
  renv::hydrate(packages = c(packages, "renv"), sources = normalizePath(".R/library"), prompt = FALSE)
  renv::settings$snapshot.dev(TRUE)
  renv::snapshot(prompt = FALSE)
}
cat("Environment ready. Run Rscript scripts/run_pipeline.R --mode demo\n")
