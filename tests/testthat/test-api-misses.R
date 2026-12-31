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

# The default fake, as ogdb-api main reports (#56 fix round 1) --------------------------------------------
# It holds rs6567160 (18:60161902:T:C) and the two CPRAs of rs1421085, and two merged rsIDs: rs90001 into
# rs6567160, rs90002 into rs1421085. Each has an Association in OGS-00011:GCST003116.

plain_fake <- local_fake_api(n_synthetic = 0)
plain <- fake_source(plain_fake)
cad <- "OGS-00011:GCST003116"

test_that("two merged rsIDs are two aliases, and every verb answers, on the API Source", {
  m <- expect_message(x <- og_variants_rsid(plain, c("rs90001", "rs90002"), releases = "OGS-00011"), class = "opengwasr_rsid_alias")
  expect_equal(m$aliases$identifier, c("rs90001", "rs90002"))
  expect_equal(m$aliases$rsid, c("rs6567160", "rs1421085"))
  expect_equal(sort(x$cpra), c("16:53767042:A:G", "16:53767042:T:C", "18:60161902:T:C"))
  m <- expect_message(a <- og_associations(plain, c("rs90001", "rs90002"), cad), class = "opengwasr_rsid_alias")
  expect_equal(m$aliases$identifier, c("rs90001", "rs90002"))
  expect_equal(sort(a$cpra), c("16:53767042:T:C", "18:60161902:T:C"))
  suppressMessages(p <- og_phewas(plain, c("rs90001", "rs90002"), threshold = 1, analyses = cad))
  expect_equal(sort(p$cpra), c("16:53767042:T:C", "18:60161902:T:C"))
})

test_that("two merged rsIDs are two aliases, and every verb answers, on a Local Source", {
  skip_if_no_local()
  src <- local_source_of("dense")
  m <- expect_message(x <- og_variants_rsid(src, c("rs90001", "rs90002")), class = "opengwasr_rsid_alias")
  expect_equal(m$aliases$identifier, c("rs90001", "rs90002"))
  expect_gt(nrow(x), 1)
  suppressMessages(a <- og_associations(src, c("rs90001", "rs90002"), "contract:a"))
  expect_gt(nrow(a), 1)
  suppressMessages(p <- og_phewas(src, c("rs90001", "rs90002"), threshold = 1, analyses = "contract:a"))
  expect_gt(nrow(p), 1)
})

test_that("a PheWAS plans from every CPRA the rsID lookup returned, whatever the alias cap dropped", {
  fake_set(plain_fake, "diagnostics_cap", "1", "1000")
  # (Asked in this order: a Job is found by its body, and an earlier test asked the other.) rs90002's alias isn't sent (the cap is 1), but its variants are.
  m <- expect_message(x <- og_variants_rsid(plain, c("rs90002", "rs90001"), releases = "OGS-00011"), class = "opengwasr_rsid_alias")
  expect_equal(m$aliases$identifier, "rs90001")
  expect_equal(sort(x$cpra), c("16:53767042:A:G", "16:53767042:T:C", "18:60161902:T:C"))
  suppressMessages(p <- og_phewas(plain, c("rs90002", "rs90001"), threshold = 1, analyses = cad))
  expect_equal(sort(p$cpra), c("16:53767042:T:C", "18:60161902:T:C"))
})

test_that("the default fake reports an rsID it doesn't hold as a Variant Miss", {
  w <- expect_warning(a <- og_associations(plain, c("rs1421085", "rs999999999"), cad),
                      class = "opengwasr_variant_misses")
  expect_equal(w$counts, c(rsid_absent = 1L))
  expect_equal(og_misses(a)$identifier, "rs999999999")
})

test_that("`omitted` counts the misses of identifiers the user gave, not of opengwasr's expansion", {
  # The fake holds rs1421085 in OGS-00011 only. With a cap of 1: the lookup misses it once, in OGS-00009
  # (nothing left out). The Association Job asks the two CPRAs opengwasr expanded it to, and misses both in
  # OGS-00009: its metadata sends one of two. That excess isn't the user's.
  fake_set(plain_fake, "diagnostics_cap", "1", "1000")
  w <- expect_warning(a <- og_associations(plain, "rs1421085", c(cad, "OGS-00009:ukb-b-19953")),
                      class = "opengwasr_variant_misses")
  expect_equal(w$counts, c(rsid_absent = 1L))
  expect_identical(w$omitted, 0L)
  expect_null(attr(og_misses(a), "omitted"))
  expect_equal(og_misses(a)$identifier, "rs1421085")
  # The user's own excess is still said: 2 unknown rsIDs asked, 1 sent.
  w <- expect_warning(a <- og_associations(plain, c("rs999999991", "rs999999992"), c(cad, "OGS-00009:ukb-b-19953")),
                      class = "opengwasr_variant_misses")
  expect_gt(w$omitted, 0L)
})

