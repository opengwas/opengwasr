# Variant resolution: the one place that turns what a user calls variants into CPRAs.
#
# A user names variants by CPRA (`chromosome:position:REF:ALT`, ADR 0007) or by rsID, mixed. The
# GWAS Stores are queried by CPRA, so every query function that takes `variants` calls
# `classify_variants()` once and then `resolve_variants()`. An rsID is resolved through POST
# /api/variants/rsid (a Job) in the Store Releases the query uses, and stands for EVERY CPRA it
# names there: a multiallelic site names several. opengwasr never picks one (ADR 0004: no proxies,
# no guessing). An rsID no Store Release holds is "unresolved", reported by `warn_unresolved()`,
# never dropped quietly. Anything else is taken as a CPRA as given: whether it is one, and in its
# normal form, is the Store Reader's to say (ADR 0007), never opengwasr's. `og_variants_rsid()`
# and `og_variants_chrpos()` (R/variant-lookups.R) are the lookups themselves, on the same helpers.

#' Classify a user's variants: rsIDs, and CPRAs, which is everything else.
#'
#' @param variants A character vector of CPRAs and rsIDs.
#' @return `list(cpras, rsids, given)`, of class `og_variant_kinds`: the unique CPRAs and unique
#'   (lower-case) rsIDs, in order of first appearance, and `given`, every variant once in that
#'   order. Anything but a character vector, or a missing value, raises `opengwasr_argument`.
#' @noRd
classify_variants <- function(variants, arg = "variants", call = rlang::caller_env()) {
  if (inherits(variants, "og_variant_kinds")) return(variants)
  if (!is.character(variants) || length(variants) == 0 || anyNA(variants)) {
    og_abort(paste0("`", arg, "` must be a character vector of rsIDs and CPRAs, with no missing values."),
             class = "opengwasr_argument", call = call)
  }
  is_rsid <- is_rsid(variants)
  # `given`: every variant once, in the order given (rsIDs in lower case).
  given <- ifelse(is_rsid, tolower(variants), variants)
  structure(list(cpras = unique(variants[!is_rsid]), rsids = unique(tolower(variants[is_rsid])),
                 given = unique(given)),
            class = "og_variant_kinds")
}

is_rsid <- function(x) grepl("^rs[0-9]+$", x, ignore.case = TRUE)

# The chromosome and position (as text) of each of `cpras`: the first two fields of
# `chromosome:position:REF:ALT`, for a lookup by position (og_variants_chrpos()'s endpoint).
cpra_parts <- function(cpras) {
  parts <- strsplit(cpras, ":", fixed = TRUE)
  list(chromosome = vapply(parts, `[`, "", 1), position = vapply(parts, `[`, "", 2))
}

