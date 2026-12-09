numeric_features <- c("DrivAge", "VehAge", "VehPower", "Density", "BonusMalus")
categorical_features <- c("VehBrand", "VehGas", "Region", "Area")

fit_preprocessor <- function(training, config, bonus = TRUE) {
  numeric <- if (bonus) numeric_features else setdiff(numeric_features, "BonusMalus")
  pp <- list(schema_version = config$schema_version, numeric = list(), categories = list(),
             splines = list(), bonus = bonus, input_names = c(numeric, categorical_features))
  for (name in numeric) {
    x <- training[[name]]
    valid <- is.finite(x)
    assert(any(valid), paste("No observed training values for", name))
    pp$numeric[[name]] <- list(median = median(x[valid]), range = range(x[valid]),
      missing_indicator = any(!valid) && any(valid))
  }
  for (name in categorical_features) {
    x <- as.character(training[[name]])
    x[is.na(x) | !nzchar(x)] <- "Missing"
    support <- data.table::data.table(level = x, claims = training$N_positive)[,
      .(policies = .N, claims = sum(claims)), by = level][order(-policies, level)]
    keep <- support[policies >= config$models$category_min_policies &
                    claims >= config$models$category_min_claims, level]
    fallback <- support$level[1L]
    keep <- unique(c(fallback, keep))
    mapped <- ifelse(x %in% keep, x, fallback)
    pp$categories[[name]] <- list(levels = sort(unique(mapped)), fallback = fallback,
      observed = support$level, pooled = setdiff(support$level, keep), support = support)
  }
  for (name in c("DrivAge", "VehAge")) {
    x <- training[[name]]
    x[!is.finite(x)] <- pp$numeric[[name]]$median
    basis <- splines::ns(x, df = config$models$spline_df)
    pp$splines[[name]] <- basis[seq_len(min(nrow(basis), 2L)), , drop = FALSE]
    attributes(pp$splines[[name]]) <- attributes(basis)[setdiff(names(attributes(basis)), c("dim", "dimnames"))] |>
      c(list(dim = c(min(nrow(basis), 2L), ncol(basis))))
  }
  pp$fingerprint <- hash_object(pp)
  pp
}

transform_features <- function(pp, data) {
  assert(all(pp$input_names %in% names(data)), "Input does not match saved feature schema.")
  n <- nrow(data)
  flags <- rep("", n)
  add_flag <- function(index, label) {
    index[is.na(index)] <- FALSE
    flags[index] <<- ifelse(nzchar(flags[index]), paste(flags[index], label, sep = "; "), label)
  }
  out <- data.frame(row.names = seq_len(n))
  for (name in names(pp$numeric)) {
    x <- data[[name]]
    assert(is.numeric(x), paste(name, "must be numeric."))
    spec <- pp$numeric[[name]]
    missing <- !is.finite(x)
    add_flag(missing, paste(name, "imputed"))
    add_flag(!missing & (x < spec$range[1L] | x > spec$range[2L]), paste(name, "outside training range"))
    x[missing] <- spec$median
    assert(all(x >= 0), paste(name, "cannot be negative."))
    if (spec$missing_indicator) out[[paste0(name, "_missing")]] <- as.integer(missing)
    if (name %in% names(pp$splines)) {
      saved <- pp$splines[[name]]
      b <- splines::ns(x, knots = attr(saved, "knots"), Boundary.knots = attr(saved, "Boundary.knots"),
                      intercept = attr(saved, "intercept"))
      for (j in seq_len(ncol(b))) out[[paste0(name, "_s", j)]] <- b[, j]
    } else out[[name]] <- if (name == "Density") log1p(x) else x
  }
  for (name in names(pp$categories)) {
    spec <- pp$categories[[name]]
    x <- as.character(data[[name]])
    x[is.na(x) | !nzchar(x)] <- "Missing"
    fallback <- !x %in% spec$levels
    add_flag(fallback, paste(name, "mapped to", spec$fallback))
    x[fallback] <- spec$fallback
    if (length(spec$levels) > 1L) out[[name]] <- factor(x, levels = spec$levels)
  }
  list(data = out, flags = flags)
}
