# Provenance: what produced a data frame, which no single row can hold.
#
# Every query function ends with `attach_provenance()`; `og_provenance()` reads it back. It is an
# attribute, and base `rbind()` keeps the first frame's, so each carries a fingerprint of its rows:
# `og_provenance()` refuses it once the rows are no longer the ones the query returned.

#' Provenance of a query's result
#'
#' `og_provenance(x)` says how `x` was produced: the call, the Store Releases that answered, the
#' Job ids, and the counts, including whether `limit` cut any off (`truncated`, the reliable signal) and upstream's own count (`total`). A Local
#' Source runs no Jobs: its answers record no Job ids, and no cost estimate.
#'
#' It is attached to the data frame a query function returns, and describes exactly those rows. After
#' you `rbind()` or subset the rows they are no longer what the query returned: the attribute may
#' survive, but `og_provenance()` then warns (class `opengwasr_provenance_stale`) and returns `NULL`
#' rather than give counts that no longer fit. Some operations, such as `merge()`, drop the attribute
#' altogether, and `og_provenance()` then stops with class `opengwasr_no_provenance`. Keep it, or its
#' counts, before you combine data frames. Adding columns doesn't matter. Every Association also
#' carries its own `store_id` and `release_id`.
#'
#' @param x A data frame returned by a query function such as [og_tophits()].
#' @return A list of class `og_provenance`:
#'   * `query`: the call and its arguments, as text; `args`: the arguments as a list.
#'   * `store_releases`: the Store Releases that answered, as `<store_id>/<release_id>`.
#'   * `job_ids`: the API's Job ids (none for what a Local Source answered); `existing`: whether the
#'     API reattached you to a Job it already had.
#'   * `cost_estimate`: the API's cost estimate for the Jobs, summed.
#'   * `total`, `truncated`: `total` is upstream's own count: the Associations it matched where it
#'     counted them (a PheWAS), the rows it returned where it stopped at `limit` (top hits), so it is
#'     not always a count of matches. `truncated` is the reliable signal that `limit` cut any off; the
#'     print says "N returned of M matching" only when `total` is more than `returned`, and adds
#'     "(truncated)" only when `truncated` is `TRUE`; otherwise "N returned". For [og_tophits()] with
#'     `clump = TRUE` on a PLINK Reference, `total` counts the index variants PLINK found before
#'     `limit`; [og_clump()] reports its leads in `clump$leads`, not in `total`. `returned`: the rows
#'     of `x`.
#'   * `retrieved`: when the answer was read, as a `POSIXct`.
#'   * Clumped results: `clump`, a data frame with one row per Analysis clumped (one row, `id` `NA`,
#'     for [og_clump()] of one set): `id`, `ld`, `ld_choice`, `r2`, `kb`, and the API's counts `hits`
#'     (the variants clumped), `absent` and `ambiguous` (dropped rows) and `leads` (index variants),
#'     with `imputed` and `not_clumped` reported separately. `clumps` is `"stored"` or
#'     `"computed"`. Settings include `r2_by_chromosome`, `r2_source` and `kb_source`, and `ld_id`
#'     identifies the resource. API top hits also have `clump_metadata`: one entry per Job, with
#'     its `source`, `kb_capped`, `configurations` and per-release `stored` details. `ld_from` says
#'     where the LD came from: `"source"` (the Source's LD resource) or `"ancestry"` (each
#'     Analysis's Assigned Ancestry, on an API Source with none).
#'   * LD results: `ld`, `ld_choice`, `ld_from` (as above) and `absent` (see [og_ld_matrix()]).
#'     [og_clump()] of Analyses matched to several LD Stores gives each in `ld`, and how each was
#'     chosen in `ld_choice`, one for one.
#'
#'   A data frame whose provenance was dropped (by `merge()`, say) raises an error of class
#'   `opengwasr_no_provenance`; one whose rows changed after `rbind()` or subsetting keeps a stale
#'   attribute, and gives the `opengwasr_provenance_stale` warning and `NULL`.
#' @examples
#' \dontrun{
#' top <- og_tophits(src, "OGS-00011:GCST003116", clump = FALSE, limit = 3)
#' og_provenance(top)$truncated
#' }
#' @export
og_provenance <- function(x) {
  prov <- attr(x, "og_provenance", exact = TRUE)
  if (!is.null(prov) && !identical(prov$fingerprint, provenance_fingerprint(x))) {
    warn_provenance_stale()
    return(NULL)
  }
  if (is.null(prov)) {
    og_abort(c("`x` carries no provenance.",
               i = "Provenance is attached to what a query function returns. It is gone from a data frame that `merge()` or other operations rebuilt."),
             class = "opengwasr_no_provenance")
  }
  prov
}

