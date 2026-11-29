# A Local Source answers og_analyses() and the variant lookups (#32), and refuses the verbs that mean
# nothing for it.
#
# Reads use the example Store Releases bundled in inst/stores (helper-local.R) and skip without a
# Python that has ogquery. Expected values are literals: Analyses from each release's analyses.tsv
# and manifest.json, read by eye; variants from ogquery's contract answers for the same releases
# (tests/contract/expected/{dense_ranges,ragged_completed,hybrid_observed}.json, read by eye). The
# refusals need no Python: a Local Source object is enough to dispatch on.


# Analyses ---------------------------------------------------------------------------------------

test_that("og_analyses() on a Local Source returns the Analyses named, with their Store Release", {
  skip_if_no_local()
  x <- og_analyses(local_source_of(), c("hyb:trait_b", "s:bmi_irn", "residual-rag:a"))
  expect_equal(x$requested_id, c("hyb:trait_b", "s:bmi_irn", "residual-rag:a"))
  expect_equal(x$id, c("hyb:trait_b", "s:bmi_irn", "residual-rag:a"))
  expect_equal(x$store_id, c("hyb", "s", "residual-rag"))
  expect_equal(x$analysis_id, c("trait_b", "bmi_irn", "a"))
  expect_equal(x$release_id, c("v1", "r", "comp"))
  expect_equal(x$analysis_label, c("Trait B", "BMI_IRN", NA))
  expect_identical(x$sample_size, c(1000L, 500000L, 50000L))
  expect_identical(x$stored_effect_scale, c("sd", "sd", "sd"))
  expect_identical(x$trait_chr, c(NA, NA, "1"))
  expect_identical(x$trait_bp, c(NA, NA, 1020000L))
  expect_identical(x$original_sd, rep(NA_real_, 3))
  expect_identical(x$original_sd_method, rep("declared_standardised", 3))
  # No sample_size_kind in these releases, so no outcome_type (policy.py: "None ... rather than a guess").
  expect_identical(x$outcome_type, rep(NA_character_, 3))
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
  x <- og_analyses(local_source_of(), c("hyb:trait_b", "s:bmi_irn", "residual-rag:a"))
  expect_identical(x$eaf_scope, rep("association", 3))
  expect_identical(x$original_sd_dispersion, rep(NA_real_, 3))
  expect_identical(x$completed_against, c(NA, NA, "EUR"))
  expect_identical(x$completion_median_pearson_r, c(NA, NA, 0.596944))
  expect_identical(x$completion_n_imputed_total, c(NA, NA, 3L))
  expect_identical(x$completion_n_missing_total, c(NA, NA, 1L))
  expect_identical(x$n_missing_se_out_of_range, c(0L, 0L, 0L))
  expect_identical(x$eaf_orientation, rep("unverified", 3))
  expect_identical(x$eaf_orientation_r, rep(NA_real_, 3))
  expect_identical(x$eaf_orientation_n, c(0L, 0L, 0L))
  expect_identical(x$n_hits_5e8, c(4L, 8L, 60L))
  expect_identical(x$n_hits_5e6, c(4L, 8L, 60L))
  expect_identical(x$n_hits_5e4, c(4L, 8L, 60L))
  # The completed Hybrid release's, on its own.
  y <- og_analyses(local_source_of(c("hyb-c")))
  expect_identical(y$completion_median_pearson_r, c(0.29718, 0.283722))
  expect_identical(y$completion_n_imputed_total, c(0L, 4L))
  expect_identical(y$n_hits_5e8, c(7L, 4L))
})

test_that("a release-only column's type never depends on which Analyses were asked for", {
  skip_if_no_local()
  # Every completion column is blank for this Analysis: typed NA all the same.
  x <- og_analyses(local_source_of(), "hyb:trait_b")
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
  expect_equal(x$id, c("residual-rag:a", "residual-rag:b"))
  for (name in c("eaf_scope", "completed_against", "eaf_orientation")) {
    expect_identical(x[[name]], rep(NA_character_, 2), label = name)
  }
  for (name in c("original_sd_dispersion", "completion_median_pearson_r", "eaf_orientation_r")) {
    expect_identical(x[[name]], rep(NA_real_, 2), label = name)
  }
  for (name in c("completion_n_imputed_total", "completion_n_missing_total", "n_missing_se_out_of_range",
                 "eaf_orientation_n", "n_hits_5e8", "n_hits_5e6", "n_hits_5e4")) {
    expect_identical(x[[name]], rep(NA_integer_, 2), label = name)
  }
})

