# Stored Clumps and per-Analysis clumping on the API Source (#61, #72). Expected rows and counts
# come from the fake's world data and ogdb-api b1cd167's stored-Clumps contract, not from R code.

fake <- local_fake_api(n_synthetic = 1)
withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)

cad <- "OGS-00011:GCST003116"
bmi <- "OGS-00011:GCST90029007"
afr <- "OGS-00011:GCST90475090"
unassigned <- "OGS-00017:finngen-r13-I9_CHD"
rel <- "OGS-00011/OGS-00011-completed"
panukb <- "panukb-EUR-X-k15-cpra"

request_bodies <- function(endpoint) {
  all <- raw_api(fake$url(), fake_key, "_fake/bodies")
  lapply(Filter(function(b) identical(b$endpoint, endpoint), all), `[[`, "body")
}

test_that("default clumped top hits send an empty object and read the world's stored leads", {
  src <- fake_source(fake)
  top <- og_tophits(src, cad, releases = rel)
  sent <- utils::tail(request_bodies("/api/tophits"), 1)[[1]]
  expect_equal(sent$clump, structure(list(), names = character()))
  # The stored-Clumps fixture leads with rs2891168 (four hits) and rs4977574 (one), read as stored.
  expect_equal(top$cpra, c("9:22098620:A:G", "9:22098575:A:G"))
  expect_equal(top$clump_size, c(4L, 1L))
  expect_equal(unique(top$clump_ld), panukb)
  expect_equal(unique(top$clump_ld_choice), "recorded")
  expect_equal(unique(top$clump_r2), 0.001)
  expect_equal(unique(top$clump_kb), 8000)
  prov <- og_provenance(top)
  expect_equal(prov$clump$clumps, "stored")
  expect_equal(prov$clump$hits, 5)
  expect_equal(prov$clump$leads, 2)
  expect_equal(prov$clump_metadata[[1]]$source, "stored")
})

test_that("the API's ld_ancestry_unserved refusal names its Analyses and the Source's ld alternative", {
  src <- fake_source(fake)
  before <- length(request_bodies("/api/tophits"))
  e <- expect_error(og_tophits(src, unassigned, releases = "OGS-00017/OGS-00017-completed"),
                    class = "opengwasr_ld_ancestry_unserved")
  expect_s3_class(e, "opengwasr_ld_unmatched")
  expect_s3_class(e, "opengwasr_refusal")
  expect_equal(e$analyses, list(list(analysis = unassigned, ancestry = "Unassigned")))
  expect_match(conditionMessage(e), "LD never falls back", fixed = TRUE)
  expect_match(conditionMessage(e), "og_api(inherit = src, ld =", fixed = TRUE)
  expect_length(request_bodies("/api/tophits"), before + 1L)
})

test_that("non-default settings and a Source LD resource are sent and reported as computed", {
  src <- fake_source(fake)
  computed <- og_tophits(src, cad, r2 = 0.05, kb = 3000, releases = rel)
  sent <- utils::tail(request_bodies("/api/tophits"), 1)[[1]]
  expect_equal(sent$clump, list(r2 = 0.05, kb = 3000))
  expect_equal(unique(computed$clump_ld_choice), "matched")
  expect_equal(og_provenance(computed)$clump$clumps, "computed")
  expect_equal(og_provenance(computed)$clump$r2_source, "user")
  expect_equal(og_provenance(computed)$clump$kb_source, "user")

  chosen <- og_tophits(og_api(inherit = src, ld = "EUR"), cad, r2 = 0.05, kb = 3000, releases = rel)
  sent <- utils::tail(request_bodies("/api/tophits"), 1)[[1]]
  expect_equal(sent$clump, list(ancestry = "EUR", r2 = 0.05, kb = 3000))
  expect_equal(unique(chosen$clump_ld_choice), "ancestry_default")
  prov <- og_provenance(chosen)
  expect_equal(prov$clump$clumps, "computed")
  expect_equal(prov$clump$r2_source, "user")
  expect_equal(prov$clump$kb_source, "user")
  expect_equal(prov$clump_metadata[[1]]$source, "computed")
  expect_length(prov$clump_metadata[[1]]$configurations, 1)
  config <- prov$clump_metadata[[1]]$configurations[[1]]
  expect_equal(config[c("name", "kind", "r2", "kb")],
               list(name = "Pan-UKB-EUR", kind = "ld_store", r2 = 0.05, kb = 3000))
})

