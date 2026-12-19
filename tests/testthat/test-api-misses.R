# Variant Misses and rsID aliases on the API Source (#56, API half): read from the Job's `metadata`
# (ogdb-api#251: `misses`, `aliases`, `misses_total`, `aliases_total`) and reported as a Local Source reports
# them, through the same owner (R/misses.R).
#
# The fake is the parity world (fake-server.R `fake_parity_world()`): its answers were made by
# fixtures/parity/generate.py through ogquery 0.16 on the bundled example Store Releases, following
# ogdb-api main (b1cd167). The expected values are hand-written literals (ogquery's own reasons, as
# test-local-misses.R reads them off `lookup()` on dense_completed), never from the R code under test.
# test-parity.R compares the two Sources on the same golden queries.

dense <- local_fake_api(n_synthetic = 0, parity = "three")
withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)
api <- fake_source(dense)

reasons <- c("swapped_alleles", "indel_absent", "position_absent", "cpra_absent")
asked <- c("1:619020:G:A", "1:700000:A:AT", "1:799999:C:T", "1:619020:A:T", "1:619020:A:G")

empty_misses_frame <- data.frame(identifier = character(), reason = character(), store_id = character(),
                                 release_id = character(), stringsAsFactors = FALSE)

test_that("og_associations() reports one Variant Miss per CPRA reason from the Job's metadata, none as a row", {
  w <- expect_warning(found <- og_associations(api, asked, "contract:a"), class = "opengwasr_variant_misses")
  expect_equal(found$cpra, "1:619020:A:G")
  expect_equal(w$counts, c(swapped_alleles = 1L, indel_absent = 1L, position_absent = 1L, cpra_absent = 1L))
  expect_identical(w$omitted, 0L)
  expect_equal(
    og_misses(found),
    data.frame(identifier = c("1:619020:G:A", "1:700000:A:AT", "1:799999:C:T", "1:619020:A:T"),
               reason = c("swapped_alleles", "indel_absent", "position_absent", "cpra_absent"),
               store_id = "contract", release_id = "dense_completed", stringsAsFactors = FALSE)
  )
})

test_that("a missing rsID is an rsid_absent Variant Miss on the API Source, and a merged one an alias message", {
  rs <- c("rs90001", "rs30002")
  w <- expect_warning(
    m <- expect_message(found <- og_associations(api, rs, "contract:a"), class = "opengwasr_rsid_alias"),
    class = "opengwasr_variant_misses"
  )
  # Not also "unresolved": the API said why.
  expect_false(inherits(w, "opengwasr_unresolved_variants"))
  expect_equal(w$counts, c(rsid_absent = 1L))
  expect_equal(m$aliases, data.frame(identifier = "rs90001", rsid = "rs10030", stringsAsFactors = FALSE))
  expect_equal(found$cpra, "1:629030:G:T")
  expect_equal(found$rsid, "rs10030")
  expect_equal(og_misses(found),
               data.frame(identifier = "rs30002", reason = "rsid_absent", store_id = "contract",
                          release_id = "dense_completed", stringsAsFactors = FALSE))
})

test_that("og_variants_rsid() reports its Variant Miss and its alias", {
  w <- expect_warning(
    m <- expect_message(x <- og_variants_rsid(api, c("rs90001", "rs10030", "rs30002"), releases = "contract"),
                        class = "opengwasr_rsid_alias"),
    class = "opengwasr_variant_misses"
  )
  expect_equal(w$counts, c(rsid_absent = 1L))
  expect_equal(m$aliases$identifier, "rs90001")
  expect_equal(x$cpra, "1:629030:G:T")
  expect_equal(og_misses(x)$identifier, "rs30002")
})

test_that("og_phewas() reports a Variant Miss of each CPRA reason, and of an rsID, once", {
  vars <- c("1:619020:G:A", "1:700000:A:AT", "1:799999:C:T", "1:619020:A:T", "rs30002", "rs90001")
  w <- expect_warning(
    x <- suppressMessages(og_phewas(api, vars, threshold = 1, releases = "contract")),
    class = "opengwasr_variant_misses"
  )
  expect_equal(w$counts, c(swapped_alleles = 1L, indel_absent = 1L, position_absent = 1L, cpra_absent = 1L,
                           rsid_absent = 1L))
  expect_equal(og_misses(x)$identifier, c("1:619020:G:A", "1:700000:A:AT", "1:799999:C:T", "1:619020:A:T", "rs30002"))
  expect_equal(unique(x$cpra), "1:629030:G:T")
})

test_that("a call with no Variant Miss warns of none, and og_misses() is an empty frame", {
  expect_no_warning(found <- og_phewas(api, "1:619020:A:G", threshold = 1))
  expect_equal(og_misses(found), empty_misses_frame)
  expect_null(attr(og_misses(found), "omitted"))
})

# The cap ------------------------------------------------------------------------------------------

# The Data API keeps 1,000 misses a Job and says how many there were (`misses_total`). The fake is made to
# send fewer: `keep` of each list, the totals as they were.
capped_fake <- function(keep, env = parent.frame()) {
  cut <- function(answers) {
    for (i in seq_along(answers$answers)) {
      m <- answers$answers[[i]]$metadata
      if (is.null(m$misses_total)) next
      answers$answers[[i]]$metadata$misses <- utils::head(m$misses, keep)
      answers$answers[[i]]$metadata$aliases <- utils::head(m$aliases, keep)
    }
    answers
  }
  fake_source(local_fake_api(n_synthetic = 0, parity = "three", parity_edit = cut, env = env))
}

test_that("a Job with more misses than it sent says so, and counts only what was sent", {
  two <- capped_fake(2)
  w <- expect_warning(found <- og_associations(two, asked, "contract:a"), class = "opengwasr_variant_misses")
  # misses_total is 4; the first two sent, in the API's order (by identifier): 1:619020:A:T, 1:619020:G:A.
  expect_equal(w$counts, c(swapped_alleles = 1L, cpra_absent = 1L))
  expect_identical(w$omitted, 2L)
  expect_match(conditionMessage(w), "at least 2 more", fixed = TRUE)
  expect_match(conditionMessage(w), "of those it sent only", fixed = TRUE)
  misses <- og_misses(found)
  expect_equal(sort(misses$identifier), c("1:619020:A:T", "1:619020:G:A"))
  expect_identical(attr(misses, "omitted"), 2L)
})

test_that("a Job whose misses were all sent has no `omitted`", {
  all <- capped_fake(1000)
  w <- expect_warning(found <- og_associations(all, asked, "contract:a"), class = "opengwasr_variant_misses")
  expect_identical(w$omitted, 0L)
  expect_null(attr(og_misses(found), "omitted"))
  expect_false(grepl("at least", conditionMessage(w)))
})

test_that("a Job that sent no miss of the `misses_total` it had still warns, and counts none", {
  none <- capped_fake(0)
  w <- expect_warning(found <- og_associations(none, asked, "contract:a"), class = "opengwasr_variant_misses")
  expect_length(w$counts, 0)
  expect_identical(w$omitted, 4L)
  expect_identical(attr(og_misses(found), "omitted"), 4L)
  expect_equal(nrow(og_misses(found)), 0)
})

test_that("an alias the Data API had but didn't send is said so in the message", {
  none <- capped_fake(0)
  m <- expect_message(
    suppressWarnings(og_variants_rsid(none, c("rs90001", "rs10030", "rs30002"), releases = "contract")),
    class = "opengwasr_rsid_alias"
  )
  expect_match(paste(conditionMessage(m), collapse = " "), "at least 1 more merged rsIDs than it sent")
})
