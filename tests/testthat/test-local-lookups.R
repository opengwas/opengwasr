# A Local Source answers og_analyses() and the variant lookups (#32), and refuses the verbs that mean
# nothing for it.
#
# Reads use opengwasdb's 0.4.0 contract bundle in inst/stores (helper-local.R) and skip without a
# Python that has ogquery. Expected values are literals: Analyses from each release's analyses.tsv
# and manifest.json, variants from its variants.tsv.gz, read by eye. The default Local Source holds
# dense_completed (GWAS Store `contract`), ragged_completed (`contract-ragged`) and hybrid_observed
# (`contract-hybrid`). The refusals need no Python: a Local Source object is enough to dispatch on.


# Analyses ---------------------------------------------------------------------------------------

test_that("og_analyses() on a Local Source returns the Analyses named, with their Store Release", {
  skip_if_no_local()
  x <- og_analyses(local_source_of(), c("contract-hybrid:b", "contract:a", "contract-ragged:c"))
  expect_equal(x$requested_id, c("contract-hybrid:b", "contract:a", "contract-ragged:c"))
  expect_equal(x$id, c("contract-hybrid:b", "contract:a", "contract-ragged:c"))
  expect_equal(x$store_id, c("contract-hybrid", "contract", "contract-ragged"))
  expect_equal(x$analysis_id, c("b", "a", "c"))
  expect_equal(x$release_id, c("hybrid_observed", "dense_completed", "ragged_completed"))
  # ragged_completed's labels are blank.
  expect_equal(x$analysis_label, c("b", "a", NA))
  expect_identical(x$sample_size, c(10000L, 10000L, 10000L))
  expect_identical(x$stored_effect_scale, c("sd", "sd", "sd"))
  expect_identical(x$assigned_ancestry, c("EUR", "EUR", NA))
  expect_identical(x$sample_size_kind, c(NA, NA, "total"))
  expect_identical(x$original_sd, rep(NA_real_, 3))
  expect_identical(x$original_sd_method, rep("declared_standardised", 3))
  # outcome_type: "sd" with "total" is continuous; with no sample_size_kind, no guess.
  expect_identical(x$outcome_type, c(NA, NA, "continuous"))
  # What the catalogue adds is NA, of the catalogue's types.
  expect_identical(x$status, rep(NA_character_, 3))
  expect_identical(x$listed, rep(NA_integer_, 3))
  expect_identical(x$trait_class, rep(NA_character_, 3))
  expect_identical(x$ancestry_category, rep(NA_character_, 3))
  expect_identical(x$label_from_source, rep(NA_integer_, 3))
  # So is a column analyses.tsv lacks.
  expect_identical(x$maf_threshold, rep(NA_real_, 3))
  expect_identical(x$source_label, rep(NA_character_, 3))
})

# analyses.tsv's columns the API Source doesn't return, with the types opengwasdb's analyses model
# gives them (#42). Values read by eye from each release's analyses.tsv.
test_that("a Local Source gives analyses.tsv's release-only columns their types", {
  skip_if_no_local()
  x <- og_analyses(local_source_of(), c("contract-hybrid:b", "contract:a", "contract-ragged:b"))
  expect_identical(x$eaf_scope, rep("association", 3))
  expect_identical(x$original_sd_dispersion, rep(NA_real_, 3))
  expect_identical(x$completed_against, c(NA, "EUR", "EUR"))
  expect_identical(x$completion_median_pearson_r, c(NA, 0.723361, 0.670137))
  expect_identical(x$completion_n_imputed_total, c(NA, 34L, 59L))
  expect_identical(x$completion_n_missing_total, c(NA, 0L, 71L))
  expect_identical(x$n_missing_se_out_of_range, c(0L, 0L, 0L))
  expect_identical(x$eaf_orientation, rep("unverified", 3))
  expect_identical(x$eaf_orientation_r, rep(NA_real_, 3))
  expect_identical(x$eaf_orientation_n, c(26L, 26L, 26L))
  expect_identical(x$effect_consistency, rep("skipped", 3))
  expect_identical(x$effect_consistency_reason, rep("no_source_p_value", 3))
  expect_identical(x$n_hits_5e8, c(2L, 8L, 2L))
  expect_identical(x$n_hits_5e6, c(3L, 9L, 3L))
  expect_identical(x$n_hits_5e4, c(4L, 9L, 4L))
  # The completed Hybrid release's, on its own: four Analyses, d among them.
  y <- og_analyses(local_source_of(c("hyb-c")))
  expect_equal(y$id, paste0("contract-hybrid:", c("a", "b", "c", "d")))
  expect_identical(y$completion_median_pearson_r, c(0.723361, 0.670348, NA, NA))
  expect_identical(y$completion_n_missing_total, c(0L, 1L, 0L, 3L))
})

