# The local Job: a request the engine would send the API as a Job, answered at once from the Store
# Releases a Local Source holds (notes of 25 November 2026 on #31-#33).
#
# Every query reaches its Jobs through run_window(), which, for a Local Source, hands each request,
# the API endpoint's `path` and the Job's `body` exactly as the API would get them, to
# local_request(). That answers `list(rows, job)` in the shape collect_job() returns for an API
# Job, so splitting, combining, shaping, ordering, truncation and provenance run unchanged. Its
# rows have the API's field names and types, in the API's field order. Each endpoint is one entry
# of `local_endpoints`: a function of the Source, the body, the body's Store Releases and the
# call, returning `list(rows)`, and, for an endpoint that cuts rows off at a limit, `total` and
# `truncated` (and anything else the API reports in a Job's `metadata`, in `metadata`).

local_request <- function(src, path, body, call = rlang::caller_env()) {
  endpoint <- local_endpoints[[path]]
  if (is.null(endpoint)) {
    og_abort(c(paste0("A Local Source can't answer `", path, "`."), i = "This is a bug in opengwasr."),
             class = "opengwasr_internal", path = path, call = call)
  }
  releases <- local_releases_held(src, body$releases, call)
  # A release damaged where only a read meets it: not readable, with the file named.
  answer <- local_reading(endpoint(src, body, releases, call), call)
  rows <- answer$rows
  rownames(rows) <- NULL
  # `canonical`: an LD answer's CPRA for each variant sent (local_ld_request()), which the LD engine
  # matches the answer to the variants given by (ld_as_sent()).
  list(rows = rows, diagnostics = answer$diagnostics, canonical = answer$canonical, job = list(
    # A Local Source runs no Job, so has no Job id: provenance records none (attach_provenance()).
    job_id = NA_character_,
    existing = FALSE,
    cost_estimate = NA_real_,
    total = answer$total %||% nrow(rows),
    truncated = answer$truncated %||% FALSE,
    metadata = answer$metadata %||% list(),
    releases = release_names(releases)
  ))
}

# Store Releases as the API takes them (`list(store_id, release_id)` each) that this Source holds;
# one it doesn't is refused as the API refuses a Store Release it doesn't serve. A GWAS Store id
# was resolved to the Release held by resolve_releases(); a pin is checked here, as the API checks
# it, so every local read (each request, and the Analyses) checks what it is asked to read.
local_releases_held <- function(src, releases, call = rlang::caller_env()) {
  held <- release_names(src$releases$store_id, src$releases$release_id)
  asked <- release_names(releases)
  unknown <- unique(asked[!asked %in% held])
  if (length(unknown) > 0) {
    og_abort(c(paste0("This Local Source holds no Store Release ",
                      some_ids(unknown, length(unknown), quote = "`"), "."),
               i = paste0("It holds ", some_ids(held, length(held), quote = "`"), ".")),
             class = "opengwasr_release_not_found", api_error = "release_not_found", releases = unknown,
             call = call)
  }
  releases
}

