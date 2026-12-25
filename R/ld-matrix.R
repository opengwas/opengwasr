#' LD matrices
#'
#' `og_ld_matrix()` returns the signed LD correlation r between every pair of `variants`, read from
#' an LD Store. See `vignette("ld")`.
#'
#' From an LD Store, the matrix is named by CPRA, on both dimensions, and r is for the ALT allele
#' of each: a positive r means the ALT alleles of the two variants go together, as `beta`, `z` and
#' `eaf` are for ALT on every Association (ADR 0007). From a PLINK Reference, r is for each
#' variant's `.bim` A1 allele instead, which is ALT only where the reference puts it first (below). `variants` are CPRAs or rsIDs (an rsID stands for every CPRA it names), or a data frame of
#' Associations, whose `cpra` column names the variants and whose Analyses' Assigned Ancestry chooses
#' the LD Store when the Source has no LD resource. A variant the LD Store doesn't hold is left out of the matrix,
#' with a warning of class `opengwasr_ld_absent_variants` (`count`, `ids`); they are in
#' `og_provenance(m)$absent`.
#'
#' An LD resource doesn't hold every pair: a pair it doesn't hold is `NA`, whether its r² is below
#' the resource's Far Threshold (`t_far`) or it isn't measured at all (further apart than `far_bp`,
#' or on different chromosomes). `fill` gives a number for every such pair, of either kind, as the
#' LD resource's own `fill` does: see `vignette("ld")`. One Job takes at most 500 variants; more are
#' split into several Jobs and put back together, so the matrix covers every pair.
#' The API judges each Job on its own, so a Job of only variants on a chromosome the LD resource
#' doesn't hold, such as Y in Pan-UKB, is refused (`chromosome_not_held`) even where the whole
#' request, in one Job, would have answered with them absent.
#'
#' The LD is the Source's LD resource: on the API Source its `ld` (`og_api(ld = )`), else the
#' default LD resource of the Assigned Ancestry of the Associations' Analyses (refused for Unassigned
#' or mixed ancestries, and for variants given without Analyses). For other LD, pass another Source,
#' such as `og_api(inherit = src, ld = "EUR")`.
#'
#' On a Local Source, PLINK computes the matrix on your machine from its PLINK Reference
#' (`og_local(bfile = )`). Its LD isn't adjusted for principal components, so the first call in a session to read each PLINK Reference warns, with class `opengwasr_plink_unadjusted` (see [og_local()]). Variants are matched to the reference by rsID (a CPRA by its `rsid`
#' column, if `variants` is a data frame that has one, else by the Source's Store Releases' variant
#' table); those with no rsID, or not in the reference, are left out, with a message (class
#' `opengwasr_plink_unmatched`, `count`). An LD-only Local Source (`og_local(bfile = )` with no
#' `gwas`) has nothing to look a CPRA up in, so CPRAs without an `rsid` column are refused (class
#' `opengwasr_gwas_store_required`, with the CPRAs in `cpras`, and the ways round in `forms`: see
#' [og_local()]). A Local Source with no LD resource is refused (`opengwasr_ld_resource_required`).
#' The matrix holds every pair, in the order of `variants`, and is named
#' `<rsid>_<allele>_<allele>` with the reference's alleles, A1 first: the sign of r refers to A1,
#' the first one, which is not necessarily ALT. Check it against the CPRA's ALT before reading r
#' with an Association's `beta`.
#' `fill` has nothing to fill. Provenance's `ld` is the reference's path.
#'
#' A request the LD resource can't answer is refused by the API (`opengwasr_ld_refusal`, with
#' `reason` and the resource's limits); an `ld` the registry doesn't know, or a choice of LD resource
#' that can't be made without guessing, is refused by opengwasr (`opengwasr_ld_unmatched`, with the
#' registry in `ld_stores`).
#'
#' @param src A Source, from [og_api()] or [og_local()], which carries the LD resource.
#' @param variants CPRAs and rsIDs, or a data frame of Associations.
#' @param fill A number for every pair the LD resource doesn't hold, sent as the API's `fill`;
#'   `NULL` (the default) leaves them `NA`.
#' @return A numeric matrix (class `og_ld_matrix`, which is also a `matrix`) with [og_provenance()] attached: `ld` (the LD Store that answered),
#'   `ld_choice` (`"user"`, `"ancestry_default"` or `"matched"`), `ld_from` and `absent`.
#' @examples
#' \dontrun{
#' src <- og_api(ld = "EUR")
#' m <- og_ld_matrix(src, c("16:53772541:A:G", "16:53767042:T:C"))
#' og_provenance(m)$ld
#' }
#' @export
og_ld_matrix <- function(src, variants, fill = NULL) UseMethod("og_ld_matrix")

