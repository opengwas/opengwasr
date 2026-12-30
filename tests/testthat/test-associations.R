fake <- local_fake_api(n_synthetic = 1)

cad <- "OGS-00011:GCST003116"
bmi <- "OGS-00011:GCST90029007"
ukb <- "OGS-00009:ukb-b-19953"
# Pinned, so the tests that aren't about discovering Store Releases skip the /api/batches call.
rel <- "OGS-00011/OGS-00011-completed"
snv <- "16:53767042:T:C"
other_snv <- "16:53767042:A:G"
insertion <- "5:75701728:A:AAAAT"

expected_columns <- c("id", "store_id", "analysis_id", "analysis_label", "cpra", "chromosome", "position",
                      "ref", "alt", "rsid", "eaf", "beta", "se", "z", "pval", "effect_scale",
                      "effect_unit", "effect_type", "effect_exposure", "n",
                      "sample_size_kind", "ncase", "ncontrol", "r2_pred", "effective_n", "association_status",
                      "release_id")

withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)

# The bodies the fake was sent (oldest first), for tests of the request itself.
fake_bodies <- function(endpoint = NULL) {
  all <- raw_api(fake$url(), fake_key, "_fake/bodies")
  if (is.null(endpoint)) all else Filter(function(b) identical(b$endpoint, endpoint), all)
}

# Live, these assert what opengwasr does with whatever the dev Data API holds (the dev stores are
# reloaded); the fake's rows are literal values the dev Data API once gave for these variants (z, se,
# log10_p), with beta = z * se worked by hand, and the fake asserts them.
test_api("CPRAs in Analyses: columns, Imputed included by default, observed_only drops them", {
  assoc <- og_associations(src, c(snv, insertion), c(cad, bmi), releases = rel)
  expect_s3_class(assoc, "data.frame")
  expect_equal(names(assoc)[seq_along(expected_columns)], expected_columns)
  expect_false("log10_p" %in% names(assoc))
  expect_true(all(assoc$id %in% c(cad, bmi)))
  expect_false(anyNA(assoc$cpra))
  expect_true(all(assoc$cpra %in% c(snv, insertion)))
  expect_false(any(duplicated(paste(assoc$id, assoc$cpra))))
  expect_equal(assoc$beta, assoc$z * assoc$se)
  expect_equal(unique(assoc$effect_scale[assoc$id == cad]), "log_or")
  expect_equal(unique(assoc$effect_scale[assoc$id == bmi]), "sd")

  if (backend == "fake") {
    expect_equal(nrow(assoc), 4)
    expect_false(anyNA(assoc$rsid))
    expect_equal(assoc$association_status[assoc$cpra == insertion], c("imputed", "imputed"))
    expect_equal(assoc$association_status[assoc$cpra == snv], c("observed", "observed"))
    in_cad <- assoc[assoc$id == cad, ]
    in_cad <- in_cad[match(c(insertion, snv), in_cad$cpra), ]
    expect_equal(in_cad$rsid, c("rs34159589", "rs1421085"))
    # #57: r2_pred and effective_n on the Imputed row (the fake's 0.75, and CAD's catalogue sample size
    # 187,599 times it, 140,699.25), NA on the observed one.
    expect_identical(in_cad$r2_pred, c(0.75, NA))
    expect_identical(in_cad$effective_n, c(140699.25, NA))
    expect_equal(in_cad$z, c(-0.3066406, 3.0810547), tolerance = 1e-6)
    expect_equal(in_cad$se, c(0.009841919, 0.009628296), tolerance = 1e-6)
    expect_equal(in_cad$beta, c(-0.003017932, 0.029665306), tolerance = 1e-6)
    expect_equal(log10(in_cad$pval), c(-0.1196913, -2.6855665), tolerance = 1e-6)
    in_bmi <- assoc[assoc$id == bmi, ]
    in_bmi <- in_bmi[match(c(insertion, snv), in_bmi$cpra), ]
    # z of -12 and 38, se of 0.002: beta = -0.024 and 0.076.
    expect_equal(in_bmi$beta, c(-0.024, 0.076))
    expect_equal(in_bmi$pval[[2]], 0)
  }

  observed <- og_associations(src, c(snv, insertion), c(cad, bmi), observed_only = TRUE, releases = rel)
  expect_observed_subset(observed, assoc)
  if (backend == "fake") expect_equal(unique(observed$cpra), snv)

  # CPRAs need no rsID lookup: one Job. Provenance says what was asked.
  prov <- og_provenance(assoc)
  expect_length(prov$job_ids, 1)
  expect_equal(prov$total, nrow(assoc))
  expect_false(prov$truncated)
  expect_match(prov$query, "og_associations(", fixed = TRUE)
  expect_match(prov$query, "observed_only = FALSE", fixed = TRUE)
  expect_equal(prov$query, "og_associations(observed_only = FALSE, original_units = FALSE)")
  expect_equal(names(prov$args), c("variants", "analyses", "observed_only", "original_units", "releases"))
  expect_true(rel %in% prov$store_releases)
  expect_warning(og_provenance(assoc[-1, ]), class = "opengwasr_provenance_stale")
})