# The endpoints a Local Source answers, by the API's path.
local_endpoints <- list(
  # rsIDs to the variants they name in each Store Release: one row per variant, so a multiallelic
  # rsID gives several, and an rsID the release lacks none. As the API (ogdb-api
  # query_operations.py `variants_by_rsid`), an rsID is matched whole, never as a CPRA.
  "api/variants/rsid" = function(src, body, releases, call) {
    wanted <- as.character(unlist(body$rsids))
    # rsIDs only, as the API's endpoint (ogdb-api schemas.py `check_rsids`): ogquery's `variants()` would
    # read a CPRA too, whose row the filter below then drops without a word.
    other <- wanted[!grepl("^rs[0-9]+$", wanted)]
    if (length(other) > 0) {
      og_abort(paste0("'", other[[1]], "' is not an rsID (rs and digits, such as rs123)"),
               class = api_error_class("identity_malformed", 400L), api_error = "identity_malformed",
               identifier = other[[1]], call = call)
    }
    diagnostics <- local_diagnostics_keeper()
    answer <- local_variant_lookup(src, releases, call, function(facade, release) {
      read <- local_read_variants(facade, wanted, call)
      diagnostics$keep(read$record, release$store_id)
      # A merged rsID is answered by the variants of its current rsID (an alias, R/misses.R): its rows
      # are kept, with that rsID, and the alias says which identifier they answer.
      answers <- vapply(read$record$aliases, function(a) a$rsid, "")
      read$rows[read$rows$rsid %in% c(wanted, answers), , drop = FALSE]
    })
    answer$diagnostics <- diagnostics$all()
    answer
  },
  # `chromosome:position` values to the variants there, in each Store Release. The chromosome is
  # spelled as ogquery spells it (local_normalise_chromosomes(): `chr` in any case dropped, `23` is
  # X), and refused, as the API fails the Job, when ogquery can't spell it. A value that isn't
  # `chromosome:position` names none.
  "api/variants/chrpos" = function(src, body, releases, call) {
    wanted <- as.character(unlist(body$positions))
    at <- unique(Filter(function(m) length(m) == 3, regmatches(wanted, regexec("^(.+):([0-9]+)$", wanted))))
    # A position past any chromosome's end holds nothing (and isn't an R integer).
    at <- Filter(function(m) as.numeric(m[[3]]) <= .Machine$integer.max, at)
    chromosome <- local_normalise_chromosomes(local_ogquery(call), vapply(at, `[[`, "", 2), call)
    position <- as.integer(vapply(at, `[[`, "", 3))
    local_variant_lookup(src, releases, call, function(facade, release) {
      rows <- variants_at_positions(facade, chromosome, position, call)
      rows[paste0(rows$chromosome, ":", rows$position) %in% paste0(chromosome, ":", position), , drop = FALSE]
    })
  },
  # Associations of variants (CPRAs: the engine resolved rsIDs before) in Analyses, as the API
  # (query_operations.py `execute_operation`): ogquery's `lookup()` in each Store Release, of the
  # Analyses it holds, in the API's order (local_source_order()).
  "api/associations" = function(src, body, releases, call) {
    local_require_associations(src, releases, call)
    ogquery <- local_ogquery(call)
    variants <- as.list(as.character(unlist(body$variants)))
    diagnostics <- local_diagnostics_keeper()
    rows <- local_release_rows(src, releases, call, function(facade, release) {
      here <- analyses_held_here(facade, body$analyses, release$store_id)
      if (NROW(here) == 0) return(NULL)
      record <- local_read_associations(facade, "lookup", list(variants, as.list(here$analysis_id),
                                                               observed_only = body$observed_only), call,
                                       store_id = release$store_id)
      diagnostics$keep(record, release$store_id)
      local_resolve_rows(ogquery, facade, record)
    })
    list(rows = local_source_order(ogquery, local_distinct_rows(rows, call)), diagnostics = diagnostics$all())
  },
  # One Analysis's Associations at an Indexed Variant Subset (local_subset_rows(), R/variant-subset.R).
  "api/associations/analysis" = function(src, body, releases, call) local_subset_rows(src, body, releases, call),
  # Every Association of a window of one chromosome, in the Analyses named, as the API
  # (`execute_operation`): ogquery's `range_phewas()`, cut to those Analyses before any row is
  # resolved (`keep_analyses`). A chromosome other than 1-22, X, Y or MT is refused, as the API's
  # body model refuses it (schemas.py `check_chromosome`). In the API's order (local_source_order()).
  "api/associations/range" = function(src, body, releases, call) {
    ogquery <- local_ogquery(call)
    if (!local_primary_chromosome(ogquery, body$chromosome)) {
      local_malformed(paste0("chromosome '", body$chromosome, "' is not one of 1-22, X, Y or MT"), "chromosome", call)
    }
    local_require_associations(src, releases, call)
    rows <- local_release_rows(src, releases, call, function(facade, release) {
      here <- analyses_held_here(facade, body$analyses, release$store_id)
      if (!is.null(here) && nrow(here) == 0) return(NULL)
      record <- local_read_associations(facade, "range_phewas", list(
        body$chromosome, as.integer(body$start), as.integer(body$end), observed_only = body$observed_only), call,
        store_id = release$store_id)
      analysis <- local_record_analyses(ogquery, record)
      keep <- seq_along(analysis) - 1L
      if (!is.null(here)) keep <- keep[analysis %in% here$analysis_index]
      local_resolve_rows(ogquery, facade, record, keep)
    })
    list(rows = local_source_order(ogquery, local_distinct_rows(rows, call)))
  },
  # A GWAS Store's whole Rho Matrix (the API's `_rho`): ogquery's `rho_matrix()`, one row per Analysis
  # with `analysis_id` (bare, as the API sends it), its `rho` and `n_null` over every column, and the
  # Store Release. A Ragged one, or one with no Rho Matrix, is refused (local_read_rho()). og_rho()
  # never sends `analyses`, so, unlike the API, this answers the whole matrix only.
  "api/rho" = function(src, body, releases, call) {
    release <- releases[[1]]
    layout <- tolower(as.character(local_release(src, release$store_id, call)$manifest$primary_layout))
    answer <- local_read_rho(local_facade(src, release$store_id, call), release$store_id, NULL, call, layout)
    n <- length(answer$analysis_id)
    rows <- data.frame(analysis_id = as.character(answer$analysis_id))
    rows$n_null <- lapply(seq_len(n), function(i) as.integer(answer$n_null[i, ]))
    rows$rho <- lapply(seq_len(n), function(i) as.numeric(answer$rho[i, ]))
    rows$release_id <- release$release_id
    rows$store_id <- release$store_id
    list(rows = rows)
  },
  # Each Analysis's top hits at p <= `threshold`, at most `limit` of them, strongest first:
  # ogquery's `top_hits(rank = "strength")`, which chooses the stored tier, cuts it at `threshold`
  # and ranks each Analysis's hits (ogquery#59), as the API's `_top_hits` asks it; the Analyses in
  # the API's order (query_operations.py `_top_hits`: `source_key`, each Analysis's own order kept,
  # order_by_source()). `truncated` says whether `limit` left any hit out, as ogquery reports it for
  # each read. With `clump`, each Analysis's clumped leads (local_clumped_tophits(), R/local-clump.R).
  "api/tophits" = function(src, body, releases, call) {
    if (!is.null(body$clump)) return(local_clumped_tophits(src, body, releases, call))
    threshold <- body$threshold
    if (!(threshold > 0 && threshold < 1)) local_malformed("threshold must be greater than 0 and less than 1", "threshold", call)
    ogquery <- local_ogquery(call)
    capped <- FALSE
    rows <- local_release_rows(src, releases, call, function(facade, release) {
      here <- analyses_held_here(facade, body$analyses, release$store_id)
      found <- lapply(if (is.null(here)) list(NULL) else as.list(here$analysis_id), function(analysis_id) {
        record <- local_read_associations(facade, "top_hits", list(
          analysis_id = analysis_id, threshold = threshold, limit = as.integer(body$limit), rank = "strength",
          observed_only = body$observed_only), call, store_id = release$store_id)
        capped <<- capped || isTRUE(record$truncated)
        local_resolve_rows(ogquery, facade, record)
      })
      found <- Filter(function(rows) !is.null(rows) && nrow(rows) > 0, found)
      if (length(found) > 0) bind_frames(found)
    })
    rows <- order_by_source(rows)
    list(rows = rows, total = nrow(rows), truncated = capped,
         metadata = list(threshold = threshold, observed_only = body$observed_only, total = nrow(rows),
                         truncated = capped))
  },
  # One variant across the Analyses of the Store Releases (or those named) at p <= `threshold`, as
  # the API (`_phewas`): ogquery's `phewas(threshold = )`, which cuts at the threshold (ogquery#59),
  # cut to the Analyses before any row is resolved; each Store Release's first `limit`, then all of
  # them in the API's order (local_source_order()), cut to `limit`. `total` counts every Association
  # that passed.
  "api/phewas" = function(src, body, releases, call) {
    threshold <- body$threshold
    limit <- body$limit
    if (!(threshold > 0 && threshold <= 1)) local_malformed("threshold must be greater than 0 and at most 1", "threshold", call)
    if (!(limit >= 1 && limit <= max_phewas_per_variant)) {
      local_malformed(paste0("limit must be from 1 to ", max_phewas_per_variant), "limit", call)
    }
    local_require_associations(src, releases, call, phewas = TRUE)
    ogquery <- local_ogquery(call)
    total <- 0
    diagnostics <- local_diagnostics_keeper()
    rows <- local_release_rows(src, releases, call, function(facade, release) {
      record <- local_read_associations(facade, "phewas", list(body$variant, threshold = threshold,
                                                               observed_only = body$observed_only), call, store_id = release$store_id)
      diagnostics$keep(record, release$store_id)
      analysis <- local_record_analyses(ogquery, record)
      keep <- seq_along(analysis) - 1L
      here <- analyses_held_here(facade, body$analyses, release$store_id)
      if (!is.null(here)) keep <- keep[analysis %in% here$analysis_index]
      total <<- total + length(keep)
      local_resolve_rows(ogquery, facade, record, utils::head(keep, limit))
    })
    rows <- utils::head(local_source_order(ogquery, rows), limit)
    rownames(rows) <- NULL
    list(rows = rows, total = total, truncated = total > nrow(rows), diagnostics = diagnostics$all(),
         metadata = list(variant = body$variant, threshold = threshold, observed_only = body$observed_only,
                         total = total, returned = nrow(rows), truncated = total > nrow(rows)))
  },
  # The LD operations (#59), answered from the Source's LD Store by ogquery.ld.operations
  # (ogquery#80), the Data API's own rules for them: local_ld_request(). `api/ld/region` isn't here:
  # no verb sends it. Each shapes ogquery's columns as the API's rows (ogdb-api b1cd167
  # ld_operations.py), NA where the API writes null.
  #
  # ld_operations.py:67 `ld_matrix`: `cpra`, `chromosome`, `position`, `ref`, `alt`, and `r`, each
  # variant's r with every other, NA where the store holds no pair and no `fill` was given.
  "api/ld/matrix" = function(src, body, releases, call) {
    local_ld_request(src, "matrix", body, call, c(cpra = "character", chromosome = "character",
                                                  position = "integer", ref = "character", alt = "character",
                                                  r = "matrix"))
  },
  # ld_operations.py:102 `ld_clump`: each variant the store holds, its `lead`, and its r with it.
  "api/ld/clump" = function(src, body, releases, call) {
    local_ld_request(src, "clump", body, call, c(cpra = "character", chromosome = "character",
                                                 position = "integer", score = "numeric", lead = "character",
                                                 r = "numeric"))
  },
  # ld_operations.py:136 `ld_proxies`: `query`, `proxy`, `r`, `r2`, `distance`.
  "api/ld/proxies" = function(src, body, releases, call) {
    local_ld_request(src, "proxies", body, call, c(query = "character", proxy = "character", r = "numeric",
                                                   r2 = "numeric", distance = "integer"))
  },
  # ld_operations.py:150 `ld_reflookup`: each variant, and whether the store holds it.
  "api/ld/reflookup" = function(src, body, releases, call) {
    local_ld_request(src, "reflookup", body, call, c(cpra = "character", present = "logical"))
  }
)

