# LD Stores, LD matrices and LD proxies (#12), through the public functions: the fake always, the
# dev Data API too where a test says nothing of the fake's own numbers.

fake <- local_fake_api(n_synthetic = 1)
withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)

# The tests ask hgdp1kgp-v2-EUR-k10 (OGL-00001), whose thresholds are the Genotype Stores', by its id;
# EUR's default, which an EUR Analysis is matched to, is Pan-UKB (OGL-00006).
eur <- "hgdp1kgp-v2-EUR-k10"
eur_id <- "OGL-00001"
panukb <- "panukb-EUR-X-k15-cpra"
cad <- "OGS-00011:GCST003116"
afr_analysis <- "OGS-00011:GCST90475090"
bmi_analysis <- "OGS-00011:GCST90029007"
unassigned <- "OGS-00017:finngen-r13-I9_CHD"
snv <- "16:53767042:T:C"   # as OGL-00001 and Pan-UKB hold it (REF T, ALT C)
pair <- c("16:53772541:A:G", snv)
vignette_variants <- c("7:105919152:C:T", "7:105920689:A:G", "7:110998200:C:T", "7:117559403:A:G", snv)

# The ld Jobs the fake was sent, oldest first.
ld_bodies <- function(endpoint) {
  all <- raw_api(fake$url(), fake_key, "_fake/bodies")
  lapply(Filter(function(b) identical(b$endpoint, endpoint), all), `[[`, "body")
}

# A data frame of Associations as far as LD reads it: `id` and `cpra`.
associations_of <- function(ids, cpras) data.frame(id = ids, cpra = cpras)

# ogdb-api#244 renamed the LD Jobs' variant list `alids` to `variants`, and refuses `alids` with
# `400 invalid_query`, naming the rename (errors.py ALIDS_RENAMED, at ogdb-api b1cd167).
alids_renamed <- paste0("alids is now variants: send `variants`, the CPRAs (chromosome:position:REF:ALT on GRCh38) ",
                        "that `alids` held as ALIDs")

test_that("every LD Job sends its CPRAs as `variants`; the API refuses `alids`, naming the rename", {
  src <- with_ld(fake_source(fake), "EUR")
  data <- data.frame(id = cad, cpra = pair, z = c(5, 4))
  og_ld_matrix(src, pair)
  og_ld_proxies(src, snv)
  og_ld_reflookup(src, snv)
  og_clump(src, data)
  for (endpoint in c("/api/ld/matrix", "/api/ld/proxies", "/api/ld/reflookup", "/api/ld/clump")) {
    sent <- utils::tail(ld_bodies(endpoint), 1)[[1]]
    expect_false("alids" %in% names(sent), info = endpoint)
    expect_equal(unlist(sent$variants), if (endpoint == "/api/ld/proxies" || endpoint == "/api/ld/reflookup") snv else pair,
                 info = endpoint)
    # A client that still sends `alids` is told to send `variants`.
    old <- raw_api(fake$url(), fake_key, sub("^/", "", endpoint), list(store = eur, alids = as.list(pair)))
    expect_equal(old[c("error", "message")], list(error = "invalid_query", message = alids_renamed), info = endpoint)
  }
})

test_api("a plain vector of variants needs the Source's LD resource: there is no ancestry to match", {
  expect_error(with_ld(src, 1), class = "opengwasr_argument")
  e <- expect_error(og_ld_matrix(src, pair), class = "opengwasr_ld_unmatched")
  expect_s3_class(e, "opengwasr_refusal")
  expect_true(all(c("EUR", "AFR") %in% e$ld_stores$ancestry))
  expect_error(og_ld_proxies(src, snv), class = "opengwasr_ld_unmatched")
})

test_that("Unassigned and mixed ancestries are refused before any LD request; the Source's LD Store answers them", {
  fake_set(fake, "afr_analysis", "true", "false")
  src <- fake_source(fake)
  before <- length(ld_bodies("/api/ld/matrix"))
  mixed <- associations_of(c(cad, afr_analysis), pair)
  e <- expect_error(og_ld_matrix(src, mixed), class = "opengwasr_ld_unmatched")
  expect_match(conditionMessage(e), "differ")
  e <- expect_error(og_ld_matrix(src, associations_of(unassigned, snv)), class = "opengwasr_ld_unmatched")
  expect_match(conditionMessage(e), "Unassigned")
  expect_match(conditionMessage(e), unassigned, fixed = TRUE)
  expect_length(ld_bodies("/api/ld/matrix"), before)
  # One ancestry from an Analysis with a different one is matched to its own LD Store.
  afr <- og_ld_matrix(src, associations_of(afr_analysis, pair))
  expect_equal(og_provenance(afr)$ld, "hgdp1kgp-v2-AFR-k10")
  # The Source's LD Store is the user's say-so.
  said <- og_ld_matrix(with_ld(src, "AMR"), associations_of(unassigned, snv))
  expect_equal(og_provenance(said)$ld, "hgdp1kgp-v2-AMR-k10")
})

test_api("og_ld_matrix() is named by CPRA, symmetric, with 1 on the diagonal and NA for pairs not held", {
  v <- c("16:53772541:A:G", snv, "18:60161902:T:C")
  m <- og_ld_matrix(with_ld(src, eur_id), v)
  expect_true(is.matrix(m))
  expect_equal(dimnames(m), list(v, v))
  expect_equal(unname(diag(m)), rep(1, 3))
  expect_equal(m, t(m))
  expect_true(abs(m[v[1], v[2]]) <= 1 && !is.na(m[v[1], v[2]]))
  expect_true(all(is.na(m[3, 1:2])))        # another chromosome: not measured
  prov <- og_provenance(m)
  expect_equal(prov$ld, eur)
  expect_equal(prov$absent, character())
  # The LD Store is `ld`, not a Store Release; no rsID lookup ran, so none was read.
  expect_equal(prov$store_releases, character())
  expect_match(format(prov), "LD Store", all = FALSE)
  # It prints as a matrix: the provenance is read with og_provenance(), not shown after it.
  expect_false(any(grepl("provenance", utils::capture.output(print(round(m, 3))))))
  # A fact both backends know (the vignette's): on one chromosome, 3 Mb to 10 Mb apart, no r held.
  w <- og_ld_matrix(with_ld(src, eur_id), c("7:105919152:C:T", "7:105920689:A:G", "7:110998200:C:T"))
  if (backend == "live") expect_equal(w[1, 2], -0.1819961, tolerance = 1e-5)
  expect_true(all(is.na(w[3, 1:2])))
})

test_api("variants the LD Store doesn't hold are left out with a classed warning, and listed in provenance", {
  absent <- if (backend == "fake") "1:2999:A:G" else "1:100:A:G"
  w <- expect_warning(og_ld_matrix(with_ld(src, eur_id), c(pair, absent)), class = "opengwasr_ld_absent_variants")
  expect_equal(w$count, 1)
  expect_equal(w$ids, absent)
  expect_equal(w$ld_store, eur)
  m <- suppressWarnings(og_ld_matrix(with_ld(src, eur_id), c(pair, absent)))
  expect_equal(rownames(m), pair)
  expect_equal(colnames(m), pair)
  expect_equal(og_provenance(m)$absent, absent)
  # Everything absent: an empty matrix, no Job's worth of rows.
  none <- suppressWarnings(og_ld_matrix(with_ld(src, eur_id), absent))
  expect_equal(dim(none), c(0, 0))
  expect_equal(og_provenance(none)$absent, absent)
})

