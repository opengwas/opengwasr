# Clumped top hits on a Local Source (#61; ADR 0006, clarification of 9 December 2026): stored Clumps
# read with no LD resource, clumping on the fly with the Source's LD Store, and the refusal of an
# Analysis neither answers. Expected values are literals read from ogquery directly
# (`open_release(path).query().top_hits(analysis_id = , clump = True, clump_options = )`, its
# `clump_status`, `n_in_clump`, `source` and `ld_store`), never through opengwasr; the API Source's
# answers to the same calls are compared in test-parity.R.

withr::local_options(opengwasr.progress = FALSE)

fake <- local_fake_api(n_synthetic = 1)

label <- "store-reader-contract-EUR"   # the recorded resource's name and the LD Store's panel
t_far <- 0.10472361809045226           # the recorded EUR r2, and the LD Store's t_far
t_far_mt <- 0.13986577181208054        # the recorded MT Store's r2 (its own sample mask)

dense <- function() local_source_of("dense")
with_ld <- function() local_source_of("dense", ld = example_ld_store())

# A copy of dense_c whose stored Clumps record a 10,000 kb window, as releases clumped before
# opengwasdb#566 do (ogquery's CLUMPS_WRITTEN_KB): only the attribute's `kb` changes. Every stored
# member is within 8,000 kb of its lead, so ogquery's checks still pass.
recorded_at_10000 <- function(env = parent.frame()) {
  path <- copy_release("dense", env)
  file <- file.path(path, "data.zarr", "top_hits", "p_5e_08", "clumps", "default", "zarr.json")
  text <- readLines(file, warn = FALSE)
  edited <- sub('"kb": 8000,', '"kb": 10000,', text, fixed = TRUE)
  stopifnot(!identical(edited, text))
  writeLines(edited, file)
  og_local(path)
}

test_that("a default request with no LD resource reads the stored Clumps, computing no LD", {
  skip_if_no_local()
  w <- expect_warning(top <- og_tophits(dense(), "contract:a"), class = "opengwasr_clump_absent")
  # The leads, strongest first: ogquery's stored `lead` rows and each one's `n_in_clump`.
  expect_identical(top$cpra, c("1:619020:A:G", "MT:5005:T:C", "X:96827:C:T", "1:664065:T:C"))
  expect_identical(top$clump_size, c(2L, 2L, 2L, 1L))
  expect_identical(unique(top$clump_ld), label)
  expect_identical(unique(top$clump_ld_choice), "recorded")
  # Each row's r2 is its chromosome's recorded one: MT's own sample mask has its own.
  expect_identical(top$clump_r2, c(t_far, t_far_mt, t_far, t_far))
  expect_identical(unique(top$clump_kb), 8000)
  prov <- og_provenance(top)
  expect_identical(prov$clump$clumps, "stored")
  expect_identical(prov$clump$hits, 8)
  expect_identical(prov$clump$leads, 4)
  expect_identical(prov$clump$absent, 1)
  expect_identical(prov$clump$ambiguous, 0)
  expect_identical(prov$clump$r2_source, "recorded")
  expect_identical(prov$clump$kb_source, "recorded")
  expect_identical(prov$clump$r2_by_chromosome[[1]], c(MT = t_far_mt))
  expect_identical(prov$ld_from, "ancestry")
  meta <- prov$clump_metadata[[1]]
  expect_identical(meta$source, "stored")
  config <- meta$stored[["contract/dense_completed"]]$configuration
  expect_identical(config$kb, 8000L)
  expect_identical(config$ld_stores$EUR$kind, "genotype_store")
  expect_identical(config$ld_stores_mt$EUR$r2, t_far_mt)
  # The dropped rows match the release's own count of its 5e-8 top hits the LD resource didn't hold.
  expect_identical(w$counts, data.frame(id = "contract:a", absent = 1, ambiguous = 0))
  catalogue <- og_analyses(dense(), "contract:a")
  expect_identical(as.numeric(catalogue$n_unclumped_5e8), w$counts$absent + w$counts$ambiguous)
  expect_identical(as.numeric(catalogue$n_loci_5e8), prov$clump$leads)
})

test_that("an `r2` or `kb` equal to the recorded one still reads stored Clumps; any other needs LD", {
  skip_if_no_local()
  top <- suppressWarnings(og_tophits(dense(), "contract:a", kb = 8000))
  expect_identical(og_provenance(top)$clump$clumps, "stored")
  expect_identical(top$clump_size, c(2L, 2L, 2L, 1L))
  # ogquery matches `r2` against every recorded resource, MT's included, so one value can't match
  # them both: refused here, as the API Source would clump it on the fly in its ancestry's default.
  e <- expect_error(og_tophits(dense(), "contract:a", r2 = t_far), class = "opengwasr_ld_ancestry_unserved")
  expect_identical(e$analyses, list(list(analysis = "contract:a", ancestry = "EUR")))
  e <- expect_error(og_tophits(dense(), "contract:a", kb = 3000), class = "opengwasr_ld_resource_required")
  expect_s3_class(e, "opengwasr_refusal")
})

