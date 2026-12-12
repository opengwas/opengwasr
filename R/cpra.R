# Utilities for bringing your own table to CPRA: og_cpra() finds each row's CPRA and whether the
# effect allele is ALT, og_flip() re-signs rows. Neither is a Source verb (ADR 0007). The alignment
# is ogquery's `align` (the Store Reader's); R only moves the columns in and out.

cpra_columns <- c("cpra", "ref", "alt", "effect_is_alt", "status")

#' Find each row's CPRA
#'
#' `og_cpra()` names each variant of your table by its CPRA, `chromosome:position:REF:ALT` on
#' GRCh38, against a reference genome, and says whether your effect allele `a1` is ALT. It leaves
#' your statistics alone: re-sign them with [og_flip()].
#'
#' With a **Byte Genome** (`genome`, a path) it aligns offline, with the Store Reader's alignment,
#' and needs Python with ogquery as a Local Source does (see [og_local()]).
#'
#' @param data A data frame, one row per variant.
#' @param chr,pos,a1,a2 The names of the columns holding the chromosome, the 1-based GRCh38
#'   position (whole numbers), the effect allele and the other allele.
#' @param ref The name of a column holding the allele your table declares to be REF (`NA` or `""`
#'   for rows that declare none), or `NULL`. An indel's alleles alone don't say which is REF, so name
#'   it for indels.
#' @param genome The path of a Byte Genome file.
#' @return `data`, every row in its order, with five columns added: `cpra`, `ref`, `alt`,
#'   `effect_is_alt` and `status`. Where `status` isn't `"ok"` the first four are `NA`, and one
#'   warning (class `opengwasr_cpra_unaligned`, with `w$counts`, the rows by status) says so. The
#'   Byte Genome's sequence digest is in `og_provenance(x)$sequence_digest`. A `data` that already
#'   has any of the five columns is refused, class `opengwasr_cpra_column_clash`, with the
#'   clashing names in `e$columns`.
#' @seealso [og_flip()]
#' @examples
#' \dontrun{
#' aligned <- og_cpra(my_gwas, ref = "ref_allele", genome = "grch38.bytes")
#' }
#' @export
og_cpra <- function(data, chr = "chr", pos = "pos", a1 = "a1", a2 = "a2", ref = NULL, genome = NULL) {
  call <- rlang::current_env()
  cpra_check_table(data, call)
  clash <- intersect(cpra_columns, names(data))
  if (length(clash)) {
    og_abort(c(paste0("`data` already has columns `og_cpra()` adds: ", cpra_and(clash), "."),
               i = "Rename or drop them first; `og_cpra()` never overwrites them."),
             class = "opengwasr_cpra_column_clash", columns = clash, refusal = TRUE)
  }
  columns <- list(chr = chr, pos = pos, a1 = a1, a2 = a2)
  if (!is.null(ref)) columns$ref <- ref
  cpra_check_columns(data, columns, call)
  if (is.null(genome)) {
    og_abort(c("`og_cpra()` without a `genome` aligns through the OpenGWAS API, which isn't built yet.",
               i = "Give `genome`, the path of a Byte Genome, to align offline."))
  }
  if (!is.character(genome) || length(genome) != 1 || is.na(genome) || !file.exists(genome)) {
    og_abort("`genome` must be the path of a Byte Genome file.", class = "opengwasr_argument")
  }
  positions <- data[[pos]]
  if (!is.numeric(positions) || anyNA(positions) || any(positions != round(positions))) {
    og_abort(paste0("`", pos, "` must hold whole numbers, with none missing."), class = "opengwasr_argument")
  }
  for (name in c(chr, a1, a2)) {
    if (anyNA(data[[name]])) og_abort(paste0("`", name, "` has missing values."), class = "opengwasr_argument")
  }
  ogquery <- local_ogquery(call)
  handle <- ogquery$genome$ByteGenome$open(normalise_path(genome, resolve = FALSE))
  on.exit(handle$close(), add = TRUE)
  declared <- if (!is.null(ref)) lapply(as.character(data[[ref]]), function(x) if (is.na(x)) NULL else x)
  found <- ogquery$align$align(handle, as.character(data[[chr]]), reticulate::np_array(positions, dtype = "int64"),
                               as.character(data[[a1]]), as.character(data[[a2]]), declared)
  # reticulate has converted the columns: strings (None is NA) and a list for effect_is_alt.
  text <- function(x) as.character(as.vector(x))
  status <- text(found$status)
  alt <- vapply(found$effect_is_alt, function(v) if (is.null(v)) NA else as.logical(v), NA)
  out <- data
  out$cpra <- text(found$cpra)
  out$ref <- text(found$ref)
  out$alt <- text(found$alt)
  out$effect_is_alt <- alt
  out$status <- status
  digest <- as.character(handle$digest())
  failed <- status != "ok"
  if (any(failed)) {
    levels <- c("ref_mismatch", "allele_not_reference", "indel_unresolved", "off_sequence",
                "contig_not_primary", "invalid_allele")
    counts <- table(factor(status[failed], levels = union(levels, unique(status[failed]))))
    counts <- stats::setNames(as.integer(counts), names(counts))
    counts <- counts[counts > 0]
    og_warn(c(paste0(sum(failed), " of ", length(status), " rows weren't aligned: ",
                     paste0(counts, " `", names(counts), "`", collapse = ", "), "."),
              i = "Their `cpra`, `ref`, `alt` and `effect_is_alt` are `NA`; `status` says why."),
            class = "opengwasr_cpra_unaligned", counts = counts, call = call)
  }
  attach_provenance(out, "og_cpra()", list(genome = genome), list(), sequence_digest = digest)
}