#' Resolve a mixed vector of CPRAs and rsIDs to the CPRAs to query.
#'
#' @param variants CPRAs and rsIDs, or the result of [classify_variants()].
#' @param releases Store Releases to resolve rsIDs in, as `list(store_id, release_id)` from
#'   [resolve_releases()]. Only used when there are rsIDs.
#' @return `list(cpras, map, lookup, unresolved, jobs)`: every CPRA to query (those given, then those the
#'   rsIDs name, unique); `ordered`, the same in the order the variants were given (an rsID standing
#'   for the CPRAs it names, in the API's order); `map`, a data frame of `rsid` and `cpra`, one row per CPRA an rsID names;
#'   `lookup`, the API's rows (`alt`, `chromosome`, `cpra`, `position`, `ref`, `release_id`,
#'   `rsid`, `store_id`; none with no rsIDs); `unresolved`, the rsIDs no Store Release
#'   holds; `jobs`, the `job` of every Job the lookup ran (more than one when it was split; empty with
#'   no rsIDs).
#' @noRd
resolve_variants <- function(src, variants, releases, deadline = job_now() + src$timeout,
                             call = rlang::caller_env()) {
  kinds <- classify_variants(variants, call = call)
  lookup <- empty_lookup()
  asked <- list()
  jobs <- list()
  out <- list()
  if (length(kinds$rsids) > 0) {
    # A lookup over more rsIDs, or Store Releases, than one Job takes is split like any query, and
    # runs with the same bounded concurrency inside the call's deadline.
    asked <- lookup_requests("api/variants/rsid", "rsids", kinds$rsids, releases, "rsids")
    out <- run_window(src, asked, deadline, call)
    lookup <- result_rows(out, empty_lookup())
    jobs <- lapply(out, `[[`, "job")
  }
  map <- unique_pairs(lookup[c("rsid", "cpra")])
  # What the Store Reader said of the rsIDs (a Local Source's, or the Data API's Job metadata): a merged
  # rsID is answered by its current one's variants.
  # Every rsID a lookup Job asked is the user's, so no request is passed: collect_diagnostics() would
  # otherwise rebuild a membership table over all the rsIDs for each Job (quadratic in the Jobs).
  found <- collect_diagnostics(out, kinds, releases)
  # Matched by key, once each: the CPRAs the lookup gave an rsID, found by name, not by a scan per variant.
  if (nrow(found$aliases) > 0) {
    answered <- group_by_key(lookup$cpra, lookup$rsid)[found$aliases$rsid]
    sizes <- lengths(answered)
    map <- unique_pairs(rbind(map, data.frame(rsid = rep(found$aliases$identifier, sizes),
                                        cpra = as.character(unlist(answered, use.names = FALSE)),
                                        stringsAsFactors = FALSE)))
  }
  # In the order the variants were given: a CPRA, or the CPRAs its rsID names (in the API's order).
  named <- group_by_key(map$cpra, map$rsid)[kinds$given]
  is_cpra <- kinds$given %in% kinds$cpras
  named[is_cpra] <- as.list(kinds$given[is_cpra])
  ordered <- unlist(named, use.names = FALSE)
  # Planned from every CPRA the lookup returned: the aliases (at most 1,000 sent) only report, so a capped
  # list never drops a variant from the plan.
  cpras <- unique(c(kinds$cpras, map$cpra))
  list(cpras = cpras, ordered = unique(c(ordered, cpras)), map = map, lookup = lookup,
       unresolved = setdiff(kinds$rsids, map$rsid), jobs = jobs, diagnostics = found,
       # Whether every lookup Job said what it knew of the rsIDs: then a missing one is a Variant Miss, and
       # the old "unresolved" warning (an API that reports none) is not needed.
       reported = all(vapply(out, function(r) !is.null(r$diagnostics), NA)))
}

# `x` grouped by `key`, as `split()` does but named in order of first appearance and with no sort of the
# keys (a factor's levels are sorted): a list indexed by key, NULL for a key that names nothing.
group_by_key <- function(x, key) {
  keys <- unique(key)
  stats::setNames(split(x, structure(match(key, keys), levels = as.character(seq_along(keys)), class = "factor")),
                  keys)
}

# `unique()` of a frame of two text columns, without pasting every row through a data frame method:
# the first row of each (rsid, cpra), in order, with its row name.
unique_pairs <- function(x) x[!duplicated(paste(x[[1]], x[[2]], sep = "\r")), , drop = FALSE]

# The variant lookups (rsIDs here, positions in og_variants_chrpos()) share one shape: values to look
# up (`field`, at most `limit` a Job) in Store Releases (at most 10 GWAS Stores a Job), one row per
# variant a value matches in each Store Release. A lookup over more is split like any query.
lookup_requests <- function(path, field, values, releases, limit) {
  limits <- job_limits()
  pieces <- split_pieces(list(values = split_dim(length(values), limits[[limit]]),
                              releases = split_dim(length(releases), limits$releases)))
  lapply(pieces, function(p) {
    list(path = path, body = stats::setNames(list(as.list(values[p$values]), releases[p$releases]),
                                             c(field, "releases")))
  })
}

# A lookup's Jobs (rsIDs, positions) as a query's provenance counts them: they read Store Releases,
# but their rows are variants, not the query's answer, so they count none.
lookup_jobs <- function(jobs) lapply(jobs, utils::modifyList, list(total = 0, truncated = FALSE))

# The API's variant rows, none: its fields in the order it sends them (name order).
empty_lookup <- function() {
  data.frame(alt = character(), chromosome = character(), cpra = character(), position = integer(),
             ref = character(), release_id = character(), rsid = character(), store_id = character(),
             stringsAsFactors = FALSE)
}

# The API sends rsid "." for a variant with none: NA in R.
rsid_or_na <- function(x) {
  x[x %in% "."] <- NA_character_
  x
}

warn_unresolved <- function(ids, call = rlang::caller_env()) {
  n <- length(ids)
  og_warn(
    paste0(n, if (n == 1) " rsID is" else " rsIDs are", " in none of these Analyses' GWAS Stores, so ",
           if (n == 1) "it has" else "they have", " no Associations: ",
           some_ids(ids, 10), "."),
    class = "opengwasr_unresolved_variants", count = n, ids = ids, call = call
  )
}