# Fake only: these keys are the fake's rsID fixtures (rs1421085 names 16:53767042:A:G and :T:C,
# rs6567160 names 18:60161902:T:C); 16:53767042:A:G is the fake's own, not the dev Data API's.
test_that("rsIDs are resolved to every CPRA they name; one that resolves to none is left out with the absent", {
  src <- fake_source(fake)
  warned <- NULL
  m <- withCallingHandlers(
    og_ld_matrix(with_ld(src, eur_id), c("rs1421085", "rs6567160", "rs1")),
    opengwasr_ld_absent_variants = function(w) { warned <<- w; invokeRestart("muffleWarning") })
  expect_equal(warned$ids, "rs1")
  expect_setequal(rownames(m), c("16:53767042:A:G", "16:53767042:T:C", "18:60161902:T:C"))
  expect_equal(og_provenance(m)$absent, "rs1")
})

test_that("an rsID's CPRAs stay where the rsID was asked, among CPRAs given as such", {
  src <- with_ld(fake_source(fake), eur_id)
  m <- og_ld_matrix(src, c("rs6567160", "16:53772541:A:G"))
  expect_equal(dimnames(m), rep(list(c("18:60161902:T:C", "16:53772541:A:G")), 2))
  m <- og_ld_matrix(src, c("16:53772541:A:G", "rs6567160"))
  expect_equal(dimnames(m), rep(list(c("16:53772541:A:G", "18:60161902:T:C")), 2))
  # An rsID that names two CPRAs, between two CPRAs: both in its place.
  m <- og_ld_matrix(src, c("18:60161902:T:C", "rs1421085", "16:53772541:A:G"))
  expect_equal(rownames(m), c("18:60161902:T:C", "16:53767042:A:G", "16:53767042:T:C", "16:53772541:A:G"))
  expect_equal(colnames(m), rownames(m))
})

test_that("more variants than one Job takes are split, and the matrix equals the unsplit one", {
  expect_equal(job_limits()$ld_matrix, 500)
  expect_equal(job_limits()$ld_proxies, 1000)
  src <- fake_source(fake)
  # Variants on two chromosomes, 2.5 Mb apart on the first: near, far and beyond-far pairs.
  v <- c(sprintf("1:%d:A:G", 10000 + 2.5e6 * (0:5)), "2:10000:A:G", "2:20000:A:G")
  # One of them is absent from the LD Store: absent whichever Job finds out.
  whole <- suppressWarnings(og_ld_matrix(with_ld(src, eur_id), c(v, "1:1999:A:G")))
  before <- length(ld_bodies("/api/ld/matrix"))
  withr::local_options(opengwasr.job_limits = list(ld_matrix = 4))
  split <- suppressWarnings(og_ld_matrix(with_ld(src, eur_id), c(v, "1:1999:A:G")))
  sent <- utils::tail(ld_bodies("/api/ld/matrix"), length(ld_bodies("/api/ld/matrix")) - before)
  expect_equal(split, whole, ignore_attr = "og_provenance")
  expect_gt(length(sent), 1)
  expect_true(all(lengths(lapply(sent, `[[`, "variants")) <= 4))
  expect_equal(og_provenance(split)$job_ids |> length(), length(sent))
  # Every pair is asked about together in some Job.
  together <- function(a, b) any(vapply(sent, function(s) all(c(a, b) %in% unlist(s$variants)), NA))
  expect_true(all(outer(v, v, Vectorize(together))))
  # The values are the fake LD Store's own.
  expect_equal(whole[v[1], v[2]], fake_ld_r(v[1], v[2], fake_ld_stores()[[1]]))
  expect_equal(rownames(split), v)
})

test_api("a refusal from the LD Store surfaces with the API's message and its fields", {
  e <- expect_error(og_ld_proxies(with_ld(src, eur_id), snv, r2 = 0.001, kb = 10000), class = "opengwasr_ld_refusal")
  expect_s3_class(e, "opengwasr_refusal")
  expect_equal(e$reason, "threshold_below_t_far")
  expect_equal(e$store, eur)
  expect_equal(e$near_bp, 3e6)
  expect_equal(e$far_bp, 1e7)
  expect_true(e$t_far > 0.02 && e$t_far < 0.04)
  expect_match(conditionMessage(e), "r2=0.001 is below t_far", fixed = TRUE)
  # Its limits say what it answers: r2 at t_far reaches as far as far_bp.
  ok <- og_ld_proxies(with_ld(src, eur_id), snv, r2 = e$t_far, kb = e$far_bp / 1000)
  expect_s3_class(ok, "data.frame")
})

test_api("og_ld_proxies() returns an LD lookup: query, proxy, r, r2, distance, strongest first", {
  px <- og_ld_proxies(with_ld(src, eur), snv)
  expect_equal(names(px), c("query", "proxy", "r", "r2", "distance"))
  expect_gt(nrow(px), 0)
  expect_equal(unique(px$query), snv)
  expect_false(snv %in% px$proxy)
  expect_equal(px$r2, px$r^2, tolerance = 1e-6)
  expect_true(all(px$r2 >= 0.8) && all(px$distance <= 1e7) && all(px$distance >= 0))
  expect_false(is.unsorted(rev(px$r2)))
  prov <- og_provenance(px)
  expect_equal(prov$ld, eur)
  expect_equal(prov$ld_choice, "user")
  # The thresholds were sent as asked: a tighter r2 keeps fewer.
  strict <- og_ld_proxies(with_ld(src, eur_id), snv, r2 = 0.99)
  expect_lt(nrow(strict), nrow(px))
  expect_true(all(strict$r2 >= 0.99))
  # Absent variants have none, and say so.
  absent <- if (backend == "fake") "1:2999:A:G" else "1:100:A:G"
  w <- expect_warning(none <- og_ld_proxies(with_ld(src, eur_id), absent), class = "opengwasr_ld_absent_variants")
  expect_equal(w$ids, absent)
  expect_equal(nrow(none), 0)
  expect_equal(names(none), names(px))
  expect_error(og_ld_proxies(with_ld(src, eur_id), snv, r2 = "high"), class = "opengwasr_argument")
  expect_error(og_ld_proxies(with_ld(src, eur_id), snv, kb = c(1, 2)), class = "opengwasr_argument")
})

test_that("og_ld_proxies() rows, by the fake's stated proxies, for several variants and from Associations", {
  src <- fake_source(fake)
  a <- "5:100000:C:T"
  b <- "6:200000:C:T"
  px <- og_ld_proxies(with_ld(src, eur_id), c(b, a))
  expect_equal(px$query, c(b, b, a, a))                             # in the order asked
  expect_equal(px$proxy, c("6:199900:A:G", "6:200100:A:G", "5:99900:A:G", "5:100100:A:G"))
  expect_equal(px$r, c(-0.95, 0.95, -0.95, 0.95))
  expect_equal(px$distance, rep(100, 4))
  wide <- og_ld_proxies(with_ld(src, eur_id), a, r2 = 0.7, kb = 1)
  expect_equal(wide$distance, c(100, 100, 250, 300))                # strongest r2 first
  sent <- utils::tail(ld_bodies("/api/ld/proxies"), 1)[[1]]
  expect_equal(c(sent$r2, sent$kb), c(0.7, 1))
  expect_equal(sent$store, eur_id)  # the `ld` as given: the API's `store` takes an id or a label
  # More variants than one Job takes: split, and the same rows.
  five <- sprintf("%d:100000:C:T", 1:5)
  whole <- og_ld_proxies(with_ld(src, eur_id), five)
  withr::local_options(opengwasr.job_limits = list(ld_proxies = 2))
  split <- og_ld_proxies(with_ld(src, eur_id), five)
  expect_equal(split, whole, ignore_attr = "og_provenance")
  expect_length(og_provenance(split)$job_ids, 3)
})

