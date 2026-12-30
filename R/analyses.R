# Finding Analyses, and the one owner of Analysis identifiers.
#
# An Analysis is named `<store_id>:<analysis_id>` (its canonical id), or by a bare analysis id, or by
# a legacy OpenGWAS id. `resolve_analysis_ids()` turns what the user typed into canonical ids, with
# the successor warning and the ambiguous, not-found and retired errors. Later tickets that take
# Analyses resolve them through `og_analyses()`, never on their own.

#' Find Analyses
#'
#' Returns Analysis metadata, one row per identifier given, or the whole catalogue.
#'
#' An Analysis is named `<store_id>:<analysis_id>`, such as `OGS-00011:GCST90029007`. A bare
#' `analysis_id`, or an identifier from Legacy OpenGWAS, is accepted where it names exactly one
#' Analysis. The `requested_id` column shows what you asked for and `id` the canonical id.
#'
#' * A legacy identifier whose analysis has a later release is answered by the successor, with a
#'   warning of class `opengwasr_legacy_successor` carrying `requested_id` and `id`.
#' * An identifier that could name more than one Analysis raises `opengwasr_ambiguous_analysis`,
#'   with the candidates in `candidates`.
#' * An identifier that names no Analysis, or one that has been retired, raises
#'   `opengwasr_analysis_not_found` (`opengwasr_analysis_retired` too when retired), the classes of
#'   the API's own codes. The condition carries the identifiers in `ids`, the API's reason for each
#'   where it gave one in `api_reasons` (`NA` otherwise), and, for a retired Analysis, every
#'   successor the API named in `superseded_by`.
#'
#' @section Local Source:
#' A Local Source ([og_local()]) answers from the `analyses.tsv` of each Store Release it holds,
#' and names Analyses the same way. It has no catalogue of Legacy OpenGWAS identifiers: an
#' identifier that isn't `<store_id>:<analysis_id>` and is no `analysis_id` it holds, in any of its
#' Store Releases, raises `opengwasr_legacy_id_local` (with the identifiers in `ids`); translate it
#' once with `og_analyses(og_api(), ids)` and use the `id` that returns.
#'
#' Its rows have every column of the API Source's, in the same order and of the same types, from
#' the Store Release's `analyses.tsv`; `outcome_type` is derived as the catalogue derives it.
#' Columns the catalogue adds are NA locally (`status`, `listed`, `trait_class`,
#' `ancestry_category`, `label_from_source`), as is any column the Store Release has no value for.
#' The other columns of `analyses.tsv` follow, of the types opengwasdb gives them: the counts
#' (`n_hits_5e8`, `n_hits_5e6`, `n_hits_5e4`, `completion_n_imputed_total`,
#' `completion_n_missing_total`, `completion_n_below_floor_total`, `n_missing_se_out_of_range`, `eaf_orientation_n`, `n_loci_5e8`,
#' `n_unclumped_5e8`) integer; `completion_median_pearson_r`, `completion_observed_maf_floor`, `observed_maf_floor`, `eaf_orientation_r` and
#' `original_sd_dispersion` double, as is each `ancestry_prop_<population>` (a proportion, from 0
#' to 1); `eaf_scope`, `completed_against` and `eaf_orientation` text.
#'
#' `effect_unit`, `effect_type`, `effect_exposure`, `effect_exposure_unit` and `effect_derivation` say
#' what the Analysis's effects describe (`vignette("opengwasr")`, "What an effect describes"), and are
#' NA where nothing is recorded.
#'
#' `effect_consistency` is the build's check of each stored z against its source's p-value:
#' `"passed"` or `"skipped"`. A skip says why in `effect_consistency_reason` (`"no_source_p_value"`,
#' `"all_se_from_p_value"`, `"too_few_rows"` or `"joint_test_p_value"`; NA on a pass); a pass carries
#' `effect_consistency_median_abs_delta` and `effect_consistency_median_delta` (double) and
#' `effect_consistency_n` (integer, the source rows compared), which are NA on a skip. A Store Release
#' built before the check has none of these five columns, and they are NA for it.
#'
#' A blank is NA of its column's type, and a column opengwasr doesn't know is text. A value of
#' `analyses.tsv` the catalogue would refuse (a sample size that isn't a whole number, say), or
#' that isn't of its column's type (a count of `1.5`), raises `opengwasr_invalid_analyses`, naming
#' the Store Release, the column (`column`) and the values (`values`).
#'
#' @param src A Source, from [og_api()] or [og_local()].
#' @param ids Analysis identifiers, or `NULL` for the whole catalogue.
#' @param releases Store Releases to use. `NULL` uses the one Store Release each GWAS Store serves,
#'   as does a GWAS Store id such as `"OGS-00011"`. The API doesn't say which Store Release of a GWAS
#'   Store is latest, so if a GWAS Store serves several, opengwasr stops with
#'   `opengwasr_release_selection_required` and lists them: pin one as `"<store_id>/<release_id>"`.
#'   A Local Source holds one Store Release of each GWAS Store, so never asks. A Store Release the
#'   Source doesn't serve or hold raises `opengwasr_release_not_found`.
#' @return A data frame: `requested_id`, `id`, then the API's metadata columns (`store_id`,
#'   `analysis_id`, `analysis_label`, `assigned_ancestry`, `sample_size`, `release_id`, ...).
#' @examples
#' \dontrun{
#' src <- og_api()
#' og_analyses(src, c("OGS-00011:GCST90029007", "ukb-b-19953"))
#' catalogue <- og_analyses(src)
#' }
#' @export
og_analyses <- function(src, ids = NULL, releases = NULL) UseMethod("og_analyses")

