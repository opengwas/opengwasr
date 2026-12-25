#' Build a Byte Genome from your own GRCh38 FASTA
#'
#' `og_byte_genome()` writes a **Byte Genome**, the reference [og_cpra()] aligns against offline
#' (`genome = path`), from a GRCh38 FASTA, plain or bgzipped, with no index. It is a call to the Store
#' Reader's FASTA writer (ogquery 0.24), which reads the FASTA once, keeps the 25 primary contigs
#' (`1` to `22`, `X`, `Y`, `MT`, in any order, named `chr1` or `1`) and passes the rest over.
#' Building one from the whole genome takes a few minutes and needs about twice the genome's size
#' (3.1 GB) free beside `path` while it runs.
#'
#' A FASTA that is not GRCh38 (a contig of another length), or lacks a primary contig, is refused
#' with class `opengwasr_byte_genome_refused` (also `opengwasr_refusal`), and nothing is written.
#' `e$reason` is the Store Reader's: `"not_grch38"`, `"missing_contigs"`, `"repeated_contig"` or
#' `"not_fasta"`. A `path` that exists is never overwritten (class `opengwasr_argument`).
#'
#' @param fasta The path of a GRCh38 FASTA, plain or gzipped.
#' @param path Where to write the Byte Genome. Its sidecar, `<path>.json`, is written beside it.
#' @param check_assembly Whether to refuse a FASTA whose contigs are not GRCh38's lengths and a
#'   FASTA lacking a primary contig. `FALSE` is for a part of GRCh38 or your own test sequence, which
#'   is then called GRCh38: a real FASTA keeps the check.
#' @return `path`, invisibly, with the Byte Genome's sequence digest in `og_provenance(x)$sequence_digest`.
#' @examples
#' \dontrun{
#' og_byte_genome("/data/ref/GRCh38.primary_assembly.fa.gz", "/data/ref/grch38.bytes")
#' }
#' @export
og_byte_genome <- function(fasta, path, check_assembly = TRUE) {
  call <- rlang::current_env()
  one_path <- function(x) is.character(x) && length(x) == 1 && !is.na(x) && nzchar(x)
  if (!one_path(fasta) || !file.exists(fasta)) {
    og_abort("`fasta` must be the path of a FASTA file that exists.", class = "opengwasr_argument", call = call)
  }
  if (!one_path(path)) og_abort("`path` must be one file path.", class = "opengwasr_argument", call = call)
  if (!is.logical(check_assembly) || length(check_assembly) != 1 || is.na(check_assembly)) {
    og_abort("`check_assembly` must be `TRUE` or `FALSE`.", class = "opengwasr_argument", call = call)
  }
  ogquery <- local_ogquery(call)
  genome <- ogquery$genome
  tryCatch(
    genome$write_byte_genome_from_fasta(normalise_path(fasta), normalise_path(path, resolve = FALSE),
                                        check_assembly = check_assembly),
    python.builtin.FileExistsError = function(e) {
      og_abort(c(paste0("`path` already exists, or its sidecar does: ", path, "."),
                 i = "A Byte Genome is never overwritten. Choose a new `path`, or delete the old files."),
               class = "opengwasr_argument", call = call)
    },
    ogquery.genome.RefusedFasta = function(e) {
      og_abort(c(byte_genome_refusal_text(e),
                 i = "Build the Byte Genome from a complete GRCh38 FASTA. `check_assembly = FALSE` accepts a part of GRCh38 or your own test sequence."),
               class = "opengwasr_byte_genome_refused", reason = as.character(e$reason), refusal = TRUE, call = call)
    }
  )
  handle <- ogquery$genome$ByteGenome$open(normalise_path(path, resolve = FALSE))
  on.exit(handle$close(), add = TRUE)
  invisible(attach_provenance(path, "og_byte_genome()",
                              list(fasta = fasta, path = path, check_assembly = check_assembly),
                              list(), sequence_digest = as.character(handle$digest())))
}

# ogquery's message, without its class prefix: "<path>: <problem>".
byte_genome_refusal_text <- function(e) {
  sub("^ogquery\\.genome\\.\\w+: ", "", strsplit(conditionMessage(e), "\n", fixed = TRUE)[[1]][1])
}
