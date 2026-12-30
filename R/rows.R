# Shaping Association rows: the one place that turns the API's rows into what opengwasr returns.
#
# Every row is keyed by its CPRA (`cpra`, `chromosome`, `position`, `ref`, `alt`), with its `rsid`,
# and `beta`, `z` and `eaf` are for ALT (ADR 0007). The columns keep the names upstream gives them.
#
# `beta` (z * se) and `pval` are the Store Reader's own, sent by the API and given by ogquery to a
# Local Source alike, so both Sources give the same numbers; opengwasr derives neither. `log10_p`
# is dropped, so results carry one p-value. `eaf` and `n` sent as "." are NA.
#
# Sample size comes with every row: `n` is the row's own N where the API sends one (the dev API's
# molecular Analyses, such as OGS-00027's, do; most GWAS Stores don't), otherwise the Analysis's
# `sample_size`. `sample_size_kind`, `ncase` and `ncontrol` come from the Analysis (`n_cases`,
# `n_controls`) and describe the Analysis-level count, not where a row's `n` came from.
#
# `original_units = TRUE` rescales `beta` and `se` of Analyses stored per SD by their `original_sd`
# and sets `effect_scale` to "original" (`z` and `pval` don't change); log-odds Analyses pass through,
# and so do those in source units, already in the source's.
# It refuses every other Analysis stored per SD (see `check_original_units()`).
#
# `effect_scale` always comes from the Analysis's metadata (`stored_effect_scale`: "sd", "log_or",
# "log_hazard" or "source_units"), never from a row, and so do `effect_unit`, `effect_type` and
# `effect_exposure`, NA where the catalogue or Store Release says nothing. An answer that mixes them
# is said to once (inform_effects_differ()); no row is left out for them. `id` is the Analysis's canonical id. `rsid` is NA for a variant with
# no rsID (the API sends "."). The row fields that aren't columns of the row schema are left out
# (`unshaped_fields`).

# The columns every function that returns Associations leads with, in this order
# (vignette: What the columns mean). Columns the API sends beyond these follow.
association_columns <- c("id", "store_id", "analysis_id", "analysis_label", "cpra", "chromosome", "position",
                         "ref", "alt", "rsid", "eaf", "beta", "se", "z", "pval", "effect_scale", "effect_unit",
                         "effect_type", "effect_exposure", "n", "sample_size_kind", "ncase", "ncontrol", "r2_pred", "effective_n", "association_status",
                         "release_id")

# The fields of the API's rows (and ogquery's) that the row schema leaves out: `log10_p` (`pval`
# is the one p-value); `source_cpra`, the CPRA a source reported, which #53 keeps out of the
# Association row (ruling of 11 Dec 2026 on #55).
unshaped_fields <- c("log10_p", "source_cpra")

#' @param rows The API's result rows (a data frame, possibly with no rows or columns).
#' @param analyses Analysis metadata for the Analyses in `rows`, from the Analysis owner: needs `id`
#'   and `stored_effect_scale`; for sample size and original units also `sample_size`,
#'   `sample_size_kind`, `n_cases`, `n_controls`, `original_sd` and `outcome_type`.
#' @param original_units Give `beta` and `se` in the trait's original units.
#' @return A data frame with association_columns first.
#' @noRd
shape_associations <- function(rows, analyses, original_units = FALSE, call = rlang::caller_env()) {
  if (original_units) check_original_units(analyses, call)
  if (nrow(rows) == 0) rows <- empty_associations()
  rows$id <- canonical_ids(rows)
  # An Analysis of the rows with no metadata (the catalogue doesn't list it yet) can't be rescaled.
  if (original_units) check_original_units_known(unique(rows$id), analyses, call)
  if (!is.null(rows$rsid)) rows$rsid <- rsid_or_na(rows$rsid)
  # Numbers from both Sources, with NA where ogquery wrote "." (a column of nulls only parses as logical).
  for (name in intersect(no_value_fields, names(rows))) rows[[name]] <- as.numeric(rows[[name]])
  # `r2_pred` and `effective_n` are ogquery's, an Imputed Association's on a Reference-Completed
  # release; a release that isn't one (or the API, for it) sends neither, and they are NA.
  for (name in c("r2_pred", "effective_n")) if (is.null(rows[[name]])) rows[[name]] <- rep(NA_real_, nrow(rows))
  # A statistic an Association doesn't have (a missing one's, or beta and pval of an infinite SE) is
  # NA on both Sources: the API writes null (ogdb-api ndjson.py `finite`, every non-finite number),
  # ogquery NaN or Inf.
  for (name in intersect(statistic_fields, names(rows))) {
    x <- as.numeric(rows[[name]])
    x[!is.finite(x)] <- NA_real_
    rows[[name]] <- x
  }
  rows <- rows[setdiff(names(rows), unshaped_fields)]
  at <- match(rows$id, analyses$id)
  field <- function(name, as) {
    x <- analyses[[name]]
    if (is.null(x)) x <- rep(NA, nrow(analyses))
    as(x)[at]
  }
  rows$effect_scale <- field("stored_effect_scale", as.character)
  for (name in effect_label_columns) rows[[name]] <- field(name, as.character)
  rows$n <- if (is.null(rows$n)) field("sample_size", as.numeric) else ifelse(is.na(rows$n), field("sample_size", as.numeric), rows$n)
  rows$sample_size_kind <- field("sample_size_kind", as.character)
  rows$ncase <- field("n_cases", as.numeric)
  rows$ncontrol <- field("n_controls", as.numeric)
  if (original_units) {
    scale <- field("original_sd", as.numeric)
    per_sd <- rows$effect_scale == "sd"
    rows$beta[per_sd] <- rows$beta[per_sd] * scale[per_sd]
    rows$se[per_sd] <- rows$se[per_sd] * scale[per_sd]
    rows$effect_scale[per_sd] <- "original"
  }
  first <- intersect(association_columns, names(rows))
  rows <- rows[, c(first, setdiff(names(rows), first)), drop = FALSE]
  rownames(rows) <- NULL
  inform_effects_differ(rows)
  rows
}