test_api("rsIDs and CPRAs mix; an rsID's every CPRA is asked for; unresolvable rsIDs are Variant Misses", {
  w <- expect_warning(
    assoc <- og_associations(src, c("rs1421085", snv, "rs34159589", "rs999999999"), cad, releases = rel),
    class = "opengwasr_variant_misses"
  )
  # Which rsIDs a release holds is the release's: the live one may miss rs34159589 too.
  expect_equal(names(w$counts), "rsid_absent")
  expect_true("rs999999999" %in% og_misses(assoc)$identifier)
  if (backend == "fake") {
    expect_equal(w$counts, c(rsid_absent = 1L))
    expect_equal(og_misses(assoc)$identifier, "rs999999999")
    expect_match(conditionMessage(w), "1 Variant Miss", fixed = TRUE)
  }
  # The CPRA given twice (once by its rsID) is one row per Analysis.
  expect_false(any(duplicated(assoc$cpra)))
  if (backend == "fake") {
    expect_equal(assoc$cpra, c(insertion, snv))
    expect_equal(assoc$rsid, c("rs34159589", "rs1421085"))
  }
  # An rsID lookup and an Associations query: two Jobs, but only the second one's rows are
  # Associations.
  prov <- og_provenance(assoc)
  expect_length(prov$job_ids, 2)
  expect_equal(prov$total, nrow(assoc))

  # The Associations Job is asked for CPRAs only, every CPRA each rsID names (the API itself would
  # expand an rsID; opengwasr resolves them, so what was asked is on the record).
  # (What was asked is read from the fake's record of the bodies; a live run has no such record.)
  if (backend == "fake") {
    asked <- unlist(utils::tail(fake_bodies("/api/associations"), 1)[[1]]$body$variants)
    expect_setequal(asked, c(other_snv, snv, insertion, "5:75701728:AAAAT:AAAATAAAT"))
    expect_false(any(grepl("^rs", asked)))
    expect_false(any(duplicated(asked)))
  }

  # An rsID that names two CPRAs gives every one an Analysis holds. (Only the fake's BMI holds both.)
  if (backend == "fake") {
    both <- og_associations(src, "rs1421085", bmi, releases = rel)
    expect_setequal(both$cpra, c(other_snv, snv))
    # The API sends rsid "." where a variant has no rsID; opengwasr returns NA, not ".".
    expect_equal(both$rsid[both$cpra == other_snv], NA_character_)
    expect_equal(both$rsid[both$cpra == snv], "rs1421085")
  }

  # Resolved but absent from the Analysis is not "unresolved": no warning, no rows for it.
  none <- expect_no_warning(og_associations(src, "rs6567160", cad, releases = rel))
  expect_equal(none$cpra, "18:60161902:T:C")
})

test_api("an rsID resolves to every CPRA it names, with the lookup's rows", {
  src_releases <- served(list(list(store_id = "OGS-00011", release_id = "OGS-00011-completed")))
  rsids <- c("rs1421085", "rs34159589", "rs999999999")
  got <- resolve_variants(src, c(rsids, snv), src_releases)
  # Every CPRA the variant table gives for the rsIDs, and those it doesn't name are unresolved.
  expect_warning(table <- og_variants_rsid(src, rsids, releases = rel), class = "opengwasr_variant_misses")
  expect_setequal(got$cpras, unique(c(snv, table$cpra)))
  expect_setequal(got$unresolved, setdiff(rsids, table$rsid))
  expect_true(snv %in% got$map$cpra[got$map$rsid == "rs1421085"])
  if (backend == "fake") {
    # Only the fake's rs1421085 names a second CPRA.
    expect_setequal(got$map$cpra[got$map$rsid == "rs1421085"], c(other_snv, snv))
    expect_equal(got$unresolved, "rs999999999")
    expect_setequal(got$map$cpra[got$map$rsid == "rs34159589"], c(insertion, "5:75701728:AAAAT:AAAATAAAT"))
    expect_equal(got$lookup$alt[got$lookup$cpra == "5:75701728:AAAAT:AAAATAAAT"], "AAAATAAAT")
  }
  # The whole variant rows, for og_variants_rsid().
  expect_true(all(c("cpra", "chromosome", "position", "ref", "alt", "rsid",
                    "store_id", "release_id") %in% names(got$lookup)))
  expect_equal(got$lookup$position[got$lookup$cpra == snv], 53767042)
  expect_length(got$jobs, 1)
  # No rsIDs, no Job.
  expect_length(resolve_variants(src, snv, src_releases)$jobs, 0)
})

