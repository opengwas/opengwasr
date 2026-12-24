# og_cpra() offline and og_flip(). The table and its answers are fixtures/align-table.csv and
# fixtures/align-expected.csv: the answers are ogquery 0.16's `align`, run once in Python
# (Byte Genome inst/genome/grch38.bytes), never computed by the R code under test. #65 reuses them
# for the API path.

align_table <- function() utils::read.csv(fake_data("align-table.csv"), stringsAsFactors = FALSE, na.strings = "")
align_genome <- function() system.file("genome", "grch38.bytes", package = "opengwasr")
align_long_table <- function() utils::read.csv(fake_data("align-long-table.csv"), stringsAsFactors = FALSE, na.strings = "")
digest_of_genome <- "de4cc2da34ccd27c9d3f81f4b39df7439d5f88566d4ce49fc9bb9748d9b36032"

fake <- local_fake_api()
api_cpra <- function(data, ...) {
  withr::with_options(list(opengwasr.url = NULL),
    withr::with_envvar(c(OPENGWAS_URL = fake$url(), OPENGWAS_DEV_KEY = fake_key,
                         OPENGWAS_DEV_USER = NA, OPENGWAS_JWT = NA),
      og_cpra(data, ...)))
}

test_that("og_cpra() aligns the shared table to ogquery's answers, row for row", {
  skip_if_no_local()
  x <- align_table()
  got <- suppressWarnings(og_cpra(x, ref = "ref_allele", genome = align_genome()))
  want <- utils::read.csv(fake_data("align-expected.csv"), stringsAsFactors = FALSE, na.strings = "",
                          colClasses = c(effect_is_alt = "logical"))
  expect_equal(names(got), c(names(x), "cpra", "ref", "alt", "effect_is_alt", "status"))
  expect_equal(got[names(want)], want, ignore_attr = TRUE)
  # Statistics and the user's own spelling are untouched.
  expect_equal(got[names(x)], x)
  expect_identical(og_provenance(got)$sequence_digest, digest_of_genome)
})

test_that("og_cpra() gives the same answers through the API and offline", {
  skip_if_no_local()
  x <- align_table()
  want <- suppressWarnings(og_cpra(x, ref = "ref_allele", genome = align_genome()))
  got <- suppressWarnings(api_cpra(x, ref = "ref_allele"))
  expect_equal(got, want, ignore_attr = TRUE)
  expect_identical(og_provenance(got)$sequence_digest, digest_of_genome)
})

test_that("og_cpra() batches under the API's row limit and keeps row order", {
  skip_if_no_local()
  fake_set(fake, "align_max_rows", 3, "100000")
  before <- raw_api(fake$url(), fake_key, "_fake/align")
  x <- align_table()
  got <- suppressWarnings(api_cpra(x, ref = "ref_allele"))
  after <- raw_api(fake$url(), fake_key, "_fake/align")
  want <- suppressWarnings(og_cpra(x, ref = "ref_allele", genome = align_genome()))
  expect_equal(got, want, ignore_attr = TRUE)
  expect_equal(after$info - before$info, 1L)
  expect_equal(after$post - before$post, 4L)
})

test_that("og_cpra() batches under the API's allele-cell limit", {
  fake_set(fake, "align_max_allele_cells", 402, "none")
  before <- raw_api(fake$url(), fake_key, "_fake/align")
  got <- api_cpra(align_long_table(), ref = "ref_allele")
  after <- raw_api(fake$url(), fake_key, "_fake/align")
  want <- utils::read.csv(fake_data("align-long-expected.csv"), stringsAsFactors = FALSE, na.strings = "",
                          colClasses = c(effect_is_alt = "logical"))
  expect_equal(got[names(want)], want, ignore_attr = TRUE)
  expect_equal(got$beta, align_long_table()$beta)
  expect_equal(after$post - before$post, 2L)
})

test_that("og_cpra() batches when the byte limit alone requires it", {
  fake_set(fake, "align_max_bytes", 500, "none")
  before <- raw_api(fake$url(), fake_key, "_fake/align")
  got <- api_cpra(align_long_table(), ref = "ref_allele")
  after <- raw_api(fake$url(), fake_key, "_fake/align")
  want <- utils::read.csv(fake_data("align-long-expected.csv"), stringsAsFactors = FALSE, na.strings = "",
                          colClasses = c(effect_is_alt = "logical"))
  expect_equal(got[names(want)], want, ignore_attr = TRUE)
  expect_equal(after$post - before$post, 3L)
})

test_that("a refusal after a successful batch fails without a partial result", {
  fake_set(fake, "align_max_rows", 3, "100000")
  fake_set(fake, "align_fail_at", 2, "none")
  e <- expect_error(suppressWarnings(api_cpra(align_table(), ref = "ref_allele")),
                    class = "opengwasr_batch_too_large")
  expect_equal(e$status, 413L)
})

