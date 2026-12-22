# Variant Misses, rsID aliases and identity errors on a Local Source (#56, Local half).
#
# The expected values are ogquery 0.16's own, read by eye from `StoreQuery.lookup()` and `.variants()`
# on the bundled dense_completed release (`Associations.misses`, `.aliases`; `VariantMissWarning.miss`,
# `RsidAliasWarning.alias`), never through opengwasr. The API half is test-api-misses.R: the fake
# Data API reports them as ogdb-api main does (#251), from generated answers.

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
  expect_equal(og_provenance(found)$total, 1)
  expect_equal(w$counts, c(swapped_alleles = 1L, indel_absent = 1L, position_absent = 1L,
                           cpra_absent = 1L, rsid_absent = 1L))
  expect_equal(
    og_misses(found),
    data.frame(identifier = c("1:619020:G:A", "1:700000:A:AT", "1:799999:C:T", "1:619020:A:T", "rs30002"),
               reason = c("swapped_alleles", "indel_absent", "position_absent", "cpra_absent", "rsid_absent"),
               store_id = "contract", release_id = "dense_completed", stringsAsFactors = FALSE)
  )
})

test_that("a missing rsID is an rsid_absent Variant Miss, and not also 'unresolved'", {
  skip_if_no_local()
  w <- expect_warning(found <- og_associations(local_source_of(), c("1:619020:A:G", "rs30002"), "contract:a"),
                      class = "opengwasr_variant_misses")
  expect_equal(w$counts, c(rsid_absent = 1L))
  expect_equal(og_misses(found)$identifier, "rs30002")
  expect_equal(og_misses(found)$reason, "rsid_absent")
  expect_equal(found$cpra, "1:619020:A:G")
})

test_that("a merged rsID is answered by its current one, with one classed message, on both verbs", {
  skip_if_no_local()
  m <- expect_message(found <- og_associations(local_source_of(), "rs90001", "contract:a"),
                      class = "opengwasr_rsid_alias")
  expect_equal(m$aliases, data.frame(identifier = "rs90001", rsid = "rs10030", stringsAsFactors = FALSE))
  expect_equal(found$cpra, "1:629030:G:T")
  expect_equal(found$rsid, "rs10030")
  expect_equal(og_misses(found), data.frame(identifier = character(), reason = character(),
                                            store_id = character(), release_id = character(),
                                            stringsAsFactors = FALSE))
  # The lookup answers with the current rsID's variant, and says so.
  m <- expect_message(x <- og_variants_rsid(local_source_of("dense"), "rs90001"), class = "opengwasr_rsid_alias")
  expect_equal(m$aliases$identifier, "rs90001")
  expect_equal(x$cpra, "1:629030:G:T")
  expect_equal(x$rsid, "rs10030")
})

test_that("a Local rsID names every CPRA it names, for PheWAS too, and an alias adds no duplicate", {
  skip_if_no_local()
  # rs5000 names 1:660561:T:A and 1:660561:T:C (ADR 0002): a PheWAS of it is one query per CPRA.
  x <- og_phewas(local_source_of("dense"), "rs5000", threshold = 1, analyses = "contract:a")
  expect_equal(x$cpra, c("1:660561:T:A", "1:660561:T:C"))
  # rs90001 is rs10030: asked together they are one variant, one row, one count.
  both <- suppressMessages(og_associations(local_source_of("dense"), c("rs90001", "rs10030"), "contract:a"))
  expect_equal(both$cpra, "1:629030:G:T")
  expect_equal(og_provenance(both)$total, 1)
  ph <- suppressMessages(og_phewas(local_source_of("dense"), c("rs90001", "rs10030"), threshold = 1,
                                   analyses = "contract:a"))
  expect_equal(nrow(ph), 1)
  expect_equal(og_provenance(ph)$total, 1)
})