test_api("og_submit() works for og_ld_matrix(): the handle collects the same matrix", {
  v <- c(pair, "18:60161902:T:C")
  jobs <- og_submit(with_ld(src, eur_id), og_ld_matrix, v)
  expect_s3_class(jobs, "og_jobs")
  expect_length(jobs$job_ids, 1)
  collected <- og_job_result(src, jobs)
  direct <- og_ld_matrix(with_ld(src, eur_id), v)
  expect_equal(collected, direct, ignore_attr = "og_provenance")
  expect_equal(og_provenance(collected)$ld, eur)
  # A matrix that needs two queries to answer (rsIDs are resolved as part of the one) still is one.
  expect_error(og_submit(src, og_ld_matrix, v), class = "opengwasr_ld_unmatched")
})

test_that("the LD queries stay thin: each is a spec over the LD engine", {
  ns <- asNamespace("opengwasr")
  users <- Filter(function(n) is.function(ns[[n]]) && "ld_query" %in% all.names(body(ns[[n]])),
                  ls(ns, all.names = TRUE))
  # A Local Source's LD verbs are the API Source's methods (#34; og_ld_proxies() and
  # og_ld_reflookup(), #59).
  expect_setequal(users, c("og_ld_matrix.og_api_source", "og_ld_proxies.og_api_source", "og_clump.og_api_source",
                         "og_ld_reflookup.og_api_source", "og_ld_matrix.og_local_source", "og_clump.og_local_source",
                         "og_ld_proxies.og_local_source", "og_ld_reflookup.og_local_source"))
  expect_identical(ns$og_ld_matrix.og_local_source, ns$og_ld_matrix.og_api_source)
  expect_identical(ns$og_clump.og_local_source, ns$og_clump.og_api_source)
  expect_identical(ns$og_ld_proxies.og_local_source, ns$og_ld_proxies.og_api_source)
  expect_identical(ns$og_ld_reflookup.og_local_source, ns$og_ld_reflookup.og_api_source)
  # Neither runs a Job, or looks anything up, on its own.
  for (m in users) {
    called <- all.names(body(ns[[m]]))
    expect_false(any(c("run_query", "run_window", "query_plan", "attach_provenance", "resolve_variants") %in% called), info = m)
  }
})

test_that("provenance of an LD call: no total from lookups, no whole data frame in args, no LD Store under Store Releases", {
  src <- fake_source(fake)
  frame <- data.frame(id = cad, cpra = pair, store_id = "OGS-00011", release_id = "OGS-00011-completed")
  m <- og_ld_matrix(src, frame)
  prov <- og_provenance(m)
  expect_false(is.data.frame(prov$args$variants))
  expect_equal(prov$args$variants$ids, cad)
  expect_equal(prov$args$variants$cpras, pair)
  expect_equal(prov$store_releases, character())
  expect_false(any(grepl("Store Releases: .*hgdp", format(prov))))
  # rsIDs: the lookup read GWAS Store Releases and counts no rows.
  r <- og_provenance(suppressWarnings(og_ld_matrix(with_ld(src, eur_id), "rs1421085")))
  expect_true("OGS-00011/OGS-00011-completed" %in% r$store_releases)
  expect_false(any(grepl("hgdp", r$store_releases)))
})

test_that("an LD resource that isn't ready is listed, and choosing it says so", {
  fake_set(fake, "ld_not_ready", "true", "false")
  src <- fake_source(fake)
  # The API lists it by its label alone, with why (ld_registry.py `listing`).
  stores <- og_ld_stores(src)
  expect_true("hgdp1kgp-v2-AMR-k10" %in% stores$label)
  expect_false("AMR" %in% stores$ancestry)
  before <- length(ld_bodies("/api/ld/matrix"))
  e <- expect_error(og_ld_matrix(with_ld(src, "hgdp1kgp-v2-AMR-k10"), pair), class = "opengwasr_ld_not_ready")
  expect_match(conditionMessage(e), "isn't ready, so it can't answer yet: still building", fixed = TRUE)
  expect_s3_class(e, "opengwasr_refusal")
  # Its ancestry is then served by nothing.
  expect_error(og_ld_matrix(with_ld(src, "AMR"), pair), class = "opengwasr_ld_unmatched")
  expect_length(ld_bodies("/api/ld/matrix"), before)
  expect_equal(og_provenance(og_ld_matrix(with_ld(src, eur_id), pair))$ld, eur)
})

# --- Clumping (#13) -----------------------------------------------------------------------------

rel <- "OGS-00011/OGS-00011-completed"
clump_columns <- c("clump_ld", "clump_ld_choice", "clump_r2", "clump_kb", "clump_size")
t_far <- function(src, ancestry) { s <- og_ld_stores(src); s$t_far[s$ancestry == ancestry] }

# Top hits with their Analyses in the order of `ids` (the API gives them by id), for og_clump()
# tests whose `data` interleaves LD Stores.
in_order <- function(hits, ids) hits[order(match(hits$id, ids), seq_len(nrow(hits))), ]

test_that("default og_tophits() lets the API mix stored and computed Clumps per Analysis", {
  fake_set(fake, "afr_analysis", "true", "false")
  src <- fake_source(fake)
  bmi <- "OGS-00011:GCST90029007"
  before <- length(ld_bodies("/api/tophits"))
  # The client doesn't choose an LD resource or predict stored versus computed for this path.
  withr::local_options(opengwasr.progress = TRUE)
  messages <- character()
  w <- expect_warning(
    withCallingHandlers(top <- og_tophits(src, c(cad, afr_analysis, bmi), releases = rel),
                        message = function(m) {
                          if (inherits(m, "opengwasr_clumping")) messages <- c(messages, conditionMessage(m))
                          messages <<- messages
                          invokeRestart("muffleMessage")
                        }),
    class = "opengwasr_clump_absent")
  expect_length(messages, 0)
  # One Job each (the API caps candidate hits per Job), with no resource or settings named. CAD and AFR
  # have stored Clumps in the world; BMI is uncovered and clumped on the fly.
  sent <- ld_bodies("/api/tophits")
  sent <- sent[seq_along(sent) > before]
  expect_length(sent, 3)
  expect_equal(lapply(sent, function(body) unlist(body$analyses)), list(cad, afr_analysis, bmi))
  for (body in sent) expect_equal(body$clump, structure(list(), names = character()))
  # The answer is in the API's order (Analyses by id as text, each its strongest first), not the
  # order asked or submitted. The leads (the fake's greedy clumping of fake_ld_r()) have
  # clump_size from the API and the clumping provenance columns after the Association columns.
  expect_equal(unique(top$id), c(cad, bmi, afr_analysis))
  expect_equal(top$cpra[1:3], c("9:22098620:A:G", "9:22098575:A:G", "16:53767042:A:C"))
  expect_equal(utils::tail(names(top), 5), clump_columns)
  expect_equal(top$clump_size[1:3], c(4L, 1L, 2L))
  expect_equal(top$clump_ld, ifelse(top$id == afr_analysis, "hgdp1kgp-v2-AFR-k10", panukb))
  expect_equal(top$clump_ld_choice, ifelse(top$id == bmi, "matched", "recorded"))
  # What the API says it used: Pan-UKB's t_far (0.001), AFR's autosomes' (the fake's), 8,000 kb.
  expect_equal(top$clump_r2, ifelse(top$id == afr_analysis, 0.03490787269681742, 0.001))
  expect_equal(unique(top$clump_kb), 8000)
  # The API's counts, per Analysis in the order asked for; the one top hit the AFR LD Store doesn't hold is warned about.
  prov <- og_provenance(top)
  expect_equal(prov$clump$id, c(cad, afr_analysis, bmi))
  expect_equal(prov$clump[1:2, c("hits", "absent", "ambiguous", "leads")],
               data.frame(hits = c(5, 3), absent = c(0, 0), ambiguous = c(0, 1), leads = c(2, 1)))
  expect_equal(prov$clump$clumps, c("stored", "stored", "computed"))
  expect_equal(vapply(prov$clump_metadata, `[[`, "", "source"), c("stored", "stored", "computed"))
  expect_equal(w$count, 1)
  expect_equal(w$ids, afr_analysis)
  expect_match(format(prov), "Clumped: OGS-00011:GCST003116 in panukb-EUR-X-k15-cpra (recorded)", fixed = TRUE, all = FALSE)
  # `limit` counts the leads (the API's), and says so when it cuts them off; og_submit() collects the
  # very same answer, and says nothing with progress off.
  withr::local_options(opengwasr.progress = FALSE)
  w <- expect_warning(og_tophits(src, cad, limit = 1, releases = rel), class = "opengwasr_truncated")
  expect_match(conditionMessage(w), "more than 1 index variants", fixed = TRUE)
  expect_silent(handle <- og_submit(src, og_tophits, c(cad, afr_analysis, bmi), releases = rel))
  expect_equal(suppressWarnings(og_job_result(src, handle)), top, ignore_attr = TRUE)
})

