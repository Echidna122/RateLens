Sys.setenv(RENV_PATHS_ROOT = file.path(getwd(), ".R", "renv"))
Sys.setenv(RENV_PATHS_SANDBOX = file.path(getwd(), ".R", "sandbox"))
if (file.exists("renv/activate.R") && Sys.getenv("RATELENS_NO_RENV") != "1") {
  source("renv/activate.R")
} else if (dir.exists(".R/library")) {
  .libPaths(c(normalizePath(".R/library"), .libPaths()))
}