test_that("a release-only column's type never depends on which Analyses were asked for", {
  skip_if_no_local()
  # Every completion column is blank for this Analysis: typed NA all the same.
  x <- og_analyses(local_source_of(), "contract-hybrid:b")
  expect_identical(x$completed_against, NA_character_)
  expect_identical(x$completion_median_pearson_r, NA_real_)
  expect_identical(x$completion_n_imputed_total, NA_integer_)
  expect_identical(x$completion_n_missing_total, NA_integer_)
})

test_that("a release whose release-only columns are blank gives them as typed NA", {
  skip_if_no_local()
  blank <- c("eaf_scope", "original_sd_dispersion", "completed_against", "completion_median_pearson_r",
             "completion_n_imputed_total", "completion_n_missing_total", "n_missing_se_out_of_range",
             "eaf_orientation", "eaf_orientation_r", "eaf_orientation_n", "n_hits_5e8", "n_hits_5e6",
             "n_hits_5e4")
  path <- release_with_analyses(function(table) {
    table[blank] <- ""
    table
  }, from = "ragged")
  x <- og_analyses(og_local(path))
  expect_equal(x$id, c("contract-ragged:a", "contract-ragged:b", "contract-ragged:c"))
  for (name in c("eaf_scope", "completed_against", "eaf_orientation")) {
    expect_identical(x[[name]], rep(NA_character_, 3), label = name)
  }
  for (name in c("original_sd_dispersion", "completion_median_pearson_r", "eaf_orientation_r")) {
    expect_identical(x[[name]], rep(NA_real_, 3), label = name)
  }
  for (name in c("completion_n_imputed_total", "completion_n_missing_total", "n_missing_se_out_of_range",
                 "eaf_orientation_n", "n_hits_5e8", "n_hits_5e6", "n_hits_5e4")) {
    expect_identical(x[[name]], rep(NA_integer_, 3), label = name)
  }
})

test_that("a release-only value that isn't of its column's type is refused, never coerced", {
  skip_if_no_local()
  path <- release_with_analyses(function(table) {
    table$n_hits_5e8[table$analysis_id == "b"] <- "1.5"
    table
  }, from = "ragged")
  e <- expect_error(og_analyses(og_local(path)), class = "opengwasr_invalid_analyses")
  expect_equal(e$store_id, "contract-ragged")
  expect_equal(e$release_id, "ragged_completed")
  expect_equal(e$column, "n_hits_5e8")
  expect_equal(e$values, "1.5")
})

