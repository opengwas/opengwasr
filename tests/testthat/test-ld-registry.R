# The API Source's LD resource (#58): `og_api(ld = )`, resolved against the LD Resource Registry
# (`GET /api/ld/stores`), sent as the API's `store` or `ancestry`; `og_ld_stores()` and
# `og_ld_resource()`; the API's own defaults; `fill`; and its refusals, by class, with their limits.
#
# The fake serves the registry as ogdb-api b1cd167 lists it (ld_registry.py `as_dict`), with the
# served rows of opengwasdb-stores' ld-resources.tsv (OGL-00001 to OGL-00006). Expected values are
# literals from that registry, from ogquery's reading of the stores, or from ogdb-api's code.

fake <- local_fake_api(n_synthetic = 1)
withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)

cad <- "OGS-00011:GCST003116"
afr_analysis <- "OGS-00011:GCST90475090"
unassigned <- "OGS-00017:finngen-r13-I9_CHD"
rel <- "OGS-00011/OGS-00011-completed"
snv <- "16:53767042:T:C"   # as OGL-00001 and Pan-UKB hold it (REF T, ALT C)
pair <- c("16:53772541:A:G", snv)
panukb <- "panukb-EUR-X-k15-cpra"   # OGL-00006, EUR's default
hgdp_eur <- "hgdp1kgp-v2-EUR-k10"   # OGL-00001
hgdp_afr <- "hgdp1kgp-v2-AFR-k10"   # OGL-00002

ld_bodies <- function(endpoint) {
  all <- raw_api(fake$url(), fake_key, "_fake/bodies")
  lapply(Filter(function(b) identical(b$endpoint, endpoint), all), `[[`, "body")
}
last_body <- function(endpoint) utils::tail(ld_bodies(endpoint), 1)[[1]]
n_bodies <- function() length(raw_api(fake$url(), fake_key, "_fake/bodies"))
# The LD resource a request body names, as the API reads it (ld_models.py LDStoreChoice).
selector <- function(body) body[intersect(names(body), c("store", "ancestry"))]

# --- The registry ------------------------------------------------------------------------------

test_api("og_ld_stores() lists the LD Resource Registry with the vignette's columns", {
  stores <- og_ld_stores(src)
  expect_s3_class(stores, "data.frame")
  expect_equal(names(stores), c("ld_id", "label", "kind", "ancestry", "t_far", "t_far_by_chromosome", "t_partner",
                                "near_bp", "far_bp", "format_version", "default"))
  expect_type(stores$t_far_by_chromosome, "list")
  expect_true(all(stores$kind %in% c("ld_store", "genotype_store")))
  expect_true(all(grepl("^OGL-[0-9]{5}$", stores$ld_id)))
  # Each ancestry has one default, and `t_far` is the autosomes' value.
  expect_true(all(table(stores$ancestry[stores$default]) == 1))
  for (i in seq_len(nrow(stores))) {
    expect_equal(unname(stores$t_far_by_chromosome[[i]]["1"]), stores$t_far[[i]])
  }
  if (backend == "fake") {
    # ld-resources.tsv's served rows, and ogquery's t_far_of() for each chromosome of each.
    expect_equal(stores$ld_id, sprintf("OGL-%05d", 1:6))
    expect_equal(stores$label, c(paste0("hgdp1kgp-v2-", c("EUR", "AFR", "AMR", "EAS", "SAS"), "-k10"), panukb))
    expect_equal(stores$kind, c(rep("genotype_store", 5), "ld_store"))
    expect_equal(stores$ancestry, c("EUR", "AFR", "AMR", "EAS", "SAS", "EUR"))
    expect_equal(stores$default, c(FALSE, TRUE, TRUE, TRUE, TRUE, TRUE))
    expect_equal(stores$t_far, c(0.03186544342507645, 0.03490787269681742, 0.06315151515151515,
                                 0.029228611500701263, 0.03152798789712557, 0.001))
    expect_equal(stores$t_partner, c(rep(0.01, 5), 0.001))
    expect_equal(stores$far_bp, c(rep(1e7, 5), 8032456))
    expect_equal(stores$near_bp, rep(3e6, 6))
    expect_equal(stores$format_version, rep("0.3.0", 6))
    expect_equal(names(stores$t_far_by_chromosome[[1]]), c(as.character(1:22), "X", "Y", "MT"))
    expect_equal(stores$t_far_by_chromosome[[1]][c("22", "X", "Y", "MT")],
                 c(`22` = 0.03186544342507645, X = 0.03186544342507645, Y = 0.08237154150197629, MT = 0.04143141153081511))
    expect_equal(names(stores$t_far_by_chromosome[[6]]), c(as.character(1:22), "X"))
  }
})