test_that("a release-only value that isn't of its column's type is refused, never coerced", {
  skip_if_no_local()
  path <- release_with_analyses(function(table) {
    table$n_hits_5e8[table$analysis_id == "b"] <- "1.5"
    table
  }, from = "ragged")
  e <- expect_error(og_analyses(og_local(path)), class = "opengwasr_invalid_analyses")
  expect_equal(e$store_id, "residual-rag")
  expect_equal(e$release_id, "comp")
  expect_equal(e$column, "n_hits_5e8")
  expect_equal(e$values, "1.5")
})

test_that("a local Analysis row has every API Source column in its order, then the release's own", {
  skip_if_no_local()
  x <- og_analyses(local_source_of(), "s:bmi_irn")
  expect_equal(names(x), c(
    "requested_id", "id",
    # The API Source's, in its order (fixtures/shapes.json `analysis_row`, with `id` first).
    "store_id", "analysis_id", "status", "listed", "analysis_label", "source_label", "source_analysis_id",
    "trait_ontology_id", "trait_ontology_label", "trait_ontology_mapping_method", "tissue", "context",
    "trait_chr", "trait_bp", "assigned_ancestry", "ancestry_assignment_method", "source_ancestry_label",
    "sample_size_kind", "sample_size_scope", "sample_size", "n_cases", "n_controls", "stored_effect_scale",
    "original_effect_scale", "original_sd", "original_sd_method", "maf_threshold", "info_score_threshold",
    "license", "publication_doi", "publication_pmid", "consortium", "first_author", "outcome_type",
    "trait_class", "ancestry_category", "label_from_source", "release_id",
    # analyses.tsv's columns the API Source doesn't return, in the file's order.
    "eaf_scope", "original_sd_dispersion", "completed_against", "completion_median_pearson_r",
    "completion_n_imputed_total", "completion_n_missing_total", "n_missing_se_out_of_range",
    "eaf_orientation", "eaf_orientation_r", "eaf_orientation_n", "n_hits_5e8", "n_hits_5e6",
    "n_hits_5e4"))
})

test_that("og_analyses(ids = NULL) on a Local Source lists every Analysis of its Store Releases", {
  skip_if_no_local()
  x <- og_analyses(local_source_of())
  expect_equal(x$id, c("s:bmi_irn", "residual-rag:a", "residual-rag:b", "hyb:trait_a", "hyb:trait_b"))
  expect_equal(x$requested_id, x$id)
  expect_equal(x$release_id, c("r", "comp", "comp", "v1", "v1"))
})

test_that("a bare analysis id names the one Analysis it names in the Local Source", {
  skip_if_no_local()
  x <- og_analyses(local_source_of(), c("bmi_irn", "hyb:trait_a"))
  expect_equal(x$requested_id, c("bmi_irn", "hyb:trait_a"))
  expect_equal(x$id, c("s:bmi_irn", "hyb:trait_a"))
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
    table$ancestry_prop_eur <- c("0.8", "1")
    table$ancestry_prop_afr <- c("0.2", "")
    table
  }, from = "ragged")
  x <- og_analyses(og_local(path))
  expect_equal(x$id, c("residual-rag:a", "residual-rag:b"))
  expect_identical(x$ancestry_prop_eur, c(0.8, 1))
  expect_identical(x$ancestry_prop_afr, c(0.2, NA))
  # Typed whichever Analyses are asked for: a blank one alone is a double NA.
  expect_identical(og_analyses(og_local(path), "residual-rag:b")$ancestry_prop_afr, NA_real_)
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
  e <- expect_error(og_analyses(local_source_of(), c("s:bmi_irn", "s:absent", "OGS-00011:GCST003116")),
                    class = "opengwasr_analysis_not_found")
  expect_equal(e$ids, c("s:absent", "OGS-00011:GCST003116"))
  expect_equal(e$api_error, "analysis_not_found")
})