test_that("a local Analysis row has every API Source column in its order, then the release's own", {
  skip_if_no_local()
  x <- og_analyses(local_source_of(), "contract:a")
  expect_equal(names(x), c(
    "requested_id", "id",
    # The API Source's, in its order (fixtures/shapes.json `analysis_row`, with `id` first), the #616
    # columns between `first_author` and `outcome_type`.
    "store_id", "analysis_id", "status", "listed", "analysis_label", "source_label", "source_analysis_id",
    "trait_ontology_id", "trait_ontology_label", "trait_ontology_mapping_method", "tissue", "context",
    "trait_chr", "trait_bp", "assigned_ancestry", "ancestry_assignment_method", "source_ancestry_label",
    "sample_size_kind", "sample_size_scope", "sample_size", "n_cases", "n_controls", "stored_effect_scale",
    "original_effect_scale", "original_sd", "original_sd_method", "maf_threshold", "info_score_threshold",
    "license", "publication_doi", "publication_pmid", "consortium", "first_author",
    "completion_observed_maf_floor", "completion_n_below_floor_total", "observed_maf_floor", "n_loci_5e8",
    "n_unclumped_5e8", "effect_unit", "effect_type", "effect_exposure", "effect_exposure_unit",
    "effect_derivation", "outcome_type",
    "trait_class", "ancestry_category", "label_from_source", "release_id",
    # analyses.tsv's columns the API Source doesn't return, in the file's order.
    "eaf_scope", "original_sd_dispersion", "completed_against", "completion_median_pearson_r",
    "completion_n_imputed_total", "completion_n_missing_total", "completion_reference_n", "n_missing_se_out_of_range", "eaf_orientation", "eaf_orientation_r",
    "eaf_orientation_n", "effect_consistency", "effect_consistency_reason", "effect_consistency_median_abs_delta",
    "effect_consistency_median_delta", "effect_consistency_n", "n_hits_5e8", "n_hits_5e6", "n_hits_5e4"))
})

test_that("og_analyses(ids = NULL) on a Local Source lists every Analysis of its Store Releases", {
  skip_if_no_local()
  x <- og_analyses(local_source_of())
  expect_equal(x$id, c(paste0("contract:", c("a", "b", "c")), paste0("contract-ragged:", c("a", "b", "c")),
                       paste0("contract-hybrid:", c("a", "b", "c", "d"))))
  expect_equal(x$requested_id, x$id)
  expect_equal(x$release_id, rep(c("dense_completed", "ragged_completed", "hybrid_observed"), c(3, 3, 4)))
})

test_that("a bare analysis id names the one Analysis it names in the Local Source", {
  skip_if_no_local()
  # d is an Analysis of hybrid_observed alone; a is in all three, so names none alone.
  x <- og_analyses(local_source_of(), c("d", "contract:a"))
  expect_equal(x$requested_id, c("d", "contract:a"))
  expect_equal(x$id, c("contract-hybrid:d", "contract:a"))
  expect_error(og_analyses(local_source_of(), "a"), class = "opengwasr_ambiguous_analysis")
})

test_that("a value of analyses.tsv the catalogue would refuse is refused, never rounded", {
  table <- data.frame(analysis_index = c("0", "1"), analysis_id = c("a", "b"), sample_size = c("1000", "1000.5"),
                      original_sd = c("1.5", ""), stringsAsFactors = FALSE)
  e <- expect_error(local_analysis_rows(table, "s", "r"), class = "opengwasr_invalid_analyses")
  expect_equal(e$column, "sample_size")
  expect_equal(e$values, "1000.5")
  table$sample_size <- c("1000", "")
  table$original_sd <- c("1.5", "Inf")
  expect_error(local_analysis_rows(table, "s", "r"), class = "opengwasr_invalid_analyses")
  table$original_sd <- c("1.5", "")
  # Parsed here; typed where both Sources' rows end (finish_analyses()).
  rows <- finish_analyses(local_analysis_rows(table, "s", "r"), c("s:a", "s:b"))
  expect_identical(rows$sample_size, c(1000L, NA))
  expect_identical(rows$original_sd, c(1.5, NA))
})

# `ancestry_prop_<population>` (opengwasdb model/analyses.py ANCESTRY_PROP_PREFIX, spec §7a): one
# column per reference population, each a proportion.
test_that("a release's ancestry_prop_<population> columns are proportions, as doubles", {
  skip_if_no_local()
  path <- release_with_analyses(function(table) {
    table$ancestry_prop_eur <- c("0.8", "1", "1")
    table$ancestry_prop_afr <- c("0.2", "", "")
    table
  }, from = "ragged")
  x <- og_analyses(og_local(path))
  expect_equal(x$id, c("contract-ragged:a", "contract-ragged:b", "contract-ragged:c"))
  expect_identical(x$ancestry_prop_eur, c(0.8, 1, 1))
  expect_identical(x$ancestry_prop_afr, c(0.2, NA, NA))
  # Typed whichever Analyses are asked for: a blank one alone is a double NA.
  expect_identical(og_analyses(og_local(path), "contract-ragged:b")$ancestry_prop_afr, NA_real_)
})

