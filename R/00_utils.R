`%||%` <- function(x, y) if (is.null(x)) y else x

assert <- function(ok, message) {
  if (!isTRUE(ok)) stop(message, call. = FALSE)
}

hash_object <- function(x) digest::digest(x, algo = "sha256")
hash_file <- function(path) digest::digest(file = path, algo = "sha256")

mode_label <- function(mode) switch(mode, demo = "SYNTHETIC DEMO",
  quick = "REAL DATA / DEVELOPMENT SAMPLE", full = "REAL DATA / FULL COHORT",
  stop("Unknown data mode.", call. = FALSE))

parse_mode <- function(default = "demo") {
  args <- commandArgs(trailingOnly = TRUE)
  i <- match("--mode", args)
  mode <- if (is.na(i)) default else args[i + 1L]
  assert(mode %in% c("demo", "quick", "full"), "Mode must be demo, quick, or full.")
  mode
}

write_json <- function(x, path) {
  jsonlite::write_json(x, path, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = 15)
}

write_table <- function(x, path) data.table::fwrite(x, path, na = "")

package_versions <- function() {
  packages <- c("data.table", "digest", "statmod", "ggplot2", "shiny", "bslib", "yaml")
  setNames(vapply(packages, function(p) as.character(utils::packageVersion(p)), ""), packages)
}

eur <- function(x, digits = 0) paste0("\u20ac", formatC(x, format = "f", digits = digits, big.mark = ","))
num <- function(x, digits = 0) formatC(x, format = "f", digits = digits, big.mark = ",")
pct <- function(x, digits = 1) paste0(num(100 * x, digits), "%")

safe_ratio <- function(x, y) ifelse(is.finite(y) & y > 0, x / y, NA_real_)

export_context <- function(run, scenario = "No shock") {
  list(data_mode = mode_label(run$mode), model_version = run$version,
       cohort_hash = run$cohort_hash, scenario = scenario, currency = "EUR",
       units = "annual premiums EUR/policy-year; period amounts EUR")
}

annotate_export <- function(table, context) {
  out <- data.table::copy(data.table::as.data.table(table))
  for (name in names(context)) out[[name]] <- rep(as.character(context[[name]]), nrow(out))
  out
}