test_that("a Local Source refuses a Legacy OpenGWAS id and says to translate it on the API Source", {
  skip_if_no_local()
  e <- expect_error(og_analyses(local_source_of(), c("s:bmi_irn", "ieu-a-2", "ukb-b-19953")),
                    class = "opengwasr_legacy_id_local")
  expect_s3_class(e, "opengwasr_refusal")
  expect_equal(e$ids, c("ieu-a-2", "ukb-b-19953"))
  # A bare id the Source holds, in a Store Release not asked for, is no legacy id: it names no
  # Analysis in the Store Releases asked for.
  e <- expect_error(og_analyses(local_source_of(), "trait_a", releases = "s"), class = "opengwasr_analysis_not_found")
  expect_equal(e$ids, "trait_a")
})

test_that("`releases` on a Local Source takes a GWAS Store id or a pin it holds", {
  skip_if_no_local()
  src <- local_source_of()
  expect_equal(og_analyses(src, releases = "s")$id, "s:bmi_irn")
  expect_equal(og_analyses(src, releases = c("residual-rag/comp", "s"))$id,
               c("residual-rag:a", "residual-rag:b", "s:bmi_irn"))
  expect_equal(og_analyses(src, "hyb:trait_a", releases = "hyb/v1")$release_id, "v1")
  # An Analysis outside the Store Releases asked for names nothing there.
  expect_error(og_analyses(src, "hyb:trait_a", releases = "s"), class = "opengwasr_analysis_not_found")
})

test_that("a Store Release a Local Source doesn't hold is refused with the API Source's class", {
  skip_if_no_local()
  src <- local_source_of()
  e <- expect_error(og_analyses(src, releases = "OGS-00011"), class = "opengwasr_release_not_found")
  expect_equal(e$api_error, "release_not_found")
  expect_error(og_analyses(src, "s:bmi_irn", releases = "s/other"), class = "opengwasr_release_not_found")
  # hyb-c is a Store Release of GWAS Store hyb, which this Source holds at v1.
  expect_error(og_analyses(src, releases = "hyb/v1-completed"), class = "opengwasr_release_not_found")
  expect_error(og_variants_rsid(src, "rs5000", releases = "s/other"), class = "opengwasr_release_not_found")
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
  x <- og_variants_rsid(local_source_of(), c("rs5000", "RS1100", "rs99999999"))
  # The API's fields, in the order it sends them (fake-server.R fake_variants()).
  expect_equal(names(x), c("alid", "chromosome", "effect_allele", "other_allele", "position", "release_id",
                           "rsid", "store_id"))
  expect_equal(x$alid, c("1:5000:A:C", "1:5000:C:G", "1:1096000:A:G", "1:101000:A:AACGTACGTACGT"))
  expect_equal(x$chromosome, c("1", "1", "1", "1"))
  expect_identical(x$position, c(5000L, 5000L, 1096000L, 101000L))
  expect_equal(x$effect_allele, c("A", "C", "A", "A"))
  expect_equal(x$other_allele, c("C", "G", "G", "AACGTACGTACGT"))
  expect_equal(x$rsid, c("rs5000", "rs5000", "rs1100", "rs1100"))
  expect_equal(x$store_id, c("s", "s", "residual-rag", "hyb"))
  expect_equal(x$release_id, c("r", "r", "comp", "v1"))

  prov <- og_provenance(x)
  expect_equal(prov$store_releases, c("s/r", "residual-rag/comp", "hyb/v1"))
  expect_equal(prov$total, 4)
  expect_false(prov$truncated)
  # A Local Source runs no Jobs, so records none.
  expect_identical(prov$job_ids, character())
  expect_true(any(grepl("Jobs: none", format(prov), fixed = TRUE)))
})