#' Re-sign rows for the other allele
#'
#' `og_flip()` re-signs the rows where `flip` is `TRUE`: it negates `beta` (and `z`, if you name
#' one), takes `1 - eaf`, and swaps `a1` and `a2`. Rows where `flip` is `FALSE` or `NA` are left
#' alone, and a column you set to `NULL` is skipped (the alleles are swapped only if neither is).
#' It knows nothing about CPRA. To make every effect for ALT after [og_cpra()], use
#' `og_flip(x, !x$effect_is_alt)`; flipping the same rows twice gives back your table.
#'
#' @param data A data frame.
#' @param flip A logical vector, one per row of `data`.
#' @param beta,z,eaf,a1,a2 The names of the columns to re-sign, or `NULL` to skip one.
#' @return `data`, with those rows re-signed.
#' @seealso [og_cpra()]
#' @examples
#' x <- data.frame(a1 = c("G", "T"), a2 = c("A", "C"), beta = c(0.5, -0.25), eaf = c(0.2, 0.9))
#' og_flip(x, c(FALSE, TRUE))
#' @export
og_flip <- function(data, flip, beta = "beta", z = NULL, eaf = "eaf", a1 = "a1", a2 = "a2") {
  call <- rlang::current_env()
  cpra_check_table(data, call)
  if (!is.logical(flip) || length(flip) != nrow(data)) {
    og_abort("`flip` must be a logical vector with one value per row of `data`.", class = "opengwasr_argument")
  }
  columns <- Filter(Negate(is.null), list(beta = beta, z = z, eaf = eaf, a1 = a1, a2 = a2))
  cpra_check_columns(data, columns, call)
  rows <- which(flip)
  for (name in c(beta, z)) data[[name]][rows] <- -data[[name]][rows]
  if (!is.null(eaf)) data[[eaf]][rows] <- 1 - data[[eaf]][rows]
  if (!is.null(a1) && !is.null(a2)) {
    first <- data[[a1]][rows]
    data[[a1]][rows] <- data[[a2]][rows]
    data[[a2]][rows] <- first
  }
  data
}

cpra_check_table <- function(data, call) {
  if (!is.data.frame(data)) og_abort("`data` must be a data frame.", class = "opengwasr_argument", call = call)
}

# Each argument naming a column must name one `data` has.
cpra_check_columns <- function(data, columns, call) {
  for (arg in names(columns)) {
    name <- columns[[arg]]
    if (!is.character(name) || length(name) != 1 || !name %in% names(data)) {
      og_abort(paste0("`", arg, "` must name a column of `data`."), class = "opengwasr_argument", call = call)
    }
  }
}

cpra_and <- function(x) {
  x <- paste0("`", x, "`")
  if (length(x) < 2) x else paste0(paste(x[-length(x)], collapse = ", "), " and ", x[length(x)])
}