# One LD request on the Source's LD Store, answered by ogquery's LD operation (`operation`) in its
# three stages (local_ld_stages()). Its rows are the answer's columns as `types` name them (a data
# frame of the API's fields, in its order); its metadata the API's Job's (ld_jobs.py:219-220): the
# store's facts, how it was chosen (`user`: a Local Source carries its one LD resource), and the
# answer's own. An LD Job reports no `total`: its rows are never cut off. A request ogquery refuses
# is refused as the API Source refuses it (local_ld_refuse()).
local_ld_request <- function(src, operation, body, call, types) {
  ref <- src$ld
  if (!is_local_ld_store(ref)) {
    og_abort(c(paste0("A Local Source can't answer an LD ", operation, " without an LD Store or Genotype Store."),
               i = "This is a bug in opengwasr."),
             class = "opengwasr_internal", operation = operation, call = call)
  }
  opened <- local_ld_opened(src, call)
  # The engine names no LD resource in a Local Source's requests (choose_from()): it has one.
  fields <- body[setdiff(names(body), c("store", "ancestry"))]
  answer <- local_ld_stages(local_ogquery_ld(call), opened, operation, fields)
  if (inherits(answer, "local_ld_refused")) local_ld_refuse(answer, opened, call)
  list(rows = local_ld_rows(answer$column, types),
       metadata = c(opened$api_facts, list(chosen = "user"), answer$metadata),
       total = NA_real_, truncated = NA, canonical = answer$canonical)
}

