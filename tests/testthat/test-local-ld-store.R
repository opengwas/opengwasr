# A downloaded LD Store on a Local Source (#59, ADR 0006's clarification of 9 December 2026):
# `og_local(gwas, ld = path)` and `og_local(ld = path)`. Every LD verb is answered by ogquery's LD
# operations, the Data API's own rules (`ogquery.ld.operations`, ogquery#80; R/local-request.R),
# with no PLINK and no network. The fixture is ogquery's contract LD Store (inst/ld/SOURCE).
# Expected values are literals read from ogquery directly (`ogquery.ld.open(path)`, then
# `ogquery.ld.operations.matrix()`, `proxies()`, `reflookup()` and `clump()`), never through opengwasr.

withr::local_options(opengwasr.progress = FALSE)

fake <- local_fake_api(n_synthetic = 1)

bmi <- "contract:a"
t_far <- 0.10472361809045226   # the fixture's provenance `t_far`
label <- "store-reader-contract-EUR"  # its reference panel's name (provenance `panel.id`)
four <- c("1:621022:G:A", "1:619020:A:G", "X:96827:C:T", "X:97828:A:C")

with_ld <- function() local_source_of("dense", ld = example_ld_store())
ld_only <- function() local_source_of(character(), ld = example_ld_store())

test_that("og_local(ld = ) reads an LD Store's kind and limits from its manifest", {
  skip_if_no_local()
  src <- with_ld()
  ld <- og_ld_resource(src)
  expect_identical(ld$kind, "ld_store")
  expect_identical(ld$path, example_ld_store())
  expect_identical(ld$label, label)
  expect_identical(ld$ld_id, NA_character_)
  expect_identical(ld$ancestry, "EUR")
  expect_identical(ld$t_far, t_far)
  expect_identical(ld$t_far_by_chromosome, c(`1` = t_far, `2` = t_far, X = t_far))
  expect_identical(ld$t_partner, 0.01)
  expect_identical(ld$near_bp, 3e6)
  expect_identical(ld$far_bp, 1e7)
  expect_true(paste0("\u2022 LD resource: LD Store ", example_ld_store()) %in% format(src))
  # An LD-only Local Source holds no Store Releases.
  expect_equal(nrow(ld_only()$releases), 0)
  expect_identical(og_ld_resource(ld_only()), ld)
})

test_that("og_ld_matrix() reads r for ALT from the LD Store, with and without Store Releases", {
  skip_if_no_local()
  # ogquery: operations.matrix(four), its `r`.
  r <- 0.5538160469667319
  rx <- 0.7279843444227005
  expected <- matrix(c(1, r, NA, NA, r, 1, NA, NA, NA, NA, 1, rx, NA, NA, rx, 1), 4, dimnames = list(four, four))
  for (src in list(with_ld(), ld_only())) {
    m <- og_ld_matrix(src, four)
    expect_s3_class(m, "og_ld_matrix")
    expect_equal(unclass(m)[, ], expected, tolerance = 1e-15)
    prov <- og_provenance(m)
    expect_identical(prov[c("ld", "ld_choice", "ld_from")], list(ld = label, ld_choice = "user", ld_from = "source"))
  }
  # A variant the LD Store doesn't hold is left out, with the API's warning.
  w <- expect_warning(m <- og_ld_matrix(ld_only(), c("1:619020:A:G", "1:660561:T:A", "1:621022:G:A")),
                      class = "opengwasr_ld_absent_variants")
  expect_identical(w$ids, "1:660561:T:A")
  expect_identical(rownames(m), c("1:619020:A:G", "1:621022:G:A"))
  expect_identical(og_provenance(m)$absent, "1:660561:T:A")
  # `fill` stands for every pair the LD Store doesn't hold.
  expect_equal(unclass(og_ld_matrix(ld_only(), four, fill = 0))[1, 3], 0)
  # rsIDs are looked up in the Source's Store Releases: rs10020 is 1:619020:A:G.
  expect_equal(unclass(og_ld_matrix(with_ld(), c("rs10020", "1:621022:G:A")))[1, 2], r, tolerance = 1e-15)
  # An LD-only Local Source has nothing to look an rsID up in.
  e <- expect_error(og_ld_matrix(ld_only(), c("rs10020", "1:621022:G:A")), class = "opengwasr_gwas_store_required")
  expect_identical(e$forms, "gwas")
})