test_that("every alignment batch must carry the same genome digest", {
  fake_set(fake, "align_max_rows", 3, "100000")
  fake_set(fake, "align_change_digest", "true", "false")
  e <- expect_error(suppressWarnings(api_cpra(align_table(), ref = "ref_allele")),
                    class = "opengwasr_cpra_digest_mismatch")
  expect_equal(e$digests, c(digest_of_genome, strrep("f", 64)))
  expect_match(conditionMessage(e), digest_of_genome, fixed = TRUE)
  expect_match(conditionMessage(e), strrep("f", 64), fixed = TRUE)
})

test_that("info and every alignment batch share one call deadline", {
  fake_set(fake, "align_max_rows", 5, "100000")
  withr::local_options(list(opengwasr.timeout = 2))
  clock <- local_virtual_clock(latency = list("api/align" = 0.75))
  e <- expect_error(suppressWarnings(api_cpra(align_table(), ref = "ref_allele")),
                    class = "opengwasr_timeout")
  expect_length(clock$requests, 3)
})

test_that("a refused alignment batch fails the whole API call", {
  fake_set(fake, "align_max_rows", 3, "100000")
  fake_set(fake, "align_fail", "batch_too_large", "none")
  e <- expect_error(suppressWarnings(api_cpra(align_table(), ref = "ref_allele")),
                    class = "opengwasr_batch_too_large")
  expect_equal(e$status, 413L)
  expect_equal(e$limit, 3L)
})

test_that("alignment API errors keep their class, status and message", {
  cases <- list(
    invalid_request = list(status = 400L, message = "rows[0].a1 must be text, not null"),
    unsupported_assembly = list(status = 422L, message = "Only GRCh38 is supported; 'GRCh37' was named. Nothing is guessed or lifted"),
    genome_incomplete = list(status = 500L, message = "The server's GRCh38 byte genome lacks a primary contig a row names: 3"),
    align_unavailable = list(status = 503L, message = "Alignment is unavailable: OGDB_GENOME names no readable GRCh38 byte genome on this server")
  )
  for (code in names(cases)) {
    fake_set(fake, "align_fail", code, "none")
    e <- expect_error(api_cpra(align_table()[1, ]), class = paste0("opengwasr_", code))
    expect_equal(e$status, cases[[code]]$status)
    expect_identical(e$api_message, cases[[code]]$message)
    expect_identical(conditionMessage(e), cases[[code]]$message)
  }
})

test_that("the API's missing-value refusal is passed on (ogdb-api accepts no null chr or allele)", {
  messages <- c(chr = "rows[0].chr must be text or an integer, not null",
                a1 = "rows[0].a1 must be text, not null",
                a2 = "rows[0].a2 must be text, not null")
  for (column in names(messages)) {
    x <- align_table()[1, ]
    x[[column]] <- NA
    e <- expect_error(api_cpra(x), class = "opengwasr_invalid_request")
    expect_identical(e$api_message, unname(messages[[column]]))
  }
  # A missing position is refused here, before any request: the API's ogquery 0.16 has no
  # `position_missing` (ogdb-api#316), as the Byte Genome path has with ogquery 0.20.
  x <- align_table()[1, ]
  x$pos <- NA
  expect_error(api_cpra(x), class = "opengwasr_argument")
})

test_that("a missing position is refused before any request when aligning through the API", {
  x <- align_table()[1:2, ]
  x$pos[2] <- NA
  before <- raw_api(fake$url(), fake_key, "_fake/align")
  expect_error(api_cpra(x), class = "opengwasr_argument")
  after <- raw_api(fake$url(), fake_key, "_fake/align")
  expect_equal(after, before)  # neither `info` nor `align` was called
})

test_that("the API refuses an allele over its per-field character cap", {
  x <- align_table()[1, ]
  x$a1 <- strrep("A", 10001)
  e <- expect_error(api_cpra(x), class = "opengwasr_invalid_request")
  expect_identical(e$api_message, "rows[0].a1 is 10001 characters; at most 10000")
})

test_that("the API warning counts the statuses it returned", {
  w <- expect_warning(api_cpra(align_table(), ref = "ref_allele"), class = "opengwasr_cpra_unaligned")
  expect_equal(w$counts, c(ref_mismatch = 1L, allele_not_reference = 1L, indel_unresolved = 1L,
                           off_sequence = 1L, contig_not_primary = 1L, invalid_allele = 1L))
  ok <- align_table()[c(1:4, 11), ]
  expect_no_warning(api_cpra(ok, ref = "ref_allele"))
})