test_that("stored and computed sources stay per Analysis; the fake also marks a combined Job mixed", {
  src <- fake_source(fake)
  top <- og_tophits(src, c(cad, bmi), releases = rel)
  prov <- og_provenance(top)
  expect_length(prov$job_ids, 2)  # candidate-hit safety takes precedence over batching
  expect_equal(prov$clump$clumps[match(c(cad, bmi), prov$clump$id)], c("stored", "computed"))
  expect_equal(vapply(prov$clump_metadata, `[[`, "", "source"), c("stored", "computed"))
  expect_equal(top$clump_ld_choice[match(cad, top$id)], "recorded")
  expect_equal(top$clump_ld_choice[match(bmi, top$id)], "matched")
  expect_equal(prov$clump_metadata[[1]]$analyses, NULL)  # per-Analysis reports live in prov$clump

  body <- list(analyses = as.list(c(cad, bmi)), threshold = 5e-8, limit = 1000L,
               clump = structure(list(), names = character()), observed_only = FALSE,
               releases = list(list(store_id = "OGS-00011", release_id = "OGS-00011-completed")))
  accepted <- raw_api(fake$url(), fake_key, "api/tophits", body)
  status <- raw_api(fake$url(), fake_key, paste0("api/jobs/", accepted$job_id))
  expect_equal(status$result$metadata$clump$source, "mixed")
})

test_that("a default request matches a release whose recorded window is 10,000 kb", {
  fake_set(fake, "long_window", "true", "false")
  src <- fake_source(fake)
  id <- "OGS-00013:GCST90475090"
  w <- expect_warning(top <- og_tophits(src, id, releases = "OGS-00013/OGS-00013-completed"),
                      class = "opengwasr_clump_absent")
  expect_equal(w$counts, data.frame(id = id, absent = 1, ambiguous = 0))
  sent <- utils::tail(request_bodies("/api/tophits"), 1)[[1]]
  expect_equal(sent$clump, structure(list(), names = character()))
  expect_equal(top$cpra, "1:5000:A:G")
  expect_equal(unique(top$clump_kb), 10000)
  expect_equal(og_provenance(top)$clump$kb, 10000)
  expect_equal(og_provenance(top)$clump$clumps, "stored")
})

test_that("a release's recorded window is the default only where the threshold selects its Clumps tier", {
  fake_set(fake, "long_window", "true", "false")
  src <- fake_source(fake)
  id <- "OGS-00013:GCST90475090"
  pin <- "OGS-00013/OGS-00013-completed"
  stored <- suppressWarnings(og_tophits(src, id, releases = pin))
  expect_equal(unique(stored$clump_kb), 10000)
  looser <- suppressWarnings(og_tophits(src, id, threshold = 1e-7, releases = pin))
  expect_equal(og_provenance(looser)$clump$clumps, "computed")
  expect_equal(unique(looser$clump_kb), 8000)  # ogquery's 8,000, not the release's recorded 10,000
})

test_that("clumped Jobs stay under the API's candidate-hit cap", {
  fake_set(fake, "clump_candidate_cap", "6", "400000")
  src <- fake_source(fake)
  top <- og_tophits(src, c(cad, bmi), r2 = 0.05, kb = 3000, releases = rel)
  prov <- og_provenance(top)
  expect_length(prov$job_ids, 2)
  sent <- utils::tail(request_bodies("/api/tophits"), 2)
  expect_equal(lapply(sent, function(body) unlist(body$analyses)), list(cad, bmi))
  expect_equal(prov$clump$id[order(prov$clump$id)], c(cad, bmi)[order(c(cad, bmi))])
})

test_that("clumped top hits are refused when pinned releases overlap on an Analysis (ogdb-api#315)", {
  fake_set(fake, "overlap_release", "true", "false")
  src <- fake_source(fake)
  both <- c(rel, "OGS-00011/OGS-00011-b")
  before <- length(request_bodies("/api/tophits"))
  for (s in list(src, og_api(inherit = src, ld = "EUR"))) {
    e <- expect_error(og_tophits(s, cad, releases = both), class = "opengwasr_clump_pins_overlap")
    expect_s3_class(e, "opengwasr_refusal")
    expect_equal(e$analyses, cad)
    expect_equal(e$releases, both)
    expect_match(conditionMessage(e), "each release separately", fixed = TRUE)
    expect_match(conditionMessage(e), "ogdb-api#315", fixed = TRUE)
  }
  expect_length(request_bodies("/api/tophits"), before)  # refused before any Job
  # Unclumped top hits, and one pin each, are unaffected.
  expect_no_error(og_tophits(src, cad, clump = FALSE, releases = both))
  top <- og_tophits(src, cad, releases = "OGS-00011/OGS-00011-b")
  expect_equal(og_provenance(top)$clump$release_id, "OGS-00011-b")
  expect_equal(og_provenance(top)$clump$kb, 10000)
})

test_that("provenance is joined to a large result by key, not by scanning the reports for each row", {
  n_reports <- 500L
  ids <- sprintf("OGS-00011:A%03d", seq_len(n_reports))
  records <- lapply(ids, function(id) list(id = id, report = list(kb = 8000, r2 = 0.1, source = "stored")))
  rows_id <- rep(ids, length.out = 10000L)
  elapsed <- system.time(at <- clump_record_index(records, rows_id))[["elapsed"]]
  expect_lt(elapsed, 0.5)
  expect_equal(at, match(rows_id, ids))
})