test_api("og_ld_resource() gives the LD resource's registry entry, the same on every way of naming it", {
  stores <- og_ld_stores(src)
  expect_null(og_ld_resource(src))
  row <- which(stores$kind == "genotype_store")[[1]]
  for (ld in c(stores$ld_id[[row]], stores$label[[row]])) {
    res <- og_ld_resource(og_api(inherit = src, ld = ld))
    expect_equal(names(res), c("ld", "ld_id", "label", "kind", "ancestry", "t_far", "t_far_by_chromosome", "t_partner",
                               "near_bp", "far_bp"))
    expect_equal(res$ld, ld)
    expect_equal(res$ld_id, stores$ld_id[[row]])
    expect_identical(res$t_far_by_chromosome, stores$t_far_by_chromosome[[row]])
    expect_equal(res[c("label", "kind", "ancestry", "t_far", "t_partner", "near_bp", "far_bp")],
                 as.list(stores[row, c("label", "kind", "ancestry", "t_far", "t_partner", "near_bp", "far_bp")]))
  }
  # An ancestry code names that ancestry's default.
  eur <- og_ld_resource(og_api(inherit = src, ld = "EUR"))
  expect_equal(eur$ld, "EUR")
  expect_equal(eur$ld_id, stores$ld_id[stores$ancestry == "EUR" & stores$default])
  if (backend == "fake") expect_equal(eur$label, panukb)
})

# --- og_api(ld = ) -----------------------------------------------------------------------------

test_that("og_api(ld = ) takes an OGL- id, a registry label or an ancestry code, and every LD verb sends it as the API's `store` or `ancestry`", {
  src <- fake_source(fake)
  data <- data.frame(id = cad, cpra = pair, z = c(5, 4))
  cases <- list(list(ld = "OGL-00006", sent = list(store = "OGL-00006"), choice = "user"),
                list(ld = panukb, sent = list(store = panukb), choice = "user"),
                list(ld = "EUR", sent = list(ancestry = "EUR"), choice = "ancestry_default"))
  for (case in cases) {
    s <- og_api(inherit = src, ld = case$ld)
    expect_equal(og_ld_resource(s)$ld_id, "OGL-00006")
    m <- og_ld_matrix(s, pair)
    px <- og_ld_proxies(s, snv)
    rl <- og_ld_reflookup(s, snv)
    cl <- og_clump(s, data)
    top <- suppressWarnings(og_tophits(s, cad, limit = 2, releases = rel))
    for (x in list(m, px, rl, cl)) {
      expect_equal(og_provenance(x)[c("ld", "ld_choice", "ld_from")],
                   list(ld = panukb, ld_choice = case$choice, ld_from = "source"), info = case$ld)
    }
    expect_equal(unique(cl$clump_ld), panukb)
    expect_equal(unique(top$clump_ld), panukb)
    # The named resource is the fake's recorded one, so top hits are stored, not computed.
    expect_equal(unique(top$clump_ld_choice), "recorded")
    for (endpoint in c("/api/ld/matrix", "/api/ld/proxies", "/api/ld/reflookup", "/api/ld/clump")) {
      expect_equal(selector(last_body(endpoint)), case$sent, info = paste(case$ld, endpoint))
    }
    expect_equal(selector(last_body("/api/tophits")$clump), case$sent, info = case$ld)
  }
})

