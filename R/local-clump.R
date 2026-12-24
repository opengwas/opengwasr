# Clumped top hits on a Local Source (#61; ADR 0006, clarification of 9 December 2026): the
# `api/tophits` request with `clump`, answered as the Data API answers it, so the clumping
# contribution's `finish` (R/clump.R) reads the same rows and metadata from either Source.
#
# What the Clumps are is ogquery's. Each Analysis is read with its `top_hits(clump = TRUE)`, whose
# TopHitClumper decides, as it does for the Data API (ogdb-api stored_clumps.py, #292: "Follow
# ogquery and the ADR"), whether the Store Release's stored Clumps answer: with no LD Store, when
# the request's `r2` and `kb` are unset or the recorded ones; with the Source's LD Store, when its
# configuration (panel, kind, format, samples, provenance, `r2`, window, and the Y and MT it reads)
# is the recorded one. Otherwise it clumps on the fly with the Source's LD Store, by the same
# greedy rule the API's LD stage asks it for (ogdb-api ld_clump.py `clump_releases`). An Analysis it
# can't answer with no LD Store (`ClumpUnavailable`: the release didn't clump it, or the settings
# aren't the recorded ones) is named in the metadata, and the contribution refuses them all
# (local_refuse_unclumped()).
#
# What is shaped here follows ogdb-api at b1cd167, cited line by line: the leads and their counts
# (stored_clumps.py `clumped_leads`), each Analysis's report (`analysis_report`, `settings_of`,
# `served_resource`; ld_clump.py `_resource`), the job's `metadata.clump` (operations.py:449-461,
# ld_clump.py `clump_releases` and `merge_stored`), and the judgement of the LD Store before any
# read (main.py `clump_plan`, 1023-1053).

# The counts of a clumped answer, job-wide and per Analysis (ld_clump.py `COUNTS`).
clump_counts <- c("hits", "leads", "absent", "imputed", "ambiguous", "not_clumped")