test_that("a stricter cut that removes a stored-tier hit falls back to computed", {
  src <- fake_source(fake)
  top <- og_tophits(src, cad, threshold = 1e-10, releases = rel)
  prov <- og_provenance(top)
  expect_equal(prov$clump$clumps, "computed")
  expect_equal(prov$clump$hits, 4)  # rs1333049, with |z| 5.6, was cut from the five stored-tier hits
  expect_equal(prov$clump_metadata[[1]]$source, "computed")
})

test_that("a computed default window is capped and its configuration is reported", {
  fake_set(fake, "long_window", "true", "false")
  src <- og_api(inherit = fake_source(fake), ld = "EUR")
  top <- suppressWarnings(og_tophits(src, "OGS-00013:GCST90475090",
                                     releases = "OGS-00013/OGS-00013-completed"))
  prov <- og_provenance(top)
  expect_equal(prov$clump$kb_source, "default")
  expect_equal(unique(top$clump_kb), 8032.456)
  capped <- prov$clump_metadata[[1]]$kb_capped[["OGS-00013/OGS-00013-completed"]]
  expect_equal(capped$EUR, 8032.456)
  expect_equal(prov$clump_metadata[[1]]$configurations[[1]]$kb, 8032.456)
})

test_that("a named resource matches stored Clumps only with its recorded Y and MT resources", {
  fake_set(fake, "long_window", "true", "false")
  src <- og_api(inherit = fake_source(fake), ld = "OGL-00002")
  id <- "OGS-00013:GCST90475090"
  releases <- "OGS-00013/OGS-00013-completed"
  matched <- suppressWarnings(og_tophits(src, id, releases = releases))
  expect_equal(og_provenance(matched)$clump$clumps, "stored")
  expect_equal(og_provenance(matched)$clump$r2_by_chromosome[[1]][c("Y", "MT")],
               c(Y = 0.07923954372623575, MT = 0.04168))
  expect_true(is.na(og_provenance(matched)$clump$r2))
  expect_equal(unique(matched$clump_r2), 0.03490787269681742)  # the rows are all on chromosome 1

  fake_set(fake, "ld_y_changed", "true", "false")
  changed <- suppressWarnings(og_tophits(src, id, releases = releases))
  prov <- og_provenance(changed)
  expect_equal(prov$clump$clumps, "computed")
  expect_equal(prov$clump$ld_choice, "user")
  expect_length(prov$clump_metadata[[1]]$configurations, 1)
  expect_equal(prov$clump_metadata[[1]]$kb_capped, structure(list(), names = character()))
})

test_that("the dropped-rows warning counts absent and ambiguous per Analysis, not imputed", {
  fake_set(fake, "afr_analysis", "true", "false")
  fake_set(fake, "long_window", "true", "false")
  src <- fake_source(fake)
  long <- "OGS-00013:GCST90475090"
  w <- expect_warning(
    top <- og_tophits(src, c(cad, afr, long),
                      releases = c(rel, "OGS-00013/OGS-00013-completed")),
    class = "opengwasr_clump_absent")
  expect_equal(w$count, 2)
  expect_equal(w$counts[order(w$counts$id), ],
               data.frame(id = c(afr, long), absent = c(0, 1), ambiguous = c(1, 0)),
               ignore_attr = TRUE)
  prov <- og_provenance(top)
  expect_equal(prov$clump$imputed[match(cad, prov$clump$id)], 1)
  expect_equal(prov$clump$not_clumped, c(0, 0, 0))
  expect_false(any(c("imputed", "not_clumped") %in% names(w$counts)))
})

test_that("og_clump reports default and user setting sources and per-chromosome r2", {
  src <- og_api(inherit = fake_source(fake), ld = "EUR")
  data <- data.frame(id = cad, cpra = c("16:53767042:T:C", "16:53772541:A:G"), z = c(5, 4))
  cl <- og_clump(src, data)
  sent <- utils::tail(request_bodies("/api/ld/clump"), 1)[[1]]
  expect_false(any(c("r2", "kb") %in% names(sent)))
  prov <- og_provenance(cl)$clump
  expect_equal(prov$r2_source, "default")
  expect_equal(prov$kb_source, "default")
  expect_equal(prov$r2_by_chromosome, list(c(`16` = 0.001)))
  cl <- og_clump(src, data, r2 = 0.05, kb = 3000)
  prov <- og_provenance(cl)$clump
  expect_equal(prov$r2_source, "user")
  expect_equal(prov$kb_source, "user")
  expect_equal(prov$r2_by_chromosome, list(setNames(numeric(), character())))
})
