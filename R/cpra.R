# Utilities for bringing your own table to CPRA: og_cpra() finds each row's CPRA and whether the
# effect allele is ALT, og_flip() re-signs rows. Neither is a Source verb (ADR 0007). The alignment
# is the Data API's or ogquery's `align` (the Store Reader's); R only moves the columns in and out.

cpra_columns <- c("cpra", "ref", "alt", "effect_is_alt", "status")

#' Find each row's CPRA
#'
#' `og_cpra()` names each variant of your table by its CPRA, `chromosome:position:REF:ALT` on
#' GRCh38, against a reference genome, and says whether your effect allele `a1` is ALT. It leaves
#' your statistics alone: re-sign them with [og_flip()].
#'
#' By default it aligns through the OpenGWAS API, with the same credentials as [og_api()]. With a
#' **Byte Genome** (`genome`, a path) it aligns offline, with the Store Reader's alignment, and
#' needs Python with ogquery as a Local Source does (see [og_local()]).
#'
#' @param data A data frame, one row per variant.
#' @param chr,pos,a1,a2 The names of the columns holding the chromosome, the 1-based GRCh38
#'   position (whole numbers; with a Byte Genome (`genome`), `NA` keeps its row, with status
#'   `position_missing`; through the API, the default, a table with an `NA` position is refused,
#'   class `opengwasr_argument`, until ogdb-api#316), the effect
#'   allele and the other allele.
#' @param ref The name of a column holding the allele your table declares to be REF (`NA` or `""`
#'   for rows that declare none), or `NULL`. An indel's alleles alone don't say which is REF, so name
#'   it for indels.
#' @param genome The path of a Byte Genome file, or `NULL` (the default) to align through the API.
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
  positions <- data[[pos]]
  if (is.logical(positions) && all(is.na(positions))) positions <- as.numeric(positions)  # `NA` throughout
  # A missing position (`NA`) keeps its row: ogquery answers it `position_missing`.
  if (!is.numeric(positions) || any(positions != round(positions), na.rm = TRUE)) {
    og_abort(paste0("`", pos, "` must hold whole numbers (a missing one keeps its row, as `position_missing`)."),
             class = "opengwasr_argument", call = call)
  }
  if (is.null(genome)) {
    # The API's ogquery has no `position_missing` yet (ogdb-api#316): a missing position is refused
    # here, before any request. Only the Byte Genome path keeps its row.
    if (anyNA(positions)) {
      og_abort(c(paste0("`", pos, "` must hold whole numbers, with none missing, to align through the API."),
                 i = "With a Byte Genome (`genome`), a row with no position is kept, with status `position_missing`."),
               class = "opengwasr_argument", call = call)
    }
    return(cpra_api(data, columns, positions, call))
  }
  if (!is.character(genome) || length(genome) != 1 || is.na(genome) || !file.exists(genome)) {
    og_abort("`genome` must be the path of a Byte Genome file.", class = "opengwasr_argument", call = call)
  }
  ogquery <- local_ogquery(call)
  handle <- byte_genome_open(ogquery, genome)
  on.exit(handle$close(), add = TRUE)
  # Every column goes to Python as a list (a length-one vector would become a str), with a
  # missing value as None: ogquery answers contig_not_primary or invalid_allele for it. A missing
  # position goes as NaN in a float array, which it answers position_missing.
  as_list <- function(x) lapply(as.character(x), function(v) if (is.na(v)) NULL else v)
  declared <- if (!is.null(ref)) as_list(data[[ref]])
  found <- ogquery$align$align(handle, as_list(data[[chr]]), reticulate::np_array(as.numeric(positions), dtype = "float64"),
                               as_list(data[[a1]]), as_list(data[[a2]]), declared)
  # reticulate has converted the columns: strings (None is NA) and a list for effect_is_alt.
  text <- function(x) as.character(as.vector(x))
  status <- text(found$status)
  alt <- vapply(found$effect_is_alt, function(v) if (is.null(v)) NA else as.logical(v), NA)
  digest <- as.character(handle$digest())
  cpra_output(data, text(found$cpra), text(found$ref), text(found$alt), alt, status,
              names(found$counts()), digest, genome, call)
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
#' @return `data`, with those rows re-signed. `a1` and `a2` keep their type: a factor stays a factor,
#'   with its levels extended by any allele the swap brings in.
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
    # Swapped as character, so factors whose levels differ keep their values; a factor stays one,
    # with the levels of both columns.
    first <- as.character(data[[a1]])
    second <- as.character(data[[a2]])
    swapped <- list(first, second)
    swapped[[1]][rows] <- second[rows]
    swapped[[2]][rows] <- first[rows]
    for (i in 1:2) {
      column <- c(a1, a2)[i]
      old <- data[[column]]
      data[[column]] <- if (is.factor(old)) factor(swapped[[i]], levels = union(levels(old), swapped[[i]][!is.na(swapped[[i]])]))
                        else swapped[[i]]
    }
  }
  data
}