test_that("an ancestry proportion outside [0, 1], or not a number, is refused", {
  table <- data.frame(analysis_index = c("0", "1"), analysis_id = c("a", "b"),
                      ancestry_prop_eur = c("0.5", "1.2"), stringsAsFactors = FALSE)
  e <- expect_error(local_analysis_rows(table, "s", "r"), class = "opengwasr_invalid_analyses")
  expect_equal(e$column, "ancestry_prop_eur")
  expect_equal(e$values, "1.2")
  for (bad in c("-0.1", "high", "NaN")) {
    table$ancestry_prop_eur <- c("0.5", bad)
    e <- expect_error(local_analysis_rows(table, "s", "r"), class = "opengwasr_invalid_analyses")
    expect_equal(e$values, bad)
  }
  table$ancestry_prop_eur <- c("0", "")
  rows <- finish_analyses(local_analysis_rows(table, "s", "r"), c("s:a", "s:b"))
  expect_identical(rows$ancestry_prop_eur, c(0, NA))
})

test_that("a release-only count, number or column opengwasr doesn't know is parsed by its type", {
  table <- data.frame(analysis_index = c("0", "1"), analysis_id = c("a", "b"), n_hits_5e8 = c("3", "-1"),
                      eaf_orientation_r = c("0.5", ""), completion_n_imputed_total = c("", ""),
                      n_loci_5e8 = c("2", ""), notes = c("7", ""), stringsAsFactors = FALSE)
  # A count is a non-negative whole number (n_missing_se_out_of_range's NON_NEGATIVE_INTEGER_OR_BLANK).
  e <- expect_error(local_analysis_rows(table, "s", "r"), class = "opengwasr_invalid_analyses")
  expect_equal(e$column, "n_hits_5e8")
  expect_equal(e$values, "-1")
  table$n_hits_5e8 <- c("3", "")
  table$eaf_orientation_r <- c("0.5", "NaN")
  e <- expect_error(local_analysis_rows(table, "s", "r"), class = "opengwasr_invalid_analyses")
  expect_equal(e$column, "eaf_orientation_r")
  table$eaf_orientation_r <- c("0.5", "")
  rows <- finish_analyses(local_analysis_rows(table, "s", "r"), c("s:a", "s:b"))
  expect_identical(rows$n_hits_5e8, c(3L, NA))
  expect_identical(rows$eaf_orientation_r, c(0.5, NA))
  expect_identical(rows$completion_n_imputed_total, c(NA_integer_, NA_integer_))
  expect_identical(rows$n_loci_5e8, c(2L, NA))
  expect_identical(rows$notes, c("7", NA))
})

