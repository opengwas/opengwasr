# A Local Source answers og_associations(), og_tophits(clump = FALSE), og_phewas() and og_range()
# (#33, #55): the same calls, columns, order, refusals and provenance as the API Source, in CPRA
# rows whose effects are for ALT.
#
# Reads use opengwasdb's 0.4.0 contract bundle in inst/stores (helper-local.R) and skip without a
# Python that has ogquery. Every number is a literal read by eye from ogquery 0.16's public API on
# the same release (`StoreQuery.lookup()`, `top_hits(rank = "strength")`, `phewas()`,
# `range_phewas()`, then `resolve(include_variant_info = True)`), never through opengwasr.
#
# The default Local Source (helper-local.R) holds dense_completed as GWAS Store `contract`,
# ragged_completed as `contract-ragged` and hybrid_observed as `contract-hybrid`. Each has
# Analyses a, b and c (labels "a", "b", "c", sample size 10,000), and the same Associations: only
# a Reference-Completed release's Imputed and missing ones, and the EAF's last digits, differ.

# The column layout every Association-returning function shares (vignette: What the columns mean),
# with `r2_pred` and `effective_n` before `association_status` (#57).
local_columns <- c("id", "store_id", "analysis_id", "analysis_label", "cpra", "chromosome", "position",
                   "ref", "alt", "rsid", "eaf", "beta", "se", "z", "pval", "effect_scale",
                      "effect_unit", "effect_type", "effect_exposure", "n",
                   "sample_size_kind", "ncase", "ncontrol", "r2_pred", "effective_n", "association_status",
                   "release_id")

# Associations -----------------------------------------------------------------------------------

test_that("og_associations() on a Local Source returns CPRA rows, effects for ALT, API columns first", {
  skip_if_no_local()
  # rs424242 is no rsID the Store Release holds: a Variant Miss, `rsid_absent` (test-local-misses.R).
  w <- expect_warning(
    x <- og_associations(local_source_of(), c("rs5000", "1:690591:CATG:C", "rs424242"), c("contract:a", "contract:b")),
    class = "opengwasr_variant_misses"
  )
  expect_equal(w$counts, c(rsid_absent = 1L))
  expect_equal(names(x), local_columns)
  expect_equal(x$id, rep(c("contract:a", "contract:b"), each = 3))
  expect_equal(x$store_id, rep("contract", 6))
  expect_equal(x$release_id, rep("dense_completed", 6))
  expect_equal(x$analysis_id, rep(c("a", "b"), each = 3))
  expect_equal(x$analysis_label, rep(c("a", "b"), each = 3))
  # rs5000 names two of 1:660561's three variants; each Analysis's rows in genome order, REF then
  # ALT at one position.
  expect_equal(x$cpra, rep(c("1:660561:T:A", "1:660561:T:C", "1:690591:CATG:C"), 2))
  expect_equal(x$chromosome, rep("1", 6))
  expect_identical(x$position, rep(c(660561L, 660561L, 690591L), 2))
  expect_equal(x$ref, rep(c("T", "T", "CATG"), 2))
  expect_equal(x$alt, rep(c("A", "C", "C"), 2))
  expect_equal(x$rsid, rep(c("rs5000", "rs5000", NA), 2))
  # ogquery's lookup of the same: z, se, beta and pval for ALT, eaf ALT's frequency.
  expect_equal(x$z, c(6.599609375, 0.025390625, 0.123046875, 0.5390625, -0.802734375, 0.65625))
  expect_equal(x$se, c(0.024960871785879135, 0.03011755272746086, 0.020041096955537796,
                       0.025041038170456886, 0.029958626255393028, 0.019968261942267418))
  expect_equal(x$beta, c(0.16473200344626093, 0.0007647034872206859, 0.0024659943519509397,
                         0.013498684638761915, -0.024048819122981513, 0.013104171899612993))
  expect_equal(x$pval, c(4.1224252329642996e-11, 0.9797433888650484, 0.9020699790866283,
                         0.589843729770828, 0.42212827996996993, 0.5116632826958679), tolerance = 1e-12)
  expect_equal(x$eaf, rep(c(0.6022999882698059, 0.07050000131130219, 0.7250000238418579), 2))
  expect_equal(x$association_status, rep("observed", 6))
  expect_equal(x$effect_scale, rep("sd", 6))
  expect_equal(x$n, c(10000, 10000, 10000, 9100, 9200, 9800))  # b keeps its own N per variant (ogquery 0.19)
  expect_equal(x$ncase, rep(NA_real_, 6))
})

