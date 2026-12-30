#' Top hits of Analyses
#'
#' Returns each Analysis's Associations at or below a p-value `threshold`, strongest first, up to
#' `limit` per Analysis. The query runs as a Job on the API, and `og_tophits()` waits for it (see
#' `vignette("large-queries-and-jobs")`).
#'
#' By default (`clump = TRUE`) each Analysis's top hits come from its Store Release's stored
#' Clumps where their configuration answers the request, and are clumped on the API otherwise
#' (see `vignette("ld")`). Every top hit at `threshold` is considered and `limit` caps the index
#' variants. With no Source LD resource, the request sends `clump: {}`: the API makes that choice
#' per Analysis and applies its own defaults. A user `r2` or `kb`, or the Source's LD resource, is
#' sent as given; an exact recorded configuration can still read stored Clumps. Clumping on the fly
#' uses the Source's resource or each Analysis's Assigned Ancestry default. An uncovered Analysis
#' whose ancestry has no served resource is refused by the API (`opengwasr_ld_ancestry_unserved`,
#' also `opengwasr_ld_unmatched`), with its `analyses` and advice to give the Source an `ld`.
#' `clump_r2` and `clump_kb` report what was used. A request the LD resource can't answer exactly
#' is refused (`opengwasr_ld_refusal`). Top hits absent or ambiguous in the LD resource are left
#' out, with one `opengwasr_clump_absent` warning whose `counts` gives `absent` and `ambiguous`
#' per Analysis; `imputed` and `not_clumped` are reported separately, not counted as dropped.
#' Clumped rows add `clump_ld`, `clump_ld_choice`, `clump_r2`, `clump_kb` and `clump_size`.
#' `og_provenance(x)$clump` has each Analysis's counts, resource, settings and `"stored"` or
#' `"computed"` origin; `og_provenance(x)$clump_metadata` keeps the job-wide source, configurations
#' and stored-release details. Pass `clump = FALSE` for every top hit.
#'
#' The LD is the Source's LD resource (`og_api(ld = )`, `og_local(ld = )`, `og_local(bfile = )`), and
#' nothing else: for other LD, pass another Source, such as `og_api(inherit = src, ld = "EUR")`. A
#' Local Source answers as the API does, through the same Store Reader (`ogquery.clumped`): its stored Clumps where they
#' answer (with no LD resource, or with the recorded one), and with its LD Store on the fly otherwise.
#' With none, the Analyses its stored Clumps don't answer (one the Store Release didn't clump, or a
#' request other than the recorded `r2` and `kb`) are refused before anything is read, all of them
#' together, with the API Source's class, `opengwasr_ld_ancestry_unserved` (and `opengwasr_ld_resource_required`), naming
#' them in `analyses` and offering `clump = FALSE`. An LD-only Local Source (`og_local(bfile = )`
#' with no `gwas`) holds no Associations, so it is refused (`opengwasr_gwas_store_required`).
#'
#' With a PLINK Reference as a Local Source's LD resource (`og_local(gwas = , bfile = )`) the
#' clumping is local: each Analysis's
#' top hits are fetched unclumped (up to the API's most, 10,000), matched to the reference by rsID
#' (those not in it are left out, with a message) and clumped by PLINK (whose LD isn't adjusted for
#' principal components: a warning of class `opengwasr_plink_unadjusted` says so, once per PLINK
#' Reference in a session), and `limit` is then applied
#' to its index variants. If the API cut an Analysis's top hits off at 10,000, you get an
#' `opengwasr_truncated` warning that clumping saw only the strongest; clumping on the server (an
#' API Source's LD Store) has no such cap. `og_provenance(x)$clump` names the reference's path and the `r2`
#' and `kb`.
#'
#' The columns are those the vignette section "What the columns mean" lists: the Analysis `id`, the variant (`cpra`, `chromosome`, `position`, `ref`, `alt` and `rsid`), `eaf`, `beta`, `se`, `z` and `pval`, all for ALT, `effect_scale`
#' (`"sd"`, `"log_or"`, `"log_hazard"` or `"source_units"` from the Analysis's stored effect scale, or
#' `"original"` with `original_units = TRUE`), `effect_unit` (the unit, for `"source_units"`),
#' `effect_type` and `effect_exposure` (NA where not recorded), `n`, `sample_size_kind`, `ncase` and `ncontrol`, `r2_pred` and `effective_n` (NA unless Imputed), `association_status` and
#' the `store_id` and `release_id` each Association came from. `n` is the Association's own sample size
#' where the API sends one, otherwise the Analysis's `sample_size`; the other three describe the Analysis. `pval` underflows to 0 when `|z|` is
#' above about 38.5; `z` stays exact, so rank the strongest signals by `abs(z)`.
#'
#' When the Analyses returned don't all have the same `effect_scale`, `effect_unit` and
#' `effect_type`, one message of class `opengwasr_effects_differ` says so, with the number of
#' Analyses of each in `counts`: compare `z` or `pval` between them, not `beta`. No row is left out.
#'
#' One Job takes at most 100 Analyses from 10 GWAS Stores, and at most 100,000 rows (`limit` times its
#' Analyses). A larger request is split into several Jobs,
#' run a few at a time (`og_api(max_in_flight = )`) and put back together: you get the rows an unsplit
#' request would give, with every Job in [og_provenance()]. The rows come in the API's order, whether
#' one Job or several answered: by GWAS Store, Store Release and Analysis, and each Analysis's
#' strongest first (ties in genome order).
#' `limit` applies to each Analysis, so splitting never changes it. A request the API refuses as too
#' costly (`opengwasr_request_too_large`) is never split to get round that.
#'
#' When `limit` cuts any Analysis's top hits off, you get a warning of class
#' `opengwasr_truncated`, and [og_provenance()] has `truncated = TRUE`.
#'
#' @param src A Source, from [og_api()] or [og_local()].
#' @param analyses Analysis identifiers (see [og_analyses()]).
#' @param threshold The largest p-value to return. Each GWAS Store indexes `5e-8`, `5e-6` and
#'   `5e-4` and refuses a looser one (`opengwasr_unsupported_threshold`).
#' @param limit The most top hits to return per Analysis, at most 10,000.
#' @param observed_only Leave out Imputed Associations.
#' @param clump Clump the top hits to one per independent signal.
#' @param r2,kb The r² above which a top hit joins an index variant's clump, and the window in
#'   kilobases; `NULL` for the recorded Clumps' or LD resource's own (each chromosome's `t_far`;
#'   the Store Release's recorded window, else 8,000 kb, capped at its far reach). Only settings
#'   given are sent. Required with a PLINK Reference. Only with
#'   `clump = TRUE`.
#' @param original_units Give `beta` and `se` in the trait's original units: Analyses stored per SD are
#'   multiplied by their recorded phenotype SD (`original_sd`), and log-odds Analyses are unchanged. It
#'   refuses, with class `opengwasr_original_units_unavailable` and before any query runs, when an
#'   Analysis is stored per SD and isn't a continuous trait with an `original_sd`; `ids` and `reason`
#'   on the error say which and why.
#' @param releases Store Releases to use, as in [og_analyses()].
#' @return A data frame with the columns above and [og_provenance()] attached.
#' @examples
#' \dontrun{
#' src <- og_api()
#' top <- og_tophits(src, "OGS-00011:GCST003116", clump = FALSE, limit = 10)
#' og_provenance(top)
#' }
#' @export
og_tophits <- function(src, analyses, threshold = 5e-8, limit = 1000, observed_only = FALSE,
                       clump = TRUE, r2 = NULL, kb = NULL, original_units = FALSE, releases = NULL) {
  UseMethod("og_tophits")
}