test_that("og_ld_proxies() gives the LD Store's proxies, strongest first, with and without Store Releases", {
  skip_if_no_local()
  # ogquery: operations.proxies(["1:619020:A:G"], r2 = 0.3, kb = 1000).
  expected <- data.frame(
    query = "1:619020:A:G",
    proxy = c("1:621272:A:G", "1:620021:T:G", "1:624025:T:A", "1:622023:C:G", "1:618019:C:A", "1:609010:G:A",
              "1:626027:C:T", "1:621022:G:A"),
    r = c(0.7749510763209393, 0.684931506849315, 0.6438356164383562, 0.5851272015655578, 0.5831702544031311,
          -0.5694716242661448, 0.5636007827788649, 0.5538160469667319),
    r2 = c(0.6005491706909822, 0.4691311690748733, 0.4145243009945581, 0.3423738420119409, 0.3400875456206126,
           0.32429793084432124, 0.3176458423489493, 0.3067122138778574),
    distance = c(2252L, 1001L, 5005L, 3003L, 1001L, 10010L, 7007L, 2002L), stringsAsFactors = FALSE)
  for (src in list(with_ld(), ld_only())) {
    px <- og_ld_proxies(src, "1:619020:A:G", r2 = 0.3, kb = 1000)
    attr(px, "og_provenance") <- NULL
    expect_identical(px, expected)
  }
  # By default r2 is 0.8 and the window the LD Store's own reach: none of these reaches 0.8.
  expect_equal(nrow(og_ld_proxies(ld_only(), "1:619020:A:G")), 0)
})

test_that("og_ld_reflookup() says which variants the LD Store holds, with and without Store Releases", {
  skip_if_no_local()
  r <- og_ld_reflookup(with_ld(), c("1:619020:A:G", "1:660561:T:A", "rs10213"))
  expect_identical(r$cpra, c("1:619020:A:G", "1:660561:T:A", "X:96827:C:T"))
  expect_identical(r$rsid, c(NA, NA, "rs10213"))
  expect_identical(r$present, c(TRUE, FALSE, TRUE))
  r <- og_ld_reflookup(ld_only(), c("1:619020:A:G", "1:660561:T:A", "MT:5005:T:C"))
  expect_identical(r$present, c(TRUE, FALSE, FALSE))
})

test_that("og_clump() clumps at each chromosome's t_far within 8,000 kb by default, with and without Store Releases", {
  skip_if_no_local()
  hits <- og_tophits(with_ld(), bmi, clump = FALSE)
  expect_equal(nrow(hits), 8)
  # ogquery: operations.clump() of the eight, by |z|, r2 and kb unset (each chromosome's t_far, 8,000 kb).
  leads <- c("1:619020:A:G", "X:96827:C:T", "1:664065:T:C")
  sizes <- c(2L, 2L, 1L)
  data_only <- hits[c("id", "cpra", "z")]
  for (case in list(list(src = with_ld(), data = hits), list(src = ld_only(), data = data_only))) {
    w <- expect_warning(clumped <- og_clump(case$src, case$data), class = "opengwasr_ld_absent_variants")
    expect_setequal(w$ids, c("MT:5005:T:C", "1:660561:T:A", "MT:6006:G:T"))
    expect_identical(clumped$cpra, leads)
    expect_identical(clumped$clump_size, sizes)
    expect_identical(clumped$clump_r2, rep(t_far, 3))
    expect_identical(clumped$clump_kb, rep(8000, 3))
    expect_identical(unique(clumped$clump_ld), label)
    expect_identical(unique(clumped$clump_ld_choice), "user")
    clump <- og_provenance(clumped)$clump
    expect_identical(clump[c("id", "ld", "r2", "kb", "hits", "absent", "leads", "clumps", "r2_source", "kb_source")],
                     data.frame(id = bmi, ld = label, r2 = t_far, kb = 8000, hits = 8, absent = 3, leads = 3,
                                clumps = "computed", r2_source = "default", kb_source = "default"))
    expect_identical(clump$r2_by_chromosome[[1]], c(`1` = t_far, X = t_far))
  }
  # Given r2 and kb are used as given.
  joint <- suppressWarnings(og_clump(ld_only(), data_only, r2 = 0.2, kb = 3000, by_analysis = FALSE))
  expect_identical(unique(joint$clump_r2), 0.2)
  expect_identical(unique(joint$clump_kb), 3000)
})