test_that("a local CPRA names one variant, REF then ALT: its swap names none", {
  skip_if_no_local()
  x <- og_associations(local_source_of(), "1:619020:A:G", "contract:a")
  expect_equal(x$cpra, "1:619020:A:G")
  expect_equal(c(x$ref, x$alt), c("A", "G"))
  expect_equal(x$z, 9)
  expect_equal(x$eaf, 0.33639997243881226)
  # 1:619020:G:A names no variant: ogquery answers it with no row (#56 reports why).
  expect_equal(nrow(suppressWarnings(og_associations(local_source_of(), "1:619020:G:A", "contract:a"))), 0)
})

test_that("observed_only = TRUE leaves out a local Imputed Association", {
  skip_if_no_local()
  # ragged_completed: rs10038 (1:636037:T:A) is observed in a, imputed in b.
  all <- og_associations(local_source_of(), "rs10038", c("contract-ragged:a", "contract-ragged:b"))
  expect_equal(all$association_status, c("observed", "imputed"))
  expect_equal(all$z, c(0.0615234375, -0.59765625))
  observed <- og_associations(local_source_of(), "rs10038", c("contract-ragged:a", "contract-ragged:b"),
                              observed_only = TRUE)
  expect_equal(observed$id, "contract-ragged:a")
  expect_equal(names(observed), local_columns)
})

test_that("a local Association the release holds as missing comes back as the API sends it", {
  skip_if_no_local()
  # ragged_completed holds 1:600251:C:G as missing: no z, se, beta, pval or EAF. ogquery gives NaN;
  # the API writes null, so both Sources give NA.
  x <- og_associations(local_source_of(), "1:600251:C:G", "contract-ragged:a")
  expect_equal(x$association_status, "missing")
  expect_identical(c(x$z, x$se, x$beta, x$pval), rep(NA_real_, 4))
  expect_identical(x$eaf, NA_real_)
  expect_identical(x$rsid, NA_character_)
})

test_that("original_units = TRUE refuses a local per-SD Analysis without original_sd, as on the API", {
  skip_if_no_local()
  e <- expect_error(og_associations(local_source_of(), "rs10020", "contract:a", original_units = TRUE),
                    class = "opengwasr_original_units_unavailable")
  expect_equal(e$ids, "contract:a")
})

test_that("provenance of a local result names the Store Releases read and records the call", {
  skip_if_no_local()
  x <- og_associations(local_source_of(), c("1:619020:A:G", "rs10038"), c("contract:a", "contract-ragged:b"))
  prov <- og_provenance(x)
  expect_setequal(prov$store_releases, c("contract/dense_completed", "contract-ragged/ragged_completed"))
  expect_equal(prov$job_ids, character())
  expect_equal(prov$query, "og_associations(observed_only = FALSE, original_units = FALSE)")
  expect_equal(prov$args$variants, c("1:619020:A:G", "rs10038"))
  expect_equal(prov$args$analyses, c("contract:a", "contract-ragged:b"))
  expect_equal(prov$returned, 4)
  expect_false(prov$truncated)
})

# Top hits ---------------------------------------------------------------------------------------

