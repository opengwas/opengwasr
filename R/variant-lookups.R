#' Look up variants by rsID or position
#'
#' `og_variants_rsid()` returns the variants the GWAS Stores' own variant tables hold for `rsids`;
#' `og_variants_chrpos()` those at `positions`. They are how you find CPRAs (see `vignette("opengwasr")`).
#' Each runs as Jobs on the API, split when it is over a Job's limits (1,000 values, 10 GWAS Stores),
#' and waits for them. A Local Source ([og_local()]) answers from the Store Releases it holds, with
#' the same rows.
#'
#' You get every match: one row per CPRA per Store Release that holds it, so a multiallelic rsID, or a
#' position with several alleles, gives several rows. A value nothing matches has no row; an rsID the Store Release doesn't hold is a Variant Miss, with the
#' counted warning and [og_misses()] on the result, and an rsID merged into another is answered by it, with a
#' message of class `opengwasr_rsid_alias` (`m$aliases`). Rows are in
#' the order the Jobs returned them. rsIDs are matched in lower case.
#'
#' @param src A Source, from [og_api()] or [og_local()].
#' @param rsids rsIDs, such as `"rs1421085"`.
#' @param positions GRCh38 positions as `"chromosome:position"`, such as `"16:53767042"`. A
#'   lowercase `chr` prefix is dropped on either Source (`"chr16:53767042"`). A Local Source spells
#'   the chromosome as the Store Reader does, so `"CHR16"` is 16 and `"23"` is X; the API Source
#'   doesn't yet, and those spellings name no variant there. On a Local Source, a chromosome the Store Reader refuses
#'   (`"27"`, `"NA"`) is refused with class `opengwasr_argument`.
#' @param releases Store Releases to use, as in [og_analyses()].
#' @return A data frame with `alt`, `chromosome`, `cpra`, `position`, `ref`, `release_id`, `rsid` and
#'   `store_id`, the API's fields in the order it sends them, with [og_provenance()] attached.
#' @examples
#' \dontrun{
#' src <- og_api()
#' og_variants_rsid(src, "rs1421085", releases = "OGS-00011")
#' og_variants_chrpos(src, "16:53767042", releases = "OGS-00011")
#' }
#' @export
og_variants_rsid <- function(src, rsids, releases = NULL) UseMethod("og_variants_rsid")

#' @export
og_variants_rsid.og_api_source <- function(src, rsids, releases = NULL) {
  lookup_query(src, "api/variants/rsid", "rsids", check_lookup_values(rsids, "rsids", tolower),
               releases, limit = "rsids")
}

#' @export
og_variants_rsid.og_local_source <- og_variants_rsid.og_api_source

#' @rdname og_variants_rsid
#' @export
og_variants_chrpos <- function(src, positions, releases = NULL) UseMethod("og_variants_chrpos")

#' @export
og_variants_chrpos.og_api_source <- function(src, positions, releases = NULL) {
  lookup_query(src, "api/variants/chrpos", "positions",
               check_lookup_values(positions, "positions", identity), releases, limit = "positions")
}

#' @export
og_variants_chrpos.og_local_source <- og_variants_chrpos.og_api_source

# Kept: R argument types, which the API can't see. What a value looks like is the API's to say.
check_lookup_values <- function(x, arg, normalise, call = rlang::caller_env()) {
  if (!is.character(x) || length(x) == 0 || anyNA(x) || any(!nzchar(x))) {
    og_abort(paste0("`", arg, "` must be a character vector, with no missing values."),
             class = "opengwasr_argument", call = call)
  }
  unique(normalise(x))
}

# The one body of a lookup query: Store Releases, the Jobs (split by values and Store Releases) and
# the rows they return, under the query-plan contract so og_submit() works.
# `field` is the body field of the values, `limit` the job limit (`job_limits()`) on how many one Job takes.
lookup_query <- function(src, path, field, values, releases, limit) {
  method <- parent.frame()
  fn <- sys.function(sys.parent())
  engine_query(src, method, fn, function(deadline) {
    releases <- resolve_releases(src, releases, method)
    requests <- lookup_requests(path, field, values, releases, limit)
    list(requests = requests, releases = releases,
         # The lookup endpoints return every match: a Job's count is its rows.
         finish = function(results) {
           # A value nothing matches has no row, and on a Local Source is a Variant Miss; a merged rsID
           # is answered by its current one's rows, and says so (a Local Source's, or the Data API's Job metadata).
           found <- collect_diagnostics(results, list(given = values), releases, requests)
           misses <- report_diagnostics(found, method)
           list(value = attach_misses(result_rows(results, empty_lookup()), misses),
                jobs = job_counts(results, FALSE, method))
         })
  })
}