test_that("a request the LD Store can't answer exactly is refused with the API Source's classes and fields", {
  skip_if_no_local()
  hits <- data.frame(id = bmi, cpra = c("1:619020:A:G", "1:621022:G:A"), z = c(9, 7.5))
  e <- expect_error(og_clump(ld_only(), hits, r2 = 0.001, kb = 10000), class = "opengwasr_ld_refusal")
  # As the API Source raises a 422 `ld_refusal` (R/http.R): the same classes, with the API's fields
  # but those of HTTP (`status`, `api_message`, `api_body`), which a Local Source has none of.
  expect_identical(class(e), c("opengwasr_ld_refusal", "opengwasr_refusal", "opengwasr_error", "rlang_error",
                               "error", "condition"))
  expect_identical(e$api_error, "ld_refusal")
  expect_identical(e$reason, "threshold_below_t_far")
  # ogquery's own detail is the message, as the API sends it (ld_models.py `_refused`), and the
  # store's facts are fields, as the API's are (ld_registry.py `LDStoreInfo.facts`).
  expect_identical(conditionMessage(e), paste0(
    "r2=0.001 is below t_far=0.10472361809045226: beyond 3,000,000 bp the store holds only the Bound ",
    "r\u00b2 < t_far for unstored pairs, which does not decide r\u0302\u00b2 \u2265 r2"))
  expect_identical(e[c("store", "kind", "ancestry", "t_far", "t_partner", "near_bp", "far_bp")],
                   list(store = label, kind = "ld_store", ancestry = "EUR", t_far = t_far, t_partner = 0.01,
                        near_bp = 3000000L, far_bp = 10000000L))
  expect_true("ld_id" %in% names(unclass(e)))
  expect_null(e$ld_id)
  # The other reasons.
  e <- expect_error(og_ld_proxies(ld_only(), "1:619020:A:G", r2 = 0.005, kb = 1000), class = "opengwasr_ld_refusal")
  expect_identical(e$reason, "threshold_below_t_partner")
  e <- expect_error(og_ld_proxies(ld_only(), "1:619020:A:G", kb = 20000), class = "opengwasr_ld_refusal")
  expect_identical(e$reason, "window_over_far")
  # A request on no chromosome the LD Store holds is refused, naming them, never answered empty.
  e <- expect_error(og_ld_matrix(ld_only(), c("MT:5005:T:C", "MT:6006:G:T")), class = "opengwasr_ld_refusal")
  expect_identical(e$reason, "chromosome_not_held")
  expect_identical(conditionMessage(e),
                   "LD resource store-reader-contract-EUR holds none of the chromosomes the request names (MT); it holds 1, 2, X")
  # At its limits, it answers.
  expect_s3_class(og_ld_proxies(ld_only(), "1:619020:A:G", r2 = t_far, kb = 10000), "data.frame")
})

test_that("the API Source refuses the same request with the same classes", {
  skip_if_no_local()
  hits <- data.frame(id = bmi, cpra = c("1:619020:A:G", "1:621022:G:A"), z = c(9, 7.5))
  here <- expect_error(og_clump(ld_only(), hits, r2 = 0.001, kb = 10000), class = "opengwasr_ld_refusal")
  api <- expect_error(og_ld_proxies(fake_source(fake, ld = "OGL-00001"), "16:53767042:T:C", r2 = 0.001, kb = 10000),
                      class = "opengwasr_ld_refusal")
  expect_identical(class(here), class(api))
  expect_identical(setdiff(names(unclass(api)), names(unclass(here))), c("status", "api_message", "api_body"))
})

test_that("every reason ogquery refuses with is opengwasr_ld_refusal, with the API Source's fields", {
  skip_if_no_local()
  # par_variant_on_y (ogquery#80): a variant spelt on Y inside a PAR, whatever the store holds.
  e <- expect_error(og_ld_matrix(ld_only(), c("Y:20000:A:G", "1:619020:A:G")), class = "opengwasr_ld_refusal")
  expect_identical(e$reason, "par_variant_on_y")
  expect_identical(e$api_error, "ld_refusal")
  expect_identical(e$store, label)
  expect_match(conditionMessage(e), "^Y:20000:A:G lies in a pseudoautosomal region of Y")
  # Some chromosomes held and some not: answered for those held, the rest absent.
  w <- expect_warning(m <- og_ld_matrix(ld_only(), c("1:619020:A:G", "MT:5005:T:C")), class = "opengwasr_ld_absent_variants")
  expect_identical(w$ids, "MT:5005:T:C")
  expect_identical(rownames(m), "1:619020:A:G")
  # The reader's own refusal of a key, met while answering (a CPRA with REF and ALT swapped): as the
  # API's worker fails the Job (ld_jobs.py `_run`), also opengwasr_job_failed, a `request` error.
  e <- expect_error(og_ld_matrix(ld_only(), c("1:619020:G:A", "1:621022:G:A")), class = "opengwasr_ld_refusal")
  expect_s3_class(e, "opengwasr_job_failed")
  expect_identical(e$reason, "invalid")
  expect_identical(e[c("job_id", "error_kind", "retryable")], list(job_id = NA_character_, error_kind = "request", retryable = FALSE))
  expect_match(conditionMessage(e), "^1:619020:G:A spells a CPRA with REF and ALT reversed")
  # One refused at submission isn't a failed Job.
  e <- expect_error(og_clump(ld_only(), data.frame(id = bmi, cpra = "1:619020:A:G", z = 9), r2 = 0.001, kb = 10000),
                    class = "opengwasr_ld_refusal")
  expect_false(inherits(e, "opengwasr_job_failed"))
})