test_that("with no `ld`, each Analysis's Assigned Ancestry is sent as `ancestry`, and its default answers", {
  fake_set(fake, "afr_analysis", "true", "false")
  src <- fake_source(fake)
  m <- og_ld_matrix(src, data.frame(id = cad, cpra = pair))
  expect_equal(og_provenance(m)[c("ld", "ld_choice", "ld_from")], list(ld = panukb, ld_choice = "matched", ld_from = "ancestry"))
  expect_equal(selector(last_body("/api/ld/matrix")), list(ancestry = "EUR"))
  hits <- data.frame(id = c(cad, cad, afr_analysis), cpra = c(pair, "1:5000:A:G"), z = c(5, 4, 6))
  before <- length(ld_bodies("/api/ld/clump"))
  each <- og_clump(src, hits)
  sent <- utils::tail(ld_bodies("/api/ld/clump"), -before)
  expect_equal(lapply(sent, selector), list(list(ancestry = "EUR"), list(ancestry = "AFR")))
  expect_equal(unique(each[c("id", "clump_ld", "clump_ld_choice")]),
               data.frame(id = c(cad, afr_analysis), clump_ld = c(panukb, hgdp_afr), clump_ld_choice = "matched"),
               ignore_attr = TRUE)
  suppressWarnings(og_tophits(src, afr_analysis, limit = 2))
  # Top hits alone leave the choice to the API, which may answer from stored Clumps.
  expect_equal(last_body("/api/tophits")$clump, structure(list(), names = character()))
})

test_api("an `ld` that names nothing in the registry is refused when the Source is first used for LD", {
  bad <- og_api(inherit = src, ld = "OGL-09999")   # made without a call
  before <- if (backend == "fake") n_bodies()
  e <- expect_error(og_ld_matrix(bad, c(snv, "18:60161902:T:C")), class = "opengwasr_ld_unmatched")
  expect_s3_class(e, "opengwasr_refusal")
  expect_true(all(c("ld_id", "label", "ancestry") %in% names(e$ld_stores)))
  expect_match(conditionMessage(e), "The Source's `ld` = \"OGL-09999\" is neither", fixed = TRUE)
  expect_match(conditionMessage(e), "og_api(inherit = src, ld = \"EUR\")", fixed = TRUE)
  if (backend == "fake") {   # as the vignette lists them
    expect_match(conditionMessage(e), 'from: "AFR", "AMR", "EAS", "EUR", "SAS" (see `og_ld_stores()`)', fixed = TRUE)
  }
  expect_error(og_ld_resource(bad), class = "opengwasr_ld_unmatched")
  expect_error(og_ld_proxies(og_api(inherit = src, ld = "MARS"), snv), class = "opengwasr_ld_unmatched")
  expect_error(og_clump(bad, data.frame(id = cad, cpra = pair, z = c(5, 4))), class = "opengwasr_ld_unmatched")
  expect_error(og_tophits(bad, cad, limit = 2), class = "opengwasr_ld_unmatched")
  if (backend == "fake") expect_equal(n_bodies(), before)   # no Job was sent
})

test_that("og_api(ld = ) is one argument: `ld_store` and `geno_store` are gone, `inherit` replaces `ld` whole", {
  src <- fake_source(fake, ld = "EUR")
  expect_false(any(c("ld_store", "geno_store") %in% names(formals(og_api))))
  expect_error(fake_source(fake, ld_store = "EUR"), regexp = "unused argument")
  expect_error(fake_source(fake, ld = c("EUR", "AFR")), class = "opengwasr_argument")
  expect_error(fake_source(fake, ld = NA_character_), class = "opengwasr_argument")
  expect_error(fake_source(fake, ld = 1), class = "opengwasr_argument")
  expect_true("\u2022 LD resource: \"EUR\"" %in% format(src))
  amr <- og_api(inherit = src, ld = "AMR")
  expect_equal(og_ld_resource(amr)$label, "hgdp1kgp-v2-AMR-k10")
  expect_equal(og_ld_resource(src)$ld, "EUR")                       # unchanged
  expect_equal(og_ld_resource(og_api(inherit = src, timeout = 5))$ld, "EUR")
  expect_null(og_ld_resource(og_api(inherit = src, ld = NULL)))
  expect_equal(og_provenance(og_ld_matrix(og_api(inherit = src, ld = "OGL-00001"), pair))$ld, hgdp_eur)
})