test_that("effect_consistency and its measurements are typed when a Store Release has them, and absent when it hasn't", {
  base <- data.frame(analysis_index = c("0", "1"), analysis_id = c("a", "b"), stringsAsFactors = FALSE)
  # An older Store Release has none of the five columns: none appear, and nothing errors.
  old <- finish_analyses(local_analysis_rows(base, "s", "r"), c("s:a", "s:b"))
  expect_false(any(grepl("^effect_consistency", names(old))))
  # A newer one: a pass carries its medians and row count, a skip its reason and blanks (spec 7a).
  new <- base
  new$effect_consistency <- c("passed", "skipped")
  new$effect_consistency_reason <- c("", "too_few_rows")
  new$effect_consistency_median_abs_delta <- c("0.25", "")
  new$effect_consistency_median_delta <- c("-0.1", "")
  new$effect_consistency_n <- c("120", "")
  rows <- finish_analyses(local_analysis_rows(new, "s", "r"), c("s:a", "s:b"))
  expect_identical(rows$effect_consistency, c("passed", "skipped"))
  expect_identical(rows$effect_consistency_reason, c(NA, "too_few_rows"))
  expect_identical(rows$effect_consistency_median_abs_delta, c(0.25, NA))
  expect_identical(rows$effect_consistency_median_delta, c(-0.1, NA))
  expect_identical(rows$effect_consistency_n, c(120L, NA))
  # Both kinds of Store Release bind, the older one's rows NA in the new columns and typed alike.
  both <- finish_analyses(bind_frames(list(local_analysis_rows(base, "s", "r"), local_analysis_rows(new, "t", "r"))),
                          c("s:a", "s:b", "t:a", "t:b"))
  expect_identical(both$effect_consistency_n, c(NA, NA, 120L, NA))
  expect_identical(both$effect_consistency_median_delta, c(NA, NA, -0.1, NA))
  # A count that isn't one is refused like any other.
  new$effect_consistency_n <- c("1.5", "")
  e <- expect_error(local_analysis_rows(new, "s", "r"), class = "opengwasr_invalid_analyses")
  expect_equal(e$column, "effect_consistency_n")
})

test_that("an Analysis a Local Source doesn't hold gets the API Source's class", {
  skip_if_no_local()
  e <- expect_error(og_analyses(local_source_of(), c("contract:a", "contract:absent", "OGS-00011:GCST003116")),
                    class = "opengwasr_analysis_not_found")
  expect_equal(e$ids, c("contract:absent", "OGS-00011:GCST003116"))
  expect_equal(e$api_error, "analysis_not_found")
})

test_that("a Local Source refuses a Legacy OpenGWAS id and says to translate it on the API Source", {
  skip_if_no_local()
  e <- expect_error(og_analyses(local_source_of(), c("contract:a", "ieu-a-2", "ukb-b-19953")),
                    class = "opengwasr_legacy_id_local")
  expect_s3_class(e, "opengwasr_refusal")
  expect_equal(e$ids, c("ieu-a-2", "ukb-b-19953"))
  # A bare id the Source holds, in a Store Release not asked for, is no legacy id: it names no
  # Analysis in the Store Releases asked for.
  e <- expect_error(og_analyses(local_source_of(), "d", releases = "contract"), class = "opengwasr_analysis_not_found")
  expect_equal(e$ids, "d")
})

test_that("`releases` on a Local Source takes a GWAS Store id or a pin it holds", {
  skip_if_no_local()
  src <- local_source_of()
  expect_equal(og_analyses(src, releases = "contract")$id, paste0("contract:", c("a", "b", "c")))
  expect_equal(og_analyses(src, releases = c("contract-ragged/ragged_completed", "contract"))$id,
               c(paste0("contract-ragged:", c("a", "b", "c")), paste0("contract:", c("a", "b", "c"))))
  expect_equal(og_analyses(src, "contract-hybrid:a", releases = "contract-hybrid/hybrid_observed")$release_id,
               "hybrid_observed")
  # A bare id names the one Analysis it names in the Store Releases asked for.
  expect_equal(og_analyses(src, "a", releases = "contract")$id, "contract:a")
  # An Analysis outside the Store Releases asked for names nothing there.
  expect_error(og_analyses(src, "contract-hybrid:a", releases = "contract"), class = "opengwasr_analysis_not_found")
})

test_that("a Store Release a Local Source doesn't hold is refused with the API Source's class", {
  skip_if_no_local()
  src <- local_source_of()
  e <- expect_error(og_analyses(src, releases = "OGS-00011"), class = "opengwasr_release_not_found")
  expect_equal(e$api_error, "release_not_found")
  expect_error(og_analyses(src, "contract:a", releases = "contract/other"), class = "opengwasr_release_not_found")
  # hybrid_completed is a Store Release of GWAS Store contract-hybrid, which this Source holds at
  # hybrid_observed.
  expect_error(og_analyses(src, releases = "contract-hybrid/hybrid_completed"), class = "opengwasr_release_not_found")
  expect_error(og_variants_rsid(src, "rs5000", releases = "contract/other"), class = "opengwasr_release_not_found")
  expect_error(og_variants_chrpos(src, "1:5000", releases = "OGS-00011"), class = "opengwasr_release_not_found")
})

