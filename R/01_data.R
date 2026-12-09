read_openml_arff <- function(path) {
  header <- readLines(path, n = 100L, warn = FALSE)
  start <- grep("^@data", header, ignore.case = TRUE)[1L]
  assert(is.finite(start), "ARFF data marker not found.")
  attributes <- grep("^@attribute", header[seq_len(start)], value = TRUE, ignore.case = TRUE)
  names <- sub("^@attribute[[:space:]]+['\"]?([^ '\"]+).*", "\\1", attributes, ignore.case = TRUE)
  x <- data.table::fread(path, skip = start, header = FALSE, col.names = names,
    colClasses = list(character = 1L), na.strings = c("?", "NA", ""), quote = "'")
  for (name in names(x)[vapply(x, is.character, logical(1))]) {
    x[[name]] <- gsub("^['\"]|['\"]$", "", x[[name]])
  }
  x$IDpol <- sub("\\.0+$", "", x$IDpol)
  x
}

acquire_data <- function(config) {
  folder <- "data/raw/openml-v1"
  dir.create(folder, recursive = TRUE, showWarnings = FALSE)
  manifest_path <- file.path(folder, "manifest.json")
  if (file.exists(manifest_path)) {
    manifest <- jsonlite::read_json(manifest_path, simplifyVector = TRUE)
    for (item in manifest$files) {
      assert(identical(hash_file(item$path), item$sha256), paste("Raw file changed:", item$path))
      metadata_path <- file.path(folder, paste0(item$id, ".json"))
      assert(identical(hash_file(metadata_path), item$metadata_sha256), "Raw source metadata changed.")
    }
  } else {
    entries <- list()
    for (id in c(config$source$frequency_id, config$source$severity_id)) {
      meta_path <- file.path(folder, paste0(id, ".json"))
      source <- paste0("https://www.openml.org/api/v1/json/data/", id)
      if (!file.exists(meta_path)) utils::download.file(source, meta_path, mode = "wb", quiet = TRUE)
      meta <- jsonlite::read_json(meta_path)$data_set_description
      assert(as.integer(meta$version) == config$source$version, "Unexpected dataset version.")
      path <- file.path(folder, paste0(id, ".arff"))
      if (!file.exists(path)) {
        partial <- paste0(path, ".partial")
        utils::download.file(meta$url, partial, mode = "wb", quiet = TRUE)
        assert(file.rename(partial, path), "Could not finalize raw download.")
      }
      assert(tolower(unname(tools::md5sum(path))) == tolower(meta$md5_checksum), "OpenML checksum mismatch.")
      x <- read_openml_arff(path)
      entries[[as.character(id)]] <- list(path = path, sha256 = hash_file(path),
        metadata_sha256 = hash_file(meta_path), source_url = meta$url, metadata_url = source,
        id = id, version = meta$version, license = meta$licence, rows = nrow(x),
        schema = as.list(vapply(x, function(z) class(z)[1L], "")))
    }
    manifest <- list(provider = "OpenML", release = "41214-v1 + 41215-v1",
      retrieved_at_utc = format(Sys.time(), tz = "UTC", usetz = TRUE), currency = "EUR",
      currency_status = "EUR reporting convention from build brief; not explicit in retrieved source metadata",
      currency_verified = FALSE,
      source_documentation = "https://dutangc.github.io/CASdatasets/reference/freMTPL.html",
      files = entries)
    write_json(manifest, manifest_path)
  }
  list(policies = read_openml_arff(file.path(folder, "41214.arff")),
       claims = read_openml_arff(file.path(folder, "41215.arff")), provenance = manifest)
}