#' @export
og_tophits.og_api_source <- function(src, analyses, threshold = 5e-8, limit = 1000,
                                     observed_only = FALSE, clump = TRUE, r2 = NULL, kb = NULL,
                                     original_units = FALSE, releases = NULL) {
  check_tophits_arguments(src, threshold, limit, clump, r2, kb)
  # `limit` applies to each Analysis, so no split changes it; a Job's rows (`limit` x Analyses) must
  # fit the row cap. Clumping (R/clump.R) sets its own Jobs, fetch size and truncation message.
  association_query(src, "api/tophits", analyses, observed_only, original_units, releases,
                    body = list(threshold = threshold, limit = as.integer(limit)),
                    analyses_per_job = tophits_analyses_per_job(limit), order = "strength",
                    truncated = function(ids) truncated_message(analyses_who(ids), limit, "top hits", threshold),
                    spec = list(clump = if (clump) list(r2 = r2, kb = kb, limit = limit, threshold = threshold)))
}

# A Local Source reads stored Clumps and clumps on the fly with its LD Store as the API does
# (R/local-clump.R), or with its PLINK Reference on this machine. The same method: the engine reads
# the call from the frame UseMethod() dispatched to.
#' @export
og_tophits.og_local_source <- og_tophits.og_api_source

# Kept: R argument types and shapes, and `limit`'s range, which the splitter needs to size Jobs.
# Which thresholds are allowed is the API's to say (`opengwasr_unsupported_threshold`, or
# `opengwasr_invalid_query` outside 0 to 1).
check_tophits_arguments <- function(src, threshold, limit, clump, r2, kb, call = rlang::caller_env()) {
  bad <- function(what) og_abort(what, class = "opengwasr_argument", call = call)
  # An LD-only Local Source holds no top hits: refused before anything about clumping.
  check_gwas_source(src, call)
  check_threshold_limit(threshold, limit, call)
  if (limit < 1 || limit > max_tophits_per_analysis) {
    bad(paste0("`limit` must be one whole number from 1 to ", big_number(max_tophits_per_analysis), "."))
  }
  if (!is_flag(clump)) bad("`clump` must be `TRUE` or `FALSE`.")
  if (!clump && (!is.null(r2) || !is.null(kb))) {
    bad("`r2` and `kb` only apply with `clump = TRUE`.")
  }
  check_clump_settings(r2, kb, call)
  # The LD clumping uses, the Source's, is known now: a PLINK Reference without `r2` and `kb` is
  # refused before anything is read.
  if (clump) check_plink_settings(ld_resource(src, call, clumping = TRUE)$ld, r2, kb, call)
}

