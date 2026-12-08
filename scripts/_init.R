root <- normalizePath(getwd(), winslash = "/")
if (!file.exists(file.path(root, "config", "default.yml"))) {
  if (file.exists(file.path(root, "..", "config", "default.yml"))) {
    root <- normalizePath(file.path(root, ".."), winslash = "/")
  } else stop("Run this command from the RateLens repository root.", call. = FALSE)
}
setwd(root)
if (dir.exists(".R/library") && !file.exists("renv/activate.R")) {
  .libPaths(c(normalizePath(".R/library"), .libPaths()))
}
for (f in sort(list.files("R", pattern = "\\.R$", full.names = TRUE))) source(f)
config <- yaml::read_yaml("config/default.yml")
data.table::setDTthreads(2L)
options(timeout = 300, stringsAsFactors = FALSE)