# outcome_type: opengwasdb-stores policy.py outcome_type(), its docstring's cases ------------------

test_that("outcome_type follows the catalogue's rule", {
  # "Binary when sample_size_kind is case_control or stored_effect_scale is log_or": "an sd effect
  # with case counts is a binary trait stored in SD units".
  expect_identical(analysis_outcome_type("sd", "case_control"), "binary")
  expect_identical(analysis_outcome_type("log_or", "total"), "binary")
  expect_identical(analysis_outcome_type("log_or", NA), "binary")
  # "Continuous for sd with any other sample size kind: a total sample size or a variant_level one".
  expect_identical(analysis_outcome_type("sd", "total"), "continuous")
  expect_identical(analysis_outcome_type("sd", "variant_level"), "continuous")
  expect_identical(analysis_outcome_type("sd", "effective"), "continuous")
  # "None for every other pair, including a blank, rather than a guess."
  expect_identical(analysis_outcome_type("sd", NA), NA_character_)
  expect_identical(analysis_outcome_type(NA, "total"), NA_character_)
  expect_identical(analysis_outcome_type("log_hazard", "total"), NA_character_)
  expect_identical(analysis_outcome_type(c("sd", "log_or", NA), c("total", NA, NA)),
                   c("continuous", "binary", NA))
})

# Variant lookups ---------------------------------------------------------------------------------

test_that("og_variants_rsid() on a Local Source returns the API Source's rows", {
  skip_if_no_local()
  x <- suppressWarnings(og_variants_rsid(local_source_of(), c("rs5000", "RS10172", "rs99999999")))
  # The API's fields, in the order it sends them (ogdb-api#221's CPRA_VARIANT_FIELDS, with the
  # Store Release, by name: fake-server.R fake_variants()).
  expect_equal(names(x), c("alt", "chromosome", "cpra", "position", "ref", "release_id", "rsid", "store_id"))
  # rs5000 names two of 1:660561's three variants in each Store Release; rs10172 (2:11002:G:C) is
  # in hybrid_observed alone. Store Release by Store Release, each in its Variant Index order.
  expect_equal(x$cpra, c("1:660561:T:A", "1:660561:T:C", "1:660561:T:A", "1:660561:T:C", "1:660561:T:A",
                         "1:660561:T:C", "2:11002:G:C"))
  expect_equal(x$chromosome, c("1", "1", "1", "1", "1", "1", "2"))
  expect_identical(x$position, c(rep(660561L, 6), 11002L))
  expect_equal(x$ref, c("T", "T", "T", "T", "T", "T", "G"))
  expect_equal(x$alt, c("A", "C", "A", "C", "A", "C", "C"))
  expect_equal(x$rsid, c(rep("rs5000", 6), "rs10172"))
  expect_equal(x$store_id, rep(c("contract", "contract-ragged", "contract-hybrid"), c(2, 2, 3)))
  expect_equal(x$release_id, rep(c("dense_completed", "ragged_completed", "hybrid_observed"), c(2, 2, 3)))

  prov <- og_provenance(x)
  expect_equal(prov$store_releases, c("contract/dense_completed", "contract-ragged/ragged_completed",
                                      "contract-hybrid/hybrid_observed"))
  expect_equal(prov$total, 7)
  expect_false(prov$truncated)
  # A Local Source runs no Jobs, so records none.
  expect_identical(prov$job_ids, character())
  expect_true(any(grepl("Jobs: none", format(prov), fixed = TRUE)))
})

