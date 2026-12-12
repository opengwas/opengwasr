# og_cpra() offline and og_flip(). The table and its answers are fixtures/align-table.csv and
# fixtures/align-expected.csv: the answers are ogquery 0.16's `align`, run once in Python
# (Byte Genome inst/genome/grch38.bytes), never computed by the R code under test. #65 reuses them
# for the API path.

align_table <- function() utils::read.csv("fixtures/align-table.csv", stringsAsFactors = FALSE, na.strings = "")
align_genome <- function() system.file("genome", "grch38.bytes", package = "opengwasr")
digest_of_genome <- "de4cc2da34ccd27c9d3f81f4b39df7439d5f88566d4ce49fc9bb9748d9b36032"

test_that("og_cpra() aligns the shared table to ogquery's answers, row for row", {
  skip_if_no_local()
  x <- align_table()
  got <- suppressWarnings(og_cpra(x, ref = "ref_allele", genome = align_genome()))
  want <- utils::read.csv("fixtures/align-expected.csv", stringsAsFactors = FALSE, na.strings = "",
                          colClasses = c(effect_is_alt = "logical"))
  expect_equal(names(got), c(names(x), "cpra", "ref", "alt", "effect_is_alt", "status"))
  expect_equal(got[names(want)], want, ignore_attr = TRUE)
  # Statistics and the user's own spelling are untouched.
  expect_equal(got[names(x)], x)
  expect_identical(og_provenance(got)$sequence_digest, digest_of_genome)
})

test_that("the unaligned rows warn once, with counts by status", {
  skip_if_no_local()
  w <- expect_warning(og_cpra(align_table(), ref = "ref_allele", genome = align_genome()),
                      class = "opengwasr_cpra_unaligned")
  expect_equal(w$counts, c(ref_mismatch = 1L, allele_not_reference = 1L, indel_unresolved = 1L,
                           off_sequence = 1L, contig_not_primary = 1L, invalid_allele = 1L))
  # Rows that all align don't warn.
  ok <- align_table()[c(1:4, 11), ]
  expect_no_warning(og_cpra(ok, ref = "ref_allele", genome = align_genome()))
})

test_that("og_cpra() refuses a table that already has a column it adds", {
  skip_if_no_local()
  x <- align_table()
  x$status <- "x"
  x$ref <- "A"
  e <- expect_error(og_cpra(x, genome = align_genome()), class = "opengwasr_cpra_column_clash")
  expect_equal(e$columns, c("ref", "status"))
  # Aligning twice is refused the same way, naming all five.
  once <- suppressWarnings(og_cpra(align_table(), ref = "ref_allele", genome = align_genome()))
  e <- expect_error(og_cpra(once, ref = "ref_allele", genome = align_genome()), class = "opengwasr_cpra_column_clash")
  expect_equal(e$columns, c("cpra", "ref", "alt", "effect_is_alt", "status"))
})

test_that("the clash is refused before Python is needed", {
  x <- data.frame(chr = "1", pos = 1L, a1 = "A", a2 = "C", cpra = "x")
  expect_error(og_cpra(x, genome = "nowhere.bytes"), class = "opengwasr_cpra_column_clash")
})

test_that("og_cpra() takes positions as numbers or integers, and refuses others", {
  skip_if_no_local()
  x <- align_table()[1:2, ]
  as_double <- x
  as_double$pos <- as.numeric(as_double$pos)
  expect_equal(og_cpra(as_double, genome = align_genome())$cpra, c("1:619020:A:G", "1:621022:G:A"))
  x$pos[1] <- NA
  expect_error(og_cpra(x, genome = align_genome()), class = "opengwasr_argument")
  x$pos <- c(1.5, 2)
  expect_error(og_cpra(x, genome = align_genome()), class = "opengwasr_argument")
  expect_error(og_cpra(x, chr = "nope", genome = align_genome()), class = "opengwasr_argument")
})

test_that("og_cpra() with no genome stops until the API path exists (#65)", {
  expect_error(og_cpra(align_table()), class = "opengwasr_error")
})

test_that("og_flip() re-signs the rows flip is TRUE, and only those", {
  x <- data.frame(a1 = c("G", "T", "C"), a2 = c("A", "C", "T"), beta = c(0.5, -0.25, 0.1),
                  eaf = c(0.25, 0.5, 0.75), z = c(2, -1, 3), se = 0.1, stringsAsFactors = FALSE)
  got <- og_flip(x, c(FALSE, TRUE, NA), z = "z")
  expect_equal(got$a1, c("G", "C", "C"))
  expect_equal(got$a2, c("A", "T", "T"))
  expect_equal(got$beta, c(0.5, 0.25, 0.1))
  expect_equal(got$eaf, c(0.25, 0.5, 0.75))
  expect_equal(got$z, c(2, 1, 3))
  expect_equal(got$se, x$se)
  # z is untouched unless named.
  expect_equal(og_flip(x, c(TRUE, TRUE, TRUE))$z, x$z)
})

test_that("og_flip() skips a NULL column and flipping twice is the identity", {
  x <- data.frame(a1 = c("G", "T"), a2 = c("A", "C"), beta = c(0.5, -0.25), eaf = c(0.2, 0.9), z = c(1, 2))
  flip <- c(TRUE, TRUE)
  got <- og_flip(x, flip, eaf = NULL)
  expect_equal(got$eaf, x$eaf)
  expect_equal(got$beta, -x$beta)
  expect_equal(og_flip(got, flip, eaf = NULL), x)
  expect_equal(og_flip(og_flip(x, c(TRUE, NA), z = "z"), c(TRUE, NA), z = "z"), x)
  no_alleles <- og_flip(x, flip, a1 = NULL, a2 = NULL)
  expect_equal(no_alleles$a1, x$a1)
  expect_equal(no_alleles$beta, -x$beta)
})

test_that("og_flip() refuses a flip that isn't a logical vector of the table's length", {
  x <- data.frame(a1 = "G", a2 = "A", beta = 1, eaf = 0.5)
  expect_error(og_flip(x, 1), class = "opengwasr_argument")
  expect_error(og_flip(x, c(TRUE, FALSE)), class = "opengwasr_argument")
  expect_error(og_flip(x, TRUE, beta = "nope"), class = "opengwasr_argument")
})

test_that("flip from effect_is_alt makes every aligned effect for ALT", {
  skip_if_no_local()
  aligned <- suppressWarnings(og_cpra(align_table(), ref = "ref_allele", genome = align_genome()))
  got <- og_flip(aligned, !aligned$effect_is_alt)
  expect_equal(got$beta[3], 0.12)
  expect_equal(got$eaf[3], 0.14)
  expect_equal(got$a1[3], "C")
  expect_equal(got$beta[5], aligned$beta[5])  # unaligned: flip is NA
})
