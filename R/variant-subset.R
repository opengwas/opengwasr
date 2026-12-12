#' An Analysis's Associations at an Indexed Variant Subset, such as HapMap3
#'
#' A GWAS Store can hold an **Indexed Variant Subset**: every Analysis's Associations at a standard
#' set of variants, such as the roughly 1.2 million HapMap3 variants that LD score regression
#' reads, stored so that one Analysis's can be read quickly. `og_variant_subset()` returns them,
#' one row per variant of the subset that the Analysis holds, with the columns of
#' [og_associations()] and the rows in its order. See `vignette("large-queries-and-jobs")`.
#'
#' On a Local Source (`og_local()`) the Store Release answers from its named subset: a Dense Store
#' Release, or a Hybrid one through its Dense Component. Each Analysis is read as its own Job, so
#' several Analyses run as several Jobs. The subset's name is in [og_provenance()].
#'
#' A subset the Store Release doesn't index, and any subset of a Ragged Store Release, which
#' carries none, is refused, with class `opengwasr_indexed_subset_unavailable`, a kind of
#' `opengwasr_refusal`. The subsets the Store Release does index are in `e$indexed_subsets`.
#'
#' On the API Source (`og_api()`) this isn't available yet: the Data API's answer for a subset
#' (ogdb-api#254) doesn't yet carry every statistic of an Association, and opengwasr doesn't
#' compute them. It stops with an error naming ogdb-api#254.
#'
#' @param src A Source from [og_api()] or [og_local()].
#' @param analyses Analysis identifiers, such as `"OGS-00013:GCST90475090"`.
#' @param subset The name of the Indexed Variant Subset, such as `"hm3"`.
#' @inheritParams og_associations
#' @return A data frame with the columns of [og_associations()] and [og_provenance()] attached.
#' @examples
#' \dontrun{
#' src <- og_local("/data/opengwas/OGS-00013")
#' hm3 <- og_variant_subset(src, "OGS-00013:GCST90475090", subset = "hm3")
#' }
#' @export
og_variant_subset <- function(src, analyses, subset, observed_only = FALSE, original_units = FALSE,
                              releases = NULL) {
  UseMethod("og_variant_subset")
}

#' @export
og_variant_subset.og_local_source <- function(src, analyses, subset, observed_only = FALSE,
                                              original_units = FALSE, releases = NULL) {
  check_subset_name(subset)
  association_query(src, "api/associations/analysis", analyses, observed_only, original_units, releases,
                    body = list(indexed_subset = subset), analyses_per_job = 1L)
}

# The Data API's subset statistics carry `z`, `se`, `eaf`, `imputed` and `n`, with no `beta`,
# `pval`, `r2_pred` or `effective_n` (ogdb-api#254), so the standard row can't be built from them
# without computing statistics here, which opengwasr never does (CONTRIBUTING.md, "opengwasr is
# thin"). Refused until the API serves them.
#' @export
og_variant_subset.og_api_source <- function(src, analyses, subset, observed_only = FALSE,
                                            original_units = FALSE, releases = NULL) {
  check_subset_name(subset)
  stop("`og_variant_subset()` isn't available on the API Source yet: the Data API's answer for an Indexed ",
       "Variant Subset carries no `beta`, `pval`, `r2_pred` or `effective_n` (ogdb-api#254), and opengwasr ",
       "doesn't compute them. Use a Local Source, `og_local()`.", call. = FALSE)
}

#' @exportS3Method og_variant_subset default
#' @noRd
og_variant_subset.default <- source_not_given

# Kept: an R argument's type; the subset's name is otherwise the Store Release's say.
check_subset_name <- function(subset, call = rlang::caller_env(2)) {
  if (!is.character(subset) || length(subset) != 1 || is.na(subset) || !nzchar(subset)) {
    og_abort("`subset` must be the name of an Indexed Variant Subset, such as \"hm3\".",
             class = "opengwasr_argument", call = call)
  }
}