test_that("og_variants_chrpos() on a Local Source returns the API Source's rows", {
  skip_if_no_local()
  x <- og_variants_chrpos(local_source_of(), c("chr1:619020", "2:11002"), releases = c("contract", "contract-hybrid"))
  expect_equal(names(x), c("alt", "chromosome", "cpra", "position", "ref", "release_id", "rsid", "store_id"))
  expect_equal(x$cpra, c("1:619020:A:G", "1:619020:A:G", "2:11002:G:C"))
  expect_identical(x$position, c(619020L, 619020L, 11002L))
  expect_identical(x$rsid, c("rs10020", "rs10020", "rs10172"))
  expect_equal(x$store_id, c("contract", "contract-hybrid", "contract-hybrid"))
  expect_equal(x$release_id, c("dense_completed", "hybrid_observed", "hybrid_observed"))

  # A position with several variants gives each, REF then ALT: rs5000's two, and one with no rsID.
  y <- og_variants_chrpos(local_source_of(), "1:660561", releases = "contract")
  expect_equal(y$cpra, c("1:660561:T:A", "1:660561:T:C", "1:660561:T:G"))
  expect_identical(y$rsid, c("rs5000", "rs5000", NA))

  # A position nothing holds, or that isn't `chromosome:position`, has no row.
  z <- og_variants_chrpos(local_source_of(), c("1:660560", "1:x", "nothing"), releases = "contract")
  expect_equal(nrow(z), 0)
  expect_equal(names(z), names(empty_lookup()))
})

test_that("a Local Source spells chromosomes as ogquery normalises them: `chr` in any case, `23` for X", {
  skip_if_no_local()
  # ogquery.identity.normalise_chromosome() gives "1" for "CHR1" and "X" for "23"; the expected rows
  # are ogquery's `variants_in_range()` at 1:619020 and X:99830 of dense_completed. (The API, at
  # ogdb-api#221, strips only a lowercase `chr`: test-parity.R's known differences.)
  x <- og_variants_chrpos(local_source_of(), c("CHR1:619020", "23:99830", "chrX:94825"), releases = "contract")
  expect_equal(x$cpra, c("1:619020:A:G", "X:94825:T:A", "X:99830:G:T"))
  expect_identical(x$rsid, c("rs10020", NA, "rs10216"))
  expect_equal(x$chromosome, c("1", "X", "X"))
})

test_that("a chromosome ogquery can't normalise is refused, never answered with no rows", {
  skip_if_no_local()
  # "27" is a number no chromosome has (UnsupportedChromosome); "NA" and "." say none (MissingChromosome).
  for (bad in c("27", "NA", ".")) {
    e <- expect_error(og_variants_chrpos(local_source_of(), c("1:660561", paste0(bad, ":5"))), class = "opengwasr_argument")
    expect_equal(e$chromosomes, bad)
  }
  e <- expect_error(og_variants_chrpos(local_source_of(), c("27:5", "NA:5")), class = "opengwasr_argument")
  expect_equal(e$chromosomes, c("27", "NA"))
  # A spelling ogquery refuses is named as given.
  e <- expect_error(og_variants_chrpos(local_source_of(), "CHR27:5"), class = "opengwasr_argument")
  expect_equal(e$chromosomes, "CHR27")
  # "Z" is a contig name ogquery accepts (identity.py normalise_chromosome()), which these Store
  # Releases don't hold: no row, as the API answers.
  expect_equal(nrow(og_variants_chrpos(local_source_of(), "Z:5")), 0)
})

test_that("rsIDs resolve on a Local Source as on the API, the ones held by none unresolved", {
  skip_if_no_local()
  src <- local_source_of()
  releases <- resolve_releases(src, NULL)
  resolved <- resolve_variants(src, c("rs5000", "1:619020:A:G", "rs99999999"), releases)
  expect_equal(resolved$cpras, c("1:619020:A:G", "1:660561:T:A", "1:660561:T:C"))
  expect_equal(resolved$ordered, c("1:660561:T:A", "1:660561:T:C", "1:619020:A:G"))
  expect_equal(resolved$unresolved, "rs99999999")
  expect_warning(warn_unresolved(resolved$unresolved), class = "opengwasr_unresolved_variants")
  # What the Store Reader said of it, read from its Python warning: a Variant Miss in each release.
  expect_equal(resolved$diagnostics$misses$identifier, rep("rs99999999", 3))
})