test_that("a request ogquery's `validate` refuses is the API's invalid_query", {
  skip_if_no_local()
  src <- ld_only()
  # The engine never sends a variant twice; asked directly, the request is refused as the API's 400.
  e <- expect_error(local_request(src, "api/ld/reflookup", list(variants = list("1:619020:A:G", "1:619020:A:G"))),
                    class = "opengwasr_invalid_query")
  expect_identical(e$api_error, "invalid_query")
  expect_identical(conditionMessage(e), "variants must be distinct CPRAs: 1:619020:A:G is given more than once")
  # A CPRA not in its normal form, through a verb.
  e <- expect_error(og_ld_reflookup(src, "1:619020:AG:GG"), class = "opengwasr_invalid_query")
  expect_identical(conditionMessage(e), "'1:619020:AG:GG' is not a normal CPRA: the normal form is '1:619020:A:G'")
  # The API's load limits (variant counts) are the API's: ogquery leaves them out, and so does a
  # Local Source, whose LD verbs split requests as on the API Source.
  many <- paste0("1:", 600001 + seq_len(501), ":A:G")
  r <- local_request(src, "api/ld/reflookup", list(variants = as.list(many)))
  expect_equal(nrow(r$rows), 501)
})

# One LD verb's answer on `src` for `variants` in the order given, as compared across orders: the
# matrix of the held variants in a fixed order, and the rows sorted by variant.
ld_answers <- function(src, variants, held) {
  m <- suppressWarnings(og_ld_matrix(src, variants))
  px <- suppressWarnings(og_ld_proxies(src, variants, r2 = 0.3, kb = 1000))
  rl <- og_ld_reflookup(src, variants)
  sorted <- function(x, by) { x <- x[do.call(order, unname(as.list(x[by]))), , drop = FALSE]; rownames(x) <- NULL; x }
  list(matrix = unclass(m)[held, held], proxies = sorted(px[c("query", "proxy", "r")], c("query", "proxy")),
       reflookup = sorted(rl[c("cpra", "present")], "cpra"))
}

test_that("a Local Source answers each LD verb in one request, whatever the API's Job caps", {
  skip_if_no_local()
  # Caps of one variant a Job: the API Source would send each variant alone, and MT:5005:T:C, on a
  # chromosome the LD Store doesn't hold, alone would be refused as chromosome_not_held.
  withr::local_options(opengwasr.job_limits = list(ld_matrix = 2, ld_proxies = 1, ld_reflookup = 1))
  held <- c("1:619020:A:G", "1:621022:G:A", "X:96827:C:T")
  sent <- 0L
  real <- local_request
  local_mocked_bindings(local_request = function(...) { sent <<- sent + 1L; real(...) })
  last <- ld_answers(ld_only(), c(held, "MT:5005:T:C"), held)
  expect_identical(sent, 3L)  # one request for each verb
  first <- ld_answers(ld_only(), c("MT:5005:T:C", held), held)
  expect_identical(first, last)
  expect_identical(nrow(last$proxies) > 0, TRUE)
  expect_identical(last$reflookup$present[last$reflookup$cpra == "MT:5005:T:C"], FALSE)
})

test_that("on Pan-UKB, one unheld variant among the API's caps of held ones changes nothing", {
  skip_if_no_local()
  panukb <- "/data/opengwasdb/ld-stores/panukb-EUR-X-k15-cpra-ld-0.3.0-9a85199a/panukb-EUR-X-k15-cpra.store"
  skip_if_not(dir.exists(panukb), "the Pan-UKB LD Store isn't on this machine")
  src <- og_local(ld = panukb)
  # Held CPRAs of chromosome 16, read from the store's variant table alone (no r is read).
  held <- as.character(reticulate::import("ogquery.ld")$open(panukb)$variants_in("16", 52300000L, 55300000L)$cpra)
  proxies_of <- held[seq_len(1000)]   # the API's cap of a proxies Job
  lookup_of <- held[seq_len(10000)]   # and of a reflookup Job
  answer <- function(v) {
    px <- suppressWarnings(og_ld_proxies(src, v, r2 = 0.8, kb = 100))
    list(nrow(px), sum(og_ld_reflookup(src, c(lookup_of, "MT:5005:T:C"))$present))
  }
  last <- answer(c(proxies_of, "MT:5005:T:C"))
  first <- answer(c("MT:5005:T:C", proxies_of))
  expect_identical(first, last)
  expect_identical(last[[2]], 10000L)
})