# The Local Source's answer (the `api/associations/analysis` endpoint with `indexed_subset`, as the
# API takes it): ogquery's `analysis(analysis_id, indexed_subset = )` of each Analysis the Store
# Release holds, from its Dense Layout, or a Hybrid's Dense Component. Each Analysis's rows are
# resolved as every other read's (local_resolve_rows()). One Job is one Analysis of one Store Release, whose rows ogquery emits in genome order, each once, so no further ordering or de-duplication is done here; the engine orders the rows of several Jobs.
local_subset_rows <- function(src, body, releases, call) {
  subset <- body$indexed_subset
  if (is.null(subset)) {
    og_abort(c("A Local Source answers `api/associations/analysis` only for an Indexed Variant Subset.",
               i = "This is a bug in opengwasr."), class = "opengwasr_internal", call = call)
  }
  local_require_associations(src, releases, call)
  ogquery <- local_ogquery(call)
  rows <- local_release_rows(src, releases, call, function(facade, release) {
    here <- analyses_held_here(facade, body$analyses, release$store_id)
    found <- lapply(as.list(here$analysis_id), function(analysis_id) {
      record <- local_read_subset(facade, analysis_id, subset, body$observed_only, src, release, call)
      local_resolve_rows(ogquery, facade, record)
    })
    found <- Filter(function(rows) !is.null(rows) && nrow(rows) > 0, found)
    if (length(found) > 0) bind_frames(found)
  })
  list(rows = rows)
}

# One Analysis's Associations at the subset, as ogquery reads them. ogquery refuses a subset the
# release doesn't have, a name no subset can have, and any subset of a Ragged layout
# (`IndexedSubsetError` and its kinds); each is refused as `opengwasr_indexed_subset_unavailable`,
# naming the subsets the release does index. A stale or corrupt subset is a problem with the Store
# Release, not an absent subset, and is left to surface as ogquery's own error.
local_read_subset <- function(facade, analysis_id, subset, observed_only, src, release, call) {
  tryCatch(
    local_read_associations(facade, "analysis", list(analysis_id, observed_only = observed_only,
                                                     indexed_subset = subset), call),
    ogquery.indexed.IndexedSubsetStaleError = function(e) local_subset_unreadable(e, src, release, call),
    ogquery.indexed.IndexedSubsetError = function(e) {
      held <- as.character(unlist(reticulate::import("ogquery.indexed")$list_indexed_subsets(
        local_release_path(src, release$store_id, call))))
      ragged <- inherits(e, "ogquery.indexed.IndexedSubsetLayoutError")
      # Only absence (a name the release doesn't index, or that no subset can have) and a Layout that
      # carries none are "unavailable"; a subset the release does list but ogquery can't read is a
      # problem with the Store Release.
      if (!ragged && subset %in% held) local_subset_unreadable(e, src, release, call)
      name <- release_names(release$store_id, release$release_id)
      og_abort(c(paste0(name, if (ragged) " has a Ragged Layout, which carries no Indexed Variant Subset."
                              else paste0(" has no Indexed Variant Subset \"", subset, "\".")),
                 i = if (length(held) > 0) paste0("It indexes: ", paste0("\"", held, "\"", collapse = ", "), ".")
                     else "It indexes none."),
               class = "opengwasr_indexed_subset_unavailable", refusal = TRUE, indexed_subsets = held, call = call)
    }
  )
}

# A subset the Store Release lists but ogquery can't read (corrupt, stale or incomplete): the Store
# Release is unreadable, with ogquery's diagnostic kept.
local_subset_unreadable <- function(e, src, release, call) {
  path <- local_release_path(src, release$store_id, call)
  og_abort(c(paste0(release_names(release$store_id, release$release_id), " has an Indexed Variant Subset that ogquery can't read."),
             x = conditionMessage(e)),
           class = "opengwasr_not_store_release", paths = path, reasons = conditionMessage(e), call = call)
}