#' @export
og_ld_matrix.og_api_source <- function(src, variants, fill = NULL) {
  # Kept: an R argument's type (the API refuses a `fill` that isn't a finite number).
  if (!is.null(fill) && !(is.numeric(fill) && length(fill) == 1 && is.finite(fill))) {
    og_abort("`fill` must be one finite number, or `NULL`.", class = "opengwasr_argument")
  }
  ld_query(src, "api/ld/matrix", variants, list(
    # Every pair is in some piece: pieces of two chunks hold every pair of their union.
    pieces = function(n, limits) lapply(split_pairs(n, limits$ld_matrix), function(p) union(p$a, p$b)),
    # The API's `fill`, sent only when given, stands for every pair the LD resource doesn't hold.
    body = if (!is.null(fill)) list(fill = fill),
    assemble = ld_matrix_assemble,
    # A PLINK Reference holds every pair, so `fill` has nothing to fill.
    local = function(ctx) {
      m <- plink_ld_matrix(ctx$plink, unique(ctx$matched$rsid), ctx$call)
      list(value = structure(m, class = c("og_ld_matrix", "matrix", "array")), provenance = NULL)
    }))
}

# A Local Source reads its PLINK Reference, its rsIDs looked up in its own Store Releases (an LD-only
# one has none to look in). The same method: the engine reads the call from the frame UseMethod()
# dispatched to.
#' @export
og_ld_matrix.og_local_source <- og_ld_matrix.og_api_source

# The one matrix of every present variant, from the Jobs' rows. A row is `cpra` and `r`, its r with
# each of the rows' variants in the same order (null, where the LD resource holds no r and no `fill`
# was given, is NA).
ld_matrix_assemble <- function(results, ctx) {
  # Sized on the variants held: the absent are dropped before the square is made, so thousands of
  # them cost nothing (a Local Source sends every variant in one request).
  cpras <- ctx$cpras[!ctx$cpras %in% ctx$absent]
  m <- NULL
  for (res in results) {
    rows <- res$rows
    if (nrow(rows) == 0) next
    r <- ld_r_matrix(rows$r, nrow(rows))
    at <- match(rows$cpra, cpras)
    if (is.null(r) || anyNA(at)) {
      job_invalid("Its rows aren't a square matrix of the variants asked for.", res$job$job_id)
    }
    # One answer of every variant held, in order (as a Local Source's is): it is the matrix, kept
    # rather than copied into a new one, which for thousands of variants costs more than reading it.
    if (length(results) == 1 && length(at) == length(cpras) && all(at == seq_along(at))) {
      m <- r
      if (!is.double(m)) storage.mode(m) <- "double"
      if (!identical(dimnames(m), list(cpras, cpras))) dimnames(m) <- list(cpras, cpras)
      break
    }
    if (is.null(m)) m <- matrix(NA_real_, length(cpras), length(cpras), dimnames = list(cpras, cpras))
    m[at, at] <- r
  }
  if (is.null(m)) m <- matrix(NA_real_, length(cpras), length(cpras), dimnames = list(cpras, cpras))
  structure(m, class = c("og_ld_matrix", "matrix", "array"))
}

# A matrix that prints as one: its provenance is read with og_provenance(), not shown after every
# `round(m, 3)`.
#' @export
print.og_ld_matrix <- function(x, ...) {
  attr(x, "og_provenance") <- NULL
  print(unclass(x), ...)
  invisible(x)
}

# The `r` member of a Job's rows as a rows x rows numeric matrix (the JSON parser makes a matrix of
# equal-length arrays, and a list of them when any holds a null), or NULL if it isn't square.
ld_r_matrix <- function(r, n) {
  if (is.list(r)) r <- do.call(rbind, lapply(r, function(row) as.numeric(unlist(lapply(row, function(x) x %||% NA)))))
  if (is.numeric(r) && !is.matrix(r)) r <- matrix(r, nrow = n)
  if (!is.matrix(r) || !is.numeric(r) || nrow(r) != n || ncol(r) != n) return(NULL)
  r
}