local_clumped_tophits <- function(src, body, releases, call) {
  threshold <- body$threshold
  limit <- body$limit
  if (!(threshold > 0 && threshold < 1)) local_malformed("threshold must be greater than 0 and less than 1", "threshold", call)
  ogquery <- local_ogquery_clumps(call)
  r2 <- body$clump$r2
  kb <- body$clump$kb
  ld <- if (is_local_ld_store(src$ld)) local_ld_opened(src, call)
  rows <- list()
  analyses <- list()
  stored <- list()
  unserved <- list()
  configurations <- list()
  capped <- list()
  truncated <- FALSE
  for (release in releases) {
    facade <- local_facade(src, release$store_id, call)
    handle <- local_release(src, release$store_id, call)
    key <- release_names(release$store_id, release$release_id)
    facts <- local_stored_facts(src, release$store_id, handle, ogquery)
    table <- local_release_analyses(src, release$store_id, call)
    here <- analyses_held_here(facade, body$analyses, release$store_id,
                               held = data.frame(analysis_index = as.integer(table$analysis_index),
                                                 analysis_id = table$analysis_id, stringsAsFactors = FALSE))
    if (NROW(here) == 0) next
    # The window an unset `kb` is for this release, capped at the LD Store's reach; the request
    # judged against the LD Store's limits, and the release's CPRAs joined to its keys, before any
    # read, as the API judges them at submission.
    window <- if (!is.null(ld)) local_clump_window(ogquery, ld, handle, facts, threshold, r2, kb, call)
    if (!is.null(window$capped)) capped[[key]] <- stats::setNames(list(window$capped), ld$facts$ancestry)
    ancestry <- local_assigned_ancestry(table, here$analysis_id)
    counts <- stats::setNames(as.list(integer(length(clump_counts))), clump_counts)
    read_stored <- FALSE
    for (k in seq_len(nrow(here))) {
      id <- paste0(release$store_id, ":", here$analysis_id[[k]])
      options <- ogquery$clumps$options(ogquery$clumped_top_hits, if (!is.null(ld)) ld$store, r2,
                                        kb %||% window$capped)
      clumped <- tryCatch(
        local_read_associations(facade, "top_hits", list(
          analysis_id = here$analysis_id[[k]], threshold = threshold, observed_only = body$observed_only,
          clump = TRUE, clump_options = options), call, store_id = release$store_id),
        ogquery.clumped_top_hits.ClumpUnavailable = function(e) NULL)
      if (is.null(clumped)) {
        # main.py:996: an Unassigned Analysis is named "Unassigned".
        unserved[[length(unserved) + 1]] <- list(analysis = id, ancestry = if (nzchar(ancestry[[k]])) ancestry[[k]] else "Unassigned")
        next
      }
      found <- local_clump_leads(ogquery, facade, clumped, limit, if (is.null(ld)) "stored" else "computed")
      truncated <- truncated || found$tally$truncated
      if (!is.null(found$rows)) {
        # Stamped with its Store Release (query_operations.py `_provenance`), the fields in name order.
        found$rows$store_id <- release$store_id
        found$rows$release_id <- release$release_id
        rows[[length(rows) + 1]] <- found$rows[sort(names(found$rows), method = "radix")]
      }
      tally <- found$tally
      if (tally$source == "stored") {
        read_stored <- TRUE
        for (name in clump_counts) counts[[name]] <- counts[[name]] + tally[[name]]
        resource <- ogquery$clumps$stored_resource(facts, ancestry[[k]])
      } else {
        for (c in found$configurations) configurations[[length(configurations) + 1]] <- c
        # ld_clump.py:126-128: the window ogquery used where it clumped rows, else the plan's.
        used_kb <- if (length(found$configurations) > 0) found$configurations[[1]]$kb else kb %||% window$capped %||% window$wanted
        resource <- local_ld_report_resource(ld, r2, used_kb)
      }
      analyses[[id]] <- c(tally[c(clump_counts, "source")], resource)
    }
    # query_operations.py:487-489: each release some Analysis read stored Clumps of, its
    # configuration and counts (ld_clump.py:184-185, without `truncated`).
    if (read_stored) {
      configuration <- ogquery$clumps$stored_provenance(facts)
      # A JSON array, as the API's reads back (a list, never a character vector).
      configuration$components <- as.list(configuration$components)
      stored[[key]] <- c(list(configuration = configuration), counts)
    }
  }
  rows <- if (length(rows) > 0) order_by_source(bind_frames(rows)) else NULL
  if (is.null(rows)) {
    rows <- cbind(api_association_rows(list()), clump_size = integer(), clump_source = character(),
                  store_id = character(), release_id = character())
    rows <- rows[sort(names(rows), method = "radix")]
  }
  total <- nrow(rows)
  list(rows = rows, total = total, truncated = truncated,
       metadata = c(list(threshold = threshold, observed_only = body$observed_only, total = total, truncated = truncated),
                    list(clump = local_clump_metadata(analyses, stored, configurations, capped, ld, r2, kb, ogquery),
                         local_unclumped = unserved)))
}

# The job's `metadata.clump`, as the API's. Every Analysis read from stored Clumps, no LD job ran:
# operations.py:458-459, merge_stored() over no rows clumped on the fly. Otherwise ld_clump.py's
# `clump_releases` (its `clump`) through `merge_stored`. The counts are the Analyses' sums.
local_clump_metadata <- function(analyses, stored, configurations, capped, ld, r2, kb, ogquery) {
  analyses <- if (length(analyses) > 0) analyses[order(names(analyses), method = "radix")] else structure(list(), names = character())
  sources <- unique(vapply(analyses, `[[`, "", "source"))
  source <- if (length(sources) == 1) sources else if (length(sources) > 1) "mixed" else if (is.null(ld)) "stored" else "computed"
  counts <- stats::setNames(lapply(clump_counts, function(name) {
    as.integer(sum(vapply(analyses, function(a) as.numeric(a[[name]]), 0)))
  }), clump_counts)
  if (length(stored) == 0) stored <- structure(list(), names = character())
  if (!any(sources == "computed")) {
    return(c(list(source = source, r2 = NULL, kb = NULL, ld_stores = structure(list(), names = character()),
                  configurations = list()), counts, list(analyses = analyses, stored = stored)))
  }
  c(list(source = source, r2 = r2, kb = kb, kb_source = if (!is.null(kb)) "user" else "default"), counts,
    list(kb_capped = if (length(capped) > 0) capped else structure(list(), names = character()),
         ld_stores = stats::setNames(list(ld$facts$label), ld$facts$ancestry),
         configurations = ogquery$clumps$distinct_configurations(configurations),
         analyses = analyses, stored = stored))
}