# The API path is synchronous, not a Job. Its info answer states the batch limit and status order;
# the alignment itself and every error are the API's.
cpra_api <- function(data, columns, positions, call) {
  src <- og_api()
  local_query(src, query = FALSE)
  info <- api_perform(src, "api/align/info", call = call)
  values <- list(chr = as.character(data[[columns$chr]]), a1 = as.character(data[[columns$a1]]),
                 a2 = as.character(data[[columns$a2]]))
  if (!is.null(columns$ref)) values$ref <- as.character(data[[columns$ref]])
  body <- lapply(seq_len(nrow(data)), function(i) {
    row <- list(chr = values$chr[i], pos = positions[i], a1 = values$a1[i], a2 = values$a2[i])
    if (!is.null(values$ref)) row$ref <- values$ref[i]
    row
  })
  max_rows <- as.integer(info$max_rows)
  # Until ogdb-api#313 states these in info: align.py at b1cd167 caps bytes at
  # max_rows * 1024 + 1 MiB, and longest allele * rows at 20,000,000.
  max_bytes <- as.numeric(info$max_bytes %||% (max_rows * 1024 + 1048576))
  max_allele_cells <- as.numeric(info$max_allele_cells %||% 20000000)
  batches <- cpra_batches(body, max_rows, max_bytes, max_allele_cells, values)
  responses <- lapply(seq_len(nrow(batches)), function(i) {
    rows <- if (batches$end[[i]] == 0L) body[FALSE] else body[batches$start[[i]]:batches$end[[i]]]
    api_response(src, "api/align", body = rows, call = call)
  })
  digests <- vapply(responses, function(resp) httr2::resp_header(resp, "X-OGDB-Genome-Digest", NA_character_), "")
  if (anyNA(digests) || length(unique(digests)) != 1L) {
    found <- unique(ifelse(is.na(digests), "<missing>", digests))
    og_abort(c("Every alignment batch must name the same Byte Genome sequence digest.",
               x = paste0("The API answered with ", paste0("`", found, "`", collapse = " and "), ".")),
             class = "opengwasr_cpra_digest_mismatch", digests = found, call = call)
  }
  found <- do.call(c, lapply(responses, api_parse, call = call))
  text <- function(name) vapply(found, function(row) as.character(row[[name]] %||% NA_character_), "")
  alt <- vapply(found, function(row) as.logical(row$effect_is_alt %||% NA), NA)
  cpra_output(data, text("cpra"), text("ref"), text("alt"), alt, text("status"),
              unlist(info$statuses), digests[[1]], NULL, call)
}

# The one owner of the public answer: both engines supply the same five vectors and their
# reference's digest; this adds them, reports unaligned rows, and attaches provenance.
cpra_output <- function(data, cpra, ref, alt, effect_is_alt, status, statuses, digest, genome, call) {
  out <- data
  out$cpra <- cpra
  out$ref <- ref
  out$alt <- alt
  out$effect_is_alt <- effect_is_alt
  out$status <- status
  counts <- table(factor(status, levels = statuses))
  counts <- counts[names(counts) != "ok" & counts > 0]
  if (length(counts)) {
    counts <- stats::setNames(as.integer(counts), names(counts))
    og_warn(c(paste0(sum(counts), " of ", nrow(out), " rows weren't aligned: ",
                     paste0(counts, " `", names(counts), "`", collapse = ", "), "."),
              i = "Their `cpra`, `ref`, `alt` and `effect_is_alt` are `NA`; `status` says why."),
            class = "opengwasr_cpra_unaligned", counts = counts, call = call)
  }
  attach_provenance(out, "og_cpra()", list(genome = genome), list(), sequence_digest = digest)
}

