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
#' compute them. It is refused, with class `opengwasr_upstream_gap`.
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
  og_abort(c("`og_variant_subset()` isn't available on the API Source yet.",
             x = paste0("The Data API's answer for an Indexed Variant Subset carries no `beta`, `pval`, `r2_pred` or ",
                        "`effective_n` yet (ogdb-api#254), and opengwasr doesn't compute them."),
             i = "Use a Local Source, `og_local()`, over a downloaded Store Release that carries the subset."),
           class = "opengwasr_upstream_gap", refusal = TRUE, upstream = "ogdb-api#254")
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
# resolved as every other read's (local_resolve_rows()), and put in the API's order.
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
  list(rows = local_source_order(ogquery, local_distinct_rows(rows, call)))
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
    ogquery.indexed.IndexedSubsetStaleError = function(e) stop(e),
    ogquery.indexed.IndexedSubsetError = function(e) {
      held <- as.character(unlist(reticulate::import("ogquery.indexed")$list_indexed_subsets(
        local_release_path(src, release$store_id, call))))
      name <- release_names(release$store_id, release$release_id)
      ragged <- inherits(e, "ogquery.indexed.IndexedSubsetLayoutError")
      og_abort(c(paste0(name, if (ragged) " has a Ragged Layout, which carries no Indexed Variant Subset."
                              else paste0(" has no Indexed Variant Subset \"", subset, "\".")),
                 i = if (length(held) > 0) paste0("It indexes: ", paste0("\"", held, "\"", collapse = ", "), ".")
                     else "It indexes none."),
               class = "opengwasr_indexed_subset_unavailable", refusal = TRUE, indexed_subsets = held,
               subset = subset, call = call, parent = NULL)
    }
  )
}