# An answer's columns (`column`, local_ld_stages()'s: each converted when read, NaN, which the API
# writes as null, already NA) as a data frame of `types`, in that order. `r` of a matrix stays a rows x rows matrix
# (ld_matrix_assemble()), named by the rows' `cpra`, the variants it is the r of, in that order. A
# matrix of 2,000 variants is 32 MB, and each copy of it costs more than reading it: its shape and
# names are set only where they differ, and once, on the matrix as converted, before anything else
# refers to it, so R changes it in place.
local_ld_rows <- function(column, types) {
  as_type <- list(character = as.character, integer = as.integer, numeric = as.numeric, logical = as.logical)
  cols <- lapply(names(types), function(name) {
    if (types[[name]] == "matrix") return(NULL)
    as_type[[types[[name]]]](as.vector(column(name)))
  })
  out <- data.frame(stats::setNames(cols[types != "matrix"], names(types)[types != "matrix"]), stringsAsFactors = FALSE)
  for (name in names(types)[types == "matrix"]) {
    m <- column(name)
    if (!is.double(m)) storage.mode(m) <- "double"
    n <- nrow(out)
    shape <- as.integer(c(n, if (n > 0) length(m) %/% n else 0L))
    names <- if (!is.null(out$cpra) && shape[2] == n) list(out$cpra, out$cpra)
    if (!identical(dim(m), shape) || !identical(dimnames(m), names)) attributes(m) <- list(dim = shape, dimnames = names)
    out[[name]] <- m
  }
  out
}