test_api("og_tophits(): naming the recorded LD resource by its label or its ancestry reads stored Clumps", {
  skip_unless_carries(backend, "stored_clumps")
  cad_top <- function(s) suppressMessages(suppressWarnings(og_tophits(s, cad, limit = 2, releases = rel)))
  by_name <- cad_top(with_ld(src, panukb))
  by_ancestry <- cad_top(with_ld(src, "EUR"))
  # The recorded resource is Pan-UKB, so either way of naming it reads stored Clumps.
  # A live Store Release may record other LD resources for Y and MT, which Pan-UKB lacks: it is then not
  # the whole recorded configuration, and the leads are computed in it, chosen as it was named. A query with
  # no `ld` reads the stored Clumps, and its report says what they record.
  other_y_mt <- if (backend == "live") {
    recorded <- names(unlist(og_provenance(cad_top(src))$clump_metadata[[1]]$stored))
    stores <- og_ld_stores(src)
    covers <- names(stores$t_far_by_chromosome[[match(panukb, stores$label)]])
    (any(grepl("ld_stores_y.EUR.", recorded, fixed = TRUE)) && !"Y" %in% covers) ||
      (any(grepl("ld_stores_mt.EUR.", recorded, fixed = TRUE)) && !"MT" %in% covers)
  } else FALSE
  expect_equal(unique(c(by_name$clump_ld, by_ancestry$clump_ld)), panukb)
  how <- function(top) c(unique(top$clump_ld_choice), og_provenance(top)$clump$clumps)
  expect_equal(how(by_name), if (other_y_mt) c("user", "computed") else c("recorded", "stored"))
  expect_equal(how(by_ancestry), if (other_y_mt) c("ancestry_default", "computed") else c("recorded", "stored"))
  expect_equal(by_name$cpra, by_ancestry$cpra)
})

# An Unassigned Analysis in a served release without stored Clumps, read from the live catalogue:
# the API must clump it on the fly, and has no LD resource for it. Skips when none is served.
live_unclumped_unassigned <- function(src) {
  for (b in Filter(function(b) is.null(b$carries$stored_clumps), live_batches())) {
    a <- og_analyses(src, releases = b$store_id)
    id <- a$id[is.na(a$assigned_ancestry)]
    if (length(id) > 0) return(id[[1]])
  }
  testthat::skip("the dev Data API serves no Unassigned Analysis in a release without stored Clumps; #66")
}

test_api("og_tophits(): an uncovered Unassigned Analysis is refused by the API", {
  if (backend == "fake") {
    before <- length(ld_bodies("/api/tophits"))
    e <- expect_error(og_tophits(src, c(cad, unassigned)), class = "opengwasr_ld_unmatched")
    expect_match(conditionMessage(e), unassigned, fixed = TRUE)
    # The refusal is the API's, on its own Analysis's Job (one Analysis per Job); the other Job ran.
    expect_length(ld_bodies("/api/tophits"), before + 2L)
  } else {
    id <- live_unclumped_unassigned(src)
    e <- expect_error(og_tophits(src, id), class = "opengwasr_ld_ancestry_unserved")
    expect_s3_class(e, "opengwasr_ld_unmatched")
    expect_match(conditionMessage(e), id, fixed = TRUE)
  }
})

test_api("og_tophits(): a named ancestry clumps an Unassigned Analysis; the API refuses r2 below t_far beyond 3 Mb", {
  # Live, OGS-00017:finngen-r13-I9_CHD can't be clumped on HGDP AMR: ogquery refuses its deletion
  # 14:69077365:CTTATTTAT:C as a reversed CPRA (ogquery#71). OGS-00014:GCST90475125 is Unassigned too.
  amr_unassigned <- if (backend == "fake") unassigned else "OGS-00014:GCST90475125"
  said <- suppressMessages(suppressWarnings(og_tophits(with_ld(src, "AMR"), amr_unassigned, limit = 2)))
  expect_equal(og_provenance(said)$clump$ld, "hgdp1kgp-v2-AMR-k10")
  e <- expect_error(suppressMessages(og_tophits(with_ld(src, eur_id), cad, r2 = 0.001, kb = 10000, releases = rel)),
                    class = "opengwasr_ld_refusal")
  expect_s3_class(e, "opengwasr_refusal")
  expect_equal(e$reason, "threshold_below_t_far")
  expect_equal(e$near_bp, 3000000)
  # Sent as given, never adjusted to something the LD resource could answer.
  if (backend == "fake") {
    expect_equal(utils::tail(ld_bodies("/api/tophits"), 1)[[1]]$clump, list(store = eur_id, r2 = 0.001, kb = 10000))
  }
})

test_api("og_clump() clumps an Analysis's Associations in the LD Store of its ancestry; by_analysis = FALSE clumps them as one set", {
  top <- suppressWarnings(og_tophits(src, cad, clump = FALSE, limit = 5, releases = rel))
  each <- suppressWarnings(og_clump(src, top))
  expect_true(all(each$cpra %in% top$cpra))
  expect_equal(utils::tail(names(each), 5), clump_columns)
  expect_equal(unique(each$clump_ld), if (backend == "fake") panukb else unique(each$clump_ld))
  expect_equal(unique(each$clump_ld_choice), "matched")
  expect_equal(unique(each$clump_r2), og_ld_stores(src)$t_far[og_ld_stores(src)$label == unique(each$clump_ld)])
  prov <- og_provenance(each)
  expect_equal(prov$clump$id, cad)
  expect_equal(prov$clump$leads, nrow(each))
  expect_equal(sum(each$clump_size) + prov$clump$absent, nrow(top))
  expect_equal(prov$query, "og_clump(by_analysis = TRUE)")
  # One Analysis is one set either way: the same rows, the provenance saying how.
  joint <- suppressWarnings(og_clump(src, top, by_analysis = FALSE))
  expect_equal(joint, each, ignore_attr = TRUE)
  expect_true(is.na(og_provenance(joint)$clump$id))
  expect_equal(og_provenance(joint)$query, "og_clump(by_analysis = FALSE)")
  if (backend == "fake") {
    expect_equal(each$cpra, c("9:22098620:A:G", "9:22098575:A:G"))
    expect_equal(each$clump_size, c(4L, 1L))
    sent <- utils::tail(ld_bodies("/api/ld/clump"), 1)[[1]]
    expect_equal(unlist(sent$scores), abs(top$z))
    expect_equal(setdiff(names(sent), c("variants", "scores")), "ancestry")
    expect_equal(sent$ancestry, "EUR")
  }
})