test_that("og_tophits(clump = FALSE) on a Local Source gives ogquery's top hits, strongest first", {
  skip_if_no_local()
  x <- og_tophits(local_source_of(), "contract:a", clump = FALSE)
  expect_equal(names(x), local_columns)
  # ogquery's top_hits(rank = "strength"): by |z|, ties in genome order.
  expect_equal(x$cpra, c("1:619020:A:G", "1:621022:G:A", "MT:5005:T:C", "X:96827:C:T", "1:660561:T:A",
                         "1:664065:T:C", "X:97828:A:C", "MT:6006:G:T"))
  expect_equal(x$z, c(9, -7.5, 7.2001953125, 6.7998046875, 6.599609375, 6.2001953125, 6.099609375, 6))
  expect_equal(x$rsid, c("rs10020", NA, "rs10254", "rs10213", "rs5000", "rs10070", "rs10214", "rs10255"))
  expect_equal(x$ref, c("A", "G", "T", "C", "T", "T", "A", "G"))
  expect_equal(x$alt, c("G", "A", "C", "T", "A", "C", "C", "T"))
  expect_equal(x$beta[1:2], c(0.44935423135757446, -0.18766293302178383))
  expect_equal(x$pval[1:2], c(2.2571768119076845e-19, 6.38178334582184e-14), tolerance = 1e-12)
  prov <- og_provenance(x)
  expect_equal(prov$total, 8)
  expect_false(prov$truncated)
  expect_equal(prov$store_releases, "contract/dense_completed")
})

test_that("a local limit cuts each Analysis's top hits off, with the truncation warning", {
  skip_if_no_local()
  w <- expect_warning(x <- og_tophits(local_source_of(), c("contract-hybrid:b", "contract:a"), limit = 2, clump = FALSE),
                      class = "opengwasr_truncated")
  # The warning counts the Analyses asked (the API doesn't say which one it cut): a's eight are cut
  # to 2, b's two aren't.
  expect_equal(w$n_analyses, 2L)
  # Analyses in the API's order (GWAS Store, Store Release, Analysis), each its own strongest first.
  expect_equal(x$id, c("contract:a", "contract:a", "contract-hybrid:b", "contract-hybrid:b"))
  expect_equal(x$cpra, c("1:619020:A:G", "1:621022:G:A", "1:619020:A:G", "1:701102:G:T"))
  expect_true(og_provenance(x)$truncated)
  expect_no_warning(all <- og_tophits(local_source_of(), "contract:b", limit = 2, clump = FALSE))
  expect_equal(nrow(all), 2)
})

test_that("a local threshold is ogquery's, and one no stored tier holds is refused as the API refuses it", {
  skip_if_no_local()
  # 1e-7 keeps all eight of a's; 1e-9 leaves out the two weaker than |z| about 6.11.
  expect_equal(nrow(og_tophits(local_source_of(), "contract:a", threshold = 1e-7, clump = FALSE)), 8)
  expect_equal(nrow(og_tophits(local_source_of(), "contract:a", threshold = 1e-9, clump = FALSE)), 6)
  # A Dense or Hybrid release answers at its stored tiers (5e-8, 5e-6, 5e-4) only.
  e <- expect_error(og_tophits(local_source_of(), "contract:a", threshold = 1e-3, clump = FALSE),
                    class = "opengwasr_unsupported_threshold")
  expect_s3_class(e, "opengwasr_refusal")
  expect_identical(e$indexed_thresholds, list(5e-8, 5e-6, 5e-4))
  expect_identical(conditionMessage(e),
                   "threshold must be at most 0.0005, the loosest p-value the Top-Hit Index of contract holds")
  expect_error(og_tophits(local_source_of(), "contract-hybrid:a", threshold = 1e-3, clump = FALSE),
               class = "opengwasr_unsupported_threshold")
  # A Ragged release scans: ogquery's nine at 1e-3.
  expect_equal(nrow(og_tophits(local_source_of(), "contract-ragged:a", threshold = 1e-3, clump = FALSE)), 9)
  # A threshold outside (0, 1) is refused as the API's body model refuses it: `invalid_request`.
  e <- expect_error(og_tophits(local_source_of(), "contract:a", threshold = 1, clump = FALSE),
                    class = "opengwasr_invalid_request")
  expect_identical(e$api_error, "invalid_request")
  expect_identical(conditionMessage(e), "Malformed request")
  expect_identical(e$reason_code, "threshold")
})

