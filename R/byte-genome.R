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
  if (grepl("[/\\\\]$", path)) {
    og_abort(c(paste0("`path` must be a file, but it ends in a separator: ", path),
               i = "Name the Byte Genome's file, such as `file.path(directory, \"grch38.bytes\")`."),
             class = "opengwasr_argument", call = call)
  }
  fasta <- path.expand(fasta)
  path <- path.expand(path)
  if (!dir.exists(dirname(path))) {
    og_abort(c(paste0("The directory of `path` doesn't exist: ", dirname(path), "."),
               i = "Create the directory first, or choose a `path` in one that exists."),
             class = "opengwasr_argument", call = call)
  }
  ogquery <- local_ogquery(call)
  tryCatch(
    ogquery$genome$write_byte_genome_from_fasta(normalise_path(fasta), normalise_path(path, resolve = FALSE),
                                                check_assembly = check_assembly),
    python.builtin.FileExistsError = function(e) {
      og_abort(c(paste0("`path` already exists, or its sidecar does: ", path, "."),
                 i = "A Byte Genome is never overwritten. Choose a new `path`, or delete the old files."),
               class = "opengwasr_argument", call = call)
    },
    python.builtin.OSError = function(e) {
      og_abort(c(paste0("The Byte Genome can't be written to `path`: ", byte_genome_first_line(e), "."),
                 i = "Choose a `path` in a directory you can write to, with room for the genome (about twice its size while it is built)."),
               class = "opengwasr_argument", call = call)
    },
    ogquery.genome.RefusedFasta = function(e) {
      og_abort(c(byte_genome_first_line(e),
                 i = "Build the Byte Genome from a complete GRCh38 FASTA. `check_assembly = FALSE` accepts a part of GRCh38 or your own test sequence."),
               class = "opengwasr_byte_genome_refused", reason = as.character(e$reason), refusal = TRUE, call = call)
    }
  )
  # ogquery computed the digest as it wrote, and recorded it in the sidecar it wrote: read that,
  # not the genome's 3 GB again.
  sidecar <- jsonlite::read_json(normalise_path(paste0(path, ".json"), resolve = FALSE))
  invisible(attach_provenance(path, "og_byte_genome()",
                              list(fasta = fasta, path = path, check_assembly = check_assembly),
                              list(), sequence_digest = sidecar$sequence_digest))
}

# The first line of a Python error's message, without its class prefix: "<path>: <problem>".
byte_genome_first_line <- function(e) {
  sub("^[A-Za-z_.]+: ", "", strsplit(conditionMessage(e), "\n", fixed = TRUE)[[1]][1])
}