# One Analysis's clumped answer as the API returns it (stored_clumps.py `clumped_leads`): its
# leads, resolved, strongest first with ties in genome order, at most `limit`, each with
# `clump_size` and `clump_source`; `tally`, its counts by ogquery's markers, whether `limit` cut any
# lead, and `source`, which ogquery says its rows came from (`default` when it has no rows); and the
# configurations ogquery used.
local_clump_leads <- function(ogquery, facade, clumped, limit, default) {
  summary <- ogquery$clumps$summary(clumped)
  origins <- as.character(unlist(summary$origins))
  source <- if ("computed" %in% origins) "computed" else if (length(origins) > 0) "stored" else default
  rows <- local_resolve_rows(ogquery, facade, clumped$associations, as.integer(unlist(summary$leads)))
  if (!is.null(rows)) {
    rows$clump_size <- as.integer(unlist(summary$sizes))
    rows$clump_source <- rep(source, nrow(rows))
    strength <- abs(rows$z)
    strength[is.na(strength)] <- -1  # top_hits.py `strength`: a missing z sorts last
    rows <- rows[order(-strength, local_genome_place(ogquery, rows), method = "radix"), , drop = FALSE]
  }
  leads <- NROW(rows)
  tally <- c(list(hits = as.integer(summary$hits), leads = as.integer(leads)),
             lapply(summary$markers[c("absent", "imputed", "ambiguous", "not_clumped")], as.integer),
             list(truncated = leads > limit, source = source))
  list(rows = if (leads > 0) utils::head(rows, limit), tally = tally, configurations = summary$configurations)
}

# The release's recorded stored-Clumps configuration (stored_facts()), read once per handle, as
# local_release_analyses() reads its Analyses: a clumped query is one Job per Analysis.
local_stored_facts <- function(src, store_id, handle, ogquery) {
  key <- paste0("clump_facts:", local_release_path(src, store_id))
  kept <- get0(key, envir = src$handles, inherits = FALSE)
  if (is.null(kept) || !identical(kept$handle, handle)) {
    kept <- list(handle = handle, facts = ogquery$clumps$stored_facts(handle))
    assign(key, kept, envir = src$handles)
  }
  kept$facts
}

# Each Analysis's Assigned Ancestry, "" for Unassigned, from the release's analyses.tsv, `table`
# (local_release_analyses(); the API reads the catalogue's, the same column).
local_assigned_ancestry <- function(table, analysis_ids) {
  ancestry <- table$assigned_ancestry %||% rep("", nrow(table))
  ancestry <- ancestry[match(analysis_ids, table$analysis_id)]
  ifelse(is.na(ancestry), "", trimws(ancestry))
}

# What an Analysis clumped on the fly reports of its LD resource (ld_clump.py `_resource`): an unset
# `r2` is each chromosome's `t_far`, reported as the store's, with the chromosomes whose own differs.
local_ld_report_resource <- function(ld, r2, kb) {
  facts <- ld$facts
  by <- facts$t_far_by_chromosome
  by <- by[order(names(by), method = "radix")]
  by <- if (is.null(r2)) as.list(by[by != facts$t_far]) else list()
  list(r2 = if (is.null(r2)) facts$t_far else as.numeric(r2),
       r2_by_chromosome = if (length(by) > 0) by else structure(list(), names = character()),
       kb = if (is.null(kb)) NULL else as.numeric(kb), ld_id = NULL, label = facts$label)
}

# The window an unset `kb` is for a release, and the LD Store judged, as the API's `clump_plan`
# does at submission (main.py:1023-1053): the release's recorded window where the threshold selects
# its Clumps' tier, else ogquery's 8,000 kb (`wanted`), capped at the store's reach (`capped`, set
# only where the cap changed it); a request the store can't answer exactly is refused with the API's
# `ld_refusal` (`window_of`, ogquery's judgement, which the API's `ld_models.refusal` asks), and so
# is a release whose CPRAs can't be looked up in it (`require_ld_joinable`; ld_models.py
# `join_refusal`).
local_clump_window <- function(ogquery, ld, handle, facts, threshold, r2, kb, call) {
  wanted <- as.numeric(ogquery$clumps$wanted_window(ogquery$top_hits, facts, threshold))
  reach <- if (is.null(kb)) as.numeric(ogquery$clumps$default_window_kb(as.integer(ld$facts$far_bp), wanted))
  judged <- tryCatch(
    ogquery$clumps$judge(ogquery$requests, ld$limits, if (is.null(r2)) ld$facts$t_far else r2, kb %||% reach),
    ogquery.ld.format.semantics.Refusal = function(e) structure(list(stage = "resolve", error = e), class = "local_ld_refused"))
  if (inherits(judged, "local_ld_refused")) local_ld_refuse(judged, ld, call)
  joined <- tryCatch(ogquery$ld_format$require_ld_joinable(handle, ld$store),
                     ogquery.format.CpraNormalFormMismatch = identity)
  if (inherits(joined, "error")) {
    rlang::exec(og_abort, conditionMessage(joined), class = api_error_class("ld_refusal", 422L),
                reason = "cpra_normal_form_mismatch", !!!ld$api_facts, api_error = "ld_refusal", call = call)
  }
  list(wanted = wanted, capped = if (!is.null(reach) && reach < wanted) reach)
}