test_api("the vignette workflow: BMI top hits looked up in CAD, Imputed included and excluded", {
  muffle_truncated <- function(expr) {
    withCallingHandlers(expr, opengwasr_truncated = function(w) invokeRestart("muffleWarning"))
  }
  bmi_top <- muffle_truncated(og_tophits(src, bmi, clump = FALSE, releases = rel))
  outcome <- og_associations(src, bmi_top$cpra, cad, releases = rel)
  observed <- og_associations(src, bmi_top$cpra, cad, observed_only = TRUE, releases = rel)
  expect_true(all(outcome$cpra %in% bmi_top$cpra))
  expect_equal(unique(outcome$id), cad)
  expect_true(all(outcome$association_status %in% c("observed", "imputed")))
  expect_observed_subset(observed, outcome)
  if (backend == "fake") {
    expect_true(any(outcome$association_status == "imputed"))
    # BMI's two hits; CAD holds an Imputed Association for the first and an Observed one for the second.
    expect_equal(table(outcome$association_status)[["imputed"]], 1L)
    expect_equal(observed$cpra, "16:53800000:A:G")
    expect_equal(observed$beta, 0.04)
  }
})

test_api("an EAF the API sends as \".\" is NA, and eaf stays a number", {
  x <- og_associations(src, c(snv, "21:1000:A:G"), bmi, releases = rel)
  expect_equal(x$cpra, c(snv, "21:1000:A:G"))
  expect_type(x$eaf, "double")
  expect_equal(x$eaf, c(0.38, NA))
}, live = FALSE)

test_api("eaf and n keep every digit of the API's numbers when a page also holds \".\" in them", {
  x <- og_associations(src, c("21:3000:A:G", "21:4000:A:G"), bmi, releases = rel)
  expect_identical(x$eaf, c(0.05000000074505806, NA))
  # A per-Association N as sent; "." falls back to the Analysis's sample size.
  expect_identical(x$n, c(30694.123456789012, 532396))
}, live = FALSE)

test_that("a result page spaced as json.dumps spaces it reads \".\" in eaf and n as NA, and rsid \".\" as text", {
  page <- paste('{"eaf": 0.05000000074505806, "n": ".", "rsid": "."}', '{"eaf": ".", "n": 30694.123456789012, "rsid": "rs1"}',
                sep = "\n")
  rows <- ndjson_rows(page, "job", NULL)
  expect_identical(rows$eaf, c(0.05000000074505806, NA))
  expect_identical(rows$n, c(NA, 30694.123456789012))
  expect_identical(rows$rsid, c(".", "rs1"))
})

test_api("an infinite SE, and the beta it gives, are NA, as the API writes them (null); pval is the API's", {
  x <- og_associations(src, c(snv, "21:2000:A:G"), bmi, releases = rel)
  inf <- x[x$cpra == "21:2000:A:G", ]
  expect_identical(inf$se, NA_real_)
  expect_identical(inf$beta, NA_real_)
  expect_equal(inf$pval, 10^-8.7)
}, live = FALSE)

test_api("original_units is passed to the shaper: per-SD Analyses are rescaled, log-odds ones are not", {
  plain <- og_associations(src, snv, c(cad, bmi), releases = rel)
  scaled <- og_associations(src, snv, c(cad, bmi), original_units = TRUE, releases = rel)
  expect_equal(scaled$effect_scale[scaled$id == cad], "log_or")
  expect_equal(scaled$effect_scale[scaled$id == bmi], "original")
  sd <- og_analyses(src, bmi, releases = rel)$original_sd
  expect_equal(scaled$beta[scaled$id == bmi], plain$beta[plain$id == bmi] * sd)
  expect_equal(scaled$beta[scaled$id == cad], plain$beta[plain$id == cad])
  expect_true(og_provenance(scaled)$args$original_units)
  expect_match(og_provenance(scaled)$query, "original_units = TRUE", fixed = TRUE)
})