synthetic_data <- function(n = 16000L, seed = 2027L) {
  set.seed(seed)
  p <- data.table::data.table(IDpol = sprintf("DEMO-%07d", seq_len(n)),
    Exposure = sample(c(.1, .25, .5, .75, 1, 1.2), n, TRUE, c(.03, .08, .15, .13, .60, .01)),
    DrivAge = sample(18:85, n, TRUE), VehAge = sample(0:25, n, TRUE),
    VehPower = sample(4:12, n, TRUE), VehBrand = sample(paste0("B", 1:6), n, TRUE),
    VehGas = sample(c("Diesel", "Regular"), n, TRUE),
    Region = sample(c("R11", "R24", "R52", "R82", "R93"), n, TRUE),
    Area = sample(LETTERS[1:6], n, TRUE), Density = round(exp(runif(n, 2, 9))),
    BonusMalus = sample(c(50, 60, 75, 90, 100, 120, 150), n, TRUE, c(.32, .18, .16, .13, .11, .07, .03)))
  rate <- exp(-2.55 + .025 * (p$BonusMalus - 70) + .6 * (p$DrivAge < 25) + .10 * (p$VehPower - 6))
  p$ClaimNb <- rpois(n, p$Exposure * rate)
  index <- rep(seq_len(n), p$ClaimNb)
  severity <- 2100 * exp(.018 * p$VehAge[index] + .025 * (p$VehPower[index] - 6))
  amount <- rgamma(length(index), shape = 1.5, scale = severity / 1.5)
  tail <- runif(length(index)) < .008
  amount[tail] <- amount[tail] * 18
  c <- data.table::data.table(IDpol = p$IDpol[index], ClaimAmount = round(amount, 2))
  if (n >= 500L) {
    p$ClaimNb[seq(101L, n, by = 241L)] <- p$ClaimNb[seq(101L, n, by = 241L)] + 1L
    c <- rbind(c, data.table::data.table(IDpol = p$IDpol[c(10L, 20L)], ClaimAmount = 0))
  }
  list(policies = p, claims = c, provenance = list(provider = "Deterministic synthetic generator",
    seed = seed, generator_version = "1", currency = "EUR (illustrative)",
    policies_sha256 = hash_object(p), claims_sha256 = hash_object(c), real_records = FALSE))
}

stable_fraction <- function(ids, seed = 2027L) {
  hashes <- vapply(paste0(seed, ":", ids), digest::digest, "", algo = "sha256", serialize = FALSE)
  strtoi(substr(hashes, 1L, 7L), base = 16L) / 16^7
}

assign_split <- function(ids, seed = 2027L) {
  u <- stable_fraction(ids, seed)
  ifelse(u < .6, "training", ifelse(u < .8, "validation", "test"))
}