test_that("an rsID in capitals behaves as in lower case: no false 'unresolved', the alias message, PheWAS rows", {
  skip_if_no_local()
  m <- expect_message(found <- og_associations(local_source_of(), "RS90001", "contract:a"),
                      class = "opengwasr_rsid_alias")
  expect_equal(found$cpra, "1:629030:G:T")
  expect_equal(m$aliases$identifier, "rs90001")
  ph <- suppressMessages(og_phewas(local_source_of("dense"), "RS90001", threshold = 1, analyses = "contract:a"))
  expect_equal(ph$cpra, "1:629030:G:T")
})

test_that("og_variants_rsid() on a Local Source keeps the Variant Miss of a missing rsID", {
  skip_if_no_local()
  w <- expect_warning(x <- og_variants_rsid(local_source_of("dense"), c("rs10030", "rs30002")),
                      class = "opengwasr_variant_misses")
  expect_equal(w$counts, c(rsid_absent = 1L))
  expect_equal(x$rsid, "rs10030")
  expect_equal(og_misses(x)$identifier, "rs30002")
  expect_equal(og_misses(x)$reason, "rsid_absent")
})

test_that("only the misses of identifiers the user gave are reported, not of opengwasr's own expansion", {
  skip_if_no_local()
  # rs10172 is 2:11002:G:C in one Store Release only; looking the expanded CPRA up in the others
  # misses at the position, but that is opengwasr's lookup, not the user's miss. The user's is the
  # rsID's own, where the release doesn't hold it.
  w <- expect_warning(x <- og_associations(local_source_of(), "rs10172",
                                           c("contract:a", "contract-ragged:a", "contract-hybrid:a")),
                      class = "opengwasr_variant_misses")
  expect_equal(w$counts, c(rsid_absent = 1L))
  expect_equal(unique(og_misses(x)$identifier), "rs10172")
  expect_false("position_absent" %in% og_misses(x)$reason)
})

test_that("a Local PheWAS reports the Variant Misses of a CPRA, per Store Release", {
  skip_if_no_local()
  w <- expect_warning(x <- og_phewas(local_source_of(), c("1:799999:C:T", "1:619020:A:G")),
                      class = "opengwasr_variant_misses")
  expect_equal(w$counts, c(position_absent = 1L))
  # The default Local Source holds three GWAS Stores, and each misses it.
  expect_equal(og_misses(x)$store_id, c("contract", "contract-ragged", "contract-hybrid"))
  expect_equal(unique(og_misses(x)$identifier), "1:799999:C:T")
  expect_gt(nrow(x), 0)
})

test_that("a call with no Variant Miss warns of none, and og_misses() is an empty frame", {
  skip_if_no_local()
  expect_no_warning(found <- og_associations(local_source_of(), "1:619020:A:G", "contract:a"))
  expect_equal(og_misses(found), data.frame(identifier = character(), reason = character(),
                                            store_id = character(), release_id = character(),
                                            stringsAsFactors = FALSE))
})

test_that("og_misses() refuses a frame whose rows changed, as og_provenance() does", {
  skip_if_no_local()
  found <- suppressWarnings(og_associations(local_source_of(), c("1:619020:A:G", "1:621022:G:A", "rs30002"), "contract:a"))
  expect_equal(nrow(og_misses(found)), 1)
  expect_warning(none <- og_misses(found[0, ]), class = "opengwasr_provenance_stale")
  expect_null(none)
  expect_warning(some <- og_misses(found[1, ]), class = "opengwasr_provenance_stale")
  expect_null(some)
  expect_error(og_misses(data.frame(a = 1)), class = "opengwasr_no_provenance")
})

# Python warnings ----------------------------------------------------------------------------------

test_that("ogquery's miss and alias warnings are read, and no Python warning of them reaches stderr", {
  skip_if_no_local()
  err <- reticulate::py_capture_output(
    x <- suppressWarnings(suppressMessages(og_variants_rsid(local_source_of(), c("rs30002", "rs90001", "rs10030")))), type = "stderr")
  expect_false(grepl("Warning", err, fixed = TRUE))
  # Nor ogquery's log lines of the same: opengwasr reports them itself.
  expect_false(grepl("variant not found|rsid merged", err))
  expect_equal(unique(x$rsid), "rs10030")
})

