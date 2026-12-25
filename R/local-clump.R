# Clumped top hits on a Local Source (#61; ADR 0006, clarification of 9 December 2026): the
# `api/tophits` request with `clump`, answered as the Data API answers it, so the clumping
# contribution's `finish` (R/clump.R) reads the same rows and metadata from either Source.
#
# ogquery answers it, as it answers the Data API (`ogquery.clumped`, ogquery#84): `plan` decides,
# for each Analysis, whether its Store Release's stored Clumps answer or it is clumped on the fly in
# the Source's LD Store, and refuses the Analyses neither can answer (`ld_resource_required`) or
# settings the LD Store can't answer exactly; `read` reads the plan; `metadata` reports it.
#
# The whole request is judged before any Job runs, as the API judges it at submission
# (local_clump_plan(), called by clump_contribution()): its threshold against each Store Release's
# Top-Hit Index, then every Analysis planned, the refusals of all of them combined. Each Job then
# reads its Analyses' part of those plans (local_clumped_tophits()). What is left here is shaping:
# the leads resolved into the API's rows, stamped with their Store Release, and each Analysis's
# `metadata.clump` keyed as the API keys a Job's of that one Analysis (`stored` and `kb_capped` by
# Store Release, the Analysis by `<store_id>:<analysis_id>` with its `ld_id`, null on a Local
# Source).

# The request judged and planned, before any Job: `info` is the scope's Analyses (their canonical
# `id`, `store_id`, `release_id` and `analysis_id`), `clump` the query's settings. Returns a function
# of a Job's Analyses (rows of `info`) giving what its body carries: each Store Release's plan and
# the Analyses of it the Job reads.
local_clump_plan <- function(src, clump, info, call) {
  ogquery <- local_ogquery_clumps(call)
  clumped <- ogquery$clumped
  ld <- if (is_local_ld_store(src$ld)) local_ld_opened(src, call)
  resource <- if (!is.null(ld)) clumped$describe(ld$store, name = ld$facts$label)
  key <- release_names(info$store_id, info$release_id)
  threshold <- clump$threshold
  # The API's schema first: a threshold outside (0, 1) is a malformed request, as unclumped.
  if (!(threshold > 0 && threshold < 1)) local_malformed("threshold must be greater than 0 and less than 1", "threshold", call)
  # Then a threshold no stored tier answers is the API's unsupported_threshold, whatever LD there
  # is, judged as its layout-aware preflight judges it (query_operations.py `_top_hit_tiers`) from
  # ogquery's tier metadata, reading no hits: a Ragged release scans, so any threshold is answered;
  # a Dense one, or a Hybrid's Dense Component, needs a tier at least that loose.
  for (store_id in unique(info$store_id)) local_require_tier(src, store_id, threshold, call)
  plans <- list()
  unserved <- list()
  for (k in unique(key)) {
    here <- info[key == k, , drop = FALSE]
    store_id <- here$store_id[[1]]
    facade <- local_facade(src, store_id, call)
    plan <- tryCatch(
      clumped$plan(clumped$ancestries(facade, as.list(here$analysis_id)), clumped$recorded(facade),
                   threshold = threshold, limit = as.integer(clump$limit), r2 = clump$r2, kb = clump$kb,
                   ld = resource),
      ogquery.ld.format.semantics.InputError = local_ld_refused("validate"),
      ogquery.ld.format.semantics.Refusal = local_ld_refused("resolve"))
    if (inherits(plan, "local_ld_refused")) {
      if (!identical(as.character(plan$error$reason), "ld_resource_required")) local_ld_refuse(plan, ld, call)
      named <- plan$error$analyses
      unserved <- c(unserved, lapply(names(named), function(id) {
        list(analysis = paste0(store_id, ":", id), ancestry = if (nzchar(named[[id]])) named[[id]] else "Unassigned")
      }))
      next
    }
    plans[[k]] <- plan
  }
  if (length(unserved) > 0) local_refuse_unclumped(unserved, call)
  function(rows) {
    part <- split(rows$analysis_id, release_names(rows$store_id, rows$release_id))
    lapply(stats::setNames(names(part), names(part)), function(k) list(plan = plans[[k]], analyses = as.list(part[[k]])))
  }
}

# One Job of clumped top hits: each Store Release's plan (body$local_clump, from local_clump_plan())
# read for the Job's Analyses, with ogquery's `read`.
local_clumped_tophits <- function(src, body, releases, call) {
  if (is.null(body$local_clump)) {
    og_abort("A Local Source's clumped top hits are planned before any Job runs. This is a bug in opengwasr.",
             class = "opengwasr_internal", call = call)
  }
  ogquery <- local_ogquery_clumps(call)
  clumped <- ogquery$clumped
  ld <- if (is_local_ld_store(src$ld)) local_ld_opened(src, call)
  rows <- list()
  each <- list()
  truncated <- FALSE
  for (release in releases) {
    key <- release_names(release$store_id, release$release_id)
    part <- body$local_clump[[key]]
    if (is.null(part)) next
    facade <- local_facade(src, release$store_id, call)
    plan <- ogquery$clumps$batch(part$plan, part$analyses, isTRUE(body$observed_only))
    answer <- tryCatch(
      local_read_associations(clumped, "read", list(facade, plan, ld_store = ld$store), call, store_id = release$store_id),
      ogquery.ld.format.semantics.Refusal = local_ld_refused("answer"),
      ogquery.format.CpraNormalFormMismatch = identity)
    if (inherits(answer, "local_ld_refused")) local_ld_refuse(answer, ld, call)
    if (inherits(answer, "error")) {
      rlang::exec(og_abort, conditionMessage(answer), class = api_error_class("ld_refusal", 422L),
                  reason = "cpra_normal_form_mismatch", !!!ld$api_facts, api_error = "ld_refusal", call = call)
    }
    truncated <- truncated || isTRUE(answer$truncated)
    each <- c(each, jsonlite::fromJSON(ogquery$clumps$each_metadata(clumped, key, release$store_id, answer),
                                       simplifyVector = FALSE))
    found <- local_resolve_rows(ogquery, facade, answer$leads)
    if (NROW(found) == 0) next
    found$clump_size <- as.integer(answer$clump_size)
    found$clump_source <- as.character(unlist(answer$clump_source))
    # Stamped with its Store Release (query_operations.py `_provenance`), the fields in name order.
    found$store_id <- release$store_id
    found$release_id <- release$release_id
    rows[[length(rows) + 1]] <- found[sort(names(found), method = "radix")]
  }
  rows <- if (length(rows) > 0) order_by_source(bind_frames(rows)) else {
    empty <- cbind(api_association_rows(list()), clump_size = integer(), clump_source = character(),
                   store_id = character(), release_id = character())
    empty[sort(names(empty), method = "radix")]
  }
  # `clump_each`: each Analysis's `metadata.clump`, as the API's Job of that one Analysis has it.
  list(rows = rows, total = nrow(rows), truncated = truncated,
       metadata = list(threshold = body$threshold, observed_only = body$observed_only, total = nrow(rows),
                       truncated = truncated, clump_each = each))
}