test_that("og_clump() clumps each Analysis on its own, one Job each in the LD Store of its own ancestry, and keeps data's order", {
  fake_set(fake, "afr_analysis", "true", "false")
  src <- fake_source(fake)
  ids <- c(cad, afr_analysis, bmi_analysis)
  hits <- in_order(suppressWarnings(og_tophits(src, ids, clump = FALSE, limit = 10000)), ids)
  # Interleaved, so that the order kept is data's, not the Analyses'.
  data <- hits[c(9, 1, 6, 10, 2, 7, 3, 8, 4, 5), ]
  before <- length(ld_bodies("/api/ld/clump"))
  w <- expect_warning(each <- og_clump(src, data), class = "opengwasr_ld_absent_variants")
  expect_equal(w$ld_store, "hgdp1kgp-v2-AFR-k10")
  expect_equal(w$ids, "1:5999:A:G")
  expect_equal(each$id, c(bmi_analysis, cad, afr_analysis, cad))
  expect_equal(each$cpra, c("16:53767042:A:C", "9:22098620:A:G", "1:5000:A:G", "9:22098575:A:G"))
  expect_equal(each$clump_size, c(2L, 4L, 2L, 1L))
  expect_equal(each$clump_ld, c(panukb, panukb, "hgdp1kgp-v2-AFR-k10", panukb))
  expect_equal(each$clump_r2, c(0.001, 0.001, 0.03490787269681742, 0.001))  # as the API reports it
  expect_equal(unique(each$clump_ld_choice), "matched")
  # One Job per Analysis, submitted grouped by LD resource; each scored by its own rows.
  sent <- utils::tail(ld_bodies("/api/ld/clump"), -before)
  expect_equal(vapply(sent, `[[`, "", "ancestry"), c("EUR", "EUR", "AFR"))
  expect_equal(lapply(sent, function(b) unlist(b$variants)),
               list(c("16:53767042:A:C", "16:53800000:A:G"), hits$cpra[1:5], hits$cpra[6:8]))
  # Provenance: one row per Analysis, in order of first appearance, and each LD Store used.
  prov <- og_provenance(each)
  expect_equal(prov$clump[c("id", "ld", "hits", "absent", "leads")],
               data.frame(id = c(bmi_analysis, cad, afr_analysis), ld = c(panukb, panukb, "hgdp1kgp-v2-AFR-k10"),
                          hits = c(2, 5, 3), absent = c(0, 0, 1), leads = c(1, 2, 1)))
  expect_equal(prov$ld, c(panukb, "hgdp1kgp-v2-AFR-k10"))
  expect_equal(prov$ld_choice, c("matched", "matched"))
  expect_equal(prov$ld_from, "ancestry")
  expect_length(prov$job_ids, 3)
  expect_match(format(prov), "LD Store: panukb-EUR-X-k15-cpra (matched), hgdp1kgp-v2-AFR-k10 (matched)", fixed = TRUE, all = FALSE)
  # og_submit() collects the very same answer.
  handle <- og_submit(src, og_clump, data)
  expect_equal(suppressWarnings(og_job_result(src, handle)), each, ignore_attr = TRUE)
})

test_that("og_clump()'s Jobs are submitted grouped by LD Store, and answered in the order of the Analyses in data", {
  fake_set(fake, "afr_analysis", "true", "false")
  src <- fake_source(fake)
  ids <- c(cad, afr_analysis, bmi_analysis)
  hits <- in_order(suppressWarnings(og_tophits(src, ids, clump = FALSE, limit = 10000)), ids)
  # EUR, AFR, EUR in data; submitted EUR, EUR, AFR.
  before <- length(ld_bodies("/api/ld/clump"))
  handle <- og_submit(src, og_clump, hits)
  sent <- utils::tail(ld_bodies("/api/ld/clump"), -before)
  expect_equal(vapply(sent, `[[`, "", "ancestry"), c("EUR", "EUR", "AFR"))
  expect_equal(lapply(sent, function(b) unlist(b$variants)), list(hits$cpra[1:5], hits$cpra[9:10], hits$cpra[6:8]))
  # The Jobs (the fake gives the same body the same Job) come back in piece order: CAD, AFR, BMI.
  each <- suppressWarnings(og_clump(src, hits))
  expect_equal(og_provenance(each)$job_ids, handle$job_ids[c(1, 3, 2)])
  expect_equal(og_provenance(suppressWarnings(og_job_result(src, handle)))$job_ids, handle$job_ids[c(1, 3, 2)])
  expect_equal(og_provenance(each)$clump$id, c(cad, afr_analysis, bmi_analysis))
})

test_that("og_clump()'s provenance pairs each LD resource with how it was chosen", {
  fake_set(fake, "afr_analysis", "true", "false")
  src <- fake_source(fake)
  ids <- c(cad, afr_analysis, bmi_analysis)
  hits <- in_order(suppressWarnings(og_tophits(src, ids, clump = FALSE, limit = 10000)), ids)
  each <- suppressWarnings(og_clump(src, hits))
  prov <- og_provenance(each)
  expect_equal(prov$ld, c(panukb, "hgdp1kgp-v2-AFR-k10"))
  expect_equal(prov$ld_choice, c("matched", "matched"))
  expect_equal(prov$clump$ld_choice, c("matched", "matched", "matched"))
  expect_match(format(prov), "LD Store: panukb-EUR-X-k15-cpra (matched), hgdp1kgp-v2-AFR-k10 (matched);",
               fixed = TRUE, all = FALSE)
  # Three LD Stores, two ways of choosing: each named with its own.
  prov$ld <- c("A", "B", "C")
  prov$ld_choice <- c("matched", "user", "matched")
  expect_match(format(prov), "LD Store: A (matched), B (user), C (matched);", fixed = TRUE, all = FALSE)
  expect_equal(ld_store_pairs(c("A", "B", "A", "C"), c("matched", "user", "matched", "matched")),
               list(ld = c("A", "B", "C"), ld_choice = c("matched", "user", "matched")))
})

test_that("og_tophits(clump = TRUE) and og_clump() of the unclumped top hits give each Analysis the same index variants", {
  fake_set(fake, "afr_analysis", "true", "false")
  src <- fake_source(fake)
  ids <- c(cad, afr_analysis, bmi_analysis)
  # Non-default settings force both paths to clump on the fly. Defaults needn't agree: top hits
  # may read a release's stored Clumps, while og_clump() always computes from the rows it is given.
  settings <- list(r2 = 0.1, kb = 1000)
  by_tophits <- suppressWarnings(og_tophits(src, ids, r2 = settings$r2, kb = settings$kb))
  hits <- suppressWarnings(og_tophits(src, ids, clump = FALSE, limit = 10000))
  by_clump <- suppressWarnings(og_clump(src, hits, r2 = settings$r2, kb = settings$kb))
    # Both in the API's order of top hits (Analyses by id), as og_clump() keeps data's.
    expect_equal(by_clump$id, c(cad, cad, bmi_analysis, afr_analysis))
    expect_equal(by_clump$cpra, c("9:22098620:A:G", "9:22098575:A:G", "16:53767042:A:C", "1:5000:A:G"))
    expect_equal(by_clump[c("id", "cpra", clump_columns)], by_tophits[c("id", "cpra", clump_columns)])
    # Provenance has one row per Analysis: og_clump()'s in data's order, og_tophits()'s as asked.
    by_id <- function(x) { x <- x[order(x$id), ]; rownames(x) <- NULL; x }
  shared <- c("id", "ld", "ld_choice", "r2", "kb", "hits", "absent", "leads", "clumps",
              "ld_id", "r2_source", "kb_source")
  expect_equal(by_id(og_provenance(by_clump)$clump)[shared], by_id(og_provenance(by_tophits)$clump)[shared])
  expect_equal(by_id(og_provenance(by_clump)$clump)$r2_by_chromosome,
               by_id(og_provenance(by_tophits)$clump)$r2_by_chromosome)
})