test_that("observed_only = TRUE leaves out a local Imputed top hit", {
  skip_if_no_local()
  # ragged_completed, a, at 0.01 (a Ragged release scans): X:98078:G:C (p 0.0067) is imputed.
  all <- og_tophits(local_source_of(), "contract-ragged:a", threshold = 0.01, limit = 10000, clump = FALSE)
  expect_true("X:98078:G:C" %in% all$cpra)
  expect_equal(all$association_status[all$cpra == "X:98078:G:C"], "imputed")
  x <- og_tophits(local_source_of(), "contract-ragged:a", threshold = 0.01, limit = 10000, clump = FALSE,
                  observed_only = TRUE)
  expect_true(all(x$association_status == "observed"))
  expect_equal(x$cpra, all$cpra[all$association_status == "observed"])
})

# Clumping on a Local Source with no LD resource reads stored Clumps, and refuses what they don't
# answer (#61): test-local-stored-clumps.R.
test_that("og_tophits(clump = TRUE) on a Local Source with no LD resource reads stored Clumps, and refuses the rest", {
  skip_if_no_local()
  top <- suppressWarnings(og_tophits(local_source_of(), "contract:a"))
  expect_identical(og_provenance(top)$clump$clumps, "stored")
  expect_error(og_tophits(local_source_of(), "contract:c"), class = "opengwasr_ld_resource_required")
})

# PheWAS -----------------------------------------------------------------------------------------

test_that("og_phewas() on a Local Source searches every Analysis held, in the API's order", {
  skip_if_no_local()
  x <- og_phewas(local_source_of(), "1:619020:A:G", threshold = 1e-9)
  expect_equal(names(x), local_columns)
  # Each Store Release's a and b pass 1e-9 (z 9 and 8); GWAS Stores in the API's order.
  expect_equal(x$id, c("contract:a", "contract:b", "contract-hybrid:a", "contract-hybrid:b",
                       "contract-ragged:a", "contract-ragged:b"))
  expect_equal(x$z, rep(c(9, 8), 3))
  expect_equal(x$se[1:2], c(0.049928247928619385, 0.050108350813388824))
  expect_equal(x$n, c(10000, 9200, 10000, 9200, 10000, 10000))  # ogquery 0.19: b's stored N, not its sample_size
  expect_equal(og_provenance(x)$total, 6)
})

test_that("a local PheWAS takes rsIDs, named Analyses and observed_only, and warns when cut off", {
  skip_if_no_local()
  w <- expect_warning(x <- og_phewas(local_source_of(), c("rs5000", "rs424242")), class = "opengwasr_variant_misses")
  expect_equal(w$counts, c(rsid_absent = 1L))
  # At 1e-8 only a's 1:660561:T:A passes, in each Store Release.
  expect_equal(x$id, c("contract:a", "contract-hybrid:a", "contract-ragged:a"))
  expect_equal(x$cpra, rep("1:660561:T:A", 3))
  expect_equal(og_phewas(local_source_of(), "1:619020:A:G", analyses = "contract-hybrid:b")$id, "contract-hybrid:b")
  every <- og_phewas(local_source_of(), "rs10038", threshold = 1, analyses = c("contract-ragged:a", "contract-ragged:b"))
  expect_equal(every$association_status, c("observed", "imputed"))
  observed <- og_phewas(local_source_of(), "rs10038", threshold = 1, observed_only = TRUE,
                        analyses = c("contract-ragged:a", "contract-ragged:b"))
  expect_equal(observed$id, "contract-ragged:a")
  w <- expect_warning(cut <- og_phewas(local_source_of(), "1:619020:A:G", threshold = 1e-9, limit = 1),
                      class = "opengwasr_truncated")
  expect_equal(cut$id, "contract:a")
  prov <- og_provenance(cut)
  expect_equal(prov$total, 6)
  expect_true(prov$truncated)
})

# Ranges -----------------------------------------------------------------------------------------