test_that("an ancestry with several LD resources and no default is refused by ancestry, and answered by id", {
  fake_set(fake, "ld_no_default", "true", "false")
  src <- fake_source(fake)
  stores <- og_ld_stores(src)
  expect_false(any(stores$default[stores$ancestry == "EUR"]))
  before <- n_bodies()
  e <- expect_error(og_ld_matrix(og_api(inherit = src, ld = "EUR"), pair), class = "opengwasr_ld_unmatched")
  expect_s3_class(e, "opengwasr_refusal")
  expect_error(og_ld_matrix(src, data.frame(id = cad, cpra = pair)), class = "opengwasr_ld_unmatched")
  expect_equal(n_bodies(), before)
  expect_equal(og_provenance(og_ld_matrix(og_api(inherit = src, ld = "OGL-00001"), pair))$ld, hgdp_eur)
})

# --- Defaults are upstream's ---------------------------------------------------------------------

test_that("with no r2 or kb, none is sent: the API applies each chromosome's t_far and its own window, and the columns say what it used", {
  fake_set(fake, "afr_analysis", "true", "false")
  src <- fake_source(fake)
  eur <- og_api(inherit = src, ld = "EUR")
  og_ld_proxies(eur, snv)
  expect_false(any(c("r2", "kb") %in% names(last_body("/api/ld/proxies"))))
  # Clumping in Pan-UKB (t_far 0.001, far_bp 8,032,456): min(8,000 kb, far_bp).
  data <- data.frame(id = cad, cpra = pair, z = c(5, 4))
  cl <- og_clump(eur, data)
  expect_false(any(c("r2", "kb") %in% names(last_body("/api/ld/clump"))))
  expect_equal(unique(cl$clump_r2), 0.001)
  expect_equal(unique(cl$clump_kb), 8000)
  expect_equal(og_provenance(cl)$clump[c("r2", "kb")], data.frame(r2 = 0.001, kb = 8000))
  top <- suppressWarnings(og_tophits(eur, cad, limit = 2, releases = rel))
  expect_false(any(c("r2", "kb") %in% names(last_body("/api/tophits")$clump)))
  expect_equal(unique(top$clump_r2), 0.001)
  expect_equal(unique(top$clump_kb), 8000)
  # In a Genotype Store, each chromosome at its own t_far: Y's is its own (ogquery's t_far_of()).
  geno <- og_api(inherit = src, ld = "OGL-00002")
  ychr <- data.frame(id = afr_analysis, cpra = c("1:5000:A:G", "Y:3000000:A:G"), z = c(6, 5))
  cl <- og_clump(geno, ychr)
  expect_equal(cl$clump_r2, c(0.03490787269681742, 0.07923954372623575))
  expect_equal(unique(cl$clump_kb), 8000)
  expect_true(is.na(og_provenance(cl)$clump$r2))   # it varies by chromosome
  # Given, they are sent as given and reported so.
  cl <- og_clump(eur, data, r2 = 0.05, kb = 3000)
  expect_equal(last_body("/api/ld/clump")[c("r2", "kb")], list(r2 = 0.05, kb = 3000))
  expect_equal(unique(cl[c("clump_r2", "clump_kb")]), data.frame(clump_r2 = 0.05, clump_kb = 3000), ignore_attr = TRUE)
  og_ld_proxies(eur, snv, r2 = 0.9, kb = 100)
  expect_equal(last_body("/api/ld/proxies")[c("r2", "kb")], list(r2 = 0.9, kb = 100))
  expect_null(formals(og_ld_proxies)$kb)
  expect_null(formals(og_ld_proxies)$r2)
})