test_that("og_clump(): Unassigned Analyses, and data with no id, are refused before any Job; by_analysis = FALSE refuses mixed ancestries, and ranks a variant by its largest |z|", {
  fake_set(fake, "afr_analysis", "true", "false")
  src <- fake_source(fake)
  before <- length(ld_bodies("/api/ld/clump"))
  mixed <- data.frame(id = c(cad, afr_analysis), cpra = pair, z = c(5, -9))
  expect_error(og_clump(src, mixed, by_analysis = FALSE), class = "opengwasr_ld_unmatched")
  for (by_analysis in c(TRUE, FALSE)) {
    expect_error(og_clump(src, data.frame(id = unassigned, cpra = snv, z = 3), by_analysis = by_analysis),
                 class = "opengwasr_ld_unmatched")
    expect_error(og_clump(src, rbind(mixed, data.frame(id = unassigned, cpra = snv, z = 3)), by_analysis = by_analysis),
                 class = "opengwasr_ld_unmatched")
    expect_error(og_clump(src, mixed[c("cpra", "z")], by_analysis = by_analysis), class = "opengwasr_ld_unmatched")
  }
  expect_length(ld_bodies("/api/ld/clump"), before)
  expect_error(og_clump(with_ld(src, eur_id), mixed["cpra"]), class = "opengwasr_argument")
  expect_error(og_clump(with_ld(src, eur_id), mixed, r2 = "0.1"), class = "opengwasr_argument")
  for (bad in list(NA, "yes", c(TRUE, FALSE), 1)) {
    expect_error(og_clump(with_ld(src, eur_id), mixed, by_analysis = bad), class = "opengwasr_argument")
  }
  twice <- rbind(mixed, data.frame(id = afr_analysis, cpra = snv, z = 2))
  kept <- og_clump(with_ld(src, eur_id), twice, by_analysis = FALSE)
  expect_equal(unlist(utils::tail(ld_bodies("/api/ld/clump"), 1)[[1]]$scores), c(5, 9))
  expect_equal(unique(kept$clump_ld_choice), "user")
  expect_true(all(twice$id[twice$cpra %in% kept$cpra] %in% kept$id))
  # Per Analysis, each set is scored by its own rows: the Source's one LD Store for both.
  each <- og_clump(with_ld(src, eur_id), twice)
  sent <- utils::tail(ld_bodies("/api/ld/clump"), 2)
  expect_equal(lapply(sent, function(b) unlist(b$scores)), list(5, 9))
  # Every Association of an index variant in its set: both of the AFR Analysis's rows of snv.
  expect_equal(each$id, c(cad, afr_analysis, afr_analysis))
  expect_equal(each$cpra, c(pair, snv))
  expect_equal(og_provenance(each)$ld_from, "source")
})

test_that("every number in a request body reads back as the same double, at any depth, and NA is null", {
  t_far <- 0.03490787269681742  # the dev Data API's AFR t_far: 17 digits, which 15 would round
  body <- list(r2 = t_far, clump = list(store = eur, r2 = t_far, kb = 10000), scores = list(t_far, NA_real_, 9),
               threshold = 5e-8, limit = 1000L)
  sent <- jsonlite::parse_json(api_json(body))
  expect_identical(sent$r2, t_far)
  expect_identical(sent$clump$r2, t_far)
  expect_identical(sent$scores, list(t_far, NULL, 9L))
  # A number 15 digits hold is written as before, byte for byte (the vignette recordings match bodies).
  expect_identical(api_json(list(threshold = 5e-8, kb = 10000, r2 = 0.001, limit = 1000L)),
                   as.character(jsonlite::toJSON(list(threshold = 5e-8, kb = 10000, r2 = 0.001, limit = 1000L),
                                                 auto_unbox = TRUE, digits = NA)))
})

test_that("JSON numbers have a period whatever OutDec says, and NA is null without a warning", {
  withr::local_options(OutDec = ",")
  expect_no_warning(sent <- api_json(list(r2 = 0.8, threshold = 4.5e-8, scores = c(1.5, NA))))
  expect_identical(sent, '{"r2":0.8,"threshold":4.5e-08,"scores":[1.5,null]}')
  src <- with_ld(fake_source(fake), eur_id)
  expect_no_error(og_ld_proxies(src, snv, r2 = 0.8))
  expect_identical(utils::tail(ld_bodies("/api/ld/proxies"), 1)[[1]]$r2, 0.8)
  top <- og_tophits(fake_source(fake), cad, threshold = 4.5e-8, clump = FALSE)
  expect_s3_class(top, "data.frame")
  expect_gt(nrow(top), 0)
})

test_that("Inf, -Inf and NaN are sent as main sent them, and the API refuses r2 = Inf, kb = Inf", {
  # As `jsonlite::toJSON(digits = NA)` wrote them before d67b76f: strings the API's body model refuses.
  expect_identical(api_json(list(r2 = Inf, kb = -Inf, x = NaN, y = c(1, Inf))),
                   '{"r2":"Inf","kb":"-Inf","x":"NaN","y":[1,"Inf"]}')
  src <- with_ld(fake_source(fake), eur_id)
  expect_error(og_clump(src, data.frame(id = cad, cpra = pair, z = c(5, 4)), r2 = Inf, kb = Inf),
               class = "opengwasr_invalid_request")
  sent <- utils::tail(ld_bodies("/api/ld/clump"), 1)[[1]]
  expect_identical(sent[c("r2", "kb")], list(r2 = "Inf", kb = "Inf"))
})

test_that("a missing score is sent as JSON null, which the API refuses as invalid_query (ogdb-api#318)", {
  e <- expect_error(og_clump(with_ld(fake_source(fake), eur_id), data.frame(id = cad, cpra = pair, z = c(5, NA)),
                             by_analysis = FALSE),
                    class = "opengwasr_invalid_query")
  expect_identical(conditionMessage(e), "scores.1: Input should be a valid number")
  sent <- ld_bodies("/api/ld/clump")
  expect_identical(sent[[length(sent)]]$scores, list(5L, NULL))
})

test_that("an r2 read back from an answer reaches the API as the same double (the reviewers' case)", {
  r2 <- 0.60054917069098224  # the bundled LD Store's r2 of 1:619020:A:G with 1:621272:A:G
  suppressWarnings(og_ld_proxies(with_ld(fake_source(fake), eur_id), snv, r2 = r2, kb = 1000))
  sent <- ld_bodies("/api/ld/proxies")
  expect_identical(sent[[length(sent)]]$r2, r2)
})

test_api("an explicit r2 equal to an LD Store's t_far is sent at or above it, in top hits, clumping and proxies", {
  t_far <- 0.03490787269681742
  hits <- data.frame(id = cad, cpra = pair, z = c(5, 4))
  og_clump(with_ld(src, eur), hits, r2 = t_far, kb = 10000)
  og_ld_proxies(with_ld(src, eur), snv, r2 = t_far, kb = 10000)
  suppressWarnings(og_tophits(with_ld(src, eur), cad, r2 = t_far, kb = 10000, limit = 2, releases = rel))
  for (endpoint in c("/api/ld/clump", "/api/ld/proxies")) {
    sent <- ld_bodies(endpoint)
    expect_gte(sent[[length(sent)]]$r2, t_far)
  }
  sent <- ld_bodies("/api/tophits")
  expect_gte(sent[[length(sent)]]$clump$r2, t_far)
}, live = FALSE)