# The warning for a result whose rows are no longer the ones the query returned: og_provenance()'s, and
# og_misses()'s, which rides beside it.
warn_provenance_stale <- function() {
  og_warn(c("The rows of `x` are no longer the ones the query returned, so its provenance no longer applies.",
            i = "Combining (`rbind()`, `merge()`) or subsetting the rows makes provenance stale. Keep `og_provenance()` before you do."),
          class = "opengwasr_provenance_stale", call = rlang::caller_env(2))
}

#' Attach provenance to a query's result.
#'
#' @param x The result data frame.
#' @param query The call as text, such as `"og_tophits(limit = 3)"`.
#' @param args The call's arguments, as a list.
#' @param jobs The `job` element of each collected Job that produced `x`. A Local Source's answer
#'   (R/local-request.R) has `job_id` NA: it ran no Job, so has no id to record.
#' @param ... Further fields, for functions with more to record (clumping, LD).
#' @noRd
attach_provenance <- function(x, query, args, jobs, ...) {
  total <- vapply(jobs, function(j) as.numeric(j$total %||% NA), 0)
  truncated <- vapply(jobs, function(j) as.logical(j$truncated %||% NA), NA)
  attr(x, "og_provenance") <- structure(
    list(
      query = query,
      args = args,
      store_releases = unique(unlist(lapply(jobs, `[[`, "releases"))) %||% character(),
      fingerprint = provenance_fingerprint(x),
      job_ids = {
        ids <- vapply(jobs, function(j) j$job_id, "")
        ids[!is.na(ids)]
      },
      cost_estimate = {
        cost <- vapply(jobs, function(j) as.numeric(j$cost_estimate %||% NA), 0)
        if (anyNA(cost)) NA_real_ else sum(cost)
      },
      existing = any(vapply(jobs, function(j) isTRUE(j$existing), NA)),
      total = if (anyNA(total)) NA_real_ else sum(total),
      truncated = if (anyNA(truncated)) NA else any(truncated),
      returned = NROW(x),
      retrieved = Sys.time(),
      ...
    ),
    class = "og_provenance"
  )
  x
}

# The number of rows and a hash of their identity columns, so provenance can tell the rows it
# describes from other rows.
provenance_fingerprint <- function(x) {
  if (is.matrix(x)) return(rlang::hash(list(dim(x), dimnames(x))))  # an LD matrix: named by CPRA
  if (is.character(x)) return(rlang::hash(as.vector(x)))  # a path (og_byte_genome())
  # Without a `cpra` (og_clump() of rsID-only rows), the rsID names the variant.
  rlang::hash(list(nrow(x), x[["id"]], x[["cpra"]] %||% x[["rsid"]]))
}

# "og_tophits(threshold = 5e-08, limit = 3)" from a function name and arguments (named or not),
# each deparsed to at most `nlines` lines (-1: all) of `width`.
call_text <- function(name, args, width = 500L, nlines = -1L) {
  shown <- vapply(args, function(a) paste(deparse(a, width.cutoff = width, nlines = nlines), collapse = ""), "")
  names <- names(args) %||% rep("", length(args))
  paste0(name, "(", paste0(ifelse(nzchar(names), paste0(names, " = "), ""), shown, collapse = ", "), ")")
}

#' @export
format.og_provenance <- function(x, ...) {
  retrieved <- format(x$retrieved, "%Y-%m-%d %H:%M:%S UTC", tz = "UTC")
  # `total` is upstream's own count: the rows it matched where it counted them (PheWAS), the rows it
  # returned where it stopped at `limit` (top hits). "of M matching" only when upstream counted more
  # than it returned; `truncated` is the reliable sign that `limit` cut the answer off.
  counts <- if (is.na(x$total)) NULL else paste0(
    "\u2022 Rows: ", big_number(x$returned %||% x$total), " returned",
    if (isTRUE((x$returned %||% x$total) < x$total)) paste0(" of ", big_number(x$total), " matching"),
    if (isTRUE(x$truncated)) " (truncated)"
  )
  c(
    paste0("\u2500\u2500 opengwasr provenance ", strrep("\u2500", 17)),
    paste0("\u2022 Query: ", x$query),
    paste0("\u2022 Store Releases: ", paste(x$store_releases, collapse = ", ")),
    # og_clump() of Analyses matched to several LD Stores names each.
    if (!is.null(x$ld)) paste0("\u2022 LD Store: ", paste0(x$ld, " (", x$ld_choice, ")", collapse = ", "), "; ",
                               length(x$absent), " variant(s) absent"),
    if (!is.null(x$clump)) format_clump(x$clump),
    paste0("\u2022 Jobs: ", if (length(x$job_ids)) paste(x$job_ids, collapse = ", ") else "none"),
    counts,
    paste0("\u2022 Retrieved: ", retrieved)
  )
}

#' @export
print.og_provenance <- function(x, ...) {
  cat(format(x), sep = "\n")
  invisible(x)
}
