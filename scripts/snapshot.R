.libPaths(c(normalizePath(".R/library"), .libPaths()))
renv::consent(provided = TRUE)
renv::load(project = getwd())
renv::hydrate(packages = c("renv", "data.table", "digest", "jsonlite", "yaml", "statmod", "glm2",
  "ggplot2", "shiny", "bslib", "htmltools", "rmarkdown", "knitr", "testthat"),
  sources = normalizePath(".R/library"), prompt = FALSE)
renv::settings$snapshot.dev(TRUE)
renv::snapshot(prompt = FALSE)