#' @export
og_analyses.og_api_source <- function(src, ids = NULL, releases = NULL) {
  check_analysis_ids(ids)
  releases <- resolve_releases(src, releases)
  if (is.null(ids)) return(analyses_catalogue(src, releases))
  analyses_lookup(src, ids, releases)
}

# One route for both Sources, like every other verb: analyses_lookup() and analyses_catalogue()
# read a Local Source's Store Releases themselves.
#' @export
og_analyses.og_local_source <- og_analyses.og_api_source

# Kept: an R argument's type, checked before any request.
check_analysis_ids <- function(ids, call = rlang::caller_env()) {
  if (!is.null(ids) && (!is.character(ids) || anyNA(ids) || any(!nzchar(ids)))) {
    og_abort("`ids` must be a character vector of Analysis identifiers, with no missing values.",
             class = "opengwasr_argument", call = call)
  }
}

# The API's limit on ids in one lookup, and on analyses in one catalogue page.
lookup_limit <- 1000L

analyses_lookup <- function(src, ids, releases, call = rlang::caller_env()) {
  if (length(ids) == 0) return(finish_analyses(analyses_frame(NULL), character()))
  # The engine's lookup (association-query.R), for either Source.
  if (inherits(src, "og_local_source")) return(local_analyses_lookup(src, ids, releases, call))
  chunks <- lapply(dim_chunks(split_dim(length(ids), lookup_limit)), function(at) ids[at])
  resolved <- lapply(chunks, function(chunk) {
    body <- c(list(id = as.list(unique(chunk))), if (!is.null(releases)) list(releases = releases))
    resp <- api_perform(src, "api/gwasinfo", body = body, simplify = TRUE, call = call)
    check_analyses_field(resp, call)
    resolve_analysis_ids(src, chunk, resp)
  })
  raise_analysis_problems(resolved, call)
  for (r in resolved) {
    for (w in r$successors) {
      og_warn(
        c(paste0("`", w$requested_id, "` now points to a later release of that analysis, \"", w$id,
                 "\", whose numbers differ from the ones Legacy OpenGWAS served."),
          i = paste0("Ask for \"", w$id, "\" by name to silence this warning.")),
        class = "opengwasr_legacy_successor", requested_id = w$requested_id, id = w$id, call = call
      )
    }
  }
  bind_frames(lapply(resolved, `[[`, "rows"))
}

