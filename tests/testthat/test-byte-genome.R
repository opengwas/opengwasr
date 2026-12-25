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