test_that("original_units = TRUE refuses an Analysis it can't honour before any Job runs", {
  src <- fake_source(fake)
  before <- length(fake_bodies())
  rels <- c(rel, "OGS-00009/OGS-00009-completed")
  e <- expect_error(og_associations(src, snv, c(bmi, ukb), original_units = TRUE, releases = rels),
                    class = "opengwasr_original_units_unavailable")
  expect_equal(e$ids, ukb)
  expect_length(fake_bodies(), before)
})

test_that("every rsID unresolvable gives no rows, the warning, and the columns", {
  src <- fake_source(fake)
  w <- expect_warning(
    none <- og_associations(src, c("rs999999999", "rs999999998"), cad, releases = rel),
    class = "opengwasr_variant_misses"
  )
  expect_equal(w$counts, c(rsid_absent = 2L))
  expect_equal(nrow(none), 0)
  expect_equal(names(none)[seq_along(expected_columns)], expected_columns)
  prov <- og_provenance(none)
  expect_length(prov$job_ids, 1)
  expect_equal(prov$total, 0)
})

test_that("variants that aren't a character vector, and bad arguments, are argument errors", {
  src <- fake_source(fake)
  before <- length(fake_bodies())
  bad <- function(...) {
    e <- expect_error(og_associations(src, ..., releases = rel), class = "opengwasr_argument")
    e
  }
  bad(c(snv, NA), cad)
  bad(character(), cad)
  bad(1234, cad)
  bad(snv, character())
  bad(snv, NA_character_)
  expect_error(og_associations(src, snv, cad, observed_only = NA, releases = rel), class = "opengwasr_argument")
  expect_error(og_associations(src, snv, cad, original_units = "yes", releases = rel),
               class = "opengwasr_argument")
  # None of them submitted a Job.
  expect_length(fake_bodies(), before)
  # Anything but an rsID is a CPRA as given: whether it is one, and in its normal form, is the Store
  # Reader's to say (ADR 0007), never opengwasr's. Swapped alleles, a lower-case allele or a
  # malformed string all go to the API as they are.
  kinds <- getFromNamespace("classify_variants", "opengwasr")(
    c("1:827587:GGGGCC:G", "16:53767042:C:T", "16:53767042:T:C", "X:100:ac:gt", "banana", "RS1421085"))
  expect_equal(kinds$cpras, c("1:827587:GGGGCC:G", "16:53767042:C:T", "16:53767042:T:C", "X:100:ac:gt", "banana"))
  expect_equal(kinds$rsids, "rs1421085")
})

test_that("order_associations() merges Jobs in the API's row_key order, genome order by ogquery's genome_key", {
  # Bundle CPRAs (inst/stores) with every tie genome_key breaks: chromosomes 1, 2, X and MT, a
  # position gaining a digit, a three-allele site and an indel. `expected` is the order
  # `sorted(rows, key=ogquery.ordering.genome_key)` gave once (ogquery 0.16), kept as a literal.
  # Analyses by `source_key`, as text: `s:a` before `s:b`, however they come.
  expected <- c("1:600001:T:A", "1:660561:T:A", "1:660561:T:C", "1:660561:T:G", "1:690591:CATG:C",
                "1:759410:G:C", "2:10001:T:A", "2:49290:G:C", "X:94825:T:A", "X:99830:G:T", "X:100831:C:A",
                "X:132863:C:T", "MT:1001:T:A", "MT:9009:T:G", "MT:10010:G:A", "MT:12012:A:T")
  parts <- do.call(rbind, strsplit(rev(expected), ":", fixed = TRUE))
  rows <- data.frame(id = rep(c("s:b", "s:a"), each = length(expected)), store_id = "s", release_id = "r",
                     analysis_id = rep(c("b", "a"), each = length(expected)), cpra = rev(expected),
                     chromosome = parts[, 1], position = as.integer(parts[, 2]), ref = parts[, 3], alt = parts[, 4])
  merged <- order_associations(rows)
  expect_equal(merged$id, rep(c("s:a", "s:b"), each = length(expected)))
  expect_equal(merged$cpra, rep(expected, 2))
})