# The refusal of the Analyses a Local Source with no LD resource can't clump (`unclumped`, each its
# `analysis` and `ancestry`, from every Job's metadata): the API Source's class for the same request
# (main.py:994-1000, `ld_ancestry_unserved`), and the Local Source's for want of an LD resource.
local_refuse_unclumped <- function(results, call) {
  unclumped <- unlist(lapply(results, function(r) r$job$metadata$local_unclumped), recursive = FALSE)
  if (length(unclumped) == 0) return(invisible())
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

# ogquery's clumping parts, imported on a Local Source's first clumped top hits, after ogquery is
# found and checked (local_ogquery()).
local_ogquery_clumps <- function(call = rlang::caller_env()) {
  ogquery <- local_ogquery(call)
  if (is.null(local_state$ogquery_clumps)) {
    local_state$ogquery_clumps <- c(ogquery, list(
      clumped_top_hits = reticulate::import("ogquery.clumped_top_hits"),
      top_hits = reticulate::import("ogquery.top_hits"),
      requests = reticulate::import("ogquery.ld.query.requests"),
      ld_format = reticulate::import("ogquery.ld.format"),
      clumps = reticulate::py_run_string(local_python_clumps, local = TRUE)))
  }
  local_state$ogquery_clumps
}

# The Python side, where it costs one call rather than one per row, and keeps the API's types and
# key order (`metadata.clump` is compared with the API's in test-parity.R). Each follows the
# ogdb-api b1cd167 function it names.
local_python_clumps <- "
def stored_facts(release):
    # stored_clumps.py `read_facts`: the release's stored-Clumps configuration; None where it has none
    # or they are not as Store spec 18.1 says. Its parts (`_components`, CONFIGURATION_KEYS,
    # RESOURCE_KEYS) are inside it: py_run_string(local = TRUE) keeps no top-level name.
    configuration_keys = ('configuration', 'threshold', 'score', 'ties', 'kb', 'join', 'opengwasdb', 'created_at')
    resource_keys = ('name', 'kind', 'format_version', 'samples_sha256', 'provenance_sha256', 'k', 'r2', 't_far',
                     't_partner', 'near_bp', 'far_bp', 'reference_assembly', 'n')
    if str(getattr(release.manifest, 'primary_layout', '')).lower().endswith('hybrid'):
        components = [('dense', release.dense_component()), ('overflow', release)]
    else:
        components = [('store', release)]
    try:
        if not release.manifest.clumps:
            return None
        configurations = []
        for name, component in components:
            tier = component.top_hit_tiers().tier(5e-8)
            if tier is None or not tier.clumps_declared:
                return None
            stored = tier.clumps(-1, expect_space=tier.index_space)
            if stored is None:
                return None
            configurations.append((name, dict(stored.attribute)))
    except Exception:
        return None
    _, attribute = configurations[0]
    facts = {key: attribute.get(key) for key in configuration_keys}
    facts['ld_stores'] = {ancestry: {key: entry.get(key) for key in resource_keys}
                          for ancestry, entry in sorted((attribute.get('ld_stores') or {}).items())}
    for key in ('ld_stores_y', 'ld_stores_mt'):
        if attribute.get(key):
            facts[key] = {ancestry: {k: entry.get(k) for k in resource_keys}
                          for ancestry, entry in sorted(attribute[key].items())}
    if isinstance(attribute.get('unassigned_as'), str) and attribute['unassigned_as']:
        facts['unassigned_as'] = attribute['unassigned_as']
    facts['components'] = [name for name, _ in configurations]
    return facts

def stored_provenance(facts):
    # stored_clumps.py `provenance`
    keys = ('configuration', 'threshold', 'score', 'ties', 'kb', 'join', 'opengwasdb', 'created_at',
            'components', 'ld_stores')
    found = {key: facts.get(key) for key in keys}
    return found | {key: facts[key] for key in ('ld_stores_y', 'ld_stores_mt') if key in facts}

def stored_resource(facts, ancestry):
    # stored_clumps.py `recorded_configurations`, then `settings_of` and `served_resource` (a Local
    # Source serves no registry: the recorded name, no ld_id), as main.py:966-967 joins them.
    facts = facts or {}
    ancestry = ancestry or facts.get('unassigned_as') or ''
    entry = (facts.get('ld_stores') or {}).get(ancestry)
    recorded = {} if entry is None else {'': entry}
    if entry is not None:
        for chrom, key in (('Y', 'ld_stores_y'), ('MT', 'ld_stores_mt')):
            if (facts.get(key) or {}).get(ancestry):
                recorded[chrom] = facts[key][ancestry]
    r2 = float(entry['r2']) if entry is not None and entry.get('r2') is not None else None
    return {'r2': r2, 'r2_by_chromosome': {chrom: float(e['r2']) for chrom, e in recorded.items()
                                           if chrom and e.get('r2') is not None and float(e['r2']) != r2},
            'kb': None if facts.get('kb') is None else float(facts['kb']),
            'ld_id': None, 'label': None if entry is None else entry.get('name')}

def options(module, store, r2, kb):
    # ld_clump.py:116: the LD Store and the request's r2 and kb; with no store, the stored Clumps.
    r2 = None if r2 is None else float(r2)
    kb = None if kb is None else float(kb)
    if store is None:
        return module.TopHitClumpOptions(r2=r2, kb=kb)
    return module.TopHitClumpOptions(ld_store=store, r2=r2, kb=kb)

def summary(clumped):
    # stored_clumps.py `clumped_leads`: which rows lead, each lead's clump size, the markers, where
    # ogquery says the rows came from, and the configurations it used (`_configuration`).
    from collections import Counter
    import numpy as np
    status = np.asarray(clumped.clump_status, dtype=object)
    joined = np.asarray(clumped.lead_variant_index) >= 0
    at = np.flatnonzero(status == 'lead')
    marked = Counter(str(value) for value in status[~joined])
    configurations = {}
    for c in clumped.ld_store:
        if c is not None:
            key = (c.name, c.kind, c.format_version, c.samples_sha256, float(c.r2), float(c.kb))
            configurations[key] = {'name': c.name, 'kind': c.kind, 'format_version': c.format_version,
                                   'samples_sha256': c.samples_sha256, 'r2': float(c.r2), 'kb': float(c.kb)}
    return {'leads': [int(i) for i in at], 'sizes': [int(s) for s in clumped.n_in_clump[at]],
            'hits': int(len(status)), 'origins': sorted({str(v) for v in np.asarray(clumped.source)}),
            'markers': {'absent': marked.get('absent', 0), 'imputed': marked.get('imputed', 0),
                        'ambiguous': marked.get('ambiguous', 0),
                        'not_clumped': sum(n for name, n in marked.items()
                                           if name not in {'absent', 'imputed', 'ambiguous'})},
            'configurations': list(configurations.values())}

def distinct_configurations(entries):
    # ld_clump.py:122-123, 155: each configuration once, ordered by its JSON.
    import json
    found = {json.dumps(entry, sort_keys=True): entry for entry in entries}
    return [found[key] for key in sorted(found)]

def wanted_window(top_hits, facts, threshold):
    # main.py `window`: the release's stored window where the threshold selects its Clumps' tier,
    # else ogquery's CLUMPS_KB.
    facts = facts or {}
    follows = facts.get('kb') is not None and top_hits.selects_clumps_tier(float(threshold))
    return float(facts['kb']) if follows else float(top_hits.CLUMPS_KB)

def default_window_kb(far_bp, wanted):
    # ld_registry.py `default_window_kb`
    import math
    if float(wanted) * 1000 <= far_bp:
        return float(wanted)
    kb = far_bp / 1000
    while kb * 1000 > far_bp:
        kb = math.nextafter(kb, 0.0)
    return kb

def judge(requests, limits, r2, kb):
    # ld_models.py `refusal` for /api/ld/clump at submission: ogquery's `window_of`, which asks
    # `judge_partner_request` with the store's limits and name.
    return requests.window_of(limits, r2=float(r2), window=requests.Window(float(kb)))
"