test_that("a Python warning of any other kind still reaches the user", {
  skip_if_no_local()
  reticulate::py_run_string(paste0("import warnings\n",
                                   "class FakeFacade:\n",
                                   "    def variants(self, identifiers):\n",
                                   "        warnings.warn('an unrelated warning', RuntimeWarning)\n",
                                   "        return {}\n"))
  err <- reticulate::py_capture_output(read <- local_read_variants(reticulate::py$FakeFacade(), "rs1"), type = "stderr")
  expect_match(err, "an unrelated warning", fixed = TRUE)
  expect_equal(nrow(read$rows), 0)
  expect_length(read$record$misses, 0)
})

test_that("a warning raised before ogquery raises still surfaces, with the mapped error", {
  skip_if_no_local()
  reticulate::py_run_string(paste0("import warnings\n",
                                   "class RaisingFacade:\n",
                                   "    def variants(self, identifiers):\n",
                                   "        warnings.warn('before the error', RuntimeWarning)\n",
                                   "        raise RuntimeError('boom')\n"))
  err <- reticulate::py_capture_output(
    expect_error(local_read_variants(reticulate::py$RaisingFacade(), "rs1")), type = "stderr")
  expect_match(err, "before the error", fixed = TRUE)
})

test_that("under Python's warnings-as-errors policy an unrelated warning is Python's to raise", {
  skip_if_no_local()
  reticulate::py_run_string(paste0("import warnings\n",
                                   "class WarnFacade:\n",
                                   "    def variants(self, identifiers):\n",
                                   "        warnings.warn('policy', RuntimeWarning)\n",
                                   "        return {}\n"))
  warnings <- reticulate::import("warnings", convert = FALSE)
  with(warnings$catch_warnings(), {
    warnings$simplefilter("error", reticulate::import_builtins()$RuntimeWarning)
    expect_error(local_read_variants(reticulate::py$WarnFacade(), "rs1"), "policy")
  })
})

# Identity errors ----------------------------------------------------------------------------------

test_that("an identifier that is no CPRA, or an unsupported chromosome, is opengwasr_identity_malformed", {
  skip_if_no_local()
  e <- expect_error(og_associations(local_source_of(), "banana", "contract:a"), class = "opengwasr_identity_malformed")
  expect_s3_class(e, "opengwasr_identity")
  expect_s3_class(e, "opengwasr_error")
  # ogquery 0.20: the identifier as it was asked is a field of the condition.
  expect_equal(e$identifier, "banana")
  e <- expect_error(og_associations(local_source_of(), "99:5:A:C", "contract:a"), class = "opengwasr_identity_malformed")
  expect_equal(e$chromosome, "99")
  expect_equal(e$identifier, "99:5:A:C")
  e <- expect_error(og_associations(local_source_of(), "1:5:A:N", "contract:a"), class = "opengwasr_identity_malformed")
  expect_equal(e$identifier, "1:5:A:N")
  e <- expect_error(og_phewas(local_source_of(), "banana"), class = "opengwasr_identity_malformed")
  expect_equal(e$identifier, "banana")
})

test_that("a CPRA not in normal form is opengwasr_cpra_not_normal, with the CPRA it would be", {
  skip_if_no_local()
  e <- expect_error(og_associations(local_source_of(), "1:619020:AT:AC", "contract:a"),
                    class = "opengwasr_cpra_not_normal")
  expect_s3_class(e, "opengwasr_identity")
  expect_equal(e$identifier, "1:619020:AT:AC")
  expect_equal(e$trimmed, "1:619021:T:C")
  expect_error(og_phewas(local_source_of(), "1:619020:AT:AC"), class = "opengwasr_cpra_not_normal")
})