# Turn one lookup response into rows for `ids`, in order, plus what went wrong. `resp` is the parsed
# body of POST /api/gwasinfo: `analyses` (one row per Analysis however many ids name it), `opengwas`
# (how each legacy id resolved, or the API's reason it didn't), `retired` and `not_found`.
#
# Kept client-side: the lookup answers 200 and lists these ids rather than refusing them, and a query
# sent with explicit `releases` (as opengwasr always sends) neither refuses an id held by two of them
# (it would read both) nor says an Analysis is retired (ogdb-api `validate_analysis_membership()`).
resolve_analysis_ids <- function(src, ids, resp) {
  analyses <- analyses_frame(resp$analyses)
  canonical <- canonical_ids(analyses)
  legacy <- resp$opengwas
  retired <- resp$retired
  field <- function(df, name) if (is.data.frame(df) && name %in% names(df)) df[[name]] else rep(NA, NROW(df))

  index <- rep(NA_integer_, length(ids))
  unknown <- character()
  api_reasons <- character()
  superseded_by <- list()
  ambiguous <- list()
  successors <- list()
  for (i in seq_along(ids)) {
    id <- ids[[i]]
    hit_retired <- which(field(retired, "id") == id)
    hit_legacy <- which(field(legacy, "id") == id)
    if (length(hit_retired) > 0) {
      # `superseded_by` may be one id or several; keep every one.
      successor <- as.character(unlist(field(retired, "superseded_by")[[hit_retired[[1]]]]))
      unknown <- c(unknown, id)
      superseded_by[[id]] <- api_redact(src, if (length(successor) == 0) NA_character_ else successor)
      next
    }
    candidates <- if (length(hit_legacy) > 0) {
      unlist(legacy$catalog_ids[[hit_legacy[[1]]]])
    } else if (grepl(":", id, fixed = TRUE)) {
      id
    } else {
      canonical[analyses$analysis_id == id]
    }
    candidates <- intersect(candidates, canonical)
    if (length(candidates) == 0) {
      unknown <- c(unknown, id)
      reason <- api_redact(src, field(legacy, "reason")[hit_legacy])
      api_reasons[[id]] <- if (length(reason) == 1) reason else NA_character_
    } else if (length(candidates) > 1) {
      ambiguous[[id]] <- candidates
    } else {
      index[[i]] <- match(candidates, canonical)
      if (length(hit_legacy) > 0 && identical(field(legacy, "match")[[hit_legacy[[1]]]], "successor")) {
        successors[[length(successors) + 1]] <- list(requested_id = id, id = candidates)
      }
    }
  }
  rows <- if (anyNA(index)) analyses_frame(NULL) else finish_analyses(analyses[index, , drop = FALSE], ids)
  list(rows = rows, unknown = unknown, api_reasons = api_reasons, superseded_by = superseded_by,
       ambiguous = ambiguous, successors = successors)
}

# The classes, and `api_error`, are the API's codes for the same answers (`ambiguous_analysis`,
# `analysis_not_found`, `analysis_retired`), so a handler reads them the same way whichever path
# raised them. The message is opengwasr's; the API's own reason, where it gave one, is quoted.
raise_analysis_problems <- function(resolved, call) {
  ambiguous <- do.call(c, lapply(resolved, `[[`, "ambiguous"))
  if (length(ambiguous) > 0) {
    ids <- names(ambiguous)
    og_abort(c("Identifiers that name more than one Analysis:",
               stats::setNames(paste0(ids, ": ", vapply(ambiguous, paste, "", collapse = ", ")), rep("x", length(ids)))),
             class = "opengwasr_ambiguous_analysis", api_error = "ambiguous_analysis", ids = ids,
             candidates = ambiguous, call = call)
  }
  unknown <- unlist(lapply(resolved, `[[`, "unknown"))
  if (length(unknown) > 0) {
    superseded_by <- do.call(c, lapply(resolved, `[[`, "superseded_by"))
    api_reasons <- unlist(lapply(resolved, `[[`, "api_reasons"))[unknown]
    names(api_reasons) <- unknown
    said <- ifelse(unknown %in% names(superseded_by),
                   paste0("retired, superseded by ", vapply(unknown, function(id) paste(superseded_by[[id]] %||% NA, collapse = ", "), "")),
                   api_reasons)
    retired <- length(superseded_by) > 0
    og_abort(c("Identifiers that name no Analysis:",
               stats::setNames(ifelse(is.na(said), unknown, paste0(unknown, ": ", said)), rep("x", length(unknown)))),
             class = c(if (retired) "opengwasr_analysis_retired", "opengwasr_analysis_not_found"),
             api_error = if (retired) "analysis_retired" else "analysis_not_found",
             ids = unknown, api_reasons = api_reasons, superseded_by = superseded_by, call = call)
  }
}

