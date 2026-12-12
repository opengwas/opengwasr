# Variant Misses, rsID aliases and identity errors on a Local Source (#56, Local half).
#
# The expected values are ogquery 0.16's own, read by eye from `StoreQuery.lookup()` on the bundled
# dense_completed release (`Associations.misses`, `.aliases`), never through opengwasr. The API half
# waits for ogdb-api#251: the fake Data API reports no misses, and invents none.

asked <- c("1:619020:G:A", "1:700000:A:AT", "1:799999:C:T", "1:619020:A:T", "rs30002", "rs90001", "rs10030")

test_that("a Local Source gives one Variant Miss per reason, none as a row, and one counted warning", {
  skip_if_no_local()
  w <- expect_warning(
    found <- suppressMessages(og_associations(local_source_of(), asked, "contract:a")),
    class = "opengwasr_variant_misses"
  )
  # rs90001 was merged into rs10030, which was asked too: one row, answered once.
  expect_equal(found$cpra, "1:629030:G:T")
  expect_equal(found$rsid, "rs10030")
  expect_equal(w$counts, c(swapped_alleles = 1L, indel_absent = 1L, position_absent = 1L,
                           cpra_absent = 1L, rsid_absent = 1L))
  expect_match(conditionMessage(w), "5 identifiers named no variant", fixed = TRUE)
  expect_equal(
    og_misses(found),
    data.frame(identifier = c("1:619020:G:A", "1:700000:A:AT", "1:799999:C:T", "1:619020:A:T", "rs30002"),
               reason = c("swapped_alleles", "indel_absent", "position_absent", "cpra_absent", "rsid_absent"),
               store_id = "contract", release_id = "dense_completed", stringsAsFactors = FALSE)
  )
})

test_that("a merged rsID is answered by its current one, with one classed message", {
  skip_if_no_local()
  m <- expect_message(found <- og_associations(local_source_of(), "rs90001", "contract:a"),
                      class = "opengwasr_rsid_alias")
  expect_equal(m$aliases, data.frame(identifier = "rs90001", rsid = "rs10030", stringsAsFactors = FALSE))
  expect_match(conditionMessage(m), "rs90001 was merged into rs10030, and is answered by it.", fixed = TRUE)
  expect_equal(found$rsid, "rs10030")
  expect_equal(nrow(og_misses(found)), 0)
})

test_that("a call with no Variant Miss warns of none, and og_misses() is an empty frame", {
  skip_if_no_local()
  expect_no_warning(found <- og_associations(local_source_of(), "1:619020:A:G", "contract:a"))
  expect_equal(og_misses(found), empty_misses())
})

test_that("a Local PheWAS reports the same Variant Misses", {
  skip_if_no_local()
  w <- expect_warning(x <- og_phewas(local_source_of(), c("rs30002", "1:619020:A:G")),
                      class = "opengwasr_variant_misses")
  expect_equal(w$counts, c(rsid_absent = 1L))
  # The default Local Source holds three GWAS Stores, and each misses it.
  expect_equal(og_misses(x)$store_id, c("contract", "contract-ragged", "contract-hybrid"))
  expect_equal(unique(og_misses(x)$identifier), "rs30002")
  expect_gt(nrow(x), 0)
})

test_that("og_misses() reads the attachment as og_provenance() does: stale rows are refused", {
  skip_if_no_local()
  found <- suppressWarnings(og_associations(local_source_of(), c("1:619020:A:G", "rs30002"), "contract:a"))
  expect_warning(og_misses(found[0, ]), class = "opengwasr_provenance_stale")
  expect_error(og_misses(data.frame(a = 1)), class = "opengwasr_no_provenance")
})

test_that("ogquery's Python warnings for a miss or a merged rsID don't reach stderr", {
  skip_if_no_local()
  err <- reticulate::py_capture_output(
    x <- og_variants_rsid(local_source_of(), c("rs30002", "rs90001", "rs10030")), type = "stderr")
  expect_equal(err, "")
  expect_equal(unique(x$rsid), "rs10030")
})

# Identity errors ----------------------------------------------------------------------------------

test_that("an identifier that is no CPRA or rsID, or an unsupported chromosome, is opengwasr_identity_malformed", {
  skip_if_no_local()
  for (bad in c("banana", "99:5:A:C", "1:5:A:N")) {
    e <- expect_error(og_associations(local_source_of(), bad, "contract:a"), class = "opengwasr_identity_malformed")
    expect_s3_class(e, "opengwasr_identity")
    expect_s3_class(e, "opengwasr_error")
    expect_equal(e$identifier, bad)
  }
  e <- expect_error(og_associations(local_source_of(), "banana", "contract:a"), class = "opengwasr_identity_malformed")
  expect_match(conditionMessage(e), "'banana' is not a CPRA, chrom:pos:REF:ALT", fixed = TRUE)
})

test_that("a CPRA not in normal form is opengwasr_cpra_not_normal, naming the CPRA it would be", {
  skip_if_no_local()
  e <- expect_error(og_associations(local_source_of(), "1:619020:AT:AC", "contract:a"),
                    class = "opengwasr_cpra_not_normal")
  expect_s3_class(e, "opengwasr_identity")
  expect_equal(e$identifier, "1:619020:AT:AC")
  expect_equal(e$trimmed, "1:619021:T:C")
  expect_match(conditionMessage(e), "is not a normal CPRA", fixed = TRUE)
  expect_error(og_phewas(local_source_of(), "1:619020:AT:AC"), class = "opengwasr_cpra_not_normal")
})

test_that("a Store Release that lacks a sample size is opengwasr_sample_size_missing, not an identity error", {
  # ogquery's own message (associations/record.py `with_sample_sizes`) names the Analyses.
  cnd <- simpleError(paste0("2 Analysis(es) with imputed associations record no positive sample_size, so their ",
                            "effective_n cannot be stated (analysis_index (analysis_id): 0 (a), 2 (c)); a ",
                            "Reference-Completed Store never completes such an Analysis"))
  e <- expect_error(local_sample_size_missing(cnd, "contract"), class = "opengwasr_sample_size_missing")
  expect_equal(e$ids, c("contract:a", "contract:c"))
  expect_false(inherits(e, "opengwasr_identity"))
  expect_match(conditionMessage(e), "record no positive sample_size", fixed = TRUE)
})

# The API Source ------------------------------------------------------------------------------------

fake <- local_fake_api(n_synthetic = 1)
withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)

test_api("on the API Source og_misses() is an empty frame with the right columns, until ogdb-api#251", {
  found <- og_associations(src, "16:53767042:C:T", "OGS-00011:GCST003116", releases = "OGS-00011/OGS-00011-completed")
  expect_equal(og_misses(found), empty_misses())
  expect_equal(names(og_misses(found)), c("identifier", "reason", "store_id", "release_id"))
}, live = FALSE)
