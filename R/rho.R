#' A GWAS Store's Rho Matrix
#'
#' `og_rho()` returns the Rho Matrix of a GWAS Store: Rho, the null correlation of z-scores, for
#' every pair of its Analyses, as opengwasdb estimated it from their Observed null z-scores. A Local
#' Source ([og_local()]) reads it from the Store Release it holds, and gives the same matrix.
#'
#' Only a GWAS Store with a Dense Layout (a Dense Store Release, or the Dense Component of a
#' Hybrid's) carries a Rho Matrix. A Hybrid's leaves out its Overflow-only Analyses, which have no
#' Observed Associations to estimate Rho from. One without it is refused, with class
#' `opengwasr_rho_unavailable`, a kind of `opengwasr_refusal`; the message says why.
#'
#' @param src A Source, from [og_api()] or [og_local()].
#' @param store A GWAS Store id, such as `"OGS-00009"`: the Rho Matrix of the one Store Release the
#'   Source serves (or, for a Local Source, holds) for it.
#' @return A symmetric numeric matrix, its rows and columns named by Analysis `id`, with 1 on the
#'   diagonal, and `NA` for a pair with too few shared null variants to estimate Rho. [og_provenance()]
#'   is attached: the Store Release in `store_releases`, and `n_null`, the matrix of how many null
#'   variants supported each pair (0 on the diagonal).
#' @examples
#' \dontrun{
#' rho <- og_rho(og_api(), store = "OGS-00009")
#' rho[1:3, 1:3]
#' og_provenance(rho)$n_null[1:3, 1:3]
#' }
#' @export
og_rho <- function(src, store) UseMethod("og_rho")

#' @export
og_rho.og_api_source <- function(src, store) {
  method <- environment()
  engine_query(src, method, sys.function(), function(deadline) {
    check_rho_store(store, method)
    releases <- resolve_releases(src, store, method)
    # One Job: the API takes exactly one Store Release, and answers the whole matrix.
    list(requests = list(list(path = "api/rho", body = list(releases = releases))), releases = releases,
         finish = function(results) {
           job <- job_counts(results, FALSE, method)
           matrices <- rho_matrices(results[[1]]$rows, job[[1]], method)
           list(value = matrices$rho, jobs = job, provenance = list(n_null = matrices$n_null))
         })
  })
}

#' @export
og_rho.og_local_source <- og_rho.og_api_source

# Kept: an R argument's type, which the API can't see.
check_rho_store <- function(store, call = rlang::caller_env()) {
  if (!is.character(store) || length(store) != 1 || is.na(store) || !nzchar(store)) {
    og_abort(c("`store` must be one GWAS Store id.", i = 'For example `"OGS-00009"`.'),
             class = "opengwasr_argument", call = call)
  }
}

# The API's rows (one per Analysis: `analysis_id`, then `rho` and `n_null` over every column, in the
# rows' order) as the two matrices, named by Analysis `id`. Only shaping: a missing Rho is `NA`.
rho_matrices <- function(rows, job, call) {
  n <- nrow(rows)
  matrix_of <- function(column, mode) {
    values <- lapply(rows[[column]], function(v) as.vector(as.numeric(v)))
    if (is.matrix(rows[[column]])) values <- lapply(seq_len(n), function(i) as.numeric(rows[[column]][i, ]))
    if (any(lengths(values) != n)) {
      job_invalid("Its rows aren't the square matrix of its Analyses.", job$job_id, call)
    }
    out <- matrix(unlist(values, use.names = FALSE), nrow = n, ncol = n, byrow = TRUE)
    storage.mode(out) <- mode
    # A pair too sparse to estimate is NA, as the API's null is: ogquery's NaN is shaped to it.
    out[is.nan(out)] <- NA
    out
  }
  ids <- canonical_ids(rows)
  named <- function(x) structure(x, dimnames = list(ids, ids))
  list(rho = named(matrix_of("rho", "double")), n_null = named(matrix_of("n_null", "integer")))
}

# Refused as the API refuses a Store Release with no Rho Matrix (422 `rho_unavailable`, ogdb-api
# query_operations.py `_check_rho`): its message exactly. `layout` is the Store Release's primary Layout.
local_rho_unavailable <- function(store_id, layout, call) {
  og_abort(paste0(store_id, " holds no Rho Matrix. One is estimated from a Dense grid (a Dense Store, or a ",
                  "Hybrid's Dense Component), and this ", layout, " Store Release carries none"),
           class = api_error_class("rho_unavailable", 422L), api_error = "rho_unavailable",
           reason = paste0("A ", layout, " Store Release has no Rho Matrix."),
           reason_code = "no_rho_matrix", call = call)
}

# ogquery's Rho Matrix of a Store Release's query facade (`rho_matrix(ids)`, every Analysis it holds
# when `ids` is NULL): a named list, `analysis_id`, `rho` and `n_null`. A Ragged Store Release has no
# Rho reader, and a Dense or Hybrid one without a Rho Matrix answers an empty one: both refused. A
# Hybrid's matrix has no row for an Overflow-only Analysis, and ogquery refuses a read that names one
# (og_rho() never does): the same class, `reason` being ogquery's.
local_read_rho <- function(facade, store_id, ids, call, layout = "ragged") {
  if (!reticulate::py_has_attr(facade, "rho_matrix")) local_rho_unavailable(store_id, layout, call)
  answer <- tryCatch(
    facade$rho_matrix(ids),
    ogquery.rho.OverflowOnlyAnalysisError = function(e) {
      og_abort(paste0(store_id, ":", e$analysis_id, " has no row in the Rho Matrix: it is Overflow-only, with no Observed Association in the Dense Component the matrix is estimated over."),
               class = api_error_class("rho_unavailable", 422L), api_error = "rho_unavailable",
               reason = conditionMessage(e), reason_code = "overflow_only", call = call)
    }
  )
  if (length(answer$analysis_id) == 0) local_rho_unavailable(store_id, layout, call)
  answer
}