# A Dense or Hybrid Store Release's tier for `threshold` (`TopHitTiers.require_at_or_above`, the
# Hybrid's Dense Component's, which can't scan), refused as the unclumped read refuses it
# (local_read_associations()); a Ragged one needs none.
local_require_tier <- function(src, store_id, threshold, call) {
  release <- local_release(src, store_id, call)
  layout <- tolower(as.character(release$manifest$primary_layout))
  if (identical(layout, "ragged")) return(invisible())
  tiers <- if (identical(layout, "hybrid")) release$dense_component()$top_hit_tiers() else release$top_hit_tiers()
  local_read_associations(tiers, "require_at_or_above", list(threshold), call, store_id = store_id)
  invisible()
}

# A refusal of one of ogquery's stages, kept to be raised as the API's (local_ld_refuse()).
local_ld_refused <- function(stage) function(e) structure(list(stage = stage, error = e), class = "local_ld_refused")

# The refusal of the Analyses that need clumping on the fly on a Local Source with no LD resource
# (ogquery's `ld_resource_required`; `unclumped`, each its `analysis` and `ancestry`): the API
# Source's class for the same request (main.py:994-1000, `ld_ancestry_unserved`), and the Local
# Source's for want of an LD resource.
local_refuse_unclumped <- function(unclumped, call) {
  ids <- vapply(unclumped, `[[`, "", "analysis")
  one <- length(ids) == 1
  og_abort(c(paste0(some_ids(ids, 10, quote = "`"), if (one) " needs" else " need", " clumping on the fly, ",
                    "and this Local Source has no LD resource: the Store Release's stored Clumps don't answer ",
                    if (one) "it" else "them", " (it didn't clump ", if (one) "it" else "them",
                    ", or `r2` or `kb` aren't the ones it records)."),
             local_ld_forms, i = "Or pass `clump = FALSE` for every top hit, unclumped."),
           class = c("opengwasr_ld_ancestry_unserved", "opengwasr_ld_unmatched", "opengwasr_ld_resource_required"),
           refusal = TRUE, analyses = unclumped, forms = c("ld", "bfile", "api_two_step"), clump_false = TRUE,
           call = call)
}

# ogquery's clumped top hits, imported on a Local Source's first clumped top hits, after ogquery is
# found and checked (local_ogquery()).
local_ogquery_clumps <- function(call = rlang::caller_env()) {
  ogquery <- local_ogquery(call)
  if (is.null(local_state$ogquery_clumps)) {
    local_state$ogquery_clumps <- c(ogquery, list(
      clumped = reticulate::import("ogquery.clumped"),
      top_hits = reticulate::import("ogquery.top_hits"),
      clumps = reticulate::py_run_string(local_python_clumps, local = TRUE)))
  }
  local_state$ogquery_clumps
}

# Two steps in Python, where they keep ogquery's types and key order:
#  * `batch`: a release's plan, for the Analyses of one Job (`ids`), with the Job's `observed_only`.
#  * `each_metadata`: each Analysis's `metadata.clump` (`ogquery.clumped.metadata` of its own
#    report), keyed as the API keys a Job's of that one Analysis: `stored` and `kb_capped` by Store
#    Release (`release`, `<store_id>/<release_id>`), the Analysis by `<store_id>:<analysis_id>` with
#    `ld_id` (null: a Local Source serves no registry). As JSON, parsed in R as the API Source
#    parses a Job's (api_parse()), so each value has the type the API's JSON gives it.
local_python_clumps <- "
def batch(plan, ids, observed_only):
    from dataclasses import replace
    wanted = set(ids)
    return replace(plan, analyses=tuple(one for one in plan.analyses if one.analysis_id in wanted),
                   observed_only=bool(observed_only))

def each_metadata(clumped, release, store, answer):
    import json
    found = {}
    for key, report in answer.reports.items():
        one = clumped.metadata(answer.plan, {key: report})
        one['stored'] = {release: one['stored']} if one['stored'] else {}
        if 'kb_capped' in one:
            one['kb_capped'] = {release: one['kb_capped']} if one['kb_capped'] else {}
        one['analyses'] = {f'{store}:{k}': {**v, 'ld_id': None} for k, v in one['analyses'].items()}
        found[f'{store}:{key}'] = one
    return json.dumps(found, allow_nan=False)
"