test_that("a CPRA spelt otherwise is answered as the variant ogquery reads it as, in all four verbs", {
  skip_if_no_local()
  # ogquery reads chr1:619020:a:g as 1:619020:A:G and says so for each variant sent; the answer is
  # matched to the variants given through that, never by comparing spellings.
  given <- c("chr1:619020:a:g", "1:621022:G:A")
  r <- og_ld_reflookup(ld_only(), given)
  expect_identical(r$cpra, given)
  expect_identical(r$present, c(TRUE, TRUE))
  m <- og_ld_matrix(ld_only(), given)
  expect_identical(dimnames(m), list(given, given))
  expect_identical(unclass(m)[1, 2], 0.5538160469667319)
  px <- og_ld_proxies(ld_only(), given[[1]], r2 = 0.3, kb = 1000)
  expect_identical(unique(px$query), given[[1]])
  expect_equal(nrow(px), 8)
  clumped <- og_clump(ld_only(), data.frame(id = bmi, cpra = given, z = c(9, 8)))
  expect_identical(clumped$cpra, given[[1]])
  expect_identical(clumped$clump_size, 2L)
  expect_identical(og_provenance(clumped)$absent, character())
})

# Descriptors open into `dir` after R's and Python's garbage collection (Linux: /proc).
open_into <- function(dir) {
  gc()
  reticulate::import("gc")$collect()
  links <- vapply(list.files("/proc/self/fd", full.names = TRUE), function(f) {
    tryCatch(Sys.readlink(f), error = function(e) "", warning = function(w) "")
  }, "")
  sum(startsWith(links[!is.na(links)], normalizePath(dir)))
}

# A copy of the bundled LD Store under `dir`, as `name`.
copy_ld_store <- function(dir, name) {
  path <- file.path(dir, name)
  dir.create(path)
  file.copy(list.files(example_ld_store(), full.names = TRUE), path, recursive = TRUE)
  path
}

test_that("a discarded Source releases its LD Store: no descriptor into it stays open", {
  skip_if_no_local()
  skip_if_not(dir.exists("/proc/self/fd"), "counts open descriptors through /proc")
  copies <- withr::local_tempdir()
  for (i in 1:4) {
    src <- og_local(ld = copy_ld_store(copies, paste0("store", i)))
    og_ld_proxies(src, "1:619020:A:G", r2 = 0.3, kb = 1000)
    rm(src)
  }
  expect_identical(open_into(copies), 0L)
})

test_that("a Source made with inherit keeps only the LD Store it uses: a replaced or dropped one is released", {
  skip_if_no_local()
  skip_if_not(dir.exists("/proc/self/fd"), "counts open descriptors through /proc")
  copies <- withr::local_tempdir()
  src <- og_local(example_releases("dense"), ld = copy_ld_store(copies, "store0"))
  og_ld_proxies(src, "1:619020:A:G", r2 = 0.3, kb = 1000)
  one_store <- open_into(copies)
  expect_gt(one_store, 0L)
  for (i in 1:4) {
    src <- og_local(inherit = src, ld = copy_ld_store(copies, paste0("store", i)))
    og_ld_proxies(src, "1:619020:A:G", r2 = 0.3, kb = 1000)
  }
  expect_identical(open_into(copies), one_store)  # store4's only
  expect_identical(grep("^ld:", ls(src$handles), value = TRUE), paste0("ld:", src$ld$path))
  src <- og_local(inherit = src, ld = NULL)
  expect_identical(open_into(copies), 0L)
  expect_identical(grep("^ld:", ls(src$handles), value = TRUE), character())
  expect_s3_class(og_tophits(src, "contract:a", clump = FALSE), "data.frame")  # its Store Release kept
})

test_that("a Source restored from disk opens its LD Store again, into its own handles", {
  skip_if_no_local()
  src <- ld_only()
  saved <- withr::local_tempfile(fileext = ".rds")
  saveRDS(src, saved)
  restored <- readRDS(saved)
  key <- paste0("ld:", src$ld$path)
  expect_true(reticulate::py_is_null_xptr(get(key, envir = restored$handles)$store))
  expect_identical(og_ld_reflookup(restored, "1:619020:A:G")$present, TRUE)
  expect_false(reticulate::py_is_null_xptr(get(key, envir = restored$handles)$store))
})