# --- fill is the API's -------------------------------------------------------------------------

test_that("og_ld_matrix(fill = ) sends the API's `fill`, which stands for every pair the LD resource doesn't hold; NULL sends none", {
  src <- og_api(inherit = fake_source(fake), ld = hgdp_eur)
  # Held within near_bp; 5 Mb apart on one chromosome, below t_far (not held); across chromosomes.
  v <- c("7:105919152:C:T", "7:105920689:A:G", "7:110998200:C:T", "8:105920000:A:G")
  raw <- og_ld_matrix(src, v)
  expect_false("fill" %in% names(last_body("/api/ld/matrix")))
  expect_true(is.na(raw[v[1], v[3]]) && is.na(raw[v[1], v[4]]))
  filled <- og_ld_matrix(src, v, fill = 0)
  expect_identical(last_body("/api/ld/matrix")$fill, 0L)
  # Every pair the first left NA is the number given, of either kind; nothing else changed.
  expect_equal(filled[is.na(raw)], rep(0, sum(is.na(raw))))
  expect_equal(filled[!is.na(raw)], raw[!is.na(raw)])
  expect_equal(og_ld_matrix(src, v, fill = -9)[v[4], v[1]], -9)
  expect_null(formals(og_ld_matrix)$fill)
  expect_false("fill_below_t_far" %in% names(formals(og_ld_matrix)))
  expect_error(og_ld_matrix(src, v, fill_below_t_far = TRUE), regexp = "unused argument")
  for (bad in list(NA_real_, "0", c(0, 1), Inf)) {
    expect_error(og_ld_matrix(src, v, fill = bad), class = "opengwasr_argument")
  }
})

# --- Limits are refused, by class, with the limits ---------------------------------------------
# The messages are ogquery 0.16's `judge_partner_request()` and ogdb-api's `coverage_refusal()` and
# `chromosome_refusal()` (ld_models.py, b1cd167); the limits are the registry's (the fake's literals).

hgdp_limits <- list(store = hgdp_eur, ld_id = "OGL-00001", kind = "genotype_store", ancestry = "EUR",
                    t_far = 0.03186544342507645, t_partner = 0.01, near_bp = 3000000, far_bp = 10000000)
panukb_limits <- list(store = panukb, ld_id = "OGL-00006", kind = "ld_store", ancestry = "EUR",
                      t_far = 0.001, t_partner = 0.001, near_bp = 3000000, far_bp = 8032456)
refused <- function(expr, reason, limits) {
  e <- expect_error(expr, class = "opengwasr_ld_refusal")
  expect_s3_class(e, "opengwasr_refusal")
  expect_equal(e$reason, reason)
  expect_equal(e[names(limits)], limits)
  e
}

test_that("r2 below t_far beyond near_bp is refused, threshold_below_t_far, with the LD resource's limits", {
  src <- og_api(inherit = fake_source(fake), ld = "OGL-00001")
  e <- refused(og_ld_proxies(src, snv, r2 = 0.02, kb = 5000), "threshold_below_t_far", hgdp_limits)
  expect_match(conditionMessage(e), paste0(
    "r2=0.02 is below t_far=0.03186544342507645: beyond 3,000,000 bp the store holds only the Bound r\u00b2 < t_far ",
    "for unstored pairs, which does not decide r\u0302\u00b2 \u2265 r2"), fixed = TRUE)
  expect_equal(last_body("/api/ld/proxies")[c("r2", "kb")], list(r2 = 0.02, kb = 5000L))  # sent as given
  data <- data.frame(id = cad, cpra = pair, z = c(5, 4))
  refused(og_clump(src, data, r2 = 0.02, kb = 5000), "threshold_below_t_far", hgdp_limits)
  refused(suppressMessages(og_tophits(src, cad, r2 = 0.02, kb = 5000, releases = rel)), "threshold_below_t_far", hgdp_limits)
})

