# og_byte_genome(): a Byte Genome from a FASTA, by ogquery's write_byte_genome_from_fasta. Expected values
# come from outside the code under test: the digest is the one in the committed Byte Genome's sidecar
# (opengwasdb's contract bundle), and the bytes are the committed ones.

mini_fasta <- function() system.file("genome", "mini.fa", package = "opengwasr")
committed_genome <- function() system.file("genome", "grch38.bytes", package = "opengwasr")
committed_digest <- "de4cc2da34ccd27c9d3f81f4b39df7439d5f88566d4ce49fc9bb9748d9b36032"

test_that("a FASTA becomes the Byte Genome with ogquery's digest and the committed bytes", {
  skip_if_no_local()
  path <- withr::local_tempfile(fileext = ".bytes")
  got <- withVisible(og_byte_genome(mini_fasta(), path, check_assembly = FALSE))
  expect_false(got$visible)
  expect_identical(as.character(got$value), path)
  expect_identical(og_provenance(got$value)$sequence_digest, committed_digest)
  # ogquery's own report of the file written.
  expect_identical(as.character(reticulate::import("ogquery.genome")$ByteGenome$open(path)$digest()), committed_digest)
  expect_identical(unname(tools::md5sum(path)), unname(tools::md5sum(committed_genome())))
})

test_that("og_cpra() against the built Byte Genome gives the committed Byte Genome's answers", {
  skip_if_no_local()
  path <- withr::local_tempfile(fileext = ".bytes")
  genome <- og_byte_genome(mini_fasta(), path, check_assembly = FALSE)
  x <- utils::read.csv(fake_data("align-table.csv"), stringsAsFactors = FALSE, na.strings = "")
  want <- suppressWarnings(og_cpra(x, ref = "ref_allele", genome = committed_genome()))
  got <- suppressWarnings(og_cpra(x, ref = "ref_allele", genome = genome))
  expect_equal(got, want, ignore_attr = TRUE)
  expect_identical(og_provenance(got)$sequence_digest, committed_digest)
})

test_that("a FASTA that isn't GRCh38 is refused by class, with ogquery's reason, and nothing is written", {
  skip_if_no_local()
  path <- withr::local_tempfile(fileext = ".bytes")
  e <- expect_error(og_byte_genome(mini_fasta(), path), class = "opengwasr_byte_genome_refused")
  expect_s3_class(e, "opengwasr_refusal")
  expect_identical(e$reason, "not_grch38")
  expect_match(conditionMessage(e), "GRCh38", fixed = TRUE)
  expect_false(file.exists(path))
})

test_that("a FASTA lacking primary contigs is refused by class, with ogquery's reason", {
  skip_if_no_local()
  lines <- readLines(mini_fasta())
  mt <- lines[match(">MT", lines):length(lines)]   # MT is the last record; its length is GRCh38's
  fasta <- withr::local_tempfile(fileext = ".fa")
  writeLines(mt, fasta)
  path <- withr::local_tempfile(fileext = ".bytes")
  e <- expect_error(og_byte_genome(fasta, path), class = "opengwasr_byte_genome_refused")
  expect_identical(e$reason, "missing_contigs")
  expect_false(file.exists(path))
})

test_that("a file that is no FASTA is refused with reason not_fasta; an existing path is never overwritten", {
  skip_if_no_local()
  junk <- withr::local_tempfile(fileext = ".fa")
  writeLines("this is not a FASTA", junk)
  e <- expect_error(og_byte_genome(junk, withr::local_tempfile()), class = "opengwasr_byte_genome_refused")
  expect_identical(e$reason, "not_fasta")
  existing <- withr::local_tempfile()
  writeLines("mine", existing)
  expect_error(og_byte_genome(mini_fasta(), existing, check_assembly = FALSE), class = "opengwasr_argument")
  expect_identical(readLines(existing), "mine")
})

test_that("arguments are checked", {
  expect_error(og_byte_genome(1, "x"), class = "opengwasr_argument")
  expect_error(og_byte_genome(mini_fasta(), c("a", "b")), class = "opengwasr_argument")
  expect_error(og_byte_genome("/no/such/file.fa", withr::local_tempfile()), class = "opengwasr_argument")
  expect_error(og_byte_genome(mini_fasta(), withr::local_tempfile(), check_assembly = NA), class = "opengwasr_argument")
})

test_that("the digest is the one ogquery recorded as it wrote: the output is not read through again", {
  skip_if_no_local()
  py <- reticulate::import("ogquery.genome")
  reticulate::py_run_string("
import ogquery.genome as g
_original_digest = g.ByteGenome.digest
def _no_digest(self):
    raise AssertionError('ByteGenome.digest() rescanned the output')
g.ByteGenome.digest = _no_digest
")
  withr::defer(reticulate::py_run_string("import ogquery.genome as g\ng.ByteGenome.digest = _original_digest"))
  path <- withr::local_tempfile(fileext = ".bytes")
  got <- og_byte_genome(mini_fasta(), path, check_assembly = FALSE)
  expect_identical(og_provenance(got)$sequence_digest, committed_digest)
})

# R on Windows caches its home at startup, so this runs in a fresh R process with HOME set.
test_that("`~` is expanded, and the returned path opens in og_cpra()", {
  skip_if_no_local()
  skip_if_not_installed("callr")
  home <- withr::local_tempdir()
  file.copy(mini_fasta(), file.path(home, "mini.fa"))
  pkg <- getNamespaceInfo("opengwasr", "path")
  out <- callr::r(
    function(pkg, table, genome) {
      if (file.exists(file.path(pkg, "R", "local-source.R"))) {
        getExportedValue("pkgload", "load_all")(pkg, helpers = FALSE, quiet = TRUE)  # a source checkout
      } else {
        library(opengwasr, lib.loc = dirname(pkg))
      }
      got <- og_byte_genome("~/mini.fa", "~/x.bytes", check_assembly = FALSE)
      x <- utils::read.csv(table, stringsAsFactors = FALSE, na.strings = "")
      list(
        got = suppressWarnings(og_cpra(x, ref = "ref_allele", genome = got)),
        want = suppressWarnings(og_cpra(x, ref = "ref_allele", genome = genome)),
        literal_tilde = file.exists("~x.bytes"))
    },
    args = list(pkg, fake_data("align-table.csv"), committed_genome()),
    env = c(callr::rcmd_safe_env(), HOME = home, R_USER = home,
            RETICULATE_PYTHON = Sys.getenv("RETICULATE_PYTHON")))
  expect_true(file.exists(file.path(home, "x.bytes")))
  expect_false(out$literal_tilde)
  expect_equal(out$got, out$want, ignore_attr = TRUE)
})

test_that("a path ending in a separator is refused, and nothing is created", {
  skip_if_no_local()
  dir <- withr::local_tempdir()
  for (path in c(paste0(dir, "/"), paste0(dir, "/sub/"), paste0(dir, "\\"))) {
    expect_error(og_byte_genome(mini_fasta(), path, check_assembly = FALSE), class = "opengwasr_argument")
  }
  expect_length(list.files(dir, all.files = TRUE, no.. = TRUE), 0)
})

test_that("a missing parent directory is a classed error with a remedy, and nothing is written", {
  skip_if_no_local()
  path <- file.path(withr::local_tempdir(), "no", "such", "dir", "x.bytes")
  e <- expect_error(og_byte_genome(mini_fasta(), path, check_assembly = FALSE), class = "opengwasr_argument")
  expect_match(conditionMessage(e), "directory", fixed = TRUE)
  expect_false(file.exists(path))
})