# What `beta` means beyond its scale, on every Association row (vignette: What an effect describes).
effect_label_columns <- c("effect_unit", "effect_type", "effect_exposure")

# One message when an answer's Analyses don't all have the same scale, unit and effect type, so that
# their `beta`s can't be compared. `counts` has a row for each combination, the commonest first, with
# `n_analyses`. An unrecorded type (NA) is a type of its own: it isn't known to be additive. Analyses
# whose exposures alone differ don't raise it. An Analysis with no metadata (`effect_scale` NA) says
# nothing about its effects, so isn't counted.
inform_effects_differ <- function(rows) {
  by <- c("effect_scale", "effect_unit", "effect_type")
  each <- rows[!duplicated(rows$id) & !is.na(rows$effect_scale), by, drop = FALSE]
  kinds <- unique(each)
  if (nrow(kinds) < 2) return(invisible())
  of <- function(x) do.call(paste, c(x, sep = "\r"))
  kinds$n_analyses <- tabulate(match(of(each), of(kinds)), nrow(kinds))
  kinds <- kinds[order(-kinds$n_analyses, method = "radix"), , drop = FALSE]
  rownames(kinds) <- NULL
  scale <- ifelse(is.na(kinds$effect_unit), kinds$effect_scale, paste0(kinds$effect_scale, " (", kinds$effect_unit, ")"))
  type <- ifelse(is.na(kinds$effect_type), "effect type not recorded", gsub("_", " ", kinds$effect_type, fixed = TRUE))
  lines <- paste0(big_number(kinds$n_analyses), ifelse(kinds$n_analyses == 1, " Analysis: ", " Analyses: "), scale, ", ", type)
  shown <- utils::head(lines, 6)
  if (length(lines) > 6) shown <- c(shown, paste("and", length(lines) - 6, "more"))
  rlang::inform(
    c("These Analyses' effects aren't all of one kind, so compare `z` or `pval` between them, not `beta`.",
      stats::setNames(shown, rep("*", length(shown))),
      i = "See `effect_scale`, `effect_unit` and `effect_type`. No row is left out."),
    class = "opengwasr_effects_differ", counts = kinds)
  invisible()
}

# The numbers ogquery's `resolve_rows` writes as "." when there is none that the row schema keeps
# (`eaf`, `n`, `r2_pred` and `effective_n`). Both Sources read "." as NA before
# shaping: the API Source in the page's text (no_value_as_null()), a Local Source in ogquery's rows
# (api_association_rows()).
no_value_fields <- c("eaf", "n", "r2_pred", "effective_n")

# The statistics of an Association, NA where it has none (shape_associations()).
statistic_fields <- c("beta", "se", "z", "pval")

# No Associations, with the columns a result would have.
empty_associations <- function() {
  chr <- character()
  data.frame(store_id = chr, analysis_id = chr, analysis_label = chr, cpra = chr, chromosome = chr,
             position = integer(), ref = chr, alt = chr, rsid = chr, eaf = numeric(), beta = numeric(),
             se = numeric(), z = numeric(), pval = numeric(), r2_pred = numeric(), effective_n = numeric(),
             association_status = chr, release_id = chr,
             stringsAsFactors = FALSE)
}