# The catalogue, page by page. The API pages by cursor (`next_after`); a page that has `total` but
# no cursor is followed by `offset`. Rows fewer than `total` at the end are an error, never a
# shorter catalogue.
analyses_catalogue <- function(src, releases, call = rlang::caller_env()) {
  # The engine's catalogue (association-query.R), for either Source.
  if (inherits(src, "og_local_source")) return(local_analyses_catalogue(src, releases, call))
  pages <- list()
  collected <- 0L
  after <- NULL
  total <- NULL
  bar <- NULL
  repeat {
    body <- c(list(limit = lookup_limit),
              if (!is.null(after)) list(after = after) else if (collected > 0) list(offset = collected),
              if (!is.null(releases)) list(releases = releases))
    page <- api_perform(src, "api/gwasinfo", body = body, simplify = TRUE, call = call)
    check_analyses_field(page, call)
    frame <- analyses_frame(page$analyses)
    total <- page$total %||% total
    if (is.null(bar) && progress_enabled() && !is.null(total)) {
      bar <- cli::cli_progress_bar("Reading the catalogue", total = ceiling(total / lookup_limit))
    }
    if (!is.null(bar)) cli::cli_progress_update(id = bar)
    pages[[length(pages) + 1]] <- frame
    collected <- collected + nrow(frame)
    after <- page$next_after
    if (is.null(after) && (nrow(frame) == 0 || is.null(total) || collected >= total)) break
  }
  if (!is.null(bar)) cli::cli_progress_done(id = bar)
  if (!is.null(total) && collected < total) {
    og_abort(
      c("The OpenGWAS API returned fewer Analyses than it reports.",
        x = paste0("Read ", collected, " of ", total, ".")),
      class = "opengwasr_api_error", status = 200L, api_error = NA_character_,
      collected = collected, total = total, call = call
    )
  }
  analyses <- bind_frames(pages)
  finish_analyses(analyses, canonical_ids(analyses))
}

# A successful answer with no `analyses` field is malformed; only an explicit empty list is empty.
check_analyses_field <- function(resp, call) {
  if (!is.list(resp) || !"analyses" %in% names(resp)) {
    og_abort("The OpenGWAS API answered without an `analyses` field.",
             class = "opengwasr_api_error", status = 200L, api_error = NA_character_, call = call)
  }
}

# The qualified ids an `ambiguous_analysis` message names (the API gives them only in `message`).
analysis_candidates <- function(message) {
  regmatches(message, gregexpr("OGS-[0-9]+:[^[:space:],;\"')]+", message))[[1]]
}

analyses_frame <- function(analyses) {
  if (is.data.frame(analyses)) return(analyses)
  data.frame(store_id = character(), analysis_id = character(), stringsAsFactors = FALSE)
}

# Add the canonical `id` (assembled here: rows carry the bare `analysis_id` beside `store_id`) and
# `requested_id`, leading the columns. Both Sources' rows end here, so each column of
# analysis_columns and release_analysis_columns is typed here, by type_analyses().
finish_analyses <- function(analyses, requested) {
  analyses <- type_analyses(analyses)
  analyses$id <- canonical_ids(analyses)
  analyses$requested_id <- as.character(requested)
  analyses <- analyses[, c("requested_id", "id", setdiff(names(analyses), c("requested_id", "id"))), drop = FALSE]
  rownames(analyses) <- NULL
  analyses
}