test_that("an Analysis the release didn't clump is refused with no LD resource, naming it, as on the API Source", {
  skip_if_no_local()
  e <- expect_error(og_tophits(dense(), c("contract:a", "contract:c", "contract:b")),
                    class = "opengwasr_ld_ancestry_unserved")
  expect_identical(class(e), c("opengwasr_ld_ancestry_unserved", "opengwasr_ld_unmatched", "opengwasr_ld_resource_required",
                               "opengwasr_refusal", "opengwasr_error", "rlang_error", "error", "condition"))
  expect_identical(e$analyses, list(list(analysis = "contract:c", ancestry = "Unassigned")))
  expect_identical(e$forms, c("ld", "bfile", "api_two_step"))
  expect_true(e$clump_false)
  expect_match(conditionMessage(e), "`contract:c` needs clumping on the fly", fixed = TRUE)
  expect_match(conditionMessage(e), "og_local(inherit = src, ld = ", fixed = TRUE)
  expect_match(conditionMessage(e), "clump = FALSE", fixed = TRUE)
  # Unclumped, it answers.
  expect_identical(nrow(og_tophits(dense(), "contract:c", clump = FALSE)), 1L)
})

test_that("with an LD Store other than the recorded resource, a default request clumps on the fly with it", {
  skip_if_no_local()
  w <- expect_warning(top <- og_tophits(with_ld(), c("contract:a", "contract:c")), class = "opengwasr_clump_absent")
  # The recorded resource is a Genotype Store; the Source's is an LD Store of the same panel, so not
  # the recorded one: ogquery's `computed` rows, at the store's t_far and the recorded window.
  expect_identical(top$cpra, c("1:619020:A:G", "X:96827:C:T", "1:664065:T:C", "1:640041:T:C"))
  expect_identical(top$id, c(rep("contract:a", 3), "contract:c"))
  expect_identical(top$clump_size, c(2L, 2L, 1L, 1L))
  expect_identical(unique(top$clump_ld_choice), "user")
  expect_identical(unique(top$clump_r2), t_far)
  expect_identical(unique(top$clump_kb), 8000)
  prov <- og_provenance(top)
  expect_identical(prov$clump$clumps, c("computed", "computed"))
  expect_identical(prov$clump$absent, c(3, 0))   # the LD Store holds no MT, nor 1:660561:T:A
  expect_identical(prov$clump$kb_source, c("default", "default"))
  expect_identical(prov$ld_from, "source")
  expect_identical(w$counts, data.frame(id = "contract:a", absent = 3, ambiguous = 0))
  config <- prov$clump_metadata[[1]]$configurations[[1]]
  expect_identical(config[c("name", "kind", "r2", "kb")], list(name = label, kind = "ld_store", r2 = t_far, kb = 8000))
})

test_that("a non-default `r2` and `kb` clump on the fly with the Source's LD Store, and its limits are refused", {
  skip_if_no_local()
  top <- suppressWarnings(og_tophits(with_ld(), c("contract:a", "contract:c"), r2 = 0.2, kb = 3000))
  expect_identical(top$cpra, c("1:619020:A:G", "X:96827:C:T", "1:664065:T:C", "1:640041:T:C"))
  expect_identical(unique(top$clump_r2), 0.2)
  expect_identical(unique(top$clump_kb), 3000)
  prov <- og_provenance(top)
  expect_identical(prov$clump$r2_source, c("user", "user"))
  expect_identical(prov$clump$kb_source, c("user", "user"))
  expect_identical(prov$clump$leads, c(3, 1))
  # Below the store's t_far: refused before any read, with the API's class, reason and limits.
  e <- expect_error(og_tophits(with_ld(), "contract:a", r2 = 0.001), class = "opengwasr_ld_refusal")
  expect_identical(e$reason, "threshold_below_t_far")
  expect_identical(e$t_far, t_far)
  expect_identical(e$store, label)
  e <- expect_error(og_tophits(with_ld(), "contract:a", kb = 20000), class = "opengwasr_ld_refusal")
  expect_identical(e$reason, "window_over_far")
})

test_that("a release recorded at 10,000 kb is matched by a default request, and not by kb = 8000", {
  skip_if_no_local()
  src <- recorded_at_10000()
  top <- suppressWarnings(og_tophits(src, "contract:a"))
  expect_identical(og_provenance(top)$clump$clumps, "stored")
  expect_identical(unique(top$clump_kb), 10000)
  expect_identical(og_provenance(top)$clump_metadata[[1]]$stored[[1]]$configuration$kb, 10000L)
  expect_error(og_tophits(src, "contract:a", kb = 8000), class = "opengwasr_ld_ancestry_unserved")
  # With an LD Store, a default request clumps on the fly in the recorded window.
  with <- og_local(inherit = src, ld = example_ld_store())
  top <- suppressWarnings(og_tophits(with, "contract:a"))
  expect_identical(og_provenance(top)$clump$clumps, "computed")
  expect_identical(unique(top$clump_kb), 10000)
})

test_that("a stricter threshold reads the stored Clumps' tier, and `limit` caps the leads", {
  skip_if_no_local()
  top <- suppressWarnings(og_tophits(dense(), "contract:a", threshold = 1e-10))
  expect_identical(og_provenance(top)$clump$clumps, "stored")
  expect_true(all(abs(top$z) >= 6.46))
  muffle <- function(w) invokeRestart("muffleWarning")
  expect_warning(withCallingHandlers(top <- og_tophits(dense(), "contract:a", limit = 2), opengwasr_clump_absent = muffle),
                 class = "opengwasr_truncated")
  expect_identical(top$cpra, c("1:619020:A:G", "MT:5005:T:C"))
  expect_true(og_provenance(top)$truncated)
})