test_that("r2 below t_partner within near_bp is refused, threshold_below_t_partner", {
  src <- og_api(inherit = fake_source(fake), ld = "OGL-00001")
  e <- refused(og_ld_proxies(src, snv, r2 = 0.005, kb = 1000), "threshold_below_t_partner", hgdp_limits)
  expect_match(conditionMessage(e), "r2=0.005 is below the t_partner=0.01 hgdp1kgp-v2-EUR-k10 records, over a window within 3,000,000 bp",
               fixed = TRUE)
  refused(og_clump(src, data.frame(id = cad, cpra = pair, z = c(5, 4)), r2 = 0.005, kb = 1000),
          "threshold_below_t_partner", hgdp_limits)
})

test_that("a window past far_bp is refused, window_over_far", {
  src <- og_api(inherit = fake_source(fake), ld = "OGL-00006")
  e <- refused(og_ld_proxies(src, snv, r2 = 0.5, kb = 10000), "window_over_far", panukb_limits)
  expect_match(conditionMessage(e), "a 10,000,000 bp window reaches past 8,032,456 bp, where pairs are Not Measured",
               fixed = TRUE)
  refused(og_clump(src, data.frame(id = cad, cpra = pair, z = c(5, 4)), kb = 9000), "window_over_far", panukb_limits)
})

test_that("a chromosome the LD resource doesn't hold is refused, chromosome_not_held; a restricted one at its own t_far", {
  src <- og_api(inherit = fake_source(fake), ld = "OGL-00006")
  e <- refused(og_ld_matrix(src, c("Y:3000000:A:G", "Y:3000100:A:G")), "chromosome_not_held", panukb_limits)
  expect_match(conditionMessage(e), paste0("LD resource panukb-EUR-X-k15-cpra holds none of the chromosomes the ",
                                           "request names (Y); it holds ", paste(c(1:22, "X"), collapse = ", ")), fixed = TRUE)
  # A Genotype Store reads Y from a mask of fewer samples: r2 between the autosomes' t_far and Y's own.
  geno <- og_api(inherit = fake_source(fake), ld = "OGL-00001")
  e <- refused(og_ld_proxies(geno, "Y:3000000:A:G", r2 = 0.05, kb = 5000), "threshold_below_t_far",
               modifyList(hgdp_limits, list(t_far = 0.08237154150197629)))
  expect_equal(e$chromosome, "Y")
  expect_match(conditionMessage(e), "chromosome Y, read from its own sample mask: r2=0.05 is below t_far=0.08237154150197629",
               fixed = TRUE)
  expect_s3_class(og_ld_proxies(geno, "1:3000000:A:G", r2 = 0.05, kb = 5000), "data.frame")  # the autosomes answer
})

# --- A refusal from inside a Job -----------------------------------------------------------------
# Clumped top hits are judged at submission on the autosomes' t_far; a Genotype Store's Y, read from
# its own sample mask at its own t_far, is judged when the worker clumps it. ogdb-api b1cd167 then
# fails the Job with `error_detail`, the body a submission's 422 carries (ld_jobs.py
# `refusal_detail`): the fake's `failed_ld_refusal` Job replays it for AFR's Genotype Store.

afr_limits <- list(store = hgdp_afr, ld_id = "OGL-00002", kind = "genotype_store", ancestry = "AFR",
                   t_far = 0.03490787269681742, t_partner = 0.01, near_bp = 3000000, far_bp = 10000000)

test_that("a refusal raised in a Job keeps its class, reason and limits: polled, collected, and reattached", {
  fake_set(fake, "afr_analysis", "true", "false")
  fake_set(fake, "job", "failed_ld_refusal", "normal")
  src <- fake_source(fake)
  check <- function(e) {
    expect_s3_class(e, "opengwasr_refusal")
    expect_s3_class(e, "opengwasr_job_failed")
    expect_equal(e$reason, "threshold_below_t_far")
    expect_equal(e[names(afr_limits)], afr_limits)
    expect_equal(e$resources[[1]]$ld_id, "OGL-00002")
    expect_equal(e$error_kind, "request")
    expect_false(e$retryable)
    expect_match(conditionMessage(e), "chromosome Y, read from its own sample mask: r2=0.05 is below t_far=0.07923954372623575",
                 fixed = TRUE)
  }
  ask <- function() og_tophits(src, afr_analysis, r2 = 0.05, kb = 5000, releases = rel)
  check(expect_error(suppressMessages(ask()), class = "opengwasr_ld_refusal"))
  handle <- suppressMessages(og_submit(src, og_tophits, afr_analysis, r2 = 0.05, kb = 5000, releases = rel))
  check(expect_error(og_job_result(src, handle), class = "opengwasr_ld_refusal"))
  check(expect_error(suppressMessages(ask()), class = "opengwasr_ld_refusal"))   # the same call reattaches
})