# Each column of analysis_columns as the catalogue's type, and each of release_analysis_columns (or
# release_analysis_prefixes) as opengwasdb's, whatever the rows hold: the one typing of both Sources' Analysis columns, so a
# column's type never depends on which Analyses were asked for. The API's JSON makes a column null
# in every row logical, and one of whole numbers integer; a Local Source's rows hold
# catalogue_value()'s text and numbers, and NA (logical) where bind_frames() filled a column one
# Store Release lacks. A column in neither table is left as it is: text, from a Local Source.
type_analyses <- function(analyses) {
  as_type <- list(text = as.character, integer = as.integer, count = as.integer, real = as.double,
                  proportion = as.double)
  types <- c(analysis_columns, release_analysis_columns)
  # The effect labels are always columns, NA where the catalogue served predates them, in the place
  # catalogue_release_columns gives them.
  absent <- setdiff(effect_analysis_columns, names(analyses))
  if (length(absent) > 0) {
    first <- match("outcome_type", names(analyses), nomatch = ncol(analyses) + 1L) - 1L
    columns <- append(names(analyses), absent, after = first)
    for (name in absent) analyses[[name]] <- rep(NA_character_, nrow(analyses))
    analyses <- analyses[columns]
  }
  for (name in names(analyses)) {
    type <- if (name %in% names(types)) types[[name]] else release_column_type(name)
    if (!is.na(type)) analyses[[name]] <- as_type[[type]](analyses[[name]])
  }
  analyses
}

# `<store_id>:<analysis_id>` for each row.
canonical_ids <- function(analyses) {
  if (nrow(analyses) == 0) character() else paste0(analyses$store_id, ":", analyses$analysis_id)
}

# Stack data frames (NULL and none: NULL), filling a column one of them lacks with NA.
bind_frames <- function(frames) {
  frames <- Filter(Negate(is.null), frames)
  columns <- unique(unlist(lapply(frames, names)))
  frames <- lapply(frames, function(f) {
    for (name in setdiff(columns, names(f))) f[[name]] <- rep(NA, nrow(f))
    f[columns]
  })
  do.call(rbind, frames)
}

# The Local Source's Analyses ---------------------------------------------------------------------
# A Local Source reads each Store Release's analyses.tsv (ogquery's `analyses_table()`), and names
# and resolves Analyses as the API does. It has no catalogue, so no Legacy OpenGWAS ids, no retired
# Analyses and no successors.

# The Analyses of `releases` (Store Releases as the API takes them), in that order and each
# release's file order, as the API Source's rows (local_analysis_rows()).
local_analyses <- function(src, releases, call = rlang::caller_env()) {
  releases <- local_releases_held(src, releases, call)
  frames <- lapply(releases, function(r) {
    local_analysis_rows(local_reading(local_read_analyses(local_facade(src, r$store_id, call)), call),
                        r$store_id, r$release_id, call)
  })
  if (length(frames) == 0) return(local_analysis_rows(data.frame(analysis_id = character()), character(), character()))
  bind_frames(frames)
}

local_analyses_catalogue <- function(src, releases, call = rlang::caller_env()) {
  analyses <- local_analyses(src, releases, call)
  finish_analyses(analyses, canonical_ids(analyses))
}