# ogquery's refusal of an LD request, raised as the API Source raises the API's for the same reason:
# the one place an LD operation's refusal is mapped (ogdb-api b1cd167 main.py `submit_ld`, ld_jobs.py
# `_run`; R/http.R api_body_abort(), R/jobs.R job_ended()). Every field of the API's error body is
# a field of the condition, less what only HTTP has (`status`, `api_message`, `api_body`).
#   * `validate`'s `InputError`: the API's 400 `invalid_query`, its message ogquery's.
#   * `resolve`'s `Refusal`: the API's 422 `ld_refusal` (ld_models.py `_refused`), with `reason`
#     (ogquery's `RefusalReason`: every reason, `chromosome_not_held` and `par_variant_on_y`
#     included, is `opengwasr_ld_refusal`, as the API sends each), ogquery's detail as the message,
#     and the store's facts; for a chromosome read from its own sample mask, also `chromosome` and
#     its own `t_far` (ld_models.py `chromosome_refusal`).
#   * `answer`'s `Refusal` (the reader's refusal of a key, a swapped CPRA): a failed Job's, as the
#     API's worker fails it (ld_jobs.py `_run`, `refusal_detail`): the same, and also
#     `opengwasr_job_failed`, with the Job's fields (no `job_id`: a Local Source runs none; a
#     `request` error, which running again doesn't help).
local_ld_refuse <- function(refused, opened, call) {
  e <- refused$error
  if (inherits(e, "ogquery.ld.format.semantics.InputError")) {
    og_abort(as.character(e$args[[1]]), class = api_error_class("invalid_query", 400L), api_error = "invalid_query",
             call = call)
  }
  own <- c(list(reason = as.character(e$reason)), opened$api_facts)
  if (!is.null(e$chromosome)) {
    # As the API's dict has them: `chromosome` added, `t_far` the chromosome's own, in its place.
    own$chromosome <- as.character(e$chromosome)
    own$t_far <- unname(opened$facts$t_far_by_chromosome[[own$chromosome]])
  }
  failed <- identical(refused$stage, "answer")
  rlang::exec(og_abort, as.character(e$detail),
              class = c(api_error_class("ld_refusal", 422L), if (failed) "opengwasr_job_failed"),
              !!!own, api_error = "ld_refusal",
              !!!if (failed) list(job_id = NA_character_, error_kind = "request", retryable = FALSE),
              call = call)
}

