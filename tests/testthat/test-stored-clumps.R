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

test_that("one default Job mixes a stored Analysis with one clumped on the fly", {
  src <- fake_source(fake)
  top <- og_tophits(src, c(cad, bmi), releases = rel)
  expect_length(og_provenance(top)$job_ids, 1)
  prov <- og_provenance(top)
  expect_equal(prov$clump_metadata[[1]]$source, "mixed")
  expect_equal(prov$clump$clumps[match(c(cad, bmi), prov$clump$id)], c("stored", "computed"))
  expect_equal(top$clump_ld_choice[match(cad, top$id)], "recorded")
  expect_equal(top$clump_ld_choice[match(bmi, top$id)], "matched")
  expect_equal(prov$clump_metadata[[1]]$analyses, NULL)  # per-Analysis reports live in prov$clump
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