# Each of `ids` resolved as resolve_analysis_ids() resolves it on the API, in `releases`: a
# canonical id names the Analysis it spells, a bare analysis_id the one Analysis it names. One that
# names none there is unknown, unless it is a bare id that names nothing in any Store Release the
# Source holds: that is taken for a Legacy OpenGWAS id, which a Local Source can't translate
# (owner's decision, 25 November 2026), and refused, pointing to the API.
local_analyses_lookup <- function(src, ids, releases, call = rlang::caller_env()) {
  releases <- local_releases_held(src, releases, call)
  held <- local_analyses(src, source_releases(src, call), call)
  analyses <- held[release_names(held$store_id, held$release_id) %in%
                     release_names(releases), ,
                   drop = FALSE]
  canonical <- canonical_ids(analyses)
  index <- rep(NA_integer_, length(ids))
  unknown <- legacy <- character()
  ambiguous <- list()
  for (i in seq_along(ids)) {
    id <- ids[[i]]
    qualified <- grepl(":", id, fixed = TRUE)
    candidates <- if (qualified) intersect(id, canonical) else canonical[analyses$analysis_id == id]
    if (length(candidates) == 1) {
      index[[i]] <- match(candidates, canonical)
    } else if (length(candidates) > 1) {
      ambiguous[[id]] <- candidates
    } else if (qualified || id %in% held$analysis_id) {
      unknown <- c(unknown, id)
    } else {
      legacy <- c(legacy, id)
    }
  }
  legacy <- unique(legacy)
  if (length(legacy) > 0) {
    translate <- paste0("og_analyses(og_api(), ", paste(deparse(legacy, width.cutoff = 500L), collapse = ""), ")")
    og_abort(c(paste0(some_ids(legacy, 5, quote = "`"), if (length(legacy) == 1) " names" else " name",
                      " no Analysis here, and a Local Source holds only canonical ids (`<store_id>:<analysis_id>`)",
                      ": it can't translate a Legacy OpenGWAS id."),
               i = paste0("Translate with the API Source, `", translate, "`, then use the `id` it returns.")),
             class = "opengwasr_legacy_id_local", refusal = TRUE, ids = legacy, call = call)
  }
  raise_analysis_problems(list(list(ambiguous = ambiguous, unknown = unique(unknown), api_reasons = character(),
                                    superseded_by = list())), call)
  finish_analyses(analyses[index, , drop = FALSE], ids)
}

# The API Source's Analysis columns after `store_id` and `analysis_id`, in its order
# (fixtures/shapes.json `analysis_row`), and their types: the catalogue's (opengwasdb-stores
# src/analysis_catalog/columns.py ANALYSIS_COLUMNS, at 8928f40d). `release_id` follows them.
analysis_columns <- c(
  status = "text", listed = "integer",
  analysis_label = "text", source_label = "text", source_analysis_id = "text", trait_ontology_id = "text",
  trait_ontology_label = "text", trait_ontology_mapping_method = "text", tissue = "text", context = "text",
  trait_chr = "text", trait_bp = "integer", assigned_ancestry = "text", ancestry_assignment_method = "text",
  source_ancestry_label = "text", sample_size_kind = "text", sample_size_scope = "text", sample_size = "integer",
  n_cases = "integer", n_controls = "integer", stored_effect_scale = "text", original_effect_scale = "text",
  original_sd = "real", original_sd_method = "text", maf_threshold = "real", info_score_threshold = "real",
  license = "text", publication_doi = "text", publication_pmid = "text", consortium = "text",
  first_author = "text",
  outcome_type = "text", trait_class = "text", ancestry_category = "text", label_from_source = "integer"
)

# The columns of analyses.tsv the API Source doesn't return (the catalogue carries none of them:
# opengwasdb-stores src/analysis_catalog/columns.py MANIFEST_COLUMNS, at 8928f40d), and their types:
# opengwasdb's analyses model (opengwasdb/model/analyses.py, at f498e430: the `Analysis` fields
# beyond the catalogue's, STORE_ONLY_COLUMNS with TOP_HIT_COUNT_COLUMNS, EAF_ORIENTATION_COLUMNS
# and CLUMP_COUNT_COLUMNS) and the store-format spec, §7a. Its JSON schema types every column as a
# string, because a TSV cell is text, so the types are the columns' meaning there: a count is a
# non-negative whole number (N_MISSING_SE_OUT_OF_RANGE's NON_NEGATIVE_INTEGER_OR_BLANK); a
# correlation, a median r and a dispersion are numbers; a vocabulary (`eaf_scope`,
# `eaf_orientation`'s EafOrientationOutcome) or a reference name (`completed_against`) is text.
# Blank is none (NA), never 0 (§7a). Any other column is text.
# The completion's MAF floor (`completion_observed_maf_floor`), an observed build's own
# (`observed_maf_floor`) and `completion_n_below_floor_total` are typed from the same spec: the
# floors are frequencies (§7a, §12.2) and the below-floor total a count. No upstream publishes
# these types (ogquery's `analyses_table()` returns strings, the stores' schema types every column
# as text; contract map, "Typing"), so they stay in this table.
release_analysis_columns <- c(
  eaf_scope = "text", original_sd_dispersion = "real", completed_against = "text",
  completion_median_pearson_r = "real", completion_n_imputed_total = "count",
  completion_n_missing_total = "count", completion_observed_maf_floor = "real",
  completion_n_below_floor_total = "count", observed_maf_floor = "real", n_missing_se_out_of_range = "count",
  eaf_orientation = "text", eaf_orientation_r = "real", eaf_orientation_n = "count",
  n_hits_5e8 = "count", n_hits_5e6 = "count", n_hits_5e4 = "count",
  n_loci_5e8 = "count", n_unclumped_5e8 = "count",
  effect_consistency = "text", effect_consistency_reason = "text",
  effect_consistency_median_abs_delta = "real", effect_consistency_median_delta = "real",
  effect_consistency_n = "count",
  effect_unit = "text", effect_type = "text", effect_exposure = "text", effect_exposure_unit = "text",
  effect_derivation = "text"
)