# Batch ranges under all three limits, sized in bulk. A JSON string takes at most six bytes per
# input byte (a control character's \\uXXXX escape); positions take at most 24 bytes, and object
# punctuation is fixed. These conservative row sizes keep every serialized body under max_bytes
# without 100,000 individual serialisations. An individually oversized row is still sent: the API's
# 413 is the refusal the whole call returns.
cpra_batches <- function(body, max_rows, max_bytes, max_allele_cells, values) {
  if (!length(body)) return(data.frame(start = 1L, end = 0L))
  text_size <- function(x) ifelse(is.na(x), 4, 6 * nchar(x, type = "bytes"))
  sizes <- 27 + 24 + text_size(values$chr) + text_size(values$a1) + text_size(values$a2)
  if (!is.null(values$ref)) sizes <- sizes + 6 + text_size(values$ref)
  widths <- rep(0, length(body))
  for (name in c("a1", "a2", "ref")) {
    x <- values[[name]]
    if (!is.null(x)) widths <- pmax(widths, ifelse(is.na(x), 0, nchar(x, type = "chars")))
  }
  starts <- ends <- integer(length(body))
  n_batches <- 0L
  start <- 1L
  widest <- 0
  bytes <- 2
  for (i in seq_along(body)) {
    new_widest <- max(widest, widths[[i]])
    new_rows <- i - start + 1L
    new_bytes <- bytes + sizes[[i]] + if (i > start) 1 else 0
    if (i > start && (new_rows > max_rows || new_widest * new_rows > max_allele_cells || new_bytes > max_bytes)) {
      n_batches <- n_batches + 1L
      starts[[n_batches]] <- start
      ends[[n_batches]] <- i - 1L
      start <- i
      widest <- 0
      bytes <- 2
      new_widest <- widths[[i]]
      new_bytes <- bytes + sizes[[i]]
    }
    widest <- new_widest
    bytes <- new_bytes
  }
  n_batches <- n_batches + 1L
  starts[[n_batches]] <- start
  ends[[n_batches]] <- length(body)
  data.frame(start = starts[seq_len(n_batches)], end = ends[seq_len(n_batches)])
}

# Opens a Byte Genome; ogquery's ByteGenomeError family (unreadable, mismatched, a refused contig)
# is passed on as a refusal with ogquery's reason.
byte_genome_open <- function(ogquery, path) {
  tryCatch(ogquery$genome$ByteGenome$open(normalise_path(path, resolve = FALSE)),
           ogquery.genome.ByteGenomeError = function(e) {
             reason <- sub("^ogquery\\.genome\\.\\w+: ", "", strsplit(conditionMessage(e), "\n", fixed = TRUE)[[1]][1])
             og_abort(c(paste0("`genome` can't be used as a Byte Genome: ", reason),
                        i = "Build one from a GRCh38 FASTA, or use the Byte Genome opengwasr comes with."),
                      class = "opengwasr_byte_genome_refused", reason = reason, refusal = TRUE,
                      call = rlang::caller_env(2))
           })
}

cpra_check_table <- function(data, call) {
  if (!is.data.frame(data)) og_abort("`data` must be a data frame.", class = "opengwasr_argument", call = call)
}

# Each argument naming a column must name one `data` has.
cpra_check_columns <- function(data, columns, call) {
  for (arg in names(columns)) {
    name <- columns[[arg]]
    if (!is.character(name) || length(name) != 1 || !name %in% names(data)) {
      og_abort(c(paste0("`", arg, "` must name a column of `data`, and `", format(name), "` isn't one."),
                 i = paste0("`data` has columns ", cpra_and(names(data)), ".")),
               class = "opengwasr_argument", call = call)
    }
  }
}

cpra_and <- function(x) {
  x <- paste0("`", x, "`")
  if (length(x) < 2) x else paste0(paste(x[-length(x)], collapse = ", "), " and ", x[length(x)])
}