test_that("og_range() on a Local Source returns ogquery's range, in genome order, a site's alleles included", {
  skip_if_no_local()
  x <- og_range(local_source_of(), "contract:a", chromosome = "1", start = 660000, end = 661000)
  expect_equal(names(x), local_columns)
  # 1:660561 holds three variants: REF then ALT, as ogquery orders them.
  expect_equal(x$cpra, c("1:660061:T:A", "1:660561:T:A", "1:660561:T:C", "1:660561:T:G"))
  expect_equal(x$z, c(1.9736328125, 6.599609375, 0.025390625, -1.69921875))
  # Every Analysis asked, one Job's rows in the API's order (GWAS Store first); a range none holds
  # has no rows.
  both <- og_range(local_source_of(), c("contract-hybrid:a", "contract:a"), chromosome = "X", start = 96827, end = 96827)
  expect_equal(both$id, c("contract:a", "contract-hybrid:a"))
  expect_equal(nrow(og_range(local_source_of(), "contract:a", chromosome = "2", start = 1, end = 10)), 0)
  expect_setequal(og_provenance(both)$store_releases, c("contract-hybrid/hybrid_observed", "contract/dense_completed"))
})

test_that("ogquery's genome_key orders a Local Source's rows, never R's chromosome_rank()", {
  skip_if_no_local()
  local_mocked_bindings(chromosome_rank = function(...) stop("R ordered a Local Source's rows"),
                        order_associations = function(...) stop("R ordered a Local Source's rows"))
  # One Job, and several (400-position windows, one Analysis each): the API's order, GWAS Store,
  # Store Release and Analysis, then genome order, as ogquery orders it.
  a <- c("1:660061:T:A", "1:660561:T:A", "1:660561:T:C", "1:660561:T:G")
  one <- og_range(local_source_of(), c("contract:b", "contract:a"), chromosome = "1", start = 660000, end = 661000)
  expect_equal(unique(one$id), c("contract:a", "contract:b"))
  expect_equal(one$cpra[one$id == "contract:a"], a)
  withr::local_options(opengwasr.job_limits = list(range_window = 400, range_analyses = 1))
  split <- og_range(local_source_of(), c("contract:b", "contract:a"), chromosome = "1", start = 660000, end = 661000)
  expect_equal(unique(split$id), c("contract:a", "contract:b"))
  expect_equal(split$cpra[split$id == "contract:a"], a)
})

test_that("a local range takes observed_only, and refuses a chromosome the API refuses", {
  skip_if_no_local()
  # dense_completed: X:95075:C:G is imputed in a.
  all <- og_range(local_source_of(), "contract:a", chromosome = "X", start = 95075, end = 95075)
  expect_equal(all$association_status, "imputed")
  expect_equal(nrow(og_range(local_source_of(), "contract:a", chromosome = "X", start = 95075, end = 95075,
                             observed_only = TRUE)), 0)
  e <- expect_error(og_range(local_source_of(), "contract:a", chromosome = "27", start = 1, end = 10),
                    class = "opengwasr_invalid_request")
  expect_identical(e$api_error, "invalid_request")
  expect_identical(conditionMessage(e), "Malformed request")
  expect_identical(e$reason_code, "chromosome")
  expect_error(og_range(local_source_of(), "contract:a", chromosome = "Z", start = 1, end = 10),
               class = "opengwasr_invalid_request")
})

test_that("a local PheWAS threshold or limit out of range is refused as the API's body model refuses it", {
  skip_if_no_local()
  e <- expect_error(og_phewas(local_source_of(), "1:619020:A:G", limit = 0), class = "opengwasr_invalid_request")
  expect_identical(e$api_error, "invalid_request")
  expect_identical(conditionMessage(e), "Malformed request")
  expect_identical(e$reason_code, "limit")
  e <- expect_error(og_phewas(local_source_of(), "1:619020:A:G", threshold = 0), class = "opengwasr_invalid_request")
  expect_identical(e$reason_code, "threshold")
})

# What the API refuses, refused the same way ------------------------------------------------------