# The release-only columns the API's catalogue serves too (opengwasdb-stores#616, and the effect
# labels of its ADR 0047), between
# `first_author` and `outcome_type` in its rows. A Local Source gives them the same place, and NA when
# a Store Release's analyses.tsv lacks one, so the two Sources' columns agree in names and order. The
# other release-only columns follow `release_id`, and `n_hits_5e8`, `n_hits_5e6` and `n_hits_5e4` are
# a Local Source's alone (the API sends none).
catalogue_release_columns <- c("completion_observed_maf_floor", "completion_n_below_floor_total",
                               "observed_maf_floor", "n_loci_5e8", "n_unclumped_5e8",
                               "effect_unit", "effect_type", "effect_exposure", "effect_exposure_unit",
                               "effect_derivation")

# What an Analysis's effects describe (vignette: What an effect describes).
effect_analysis_columns <- c("effect_unit", "effect_type", "effect_exposure", "effect_exposure_unit", "effect_derivation")

# The release-only columns named by a prefix, and their type: `ancestry_prop_<population>`, one per
# reference population (analyses.py ANCESTRY_PROP_PREFIX; `Analysis.ancestry_prop`, "{population:
# proportion}"; spec §7a), each a proportion, a number in [0, 1].
release_analysis_prefixes <- c(ancestry_prop_ = "proportion")

# A release-only column's type: release_analysis_columns', or its prefix's; NA for a column
# opengwasr doesn't know, which stays text.
release_column_type <- function(name) {
  if (name %in% names(release_analysis_columns)) return(release_analysis_columns[[name]])
  hit <- startsWith(name, names(release_analysis_prefixes))
  if (any(hit)) release_analysis_prefixes[[which(hit)[[1]]]] else NA_character_
}

# The columns the catalogue makes rather than reads from analyses.tsv: NA locally, except
# `outcome_type`, derived as the catalogue derives it (analysis_outcome_type()).
catalogue_made <- c("status", "listed", "outcome_type", "trait_class", "ancestry_category", "label_from_source")

# One Store Release's analyses.tsv (all text, "" for none) as the API Source's rows: `store_id`,
# `analysis_id`, every column of analysis_columns, typed as the catalogue types it (empty is NA,
# never 0 or ""), and `release_id`; then the file's other columns (empty as NA), each of
# release_analysis_columns or release_analysis_prefixes parsed as its type, any other as text, so two Store Releases' rows always
# bind. ogquery's `analysis_index` is the file's row number, not metadata.
local_analysis_rows <- function(table, store_id, release_id, call = rlang::caller_env()) {
  n <- nrow(table)
  rows <- data.frame(store_id = rep(store_id, n), analysis_id = as.character(table$analysis_id),
                     stringsAsFactors = FALSE)
  for (name in names(analysis_columns)) {
    type <- analysis_columns[[name]]
    cell <- if (name %in% names(table) && !name %in% catalogue_made) trimws(table[[name]]) else rep("", n)
    rows[[name]] <- catalogue_value(cell, name, type, store_id, release_id, call)
  }
  rows$outcome_type <- analysis_outcome_type(rows$stored_effect_scale, rows$sample_size_kind)
  rows$release_id <- rep(release_id, n)
  for (name in catalogue_release_columns) {
    cell <- if (name %in% names(table)) trimws(table[[name]]) else rep("", n)
    rows[[name]] <- catalogue_value(cell, name, release_analysis_columns[[name]], store_id, release_id, call)
  }
  before <- match("outcome_type", names(rows))
  rows <- rows[c(names(rows)[seq_len(before - 1)], catalogue_release_columns,
                 setdiff(names(rows)[-seq_len(before - 1)], catalogue_release_columns))]
  for (name in setdiff(names(table), c("analysis_index", names(rows)))) {
    type <- release_column_type(name)
    if (!is.na(type)) {
      rows[[name]] <- catalogue_value(trimws(table[[name]]), name, type, store_id, release_id, call)
      next
    }
    cell <- as.character(table[[name]])
    cell[!nzchar(trimws(cell))] <- NA
    rows[[name]] <- cell
  }
  rows
}