# Fix round 2 ---------------------------------------------------------------------------------------------

test_that("a valid CPRA spelling the API canonicalises still reports its Variant Miss, on both verbs", {
  # The Data API names the miss by the canonical `1:799999:C:T` (ogdb-api's `check_variant`); opengwasr
  # normalises nothing, and drops only the misses of CPRAs it expanded from an rsID.
  w <- expect_warning(a <- og_associations(plain, "chr1:799999:c:t", cad), class = "opengwasr_variant_misses")
  expect_equal(w$counts, c(position_absent = 1L))
  expect_equal(og_misses(a)$identifier, "1:799999:C:T")
  w <- expect_warning(p <- og_phewas(plain, "chr1:799999:c:t", threshold = 1, analyses = cad),
                      class = "opengwasr_variant_misses")
  expect_equal(w$counts, c(position_absent = 1L))
  expect_equal(og_misses(p)$identifier, "1:799999:C:T")
})

test_that("a Job that mixes the user's CPRAs with expanded ones flags truncation, and gives no `omitted`", {
  # rs1421085 expands to 16:53767042:A:G and :T:C; the user also gave :T:C. In OGS-00009 the Association Job
  # misses both; with a cap of 1 it sends one of two, and which user misses are left out can't be known.
  fake_set(plain_fake, "diagnostics_cap", "1", "1000")
  w <- expect_warning(a <- og_associations(plain, c("rs1421085", "16:53767042:T:C"), c(cad, "OGS-00009:ukb-b-19953")),
                      class = "opengwasr_variant_misses")
  expect_identical(w$omitted, 0L)
  expect_true(w$truncated)
  expect_match(conditionMessage(w), "may be more", fixed = TRUE)
  expect_true(attr(og_misses(a), "truncated"))
  expect_null(attr(og_misses(a), "omitted"))
})

test_that("expanded-only Jobs never flag truncation", {
  fake_set(plain_fake, "diagnostics_cap", "1", "1000")
  w <- expect_warning(a <- og_associations(plain, "rs1421085", c(cad, "OGS-00009:ukb-b-19953")),
                      class = "opengwasr_variant_misses")
  expect_false(w$truncated)
  expect_null(attr(og_misses(a), "truncated"))
})

# Identity errors and a missing sample size (ogdb-api#311) ------------------------------------------

fake <- plain_fake  # test_api()'s fake

test_api("an identifier that names no variant is opengwasr_identity_malformed on the API Source, on every verb", {
  bmi <- "OGS-00011:GCST90029007"
  eur <- og_api(inherit = src, ld = "EUR")
  refused <- function(call) {
    e <- expect_error(call, class = "opengwasr_identity_malformed")
    expect_s3_class(e, "opengwasr_identity")
    expect_identical(e$api_error, "identity_malformed")
    expect_null(e$trimmed)
    e$identifier
  }
  expect_equal(refused(og_associations(src, "banana", bmi)), "banana")
  expect_equal(refused(og_associations(src, "99:5:A:C", bmi)), "99:5:A:C")
  expect_equal(refused(og_associations(src, "1:5:A:N", bmi)), "1:5:A:N")
  expect_equal(refused(og_phewas(src, "banana", releases = "OGS-00011")), "banana")
  expect_equal(refused(og_variants_rsid(src, "rs0000001", releases = "OGS-00011")), "rs0000001")
  expect_equal(refused(og_ld_matrix(eur, c("banana", "1:5:A:C"))), "banana")
})