test_that("under an ogquery outside the pin, an LD-only Source reports its setup, and its verbs refuse as og_local() does", {
  skip_if_no_local()
  src <- ld_only()  # opened under a supported ogquery; the Python then changes under it
  mock_python(ogquery = list(installed = TRUE, version = "0.20.0", release = TRUE, pip = TRUE))
  check <- og_local_check(src)
  expect_s3_class(check, "og_local_check")
  expect_identical(check$ogquery, "0.20.0")
  expect_false(check$ogquery_in_range)
  expect_identical(check$unavailable$need, "ogquery_version")
  expect_identical(nrow(check$releases), 0L)
  expect_identical(check$ld$path, src$ld$path)
  expect_identical(expect_output(print(check)), check)
  for (verb in list(function() og_ld_reflookup(src, "1:619020:A:G"),
                    function() og_ld_proxies(src, "1:619020:A:G"),
                    function() og_ld_matrix(src, c("1:619020:A:G", "1:621022:G:A")),
                    function() og_clump(src, data.frame(id = bmi, cpra = "1:619020:A:G", z = 9)))) {
    e <- expect_error(verb(), class = "opengwasr_local_unavailable")
    expect_false(inherits(e, "opengwasr_argument"))
    expect_identical(e$need, "ogquery_version")
  }
})

test_that("restored under a real Python with ogquery 0.20, an LD-only Source reports its setup", {
  skip_if_no_local()
  python20 <- "/data/opengwasdb/work/orchestrate/opengwasr-53/pyenv20/bin/python"
  source_dir <- testthat::test_path("..", "..")
  skip_if_not(file.exists(python20), "no Python with ogquery 0.20 on this machine")
  skip_if_not(file.exists(file.path(source_dir, "DESCRIPTION")), "needs the package source")
  saved <- withr::local_tempfile(fileext = ".rds")
  saveRDS(ld_only(), saved)
  script <- withr::local_tempfile(fileext = ".R")
  writeLines(c(
    sprintf("pkgload::load_all(%s, quiet = TRUE)", deparse(normalizePath(source_dir))),
    sprintf("src <- readRDS(%s)", deparse(saved)),
    "check <- og_local_check(src)",
    "e <- tryCatch(og_ld_reflookup(src, '1:619020:A:G'), error = identity)",
    "cat(check$ogquery, check$unavailable$need, nrow(check$releases), class(e)[[1]], e$need, sep = '\n')"
  ), script)
  out <- withr::with_envvar(c(RETICULATE_PYTHON = python20),
                            system2(file.path(R.home("bin"), "Rscript"), script, stdout = TRUE, stderr = FALSE))
  expect_identical(out, c("0.20.0", "ogquery_version", "0", "opengwasr_local_unavailable", "ogquery_version"))
})

# A known limitation, upstream: https://github.com/opengwas/ogquery/issues/83. An LD Store missing a
# chunk opens, and its first read of that chunk raises ogquery's own Python error, which opengwasr
# passes on as it is: no opengwasr_* class, no advice to download the store again. When ogquery
# raises a classed error for a damaged store, this test fails, and the error is mapped to one class.
test_that("a damaged LD Store raises ogquery's raw Python error on its first read (ogquery#83)", {
  skip_if_no_local()
  copy <- file.path(withr::local_tempdir(), "ld_store")
  dir.create(copy)
  file.copy(list.files(example_ld_store(), full.names = TRUE), copy, recursive = TRUE)
  unlink(file.path(copy, "near", "1", "r", "c", "0"))  # a lost Near Band chunk, as a broken download
  src <- og_local(ld = copy)                            # opens: nothing is read yet
  e <- expect_error(og_ld_matrix(src, c("1:619020:A:G", "1:621022:G:A")), class = "python.builtin.ValueError")
  expect_false(inherits(e, "opengwasr_error"))
  expect_match(conditionMessage(e), "a chunk the store lost", fixed = TRUE)
})

test_that("an LD-only Source over an LD Store takes CPRAs, and refuses an rsID naming its own LD Store", {
  skip_if_no_local()
  e <- expect_error(og_ld_reflookup(ld_only(), c("1:619020:A:G", "rs10213")), class = "opengwasr_gwas_store_required")
  expect_match(conditionMessage(e), "made with only an LD Store (`og_local(ld = )`)", fixed = TRUE)
  expect_match(conditionMessage(e), "`og_local(gwas = , ld = )`", fixed = TRUE)
  expect_false(grepl("PLINK", conditionMessage(e), fixed = TRUE))
})