# A column's cells parsed as the catalogue parses them (policy.py `_typed()`): empty is NA;
# `maf_threshold` and `info_score_threshold` read "NaN" as none (NAN_IS_ABSENT); a number column's
# cells are numbers. A value the catalogue refuses (a number that isn't finite, an integer that
# isn't a whole number, or one R can't hold) is refused too: the catalogue would never serve it,
# and opengwasr never rounds one. A release-only column (release_analysis_columns) is parsed the
# same way, by opengwasdb's type, a count being a whole number that isn't negative and a proportion
# a number in [0, 1]; opengwasdb
# writes a number that isn't finite as blank, so "NaN" there is refused. finish_analyses() types
# them (type_analyses()).
catalogue_value <- function(cell, name, type, store_id, release_id, call) {
  cell[!nzchar(cell) | (name %in% c("maf_threshold", "info_score_threshold") & cell %in% "NaN")] <- NA
  if (type == "text") return(cell)
  number <- suppressWarnings(as.numeric(cell))
  whole <- type %in% c("integer", "count")
  bad <- !is.na(cell) & (is.na(number) | !is.finite(number) |
                           (whole & (number != round(number) | abs(number) > .Machine$integer.max)) |
                           (type == "count" & number < 0) |
                           (type == "proportion" & (number < 0 | number > 1)))
  if (any(bad)) {
    catalogue <- name %in% names(analysis_columns)
    og_abort(c(paste0("Store Release ", release_names(store_id, release_id), " has a `", name, "` in its analyses.tsv that isn't ",
                      switch(type, integer = "a whole number", count = "a count (a whole number, 0 or more)",
                             proportion = "a proportion (a number from 0 to 1)", "a finite number"), ": ",
                      some_ids(unique(cell[bad]), 5, quote = "\""), "."),
               i = paste(if (catalogue) "The catalogue refuses such a value, so the API would never serve it." else
                           "opengwasdb's store format never writes such a value there.",
                         "Ask the Store Release's publisher.")),
             class = "opengwasr_invalid_analyses", store_id = store_id, release_id = release_id, column = name,
             values = unique(cell[bad]), call = call)
  }
  number
}

# An Analysis's outcome type as the catalogue derives it, which the API Source returns and
# `original_units` reads: opengwasdb-stores src/analysis_catalog/policy.py `outcome_type()` (at
# 8928f40d). "binary" when `sample_size_kind` is "case_control" or `stored_effect_scale` is
# "log_or"; "continuous" for "sd" with any other sample size kind (opengwasdb's SampleSizeKind,
# opengwasdb/model/enums.py at 58661470: total, effective and variant_level); NA for every other
# pair, a blank included.
analysis_outcome_type <- function(stored_effect_scale, sample_size_kind) {
  if (length(stored_effect_scale) == 0) return(character())
  ifelse(sample_size_kind %in% "case_control" | stored_effect_scale %in% "log_or", "binary",
         ifelse(stored_effect_scale %in% "sd" & sample_size_kind %in% c("total", "effective", "variant_level"),
                "continuous", NA_character_))
}