# ogquery 0.19 (#66): a completed release that records `completion_reference_n` states an imputed row's
# effective_n from it, so a blank sample_size no longer matters there. A `variant_level` Analysis (b) of a
# completed release that records none has no reference N ogquery will state: refused by name.
test_that("a completed release without completion_reference_n, and a variant_level Analysis, is opengwasr_sample_size_missing", {
  skip_if_no_local()
  path <- copy_release("dense", environment())
  table <- file.path(path, "analyses.tsv")
  analyses <- utils::read.delim(table, colClasses = "character", check.names = FALSE, quote = "")
  analyses$completion_reference_n <- NULL
  utils::write.table(analyses, table, sep = "\t", quote = FALSE, row.names = FALSE, na = "")
  damaged <- og_local(path)
  # Not an identity error, whatever it names: the data are damaged, not the identifiers.
  e <- expect_error(og_range(damaged, "contract:b", chromosome = "1", start = 630000, end = 637000),
                    class = "opengwasr_sample_size_missing")
  expect_false(inherits(e, "opengwasr_identity"))
  # ogquery 0.20: every Analysis lacking a usable N, by its id, as `og_analyses()` gives it.
  expect_equal(e$ids, "contract:b")
  expect_true(all(e$ids %in% og_analyses(damaged)$id))
  expect_no_error(og_range(damaged, "contract:b", chromosome = "1", start = 630000, end = 637000,
                           observed_only = TRUE))
})

# KNOWN LIMITATION (ogquery 0.20, ogquery#76): `phewas()` and
# `range_phewas()` take no Analysis selection and derive Effective N for every Analysis, so an Analysis the
# caller didn't ask for, here `b`, refuses a query for `a`. opengwasr cuts Analyses only after ogquery answers
# and builds nothing around it. Pins today's behaviour: when ogquery limits the derivation to the Analyses
# asked for, the two refusals below stop and this test is to assert the answers instead.
test_that("KNOWN LIMITATION: an unrequested Analysis with no reference N refuses a range or PheWAS query for another", {
  skip_if_no_local()
  path <- copy_release("dense", environment())
  table <- file.path(path, "analyses.tsv")
  analyses <- utils::read.delim(table, colClasses = "character", check.names = FALSE, quote = "")
  analyses$completion_reference_n <- NULL
  utils::write.table(analyses, table, sep = "\t", quote = FALSE, row.names = FALSE, na = "")
  damaged <- og_local(path)
  # ogquery 0.20 names the unrequested Analysis, `b`, in `analysis_ids`; keep it pinned.
  e <- expect_error(og_range(damaged, "contract:a", chromosome = "1", start = 630000, end = 637000),
                    class = "opengwasr_sample_size_missing")
  expect_equal(e$ids, "contract:b")
  e <- expect_error(og_phewas(damaged, "1:630281:T:C", "contract:a", threshold = 1),
                    class = "opengwasr_sample_size_missing")
  expect_equal(e$ids, "contract:b")
  # A lookup takes the Analysis selection, so it answers a.
  expect_equal(nrow(og_associations(damaged, "1:630281:T:C", "contract:a")), 1L)
})

test_that("og_variant_subset() names the Analysis lacking a reference N as <store_id>:<analysis_id>", {
  skip_if_no_local()
  path <- copy_release("dense", environment())
  table <- file.path(path, "analyses.tsv")
  analyses <- utils::read.delim(table, colClasses = "character", check.names = FALSE, quote = "")
  analyses$completion_reference_n <- NULL
  utils::write.table(analyses, table, sep = "\t", quote = FALSE, row.names = FALSE, na = "")
  damaged <- og_local(path)
  e <- expect_error(og_variant_subset(damaged, "contract:b", subset = "contract"),
                    class = "opengwasr_sample_size_missing")
  expect_equal(e$ids, "contract:b")
})

# The API Source ------------------------------------------------------------------------------------

fake <- local_fake_api(n_synthetic = 1)
withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)

test_api("on the API Source og_misses() is an empty frame with the right columns, until ogdb-api#251", {
  found <- og_associations(src, "16:53767042:T:C", "OGS-00011:GCST003116", releases = "OGS-00011/OGS-00011-completed")
  expect_equal(og_misses(found), data.frame(identifier = character(), reason = character(),
                                            store_id = character(), release_id = character(),
                                            stringsAsFactors = FALSE))
}, live = FALSE)