test_that("a matrix is sized on the variants held, whatever the number absent", {
  skip_if_no_local()
  skip_if_not(capabilities("profmem"), "R was built without memory profiling")
  absent <- paste0("MT:", seq(1, 50000, by = 10), ":A:G")  # 5,000 on a chromosome the store doesn't hold
  largest <- function(variants) {
    log <- withr::local_tempfile()
    utils::Rprofmem(log, threshold = 1e6)
    m <- tryCatch(suppressWarnings(og_ld_matrix(ld_only(), variants)), finally = utils::Rprofmem(NULL))
    lines <- if (file.exists(log)) readLines(log) else character()
    bytes <- suppressWarnings(as.numeric(sub(" :.*", "", lines)))
    list(m = m, bytes = max(c(0, bytes), na.rm = TRUE))
  }
  one <- largest(c("1:619020:A:G", absent))
  expect_identical(dimnames(one$m), list("1:619020:A:G", "1:619020:A:G"))
  two <- largest(c(absent, "1:619020:A:G", "1:621022:G:A"))
  expect_identical(dim(two$m), c(2L, 2L))
  expect_identical(unclass(two$m)[1, 2], 0.5538160469667319)
  # A square over every variant asked for would be 5,002^2 doubles, 200 MB; nothing near it is made.
  expect_lt(max(one$bytes, two$bytes), 2e7)
})