test_that("an rsID is matched whole, as the API matches it", {
  skip_if_no_local()
  # The third variant of each digest release names `rs77;rs78`, one name, whole (contract README).
  x <- og_variants_rsid(local_source_of(), c("rs77;rs78", "rs77"), releases = "residual-rag")
  expect_equal(x$alid, "1:1001000:A:G")
  expect_equal(x$rsid, "rs77;rs78")
})

test_that("og_variants_chrpos() on a Local Source returns the API Source's rows", {
  skip_if_no_local()
  x <- og_variants_chrpos(local_source_of(), c("chr1:1000", "2:300"))
  expect_equal(names(x), c("alid", "chromosome", "effect_allele", "other_allele", "position", "release_id",
                           "rsid", "store_id"))
  expect_equal(x$alid, c("1:1000:A:G", "2:300:C:T", "1:1000:A:G"))
  expect_identical(x$position, c(1000L, 300L, 1000L))
  expect_identical(x$rsid, c("rs1000", "rs1005", NA))
  expect_equal(x$store_id, c("s", "s", "hyb"))
  expect_equal(x$release_id, c("r", "r", "v1"))

  # A position with several variants gives each: rs5000's two, and one with no rsID.
  y <- og_variants_chrpos(local_source_of(), "1:5000", releases = "s")
  expect_equal(nrow(y), 3)
  expect_equal(y$alid[1:2], c("1:5000:A:C", "1:5000:C:G"))
  expect_identical(y$rsid, c("rs5000", "rs5000", NA))

  # A position nothing holds, or that isn't `chromosome:position`, has no row.
  z <- og_variants_chrpos(local_source_of(), c("1:4999", "1:x", "nothing"), releases = "s")
  expect_equal(nrow(z), 0)
  expect_equal(names(z), names(empty_lookup()))
})

test_that("a chromosome ogquery can't normalise is refused, never answered with no rows", {
  skip_if_no_local()
  # "27" is a number no chromosome has (UnsupportedChromosome); "NA" and "." say none (MissingChromosome).
  for (bad in c("27", "NA", ".")) {
    e <- expect_error(og_variants_chrpos(local_source_of(), c("1:5000", paste0(bad, ":5"))), class = "opengwasr_argument")
    expect_equal(e$chromosomes, bad)
  }
  e <- expect_error(og_variants_chrpos(local_source_of(), c("27:5", "NA:5")), class = "opengwasr_argument")
  expect_equal(e$chromosomes, c("27", "NA"))
  # "Z" is a contig name ogquery accepts (identity.py normalise_chromosome()), which these Store
  # Releases don't hold: no row, as the API answers.
  expect_equal(nrow(og_variants_chrpos(local_source_of(), "Z:5")), 0)
})

test_that("rsIDs resolve on a Local Source as on the API, the ones held by none unresolved", {
  skip_if_no_local()
  src <- local_source_of()
  releases <- resolve_releases(src, NULL)
  resolved <- resolve_variants(src, c("rs5000", "1:1000:A:G", "rs99999999"), releases)
  expect_equal(resolved$alids, c("1:1000:A:G", "1:5000:A:C", "1:5000:C:G"))
  expect_equal(resolved$unresolved, "rs99999999")
  expect_warning(warn_unresolved(resolved$unresolved), class = "opengwasr_unresolved_variants")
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

test_that("LD operations that read LD Stores refuse a Local Source; the others need its LD resource", {
  src <- unopened_source()
  for (call in list(quote(og_ld_stores(src)), quote(og_ld_proxies(src, "rs5000")), quote(og_ld_reflookup(src, "rs5000")))) {
    e <- expect_error(eval(call), class = "opengwasr_local_unsupported")
    expect_s3_class(e, "opengwasr_refusal")
  }
  # og_ld_matrix() and og_clump() read a Local Source's PLINK Reference (test-local-ld.R); this one has none.
  for (call in list(quote(og_ld_matrix(src, "1:1000:A:G")), quote(og_clump(src, data.frame(alid = "1:1000:A:G", z = 5))))) {
    e <- expect_error(eval(call), class = "opengwasr_ld_resource_required")
    expect_s3_class(e, "opengwasr_refusal")
  }
})