# The Analyses `original_units = TRUE` can't honour. Log-odds Analyses pass through; an Analysis
# stored per SD is rescaled only when its `outcome_type` is known to be "continuous" and it has an
# `original_sd`. Every other one stored per SD is refused, with a `reason` per Analysis:
#   * "binary_per_sd": `outcome_type` is "binary" (a phenotype SD means nothing for a case-control
#     trait, whatever `original_sd` says; the dev catalogue's 1,846 are all `ukb-b-*`);
#   * "no_original_sd": `original_sd` is NA or absent;
#   * "unknown_trait_type": `outcome_type` is absent, NA or neither "binary" nor "continuous".
# A missing field refuses; it never rescales by NA. Kept: original units are computed client-side.
check_original_units <- function(analyses, call = rlang::caller_env()) {
  n <- nrow(analyses)
  per_sd <- analyses$stored_effect_scale %in% "sd"
  type <- as.character(analyses[["outcome_type"]] %||% rep(NA_character_, n))
  sd <- as.numeric(analyses[["original_sd"]] %||% rep(NA_real_, n))
  reason <- ifelse(type %in% "binary", "binary_per_sd",
                   ifelse(is.na(sd), "no_original_sd",
                          ifelse(type %in% "continuous", NA_character_, "unknown_trait_type")))
  bad <- per_sd & !is.na(reason)
  if (!any(bad)) return(invisible())
  ids <- analyses$id[bad]
  reason <- reason[bad]
  why <- c(binary_per_sd = "a binary trait stored per SD, which has no phenotype SD to rescale by",
           no_original_sd = "it has no recorded phenotype SD (`original_sd`)",
           unknown_trait_type = "its trait type isn't recorded as continuous")[reason]
  og_abort(
    c(paste0("Can't give ", if (length(ids) == 1) "this Analysis" else paste(length(ids), "Analyses"),
             " in original units."),
      stats::setNames(paste0("`", ids, "`: ", why, "."), rep("x", length(ids))),
      i = "Use `original_units = FALSE` (the default) for per-SD effects."),
    class = "opengwasr_original_units_unavailable", refusal = TRUE, ids = ids, reason = unname(reason),
    call = call
  )
}

# `original_units` for Analyses with no metadata: refused, as opengwasr can't rescale without `original_sd`.
check_original_units_known <- function(ids, analyses, call = rlang::caller_env()) {
  ids <- setdiff(ids, analyses$id)
  if (length(ids) == 0) return(invisible())
  og_abort(
    c(paste0("Can't give ", if (length(ids) == 1) "this Analysis" else paste(length(ids), "Analyses"),
             " in original units."),
      stats::setNames(paste0("`", ids, "`: the catalogue doesn't list it, so it has no recorded phenotype SD."),
                      rep("x", length(ids))),
      i = "Use `original_units = FALSE` (the default) for per-SD effects."),
    class = "opengwasr_original_units_unavailable", refusal = TRUE, ids = ids,
    reason = rep("no_metadata", length(ids)), call = call
  )
}

# The rows of several Jobs merged into the order the API gives one Job's (ogdb-api ordering.py):
# `source_key`, the plain identifiers GWAS Store, Store Release and Analysis compared as text, then
# genome order (`row_key`). Top hits (`order = "strength"`) keep each Analysis's own order, strongest
# first, in place of genome order, as the API orders them (query_operations.py `_top_hits`); one
# Analysis's top hits all come from one Job. On a Local Source, ogquery decides genome order
# (local_source_order()); on the API Source, order_associations() does.
merge_jobs <- function(src, rows, order, call = rlang::caller_env()) {
  if (nrow(rows) < 2) return(rows)
  if (order == "strength") return(order_by_source(rows))
  if (inherits(src, "og_local_source")) local_source_order(local_ogquery(call), rows) else order_associations(rows)
}

# The rows of several API Source Jobs in the API's order (ogdb-api ordering.py `row_key`):
# `source_key` (GWAS Store, Store Release, Analysis, as text), then genome order.
#
# This is the one place R orders rows by genome, because the API Source must not need Python to
# merge Jobs. It must equal `ogquery.ordering.genome_key`, which owns the order (ogdb-api's
# `genome_key` calls its chromosome order): chromosome (1-22, X, Y, MT, then others by name),
# position, then REF and ALT compared bytewise, as radix compares them. test-associations.R pins it
# to genome_key's order of the bundle's CPRAs.
order_associations <- function(rows) {
  if (nrow(rows) < 2) return(rows)
  o <- order(rows$store_id, rows$release_id, rows$analysis_id, chromosome_rank(rows$chromosome), rows$position,
             rows$ref, rows$alt, method = "radix")
  rows <- rows[o, , drop = FALSE]
  rownames(rows) <- NULL
  rows
}

# Each chromosome's place in genome order: 1-22, X, Y, MT, then any other name, by its text
# (ogquery.identity `chromosome_sort_key`). Rows carry the names ogquery normalised them to, so no
# alias (`chr1`, `23`, `M`) reaches here.
chromosome_rank <- function(chromosome) {
  chr <- as.character(chromosome)
  rank <- match(chr, c(as.character(1:22), "X", "Y", "MT"))
  other <- is.na(rank)
  rank[other] <- 1000 + match(chr[other], sort(unique(chr[other]), method = "radix"))
  rank
}

# Rows by `source_key` (GWAS Store, Store Release, Analysis, compared as text, as ogdb-api's
# ordering.py compares them), each Analysis's rows kept in their order.
order_by_source <- function(rows) {
  if (nrow(rows) < 2) return(rows)
  rows <- rows[order(rows$store_id, rows$release_id, rows$analysis_id, seq_len(nrow(rows)), method = "radix"), ,
               drop = FALSE]
  rownames(rows) <- NULL
  rows
}
