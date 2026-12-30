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
#' On the API Source (`og_api()`) the Data API sends the subset's statistics as columns and its
#' variant identities once per Store Release. The answer has the same rows and columns as a Local
#' Source's, except that the lean payload carries no `beta` or `pval`, so those are `NA`. Call
#' [og_statistics()] to fill them from `z` and `se` with ogquery's own derivation.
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

#' @export
og_variant_subset.og_api_source <- function(src, analyses, subset, observed_only = FALSE,
                                            original_units = FALSE, releases = NULL) {
  check_subset_name(subset)
  api_subset_query(src, analyses, subset, observed_only, original_units, releases)
}

# The API's compact column result (ogdb-api subsets.py and query_operations.py `_subset`, b1cd167):
# one Analysis's statistics Job and one identities Job per Store Release, all in the same query plan
# so og_submit() collects the very same answer. The scope, request body, Jobs, shaping, ordering and
# provenance are the Association engine's owners; only the column-chunk join is specific to this query.
api_subset_query <- function(src, analyses, subset, observed_only, original_units, releases) {
  method <- parent.frame()
  fn <- sys.function(sys.parent())
  engine_query(src, method, fn, function(deadline) {
    check_query_arguments(analyses, observed_only, original_units, method)
    limits <- job_limits()
    scope <- query_scope(src, analyses, resolve_releases(src, releases, method),
                         original_units, limits, method)
    releases <- scope$releases
    info <- scope$info
    contributions <- list(scope = scope)
    contributions$scope$dim <- scope$split(1L)
    pieces <- split_pieces(list(scope = contributions$scope$dim))
    statistics <- lapply(pieces, function(piece) {
      list(path = "api/associations/analysis",
           body = request_body(contributions, piece, list(indexed_subset = subset), observed_only))
    })
    # Identities come once per Store Release, not once per Analysis. Put them first: the generated
    # answer's last request is then the statistics whose independent ogquery resolution is its oracle.
    keys <- vapply(statistics, function(r) release_names(r$body$releases), "")
    first <- which(!duplicated(keys))
    identities <- lapply(statistics[first], function(r) {
      list(path = "api/variants/subset",
           body = list(indexed_subset = subset, releases = r$body$releases))
    })
    requests <- c(identities, statistics)
    list(requests = requests, releases = releases, finish = function(results) {
      found_identities <- results[seq_along(identities)]
      found_statistics <- results[length(identities) + seq_along(statistics)]
      identity_at <- match(keys, keys[first])
      # Each Store Release's identities are decoded once, then joined to every Analysis of it.
      decoded <- lapply(found_identities, api_subset_identities, call = method)
      for (i in seq_along(found_statistics)) {
        found_statistics[[i]]$rows <- api_subset_rows(
          found_statistics[[i]], decoded[[identity_at[[i]]]], info, method)
      }
      # The identities Jobs produced no Association rows of their own, but stay in provenance.
      for (i in seq_along(found_identities)) found_identities[[i]]$rows <- data.frame()
      results <- c(found_identities, found_statistics)
      jobs <- job_counts(results, FALSE, method)
      rows <- result_rows(found_statistics)
      shaped <- shape_associations(rows, info, original_units, method)
      # Even one Analysis has an identities Job beside it: this also puts one subset in genome order.
      shaped <- merge_jobs(src, shaped, "genome", method)
      inform_effects_differ(shaped)
      list(value = shaped, jobs = jobs)
    })
  })
}

# One Analysis's statistics joined to its subset's identities by subset position. A null `imputed`
# is a position the Analysis holds no Association for, which the Local Source doesn't return; TRUE
# and FALSE are the Association Status vocabulary's imputed and observed. beta and pval are the two
# fields the lean payload doesn't send: NA here, optionally filled by the user's og_statistics().
api_subset_rows <- function(statistics, identity, analyses, call) {
  metadata <- statistics$job$metadata
  n <- as.integer(metadata$n_variants)
  columns <- as.character(unlist(metadata$columns))
  stats <- api_column_chunks(statistics$rows, columns, n, statistics$job$job_id, call)
  if (!identical(metadata$subset_digest, identity$digest) ||
      !identical(stats$.subset_position, identity$columns$.subset_position)) {
    job_invalid("Its statistics and variant identities don't describe the same Indexed Variant Subset.",
                statistics$job$job_id, call)
  }
  keep <- !is.na(stats$imputed)
  stats <- stats[keep, , drop = FALSE]
  identity <- identity$columns[keep, , drop = FALSE]
  rows <- identity[c("cpra", "chromosome", "position", "ref", "alt", "rsid")]
  rows[setdiff(columns, "imputed")] <- stats[setdiff(columns, "imputed")]
  # Metadata is repeated to the row count, so an Analysis with no Association at the subset (or
  # none observed) is a zero-row frame of the same columns, as on the Local Source.
  repeated <- function(x) rep(as.character(x), length.out = nrow(rows))
  rows$store_id <- repeated(metadata$store_id)
  rows$release_id <- repeated(metadata$release_id)
  rows$analysis_id <- repeated(metadata$analysis_id)
  at <- match(canonical_ids(rows), analyses$id)
  rows$analysis_label <- analyses$analysis_label[at]
  rows$association_status <- as.character(ifelse(stats$imputed, "imputed", "observed"))
  rows$beta <- rep(NA_real_, nrow(rows))
  rows$pval <- rep(NA_real_, nrow(rows))
  rownames(rows) <- NULL
  rows
}

# A Store Release's subset identities, decoded once: the columns and the digest they describe.
api_subset_identities <- function(identities, call = rlang::caller_env()) {
  metadata <- identities$job$metadata
  columns <- as.character(unlist(metadata$columns))
  list(columns = api_column_chunks(identities$rows, columns, as.integer(metadata$n_variants),
                                   identities$job$job_id, call),
       digest = metadata$subset_digest)
}

# Compact column chunks as one row per subset position, checking the Job protocol before joining.
# jsonlite reads each array member as a list column; null cells are NA of the column's type.
api_column_chunks <- function(chunks, columns, n, job_id, call) {
  if (is.null(chunks$offset) || is.null(columns) || is.na(n) || any(!columns %in% names(chunks))) {
    job_invalid("A compact column result is missing its offsets or declared columns.", job_id, call)
  }
  lengths <- vapply(chunks[[columns[[1]]]], length, 0L)
  if (length(lengths) == 0 || any(lengths < 1)) {
    job_invalid("A compact column result has an empty column chunk.", job_id, call)
  }
  for (name in columns) {
    if (!identical(vapply(chunks[[name]], length, 0L), lengths)) {
      job_invalid("A compact column result's columns have different lengths.", job_id, call)
    }
  }
  out <- lapply(seq_len(nrow(chunks)), function(i) {
    values <- lapply(columns, function(name) chunks[[name]][[i]])
    names(values) <- columns
    values$.subset_position <- chunks$offset[[i]] + seq_len(lengths[[i]]) - 1L
    as.data.frame(values, stringsAsFactors = FALSE, optional = TRUE)
  })
  out <- bind_frames(out)
  expected <- seq_len(n) - 1L
  if (nrow(out) != n || any(out$.subset_position != expected)) {
    job_invalid("A compact column result's offsets don't cover every subset position exactly once.",
                job_id, call)
  }
  out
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
                                                     indexed_subset = subset), call,
                           store_id = release$store_id),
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