reconcile_data <- function(policies, claims) {
  p <- data.table::copy(data.table::as.data.table(policies))
  c <- data.table::copy(data.table::as.data.table(claims))
  required <- c("IDpol", "Exposure", "ClaimNb", "DrivAge", "VehAge", "VehPower",
                "VehBrand", "VehGas", "Region", "Area", "Density", "BonusMalus")
  assert(all(required %in% names(p)), "Missing required policy columns.")
  assert(all(c("IDpol", "ClaimAmount") %in% names(c)), "Missing claim columns.")
  p$IDpol <- as.character(p$IDpol)
  c$IDpol <- as.character(c$IDpol)
  p$policy_row <- seq_len(nrow(p))
  c$claim_row <- seq_len(nrow(c))
  c$claim_id <- sprintf("claim-%09d", c$claim_row)
  duplicate_ids <- unique(p$IDpol[duplicated(p$IDpol)])
  conflicts <- p[IDpol %in% duplicate_ids, .(variants = nrow(unique(.SD))),
    by = IDpol, .SDcols = setdiff(required, "IDpol")][variants > 1, IDpol]
  p$reason <- ""
  add_reason <- function(condition, reason) {
    condition[is.na(condition)] <- FALSE
    p$reason[condition] <<- ifelse(nzchar(p$reason[condition]), paste(p$reason[condition], reason, sep = ";"), reason)
  }
  add_reason(is.na(p$IDpol) | !nzchar(p$IDpol), "missing_policy_id")
  add_reason(p$IDpol %in% conflicts, "conflicting_policy_id")
  add_reason(duplicated(p$IDpol) & !p$IDpol %in% conflicts, "identical_policy_duplicate")
  add_reason(!is.finite(p$Exposure) | p$Exposure <= 0, "invalid_exposure")
  add_reason(!is.finite(p$ClaimNb) | p$ClaimNb < 0 | p$ClaimNb != floor(p$ClaimNb), "invalid_reported_count")
  invalid_claim <- !is.finite(c$ClaimAmount) | c$ClaimAmount < 0
  add_reason(p$IDpol %in% c$IDpol[invalid_claim], "unknown_claim_total")
  c$orphan <- is.na(c$IDpol) | !c$IDpol %in% p$IDpol
  c$amount_status <- ifelse(!is.finite(c$ClaimAmount), "missing_or_nonfinite",
                          ifelse(c$ClaimAmount < 0, "negative", ifelse(c$ClaimAmount == 0, "zero", "positive")))
  totals <- c[amount_status == "positive" & !orphan,
              .(N_positive = .N, S = sum(ClaimAmount)), by = IDpol]
  p <- merge(p, totals, by = "IDpol", all.x = TRUE, sort = FALSE)
  p[is.na(N_positive), `:=`(N_positive = 0L, S = 0)]
  p[, `:=`(N_reported = ClaimNb, mismatch = ClaimNb != N_positive,
           unusual_exposure = is.finite(Exposure) & (Exposure > 1 | Exposure < .01))]
  cohort <- p[reason == ""][order(IDpol)]
  assert(!anyDuplicated(cohort$IDpol), "Reconciliation left duplicate policies.")
  cohort[, y := S / Exposure]
  c[, eligible := !orphan & IDpol %in% cohort$IDpol]
  flags <- list(duplicate_policy_id = p$IDpol %in% duplicate_ids,
    conflicting_policy_id = p$IDpol %in% conflicts,
    identical_policy_duplicate = grepl("identical_policy_duplicate", p$reason),
    invalid_exposure = !is.finite(p$Exposure) | p$Exposure <= 0,
    invalid_reported_count = grepl("invalid_reported_count", p$reason),
    unknown_claim_total = grepl("unknown_claim_total", p$reason),
    unusual_exposure = p$unusual_exposure, reported_linked_mismatch = p$mismatch,
    all_excluded_policy_rows = nzchar(p$reason))
  audit <- data.table::rbindlist(lapply(names(flags), function(name) {
    x <- p[which(flags[[name]])]
    data.table::data.table(issue = name, records = nrow(x), policies = length(unique(x$IDpol)),
      exposure = sum(x$Exposure[is.finite(x$Exposure) & x$Exposure > 0]),
      known_positive_eur = sum(x[!duplicated(IDpol), S]), unit = "policy rows")
  }))
  for (name in c("orphan", "missing_or_nonfinite", "negative", "zero")) {
    x <- if (name == "orphan") c[orphan == TRUE] else c[amount_status == name]
    affected <- cohort[IDpol %in% x$IDpol]
    audit <- rbind(audit, data.table::data.table(issue = paste0("claim_", name), records = nrow(x),
      policies = length(unique(x$IDpol)), exposure = sum(affected$Exposure),
      known_positive_eur = sum(x$ClaimAmount[is.finite(x$ClaimAmount) & x$ClaimAmount > 0]), unit = "claim rows"))
  }
  money <- c[amount_status == "positive", .(claims = .N, euros = sum(ClaimAmount)),
             by = .(bucket = ifelse(orphan, "orphan", ifelse(eligible, "eligible", "excluded_policy")))]
  assert(abs(sum(cohort$S) - sum(c[eligible & amount_status == "positive", ClaimAmount])) < 1e-6,
         "Linked loss totals do not reconcile.")
  list(cohort = cohort, ledger = c, quarantine = p[reason != ""], audit = audit,
       money = money, raw_policies = nrow(p), raw_claims = nrow(c),
       mismatch_segments = cohort[, .(policies = .N, mismatches = sum(mismatch),
         exposure = sum(Exposure), mismatch_exposure = sum(Exposure[mismatch])), by = Region])
}