test_api("the API reads a CPRA's chromosome, position and alleles as ogquery does", {
  bmi <- "OGS-00011:GCST90029007"
  eur <- og_api(inherit = src, ld = "EUR")
  # Refused: a label no CPRA has, a position with a leading zero or of 0, equal alleles.
  for (variant in c("XY:5:A:C", "01:5:A:C", "1:05:A:C", "1:0:A:C", "1:5:A:A", "1:5:A:*")) {
    for (ask in list(function() og_associations(src, variant, bmi), function() og_ld_reflookup(eur, variant))) {
      e <- expect_error(ask(), class = "opengwasr_identity_malformed", info = variant)
      expect_equal(e$identifier, variant)
    }
  }
  # Read: `chr` in any case, a chromosome's aliases, alleles in lower case.
  for (variant in c("CHR1:5:a:c", "x:5:A:C", "23:5:A:C")) {
    expect_equal(og_ld_reflookup(eur, variant)$cpra, variant)
  }
  # A held Association is found however its CPRA is spelt.
  for (spelt in c("CHR16:53767042:t:c", "16:53767042:T:C ")) {
    expect_equal(og_associations(src, spelt, bmi)$cpra, "16:53767042:T:C")
    expect_equal(og_phewas(src, spelt, releases = "OGS-00011")$id, og_phewas(src, "16:53767042:T:C", releases = "OGS-00011")$id)
  }
  # A position's chromosome is read by the same aliases (ogdb-api#221).
  at <- og_variants_chrpos(src, "16:53767042", releases = "OGS-00011")
  expect_true("16:53767042:T:C" %in% at$cpra)
  expect_equal(og_variants_chrpos(src, "CHR16:53767042", releases = "OGS-00011"), at, ignore_attr = TRUE)
  expect_equal(nrow(suppressWarnings(og_variants_chrpos(src, "16:53767042:A:C", releases = "OGS-00011"))), 0)
})

test_that("the fake's /api/variants/rsid takes rsIDs only, as the API does", {
  for (variant in c("1:5:A:C", "1:5:AG:GG", "banana", "RS123")) {
    resp <- httr2::request(paste0(sub("/$", "", fake$url()), "/api/variants/rsid")) |>
      httr2::req_auth_bearer_token(fake_key) |>
      httr2::req_headers(`X-OGDB-User` = "test") |>
      httr2::req_body_json(list(rsids = list(variant), releases = list(list(store_id = "OGS-00011", release_id = "x")))) |>
      httr2::req_error(is_error = function(r) FALSE) |>
      httr2::req_perform()
    body <- httr2::resp_body_json(resp)
    expect_equal(body$error, "identity_malformed", info = variant)
    expect_equal(body$message, paste0("`rsids` '", variant, "' is not an rsID (rs and digits, such as rs123)"))
    expect_null(body$trimmed)
  }
})

test_api("a CPRA not in normal form is opengwasr_cpra_not_normal on the API Source, with the CPRA it would be", {
  bmi <- "OGS-00011:GCST90029007"
  given <- "16:53767041:CT:CC"
  for (ask in list(function() og_associations(src, given, bmi),
                   function() og_phewas(src, given, releases = "OGS-00011"),
                   function() og_ld_matrix(og_api(inherit = src, ld = "EUR"), c(given, "1:5:A:C")))) {
    e <- expect_error(ask(), class = "opengwasr_cpra_not_normal")
    expect_s3_class(e, "opengwasr_identity")
    expect_equal(e$identifier, given)
    expect_equal(e$trimmed, "16:53767042:T:C")
  }
})

test_that("a Job stopped for a missing sample size is opengwasr_sample_size_missing, naming the Analyses", {
  fake_set(plain_fake, "job", "failed_sample_size", "normal")
  e <- expect_error(og_associations(plain, "16:53767042:T:C", cad), class = "opengwasr_sample_size_missing")
  expect_s3_class(e, "opengwasr_job_failed")
  expect_false(inherits(e, "opengwasr_identity"))
  expect_equal(e$ids, cad)
  # The release that refused, wherever it comes in the Job.
  asked <- c("OGS-00009:ukb-b-19953", cad)
  both <- expect_error(og_associations(plain, "16:53767042:T:C", asked), class = "opengwasr_sample_size_missing")
  expect_equal(both$ids, cad)
  expect_equal(both$store_id, "OGS-00011")
  # `ids` are what was asked for, so leaving them out answers the rest.
  expect_no_error(suppressWarnings(og_associations(plain, "16:53767042:T:C", setdiff(asked, both$ids))))  # a Variant Miss
  expect_equal(e$analyses, list("GCST003116"))
  expect_equal(paste0(e$store_id, "/", e$release_id), "OGS-00011/OGS-00011-completed")
  expect_match(conditionMessage(e), "Refused by Store Release `OGS-00011/OGS-00011-completed`.", fixed = TRUE)
  expect_equal(e$analyses_total, 1L)
  expect_false(e$retryable)
})

test_that("an API that doesn't name the Store Release (before ogdb-api#325) gives the bare Analysis ids", {
  fake_set(plain_fake, "job", "failed_sample_size_unnamed", "normal")
  e <- expect_error(og_associations(plain, "16:53767042:T:C", cad), class = "opengwasr_sample_size_missing")
  expect_equal(e$ids, "GCST003116")
  expect_null(e$store_id)
  expect_no_match(conditionMessage(e), "Refused by")
})