# Every CPRA the example LD Store holds, read from its `variants/cpra` with zarr (ogquery's own).
held_cpras <- function(path) {
  zarr <- reticulate::py_run_string("
def cpras(path):
    import zarr
    return [str(c) for c in zarr.open_group(path, mode='r')['variants/cpra'][:]]
", local = TRUE)
  as.character(zarr$cpras(path))
}

test_that("a matrix is converted into R once, NA where ogquery has no r, and never copied", {
  skip_if_no_local()
  skip_if_not(capabilities("profmem"), "R was built without memory profiling")
  # Chromosomes 1, 2, X and MT: almost half the pairs are on two chromosomes, with no r (NaN in ogquery).
  cpras <- held_cpras(example_ld_store())
  src <- ld_only()
  m <- og_ld_matrix(src, cpras)
  bytes <- length(cpras)^2 * 8
  log <- withr::local_tempfile()
  utils::Rprofmem(log, threshold = bytes / 4)
  m <- tryCatch(og_ld_matrix(src, cpras), finally = utils::Rprofmem(NULL))
  sizes <- suppressWarnings(as.numeric(sub(" :.*", "", readLines(log))))
  # One block the size of the matrix, reticulate's conversion: no mask, index or copy of it in R.
  expect_identical(sum(sizes >= bytes / 4, na.rm = TRUE), 1L)
  r <- unclass(m)
  expect_identical(dimnames(r), list(cpras, cpras))
  expect_gt(sum(is.na(r)), length(cpras)^2 / 3)
  expect_false(any(is.nan(r)))
  expect_identical(r["1:619020:A:G", "1:621022:G:A"], 0.5538160469667319)
})

test_that("og_ld_proxies()'s r2 left out is the proxies default, 0.8, not the LD Store's t_far", {
  skip_if_no_local()
  v <- "1:619020:A:G"
  omitted <- og_ld_proxies(ld_only(), v, kb = 1000)
  rows <- function(x) { attr(x, "og_provenance") <- NULL; x }
  expect_identical(rows(omitted), rows(og_ld_proxies(ld_only(), v, r2 = 0.8, kb = 1000)))
  at_t_far <- og_ld_proxies(ld_only(), v, r2 = og_ld_resource(ld_only())$t_far, kb = 1000)
  expect_gt(nrow(at_t_far), nrow(omitted))
})

test_that("og_clump(r2 = Inf, kb = Inf) is refused, as on the API Source", {
  skip_if_no_local()
  data <- data.frame(id = bmi, cpra = c("1:619020:A:G", "1:621022:G:A"), z = c(9, 8))
  # ogquery's `resolve` refuses it (reason `invalid`); the API's body model refuses the "Inf" strings
  # as invalid_request (test-ld.R), as it did before.
  e <- expect_error(og_clump(ld_only(), data, r2 = Inf, kb = Inf), class = "opengwasr_ld_refusal")
  expect_identical(e$reason, "invalid")
})

test_that("a missing score is sent as None, and refused before anything is read", {
  skip_if_no_local()
  hits <- data.frame(id = bmi, cpra = c("1:619020:A:G", "1:621022:G:A"), z = c(9, NA))
  # ogquery's `validate` refuses None (a NaN would pass it and be refused later, as `invalid`). The
  # API refuses the JSON null in its body model instead, as invalid_request (ogdb-api#318;
  # test-ld.R): a known difference.
  e <- expect_error(og_clump(ld_only(), hits), class = "opengwasr_invalid_query")
  expect_identical(conditionMessage(e), "scores: a list of numbers, one per variant")
})

test_that("og_local() refuses a path that is no LD resource it can read, and two kinds at once", {
  skip_if_no_local()
  gwas <- example_releases("dense")
  # Not an LD resource at all.
  e <- expect_error(og_local(gwas, ld = withr::local_tempdir()), class = "opengwasr_argument")
  expect_identical(e$arg, "ld")
  e <- expect_error(og_local(gwas, ld = file.path(tempdir(), "nothing-here")), class = "opengwasr_argument")
  expect_identical(e$arg, "ld")
  e <- expect_error(og_local(gwas, ld = c("a", "b")), class = "opengwasr_argument")
  expect_identical(e$arg, "ld")
  # An LD Store and a PLINK Reference at once: refused before anything is read.
  e <- expect_error(og_local(gwas, bfile = plink_fixture(), ld = example_ld_store()), class = "opengwasr_ld_resource_mixed")
  expect_identical(e$given, c("plink", "ld"))
})

test_that("og_local(inherit = , ld = ) keeps the Store Releases and replaces the LD resource whole", {
  skip_if_no_local()
  bare <- local_source_of("dense")
  local_ld <- og_local(inherit = bare, ld = example_ld_store())
  expect_identical(local_ld$releases, bare$releases)
  expect_identical(og_ld_resource(local_ld)$kind, "ld_store")
  expect_null(og_ld_resource(bare))
  expect_equal(dim(og_ld_matrix(local_ld, c("1:619020:A:G", "1:621022:G:A"))), c(2, 2))
  # Inherited when no LD argument is given; dropped with `ld = NULL`; and `gwas = NULL` keeps it.
  expect_identical(og_ld_resource(og_local(inherit = local_ld)), og_ld_resource(local_ld))
  expect_null(og_ld_resource(og_local(inherit = local_ld, ld = NULL)))
  only <- og_local(inherit = local_ld, gwas = NULL)
  expect_equal(nrow(only$releases), 0)
  expect_identical(og_ld_resource(only), og_ld_resource(local_ld))
  # A PLINK Reference replaces it whole.
  local_mocked_bindings(find_plink = function(...) list(bin = "/stand-in/plink", version = "1.90b6.21"))
  expect_s3_class(og_ld_resource(og_local(inherit = local_ld, bfile = plink_fixture())), "og_plink_reference")
})

test_that("og_tophits() clumps on the fly with a local LD Store as og_clump() does with its default settings (#61)", {
  skip_if_no_local()
  top <- suppressWarnings(og_tophits(with_ld(), bmi))
  expect_identical(og_provenance(top)$clump$clumps, "computed")
  hits <- og_tophits(with_ld(), bmi, clump = FALSE)
  expect_equal(nrow(hits), 8)
  two_step <- suppressWarnings(og_clump(with_ld(), hits))
  # The same index variants: ogquery's top-hits clumper and its LD clump operation, at t_far within
  # 8,000 kb (the recorded window, and the clump operation's default).
  expect_setequal(top$cpra, two_step$cpra)
  expect_identical(top$clump_size[order(top$cpra)], two_step$clump_size[order(two_step$cpra)])
})

test_that("og_ld_proxies() and og_ld_reflookup() refuse a PLINK Reference, which can't answer them", {
  local_mocked_bindings(find_plink = function(...) list(bin = "/stand-in/plink", version = "1.90b6.21"),
                        local_ogquery = function(...) stop("Python was asked for"))
  plink_only <- og_local(bfile = plink_fixture())
  expect_error(og_ld_proxies(plink_only, "rs10020"), class = "opengwasr_local_unsupported")
  expect_error(og_ld_reflookup(plink_only, "rs10020"), class = "opengwasr_local_unsupported")
})

test_that("og_local_check() reports a Local Source's LD Store", {
  skip_if_no_local()
  check <- og_local_check(with_ld())
  expect_identical(check$ld, og_ld_resource(with_ld()))
  expect_true(paste0("LD Store: ", example_ld_store()) %in% format(check))
  only <- og_local_check(ld_only())
  expect_identical(only$ld, og_ld_resource(ld_only()))
  expect_equal(nrow(only$releases), 0)
  expect_false(is.na(only$ogquery))
  expect_true(paste0("LD Store: ", example_ld_store()) %in% format(only))
})