# ogquery's resolved rows for contract:a at 1:619020:A:G (dense_completed), one per `z`: what
# local_resolve() returns, for the tests that mock it.
resolved_rows <- function(z) {
  n <- length(z)
  list(alt = rep("G", n), analysis_id = rep("a", n), analysis_label = rep("a", n),
       association_status = rep("observed", n), beta = z * 0.049928247928619385, chromosome = rep("1", n),
       cpra = rep("1:619020:A:G", n), eaf = rep(0.33639997243881226, n), log10_p = rep(-18.6464, n),
       position = rep(619020L, n), pval = rep(2.2571768119076845e-19, n), ref = rep("A", n),
       rsid = rep("rs10020", n), se = rep(0.049928247928619385, n), source_cpra = rep(".", n), z = z)
}

test_that("two local rows for one Association collapse when they agree, and are refused when they don't", {
  skip_if_no_local()
  local_mocked_bindings(local_resolve = function(ogquery, facade, record, keep = NULL) resolved_rows(c(9, 9)))
  expect_equal(og_associations(local_source_of(), "1:619020:A:G", "contract:a")$z, 9)
  local_mocked_bindings(local_resolve = function(ogquery, facade, record, keep = NULL) resolved_rows(c(9, 8)))
  e <- expect_error(og_associations(local_source_of(), "1:619020:A:G", "contract:a"), class = "opengwasr_conflicting_rows")
  expect_equal(e$api_error, "conflicting_rows")
  expect_equal(e$cpra, "1:619020:A:G")
  expect_equal(e$analysis_id, "a")
  expect_equal(e$store_id, "contract")
  expect_equal(e$release_id, "dense_completed")
})

test_that("a local PheWAS refuses a Store Release without a by-variant index, as the API does", {
  skip_if_no_local()
  local_mocked_bindings(local_variant_indexed = function(ogquery, release) FALSE)
  expect_error(og_phewas(local_source_of(), "1:619020:A:G"), class = "opengwasr_local_unsupported")
  expect_equal(nrow(og_associations(local_source_of(), "1:619020:A:G", "contract:a")), 1)
})

test_that("a Ragged Store Release without its by-variant index is refused, not ogquery's exception", {
  skip_if_no_local()
  src <- og_local(release_without(file.path("data.zarr", "ragged", "by_variant")))
  expect_error(og_phewas(src, "1:619020:A:G"), class = "opengwasr_local_unsupported")
  expect_error(og_associations(src, "1:619020:A:G", "contract-ragged:a"), class = "opengwasr_local_unsupported")
})

test_that("a local query of Associations refuses a Store Release that holds only top hits, as the API does", {
  skip_if_no_local()
  local_mocked_bindings(local_association_coverage = function(release) "top_hits")
  expect_error(og_associations(local_source_of(), "1:619020:A:G", "contract:a"), class = "opengwasr_local_unsupported")
  expect_error(og_range(local_source_of(), "contract:a", chromosome = "1", start = 1, end = 10), class = "opengwasr_local_unsupported")
  expect_error(og_phewas(local_source_of(), "1:619020:A:G"), class = "opengwasr_local_unsupported")
})

# Original units ---------------------------------------------------------------------------------

test_that("original_units = TRUE rescales a local per-SD continuous Analysis by its original_sd", {
  skip_if_no_local()
  # contract:a made a continuous trait (sample_size_kind "total") with a phenotype SD of 2.5.
  path <- release_with_analyses(function(table) {
    table$sample_size_kind[table$analysis_id == "a"] <- "total"
    table$original_sd[table$analysis_id == "a"] <- "2.5"
    table
  })
  src <- og_local(path)
  x <- og_associations(src, "1:619020:A:G", "contract:a", original_units = TRUE)
  expect_equal(x$se, 0.049928247928619385 * 2.5)
  expect_equal(x$beta, 0.44935423135757446 * 2.5)
  expect_equal(x$z, 9)
  expect_equal(x$effect_scale, "original")
  expect_equal(og_associations(src, "1:619020:A:G", "contract:a")$effect_scale, "sd")
})

# r2_pred and effective_n (#57) -------------------------------------------------------------------