test_that("an empty table keeps its columns and gains API provenance", {
  got <- api_cpra(align_table()[0, ], ref = "ref_allele")
  expect_equal(nrow(got), 0L)
  expect_equal(names(got), c(names(align_table()), "cpra", "ref", "alt", "effect_is_alt", "status"))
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

test_that("a one-row table aligns, however its alleles are spelt", {
  skip_if_no_local()
  one <- data.frame(chr = "chr1", pos = 690590L, a1 = "GC", a2 = "GCATG", ref_allele = "GCATG")
  got <- og_cpra(one, ref = "ref_allele", genome = align_genome())
  expect_equal(got$cpra, "1:690591:CATG:C")
  expect_equal(got$status, "ok")
  snv <- data.frame(chr = "1", pos = 619020L, a1 = "G", a2 = "A")
  expect_equal(og_cpra(snv, genome = align_genome())$cpra, "1:619020:A:G")
})

test_that("a missing chr, a1 or a2 keeps its row with a status from ogquery; a missing pos keeps its row as position_missing", {
  skip_if_no_local()
  x <- data.frame(chr = c("1", NA, "1", "1"), pos = c(619020L, 619020L, 619020L, 690590L),
                  a1 = c("G", "G", NA, "GC"), a2 = c("A", "A", "A", "GCATG"))
  w <- expect_warning(got <- og_cpra(x, genome = align_genome()), class = "opengwasr_cpra_unaligned")
  expect_equal(got$status, c("ok", "contig_not_primary", "invalid_allele", "indel_unresolved"))
  expect_equal(nrow(got), 4)
  expect_equal(w$counts, c(indel_unresolved = 1L, contig_not_primary = 1L, invalid_allele = 1L))
  x$pos[1] <- NA
  w <- expect_warning(got <- og_cpra(x, genome = align_genome()), class = "opengwasr_cpra_unaligned")
  expect_equal(got$status, c("position_missing", "contig_not_primary", "invalid_allele", "indel_unresolved"))
  expect_equal(nrow(got), 4)
  expect_true(all(is.na(got$cpra)))
  expect_equal(w$counts[["position_missing"]], 1L)
  expect_equal(x$pos, got$pos)  # the table is untouched, its NA included
  # A float column with NaN (what R's numeric NA becomes in Python), and a whole table of them.
  x$pos <- as.numeric(x$pos)
  got <- suppressWarnings(og_cpra(x, genome = align_genome()))
  expect_equal(got$status[1], "position_missing")
  y <- align_table()[1:2, ]
  y$pos <- NA_integer_
  got <- suppressWarnings(og_cpra(y, genome = align_genome()))
  expect_equal(got$status, rep("position_missing", 2))
})

test_that("an unreadable Byte Genome is refused with ogquery's reason", {
  skip_if_no_local()
  path <- withr::local_tempfile(fileext = ".bytes")
  file.copy(align_genome(), path)  # no sidecar .json beside it
  e <- expect_error(og_cpra(align_table(), genome = path), class = "opengwasr_byte_genome_refused")
  expect_match(e$reason, "no sidecar")
})

test_that("a column that isn't there is named with the columns the data has", {
  x <- align_table()
  e <- expect_error(og_cpra(x, chr = "chromosome", genome = "x"), class = "opengwasr_argument")
  expect_match(conditionMessage(e), "chromosome")
  expect_match(conditionMessage(e), "ref_allele")
  expect_error(og_flip(x, rep(TRUE, nrow(x)), beta = "nope"), "beta")
})

test_that("og_cpra() takes positions as numbers or integers, and refuses others", {
  skip_if_no_local()
  x <- align_table()[1:2, ]
  as_double <- x
  as_double$pos <- as.numeric(as_double$pos)
  expect_equal(og_cpra(as_double, genome = align_genome())$cpra, c("1:619020:A:G", "1:621022:G:A"))
  x$pos <- c(1.5, 2)
  expect_error(og_cpra(x, genome = align_genome()), class = "opengwasr_argument")
  expect_error(og_cpra(x, chr = "nope", genome = align_genome()), class = "opengwasr_argument")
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

test_that("og_flip() keeps factor alleles whose levels differ, and round-trips", {
  x <- data.frame(a1 = factor(c("G", "T", "C")), a2 = factor(c("A", "C", "T")), beta = c(1, 2, 3), eaf = c(0.1, 0.2, 0.3))
  flip <- c(TRUE, FALSE, TRUE)
  got <- expect_no_warning(og_flip(x, flip))
  expect_equal(as.character(got$a1), c("A", "T", "T"))
  expect_equal(as.character(got$a2), c("G", "C", "C"))
  expect_s3_class(got$a1, "factor")
  back <- og_flip(got, flip)
  expect_equal(as.character(back$a1), as.character(x$a1))
  expect_equal(as.character(back$a2), as.character(x$a2))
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

test_that("aligned rows join to a Local Source's Associations by cpra (the vignette's cpra-join)", {
  skip_if_no_local()
  aligned <- suppressWarnings(og_cpra(align_table(), ref = "ref_allele", genome = align_genome()))
  mine <- subset(og_flip(aligned, !aligned$effect_is_alt), status == "ok")
  local <- og_local(file.path(system.file("stores", package = "opengwasr"), "dense_c"))
  theirs <- suppressWarnings(og_associations(local, mine$cpra, "contract:a"))
  joined <- merge(mine[, c("cpra", "beta")], theirs[, c("cpra", "beta")], by = "cpra", suffixes = c("_mine", "_store"))
  joined <- joined[order(joined$cpra), ]
  expect_equal(joined$cpra, c("1:619020:A:G", "1:621022:G:A", "1:664065:T:C", "1:690591:CATG:C"))
  expect_equal(joined$beta_mine, c(0.45, -0.19, 0.12, 0.002))
  expect_equal(joined$beta_store, c(0.449354231, -0.187662933, 0.12359823, 0.002465994), tolerance = 1e-6)
})