test_that("a failed Job without a structured error stays opengwasr_job_failed", {
  fake_set(fake, "job", "failed_request", "normal")
  e <- expect_error(og_ld_matrix(og_api(inherit = fake_source(fake), ld = "EUR"), pair), class = "opengwasr_job_failed")
  expect_false(inherits(e, "opengwasr_ld_refusal"))
  expect_equal(conditionMessage(e), "worker rejected the query")
})

test_that("a region wider than far_bp is refused, region_over_far, with the LD resource's limits", {
  # No verb reads a region yet: ogdb-api b1cd167's 422 for a 5 Mb radius on chromosome 22 in Pan-UKB
  # (tests/test_ld_structured_refusals.py, `region_over_far`; ogquery's `judge_region()`), replayed
  # at the transport, top-level and under `detail` as errors.py `error_body` sends it.
  body <- c(list(error = "ld_refusal", reason = "region_over_far",
                 message = "a region 10,000,000 bp wide is wider than the 8,032,456 bp the store measured"),
            panukb_limits)
  httr2::local_mocked_responses(list(httr2::response_json(422, body = c(body, list(detail = body)))))
  e <- refused(api_response(fake_source(fake), "api/ld/region"), "region_over_far", panukb_limits)
  expect_equal(conditionMessage(e), "a region 10,000,000 bp wide is wider than the 8,032,456 bp the store measured")
  expect_equal(e$status, 422L)
})

test_that("the LD vignette's calls answer as it says (ld.Rmd: ld-resource-api, ld-resource-override, ld-matrices, ld-matrix-fill, ld-proxies)", {
  src <- fake_source(fake)
  src_eur <- og_api(inherit = src, ld = "EUR")
  pair_v <- c("16:53767042:T:C", "16:53772541:A:G")
  m <- expect_no_warning(og_ld_matrix(src_eur, pair_v))
  expect_equal(dimnames(m), list(pair_v, pair_v))
  expect_equal(og_provenance(m)[c("ld", "ld_choice")], list(ld = panukb, ld_choice = "ancestry_default"))
  src_amr <- og_api(inherit = src_eur, ld = "AMR")
  expect_equal(og_provenance(og_ld_matrix(src_amr, pair_v))$ld, "hgdp1kgp-v2-AMR-k10")
  four <- c("18:60161902:T:C", "16:53767042:T:C", "16:53772541:A:G", "5:75701701:C:T")
  m <- expect_no_warning(og_ld_matrix(src_eur, four))
  expect_equal(dimnames(m), list(four, four))
  expect_true(is.na(m[four[1], four[2]]) && !is.na(m[four[2], four[3]]))   # across chromosomes; near
  v <- c("7:105919152:C:T", "7:105920689:A:G", "7:110998200:C:T", "7:117559403:A:G", "16:53767042:T:C")
  raw <- expect_no_warning(og_ld_matrix(src_eur, v))
  filled <- og_ld_matrix(src_eur, v, fill = 0)
  expect_equal(dimnames(filled), list(v, v))
  expect_true(anyNA(raw[v[1:4], v[5]]))
  expect_false(anyNA(filled))
  expect_equal(filled[is.na(raw)], rep(0, sum(is.na(raw))))
  px <- og_ld_proxies(src_eur, "16:53767042:T:C")
  expect_equal(unique(px$query), "16:53767042:T:C")
})