# Chromosomes as ogquery spells them (`ogquery.identity.normalise_chromosome()`, which owns contig
# spelling): `chr` dropped in any case, aliases such as `23` for X. One ogquery refuses, a number no
# chromosome has (`UnsupportedChromosome`) or a missing-value token (`MissingChromosome`), is
# refused as variants_at_positions() refuses one, named as it was given.
local_normalise_chromosomes <- function(ogquery, chromosome, call = rlang::caller_env()) {
  spelled <- unique(chromosome)
  normal <- lapply(spelled, function(x) {
    tryCatch(ogquery$identity$normalise_chromosome(x),
             ogquery.identity.UnsupportedChromosome = function(e) NULL,
             ogquery.identity.MissingChromosome = function(e) NULL)
  })
  bad <- spelled[vapply(normal, is.null, NA)]
  if (length(bad) > 0) refuse_chromosomes(bad, call)
  as.character(unlist(normal))[match(chromosome, spelled)]
}

# A variant lookup over each Store Release in turn: `read(facade)` gives one release's rows, in
# variant-index order (`read(facade, release)`), each stamped with its Store Release by local_release_rows(). The fields are
# the API's, in the order it sends them (name order).
local_variant_lookup <- function(src, releases, call, read) {
  rows <- local_release_rows(src, releases, call, read, empty = lookup_fields())
  list(rows = rows[names(empty_lookup())])
}

# The fields of ogquery's variant rows that a lookup reads (ogdb-api query_operations.py
# `CPRA_VARIANT_FIELDS`), with none.
lookup_fields <- function() {
  data.frame(variant_index = integer(), cpra = character(), chromosome = character(), position = integer(),
             ref = character(), alt = character(), rsid = character(), stringsAsFactors = FALSE)
}

# Rows read from each Store Release in turn, stamped with it, as the API stamps them
# (query_operations.py `_provenance`): the one place rows get their `store_id` and `release_id`.
# `read(facade, release)` gives one release's rows (local_resolve_rows(), or a variant lookup's), or
# NULL for none; `empty` is the rows when there are none. The fields are in name order, as the API
# sends them (`json.dumps(sort_keys=True)`).
local_release_rows <- function(src, releases, call, read, empty = api_association_rows(list())) {
  found <- lapply(releases, function(r) {
    rows <- read(local_facade(src, r$store_id, call), r)
    if (is.null(rows) || nrow(rows) == 0) return(NULL)
    rows$store_id <- rep(r$store_id, nrow(rows))
    rows$release_id <- rep(r$release_id, nrow(rows))
    rows
  })
  found <- Filter(Negate(is.null), found)
  rows <- if (length(found) > 0) bind_frames(found)
          else cbind(empty, store_id = character(), release_id = character())
  rows[sort(names(rows), method = "radix")]
}