test_api("og_ld_reflookup() says which variants the LD Store holds, without a warning for the absent", {
  absent <- if (backend == "fake") "1:2999:A:G" else "1:100:A:G"
  expect_no_warning(r <- og_ld_reflookup(with_ld(src, eur_id), c(snv, absent, "rs1421085")))
  expect_equal(names(r), c("cpra", "rsid", "present"))
  expect_equal(r$cpra[1:2], c(snv, absent))
  expect_equal(r$present[1:2], c(TRUE, FALSE))
  expect_equal(r$rsid[1:2], c(NA_character_, NA_character_))
  expect_true("rs1421085" %in% r$rsid)
  expect_true(any(r$present[r$rsid %in% "rs1421085"]))  # an rsID can name a CPRA the LD Store lacks
  prov <- og_provenance(r)
  expect_equal(prov$ld, eur)
  expect_true(absent %in% prov$absent)
  # An rsID no GWAS Store holds is a row, not a gap.
  none <- og_ld_reflookup(with_ld(src, eur_id), "rs1")
  expect_equal(none$rsid, "rs1")
  expect_true(is.na(none$cpra))
  expect_false(none$present)
})

test_that("og_ld_reflookup() takes the rsid column of Associations, and splits", {
  src <- fake_source(fake)
  data <- data.frame(id = cad, cpra = c(snv, "5:100000:C:T"), rsid = c("rs6567160", "rs9"))
  r <- og_ld_reflookup(with_ld(src, eur_id), data)
  expect_equal(r$rsid, c("rs6567160", "rs9"))
  expect_equal(r$cpra, data$cpra)
  expect_equal(job_limits()$ld_reflookup, 10000)
  withr::local_options(opengwasr.job_limits = list(ld_reflookup = 2))
  v <- c(snv, "5:100000:C:T", "6:200000:C:T")
  r3 <- og_ld_reflookup(with_ld(src, eur_id), v)
  expect_equal(r3$cpra, v)
  expect_equal(length(ld_bodies("/api/ld/reflookup")) >= 2, TRUE)
})

test_that("og_ld_reflookup() gives one row per variant asked, in the order asked, duplicates kept", {
  src <- fake_source(fake)
  v <- c("6:200000:C:T", snv, "6:200000:C:T")
  r <- og_ld_reflookup(with_ld(src, eur_id), v)
  expect_equal(r$cpra, v)
  expect_equal(nrow(r), 3)
  expect_identical(r$present[[1]], r$present[[3]])
})

# The Source's LD resource (#34, ADR 0006, #43 and #58): `og_api(ld = )` answers every LD verb, and
# is the only place LD is chosen; other LD is another Source, `og_api(inherit = src, ld = )`.
test_that("the LD verbs take no `ld`: an `ld =` call fails", {
  src <- fake_source(fake)
  data <- data.frame(id = cad, cpra = pair, z = c(5, 4))
  # R's own unused-argument error, before anything is sent.
  before <- length(raw_api(fake$url(), fake_key, "_fake/bodies"))
  expect_error(og_tophits(src, cad, ld = "EUR"), regexp = "unused argument")
  expect_error(og_clump(src, data, ld = "EUR"), regexp = "unused argument")
  expect_error(og_ld_matrix(src, pair, ld = "EUR"), regexp = "unused argument")
  expect_error(og_ld_proxies(src, snv, ld = "EUR"), regexp = "unused argument")
  expect_error(og_ld_reflookup(src, snv, ld = "EUR"), regexp = "unused argument")
  expect_length(raw_api(fake$url(), fake_key, "_fake/bodies"), before)
  for (verb in list(og_tophits, og_clump, og_ld_matrix, og_ld_proxies, og_ld_reflookup)) {
    expect_false("ld" %in% names(formals(verb)))
  }
  # No Source is no Source: the `NULL` methods for a PLINK Reference went with `ld`.
  expect_error(og_clump(NULL, data, r2 = 0.1, kb = 1), class = "opengwasr_source_required")
  expect_error(og_ld_matrix(NULL, "rs1"), class = "opengwasr_source_required")
})

test_that("og_api(inherit = src, ld = ) keeps src's URL, key, timeout, max_in_flight and caller, and swaps the LD resource", {
  src <- fake_source(fake, timeout = 99, max_in_flight = 7, caller = "Tool/1.0", ld = "EUR")
  # The key is the inherited Source's, whatever the environment now says.
  afr <- withr::with_envvar(c(OPENGWAS_URL = "http://elsewhere.invalid", OPENGWAS_DEV_KEY = "another-key"),
                            og_api(inherit = src, ld = "AFR"))
  expect_s3_class(afr, "og_api_source")
  expect_equal(afr$url, src$url)
  expect_equal(afr$credentials(), src$credentials())
  expect_equal(afr$signed_in_with, src$signed_in_with)
  expect_equal(afr$timeout, 99)
  expect_equal(afr$max_in_flight, 7L)
  expect_equal(afr$caller, "Tool/1.0")
  expect_equal(og_ld_resource(afr)$ld, "AFR")
  expect_equal(og_ld_resource(src)$ld, "EUR")  # unchanged
  # Without an LD argument the LD resource is inherited too; any given argument replaces its own.
  same <- og_api(inherit = src, timeout = 5)
  expect_equal(og_ld_resource(same)$ld, "EUR")
  expect_equal(c(same$timeout, same$max_in_flight), c(5, 7))
  expect_null(og_ld_resource(og_api(inherit = src, ld = NULL)))
  # An explicit NULL drops the inherited value, as for the LD resource.
  no_caller <- og_api(inherit = src, caller = NULL)
  expect_null(no_caller$caller)
  expect_equal(c(no_caller$timeout, no_caller$max_in_flight), c(99, 7))
  expect_equal(og_ld_resource(no_caller)$ld, "EUR")
  # It answers on the fake with src's key: the AFR LD Store.
  m <- suppressWarnings(og_ld_matrix(afr, pair))
  expect_equal(og_provenance(m)$ld, "hgdp1kgp-v2-AFR-k10")
  expect_equal(og_provenance(m)$ld_from, "source")
  # The constructor's own checks apply to what is given.
  expect_error(og_api(inherit = src, timeout = -1), class = "opengwasr_argument")
  expect_error(og_api(inherit = src, ld = 1), class = "opengwasr_argument")
  expect_error(og_api(inherit = src, geno_store = "OGL-00001"), regexp = "unused argument")
  # Another URL reads the key again, as og_api() does.
  e <- withr::with_envvar(c(OPENGWAS_DEV_KEY = NA, OPENGWAS_JWT = NA), expect_error(og_api(inherit = src, url = "http://x.invalid"), class = "opengwasr_auth"))
})

test_that("og_api(inherit = ) must be an API Source", {
  e <- expect_error(og_api(inherit = list(url = "x")), class = "opengwasr_argument")
  expect_equal(e$arg, "inherit")
  ldonly <- structure(list(releases = data.frame(), ld = NULL), class = "og_local_source")
  expect_error(og_api(inherit = ldonly), class = "opengwasr_argument")
})