# Kept: the R types of `threshold` and `limit` (shared by og_tophits() and og_phewas()); their
# ranges are the API's to check.
check_threshold_limit <- function(threshold, limit, call = rlang::caller_env()) {
  bad <- function(what) og_abort(what, class = "opengwasr_argument", call = call)
  if (!is.numeric(threshold) || length(threshold) != 1 || is.na(threshold)) bad("`threshold` must be one number.")
  if (!is.numeric(limit) || length(limit) != 1 || is.na(limit) || limit != round(limit)) {
    bad("`limit` must be one whole number.")
  }
}

# What every `opengwasr_truncated` warning says: `who` has more than `limit` `what` at p <= `threshold`,
# then `cut` (what was kept) and `advice`.
truncated_message <- function(who, limit, what, threshold, cut = NULL, advice = raise_limit(limit)) {
  cut <- cut %||% paste0("; only the strongest ", big_number(limit), " were returned")
  c(paste0(who, " has more than ", big_number(limit), " ", what, " at p <= ", format(threshold), cut, "."),
    i = advice)
}

raise_limit <- function(limit, most = max_tophits_per_analysis) {
  if (limit < most) paste0("Raise `limit` (at most ", big_number(most), ") for more.")
}

analyses_who <- function(ids) if (length(ids) == 1) ids else paste0("At least one of the ", length(ids), " Analyses")