# The Analyses of `requested` that a Store Release of GWAS Store `store_id` holds, `analysis_index`
# and `analysis_id`, in the order requested, each once, as the API finds them (releases.py
# `local_analysis_ids`): an Analysis named `<store_id>:<analysis_id>` counts only for its own GWAS
# Store, a bare `analysis_id` for any that holds it. NULL when none are requested (every Analysis).
analyses_held_here <- function(facade, requested, store_id) {
  if (is.null(requested)) return(NULL)
  requested <- as.character(unlist(requested))
  held <- local_read_analysis_ids(facade)
  prefix <- paste0(store_id, ":")
  bare <- ifelse(startsWith(requested, prefix) & substring(requested, nchar(prefix) + 1) %in% held$analysis_id,
                 substring(requested, nchar(prefix) + 1), requested)
  bare <- unique(bare[bare %in% held$analysis_id])
  held[match(bare, held$analysis_id), , drop = FALSE]
}

# Rows `keep` of a record (0-based; NULL for all) as the API sends them (api_association_rows()),
# none when `keep` is empty.
local_resolve_rows <- function(ogquery, facade, record, keep = NULL) {
  if (!is.null(keep) && length(keep) == 0) return(NULL)
  api_association_rows(local_resolve(ogquery, facade, record, keep))
}

# ogquery's resolved rows as the API sends them (ogdb-api resolve.py, `resolve_rows` with
# `include_variant_info`, on ogdb-api#221's branch): every field ogquery's reader gives, each a
# column of the type the API's JSON parses to, in name order, as the API writes them
# (`json.dumps(sort_keys=True)`). A field ogquery may write as "." (`no_value_fields`) is numbers,
# NA for ".", as the API Source reads it (no_value_as_null()); `rsid` and `source_cpra` keep "."
# as text. A missing Association's z, se, beta, pval and log10_p are NaN here, as ogquery gives
# them; the API writes them null (ogdb-api#193), and shape_associations() makes both NA. `n` comes only from a Ragged release
# with per-Association sample sizes (ogquery ADR 0067). `r2_pred` and `effective_n` are ogquery's own
# (a Reference-Completed release's Imputed Associations; "." elsewhere), taken as they are, never
# recomputed, and only when the release has them: bind_frames() and shape_associations() make the
# rest NA.
api_association_rows <- function(fields) {
  n <- length(fields$cpra)
  column <- function(name, empty = character(n)) {
    x <- fields[[name]]
    if (is.null(x)) return(empty)
    if (!is.list(x)) return(x)
    vapply(x, function(v) if (is.numeric(v)) sprintf("%.17g", v) else as.character(v), "", USE.NAMES = FALSE)
  }
  # A field of no_value_fields: numbers, NA for ".".
  number <- function(name) {
    x <- fields[[name]]
    if (is.list(x)) return(vapply(x, function(v) if (is.numeric(v)) as.numeric(v) else NA_real_, 0, USE.NAMES = FALSE))
    if (is.character(x)) x[x == "."] <- NA
    as.numeric(x %||% numeric(n))
  }
  real <- function(name) as.numeric(column(name, numeric(n)))
  rows <- data.frame(alt = column("alt"), analysis_id = column("analysis_id"),
                     analysis_label = column("analysis_label"), association_status = column("association_status"),
                     beta = real("beta"), chromosome = column("chromosome"), cpra = column("cpra"), eaf = number("eaf"),
                     log10_p = real("log10_p"), position = as.integer(column("position", integer(n))),
                     pval = real("pval"), ref = column("ref"), rsid = column("rsid"), se = real("se"),
                     source_cpra = column("source_cpra"), z = real("z"), stringsAsFactors = FALSE)
  if (!is.null(fields$n)) rows$n <- number("n")
  for (name in c("r2_pred", "effective_n")) if (!is.null(fields[[name]])) rows[[name]] <- number(name)
  rows[sort(names(rows), method = "radix")]
}