test_that("an endpoint the local Job doesn't answer is an internal error naming it", {
  e <- expect_error(local_request(unopened_source(), "api/nothing", list()), class = "opengwasr_internal")
  expect_equal(e$path, "api/nothing")
})

# Refusals: no Python needed --------------------------------------------------------------------

test_that("og_status() and og_user() refuse a Local Source", {
  for (f in list(og_status, og_user)) {
    e <- expect_error(f(unopened_source()), class = "opengwasr_local_unsupported")
    expect_s3_class(e, "opengwasr_refusal")
  }
})

test_that("og_submit() and the og_job_* functions refuse a Local Source", {
  src <- unopened_source()
  expect_error(og_submit(src, og_variants_rsid, "rs5000"), class = "opengwasr_local_unsupported")
  expect_error(og_job_status(src, "abc"), class = "opengwasr_local_unsupported")
  expect_error(og_job_result(src, "abc", raw = TRUE), class = "opengwasr_local_unsupported")
  expect_error(og_job_cancel(src, "abc"), class = "opengwasr_local_unsupported")
})

test_that("LD operations that read LD Stores refuse a Local Source with none; the others need its LD resource", {
  src <- unopened_source()
  for (call in list(quote(og_ld_stores(src)), quote(og_ld_proxies(src, "rs5000")), quote(og_ld_reflookup(src, "rs5000")))) {
    e <- expect_error(eval(call), class = "opengwasr_local_unsupported")
    expect_s3_class(e, "opengwasr_refusal")
  }
  # og_ld_matrix() and og_clump() read a Local Source's PLINK Reference (test-local-ld.R); this one has none.
  for (call in list(quote(og_ld_matrix(src, "1:619020:A:G")), quote(og_clump(src, data.frame(cpra = "1:619020:A:G", z = 5))))) {
    e <- expect_error(eval(call), class = "opengwasr_ld_resource_required")
    expect_s3_class(e, "opengwasr_refusal")
  }
})

test_that("the completion's MAF floor and below-floor count are typed (a number, a whole number), blank NA (#57)", {
  table <- data.frame(analysis_index = c("0", "1", "2"), analysis_id = c("a", "b", "c"),
                      completion_observed_maf_floor = c("0.05000000074505806", "", "0.01"),
                      completion_n_below_floor_total = c("0", "", "12"),
                      stringsAsFactors = FALSE)
  rows <- finish_analyses(local_analysis_rows(table, "s", "r"), c("s:a", "s:b", "s:c"))
  expect_identical(rows$completion_observed_maf_floor, c(0.05000000074505806, NA, 0.01))
  expect_identical(rows$completion_n_below_floor_total, c(0L, NA, 12L))
  table$completion_n_below_floor_total <- c("1.5", "", "")
  e <- expect_error(local_analysis_rows(table, "s", "r"), class = "opengwasr_invalid_analyses")
  expect_equal(e$column, "completion_n_below_floor_total")
})

test_that("og_analyses() on a Local Source types the bundle's new columns (dense_completed's analyses.tsv)", {
  skip_if_no_local()
  x <- og_analyses(local_source_of(), c("contract:a", "contract:c"))
  expect_identical(x$completion_observed_maf_floor, c(0.05000000074505806, NA))
  expect_identical(x$completion_n_below_floor_total, c(0L, 0L))
  expect_identical(x$n_loci_5e8, c(4L, NA))
  expect_identical(x$n_unclumped_5e8, c(1L, NA))
})

test_that("og_analyses() types an observed Store Release's observed_maf_floor as a double (dense_observed)", {
  skip_if_no_local()
  x <- og_analyses(local_source_of("dense-obs"), c("contract:a", "contract:b"))
  expect_identical(x$observed_maf_floor, c(0.05000000074505806, 0.05000000074505806))
})