test_that("og_tophits() clumps in the API Source's LD resource, sending the same body whichever way the Source was made", {
  src <- fake_source(fake)
  src_eur <- fake_source(fake, ld = "EUR")
  top <- function(s, ...) suppressWarnings(og_tophits(s, cad, limit = 2, releases = rel, ...))
  by_source <- top(src_eur)
  sent_source <- utils::tail(ld_bodies("/api/tophits"), 1)[[1]]
  by_inherit <- top(with_ld(src, "EUR"))
  sent_inherit <- utils::tail(ld_bodies("/api/tophits"), 1)[[1]]
  expect_equal(sent_source, sent_inherit)
  expect_equal(sent_source$clump, list(ancestry = "EUR"))
  expect_equal(by_source, by_inherit, ignore_attr = TRUE)
  expect_equal(unique(by_source$clump_ld), panukb)
  expect_equal(unique(by_source$clump_ld_choice), "recorded")
  expect_equal(og_provenance(by_source)$clump, og_provenance(by_inherit)$clump)
  expect_equal(og_provenance(by_source)$clump$clumps, "stored")
  expect_equal(c(og_provenance(by_source)$ld_from, og_provenance(by_inherit)$ld_from), c("source", "source"))
  expect_equal(og_provenance(top(src))$ld_from, "ancestry")
  # An Unassigned Analysis, refused on `src`, is clumped in the Source's LD Store.
  expect_error(og_tophits(src, unassigned), class = "opengwasr_ld_unmatched")
  in_eur <- suppressWarnings(og_tophits(src_eur, unassigned, limit = 2))
  expect_equal(og_provenance(in_eur)$clump$ld, panukb)
  in_amr <- suppressWarnings(og_tophits(with_ld(src_eur, "AMR"), unassigned, limit = 2))
  expect_equal(og_provenance(in_amr)$clump$ld, "hgdp1kgp-v2-AMR-k10")
  # src_eur is unchanged by the Source made from it.
  again <- suppressWarnings(og_tophits(src_eur, unassigned, limit = 2))
  expect_equal(og_provenance(again)$clump$ld, panukb)
  # A label is the user's choice.
  by_name <- top(fake_source(fake, ld = eur))
  expect_equal(unique(by_name$clump_ld_choice), "user")
  # No client-side clumping message predicts the resource: the API may use the stored one.
  withr::local_options(opengwasr.progress = TRUE)
  suppressMessages(expect_no_message(top(src_eur), class = "opengwasr_clumping"))
  suppressMessages(expect_no_message(top(src), class = "opengwasr_clumping"))
})

test_that("og_ld_matrix(), og_ld_proxies(), og_ld_reflookup() and og_clump() read the API Source's LD resource", {
  src <- fake_source(fake)
  src_eur <- fake_source(fake, ld = "EUR")
  # A plain vector has no ancestry to match: refused without an LD resource, answered with one.
  expect_error(og_ld_matrix(src, pair), class = "opengwasr_ld_unmatched")
  m <- og_ld_matrix(src_eur, pair)
  expect_equal(og_provenance(m)$ld, panukb)
  expect_equal(og_provenance(m)$ld_from, "source")
  expect_equal(og_provenance(m)$ld_choice, "ancestry_default")
  m_afr <- suppressWarnings(og_ld_matrix(with_ld(src_eur, "hgdp1kgp-v2-AFR-k10"), pair))
  expect_equal(og_provenance(m_afr)$ld, "hgdp1kgp-v2-AFR-k10")
  expect_equal(og_provenance(m_afr)$ld_choice, "user")
  expect_equal(og_provenance(m_afr)$ld_from, "source")
  expect_equal(og_provenance(og_ld_matrix(src, associations_of(cad, pair)))$ld_from, "ancestry")
  # Associations of an Unassigned Analysis: no ancestry is matched when the Source has an LD resource.
  expect_error(og_ld_matrix(src, associations_of(unassigned, pair)), class = "opengwasr_ld_unmatched")
  expect_equal(og_provenance(og_ld_matrix(src_eur, associations_of(unassigned, pair)))$ld, panukb)
  px <- og_ld_proxies(src_eur, snv)
  expect_equal(og_provenance(px)$ld, panukb)
  expect_equal(og_provenance(px)$ld_from, "source")
  rl <- og_ld_reflookup(src_eur, snv)
  expect_equal(og_provenance(rl)$ld, panukb)
  expect_equal(og_provenance(og_ld_reflookup(src, associations_of(cad, snv)))$ld_from, "ancestry")
  data <- data.frame(cpra = pair, z = c(5, 4))  # no `id`: no ancestry to match
  expect_error(og_clump(src, data), class = "opengwasr_ld_unmatched")
  joint <- suppressWarnings(og_clump(src_eur, data))
  expect_equal(unique(joint$clump_ld), panukb)
  expect_equal(og_provenance(joint)$clump$clumps, "computed")
  expect_equal(og_provenance(joint)$ld_from, "source")
  e <- expect_error(og_clump(src, data), class = "opengwasr_ld_unmatched")
  expect_match(conditionMessage(e), "og_api(inherit = src, ld = ", fixed = TRUE)
})

# og_ld_resource() (#36): what a package built on opengwasr reads to honour a Source's LD resource
# (its registry entry: test-ld-registry.R).
test_that("og_ld_resource() refuses a non-Source", {
  expect_error(og_ld_resource(NULL), class = "opengwasr_source_required")
  expect_error(og_ld_resource("EUR"), class = "opengwasr_argument")
  expect_error(og_ld_resource(list(ld = "EUR")), class = "opengwasr_argument")
})

test_api("a CPRA spelt otherwise is answered as the variant the API reads it as, in all four verbs", {
  # The API's submission says which canonical CPRA each such variant is (`variants_as_sent`, ogdb-api#318); the
  # answer is matched to the variants given through that. test-local-ld-store.R asserts the same of a Local Source.
  s <- with_ld(src, eur)
  spelt <- c("chr16:53772541:a:g", snv)
  expect_equal(og_ld_reflookup(s, spelt), transform(og_ld_reflookup(s, pair), cpra = spelt), ignore_attr = TRUE)
  m <- og_ld_matrix(s, spelt)
  expect_identical(dimnames(m), list(spelt, spelt))
  expect_equal(unname(unclass(m)[1:2, 1:2]), unname(unclass(og_ld_matrix(s, pair))[1:2, 1:2]))
  px <- og_ld_proxies(s, spelt[[1]], r2 = 0.5)
  expect_identical(unique(px$query), spelt[[1]])
  expect_equal(nrow(px), nrow(og_ld_proxies(s, pair[[1]], r2 = 0.5)))
  ask <- function(v) og_clump(s, data.frame(id = cad, cpra = v, z = c(9, 8)))
  expect_equal(ask(spelt)$clump_size, ask(pair)$clump_size)
  expect_identical(ask(spelt)$cpra[[1]], spelt[[1]])
  # One Store doesn't hold is absent in the spelling given.
  gone <- "chr16:53772999:a:g"
  expect_identical(og_ld_reflookup(s, c(gone, snv))$cpra, c(gone, snv))
  w <- expect_warning(og_ld_matrix(s, c(gone, spelt)), "53772999")
  expect_match(conditionMessage(w), gone, fixed = TRUE)
  # Each lead's own chromosome's r2, where the chromosomes' thresholds differ.
  mixed <- function(mt) suppressWarnings(og_clump(s, data.frame(id = cad, cpra = c(mt, snv), z = c(9, 8)), by_analysis = FALSE))
  as_chr_m <- mixed("chrM:73:a:g")
  expect_identical(as_chr_m$cpra, c("chrM:73:a:g", snv))
  expect_identical(as_chr_m$clump_r2, mixed("MT:73:A:G")$clump_r2)
  expect_equal(length(unique(as_chr_m$clump_r2)), 2)
  # Collected later from a handle, too.
  expect_equal(og_job_result(s, og_submit(s, og_ld_reflookup, spelt)), og_ld_reflookup(s, spelt), ignore_attr = TRUE)
})