# The rows of an endpoint the API's planner answers (`FederatedPlanner.run`, planner.py:255-266),
# each Association once: rows with the same key that agree are one, and rows that disagree are
# refused, as the API refuses them (`ConflictingRowsError`, code `conflicting_rows`).
local_distinct_rows <- function(rows, call) {
  key <- c("store_id", "release_id", "analysis_id", "cpra")
  repeated <- duplicated(rows[key])
  if (!any(repeated)) return(rows)
  distinct <- rows[!duplicated(rows), , drop = FALSE]
  clash <- duplicated(distinct[key])
  if (any(clash)) {
    at <- distinct[which(clash)[[1]], key]
    og_abort(paste0("conflicting association rows for (", paste0("'", unlist(at), "'", collapse = ", "), ")"),
             class = api_error_class("conflicting_rows", 409L), api_error = "conflicting_rows",
             store_id = at$store_id, release_id = at$release_id, analysis_id = at$analysis_id, cpra = at$cpra,
             call = call)
  }
  rownames(distinct) <- NULL
  distinct
}

# Rows in the API's order (ogdb-api ordering.py `row_key`): their `source_key`, the plain
# identifiers GWAS Store, Store Release and Analysis, compared as text, then each row's place in
# genome order, which ogquery decides (local_genome_place()). Each endpoint's rows, as the API
# orders a Job's, and the rows of several Jobs, merged (merge_jobs()).
local_source_order <- function(ogquery, rows) {
  if (NROW(rows) > 1) {
    place <- local_genome_place(ogquery, rows)
    rows <- rows[order(rows$store_id, rows$release_id, rows$analysis_id, place, method = "radix"), , drop = FALSE]
  }
  rownames(rows) <- NULL
  rows
}

# Each row's place in genome order, as `ogquery.ordering.genome_key` decides it (it owns the
# order): 0 for the first; rows of one variant share a place. ogquery reads each row's `cpra`,
# `chromosome`, `position`, `ref` and `alt`.
local_genome_place <- function(ogquery, rows) {
  column <- function(x) as.list(as.character(x))
  as.integer(unlist(ogquery$columns$genome_places(ogquery$ordering$genome_key, column(rows$cpra),
                                                  column(rows$chromosome), as.list(as.integer(rows$position)),
                                                  column(rows$ref), column(rows$alt))))
}

# The API serves Associations only from a Store Release that holds them, and a PheWAS only from one
# that can read a variant across its Analyses without a scan (ogdb-api releases.py
# `_capabilities`, checked by query_operations.py `select_operation` before anything is read):
# not a release whose `association_coverage` is `top_hits` or `unknown`; for a PheWAS, not a
# Ragged or Hybrid release without its by-variant index. Every release is checked first, as there.
local_require_associations <- function(src, releases, call, phewas = FALSE) {
  ogquery <- local_ogquery(call)
  for (r in releases) {
    release <- local_release(src, r$store_id, call)
    if (local_association_coverage(release) %in% c("top_hits", "unknown")) {
      local_unsupported(paste0("The Store Release `", release_names(r$store_id, r$release_id), "` holds only top hits."),
                        "Use `og_tophits()` on it.", call = call)
    }
    if (phewas && !local_variant_indexed(ogquery, release)) {
      local_unsupported(paste0("The Store Release `", release_names(r$store_id, r$release_id),
                               "` has no by-variant index, so it can't answer a PheWAS."),
                        "Query its Associations with `og_associations()` or `og_range()` instead.", call = call)
    }
  }
}

# A request the API's body model refuses, refused the same way. The API's per-endpoint routes
# validate the body as its model (schemas.py: a range's chromosome, a threshold or limit out of
# range) before anything else, and answer 400 `invalid_request`, "Malformed request" (ogdb-api
# main.py:773-784, errors.py:56-64). Its message is the API's exactly, never reworded (ADR 0002);
# `reason` says what was wrong, for people, and `reason_code` which field: "chromosome", "threshold"
# or "limit".
local_malformed <- function(reason, reason_code, call) {
  og_abort("Malformed request", class = api_error_class("invalid_request", 400L),
           api_error = "invalid_request", reason = reason, reason_code = reason_code, call = call)
}