# ogquery 0.19 on dense_completed, Analysis a, `range_phewas("1", 630000, 637000)` then
# `resolve(include_variant_info = True)`: the three Imputed rows' r2_pred and effective_n (every other
# row has "."); dense_observed's rows have neither field. Written in as literals.
test_that("an Imputed Association carries ogquery's r2_pred and effective_n, an observed one NA", {
  skip_if_no_local()
  x <- og_range(local_source_of(), "contract:a", chromosome = "1", start = 630000, end = 637000)
  expect_equal(names(x), local_columns)
  imputed <- x[x$association_status == "imputed", ]
  expect_equal(imputed$cpra, c("1:630281:T:C", "1:633284:A:G", "1:636287:C:G"))
  expect_identical(imputed$r2_pred, c(0.7125984251968503, 0.7047244094488189, 0.6929133858267716))
  expect_identical(imputed$effective_n, c(7125.9842519685035, 7047.244094488189, 6929.133858267716))
  expect_true(all(is.na(x$r2_pred[x$association_status == "observed"])))
  expect_true(all(is.na(x$effective_n[x$association_status == "observed"])))
  expect_type(x$r2_pred, "double")
  expect_type(x$effective_n, "double")
})

test_that("both columns are present and NA on a release that is not Reference-Completed", {
  skip_if_no_local()
  x <- og_range(local_source_of(c("hyb")), "contract-hybrid:a", chromosome = "1", start = 630000, end = 637000)
  expect_true(all(c("r2_pred", "effective_n") %in% names(x)))
  expect_true(all(is.na(x$r2_pred)))
  expect_true(all(is.na(x$effective_n)))
  expect_type(x$r2_pred, "double")
})

# ogquery 0.19's association rows carry `n_basis` after `n` (ogquery#66). The row schema is one on both
# Sources and the API doesn't send it yet, so it is read out of ogquery's fields, never returned (#81).
test_that("ogquery's n_basis is not an Association column", {
  rows <- api_association_rows(list(cpra = c("1:630000:A:G", "1:630001:C:T"), analysis_id = c("a", "a"),
                                    n = c(9000, 9500), n_basis = c("stored", "fallback")))
  expect_true("n" %in% names(rows))
  expect_false("n_basis" %in% names(rows))
})

# ogquery 0.19 (ogquery#66): an imputed row's effective_n is r2_pred times the completion's
# `completion_reference_n`, not the Analysis's sample_size, and its `n` is the stored per-variant N where
# the release keeps one. ogquery 0.16 (and the Data API before ogdb-api#316) used sample_size.
# ogquery 0.19, dense_completed, Analysis b (sample_size 10000, completion_reference_n 9800),
# `range_phewas("1", 630000, 637000)` then `resolve(include_variant_info = True)`, imputed rows. Literals.
test_that("an Imputed Association's effective_n is r2_pred times the completion's reference N", {
  skip_if_no_local()
  x <- og_range(local_source_of(), "contract:b", chromosome = "1", start = 630000, end = 637000)
  imputed <- x[x$association_status == "imputed", ]
  expect_equal(imputed$cpra, c("1:630031:C:A", "1:630281:T:C", "1:633284:A:G", "1:636037:T:A", "1:636287:C:G"))
  expect_identical(imputed$effective_n, c(6443.307086614173, 6790.5511811023625, 6636.220472440945,
                                          6867.716535433071, 6481.889763779527))
  expect_equal(imputed$effective_n, imputed$r2_pred * 9800)
  expect_false(isTRUE(all.equal(imputed$effective_n, imputed$r2_pred * 10000)))
  expect_false("n_basis" %in% names(x))
})

test_that("a stored per-variant N is the row's n where the release keeps one", {
  skip_if_no_local()
  x <- og_associations(local_source_of("dense-obs"), c("1:660561:T:A", "1:660561:T:C", "1:690591:CATG:C"),
                       "contract:b")
  expect_equal(x$n, c(9100, 9200, 9800))
})

test_that("a Local Source's uncut PheWAS prints 'N returned', never 'of N matching'", {
  skip_if_no_local()
  x <- og_phewas(local_source_of(), "1:619020:A:G", threshold = 1e-9)
  text <- paste(format(og_provenance(x)), collapse = "\n")
  expect_match(text, paste0("Rows: ", nrow(x), " returned\n"))
  expect_false(grepl("matching|truncated", text))
})
