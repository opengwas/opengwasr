# og_variant_subset() (#63): an Analysis's Associations at an Indexed Variant Subset, in the
# standard row shape. API/Local parity, including the API's lean beta and pval columns, is in
# test-parity.R; the Local Source's contract values and both Sources' refusals are pinned here.
#
# Reads use opengwasdb's 0.4.0 contract bundle (helper-local.R); each of its Dense and Hybrid
# releases carries one subset, `contract`; the Ragged ones carry none. Every number is a literal
# read by eye from ogquery 0.16's `StoreQuery.analysis(analysis_id, indexed_subset = "contract")`,
# resolved with `resolve(include_variant_info = True)`, never through opengwasr.

fake_subset <- local_fake_api(n_synthetic = 0)

test_that("a Dense release's subset is its Associations in the columns of og_associations()", {
  skip_if_no_local()
  x <- og_variant_subset(local_source_of(), "contract:a", subset = "contract")
  reference <- og_associations(local_source_of(), "1:600001:T:A", "contract:a")
  expect_equal(names(x), names(reference))
  expect_equal(nrow(x), 98L)
  expect_equal(unique(x$id), "contract:a")
  expect_equal(unique(x$release_id), "dense_completed")
  expect_equal(x$cpra[1:3], c("1:600001:T:A", "1:602003:C:T", "1:604005:T:C"))
  expect_equal(x$rsid[1:3], c("rs10000", "rs10002", NA))
  expect_equal(x$z[1:3], c(1.4833984375, -0.0478515625, 1.1806640625))
  expect_equal(x$se[1:3], c(0.02003181166946888, 0.029983026906847954, 0.040046457201242447))
  expect_equal(x$beta[1:3], c(0.029715158130784403, -0.0014347346859722165, 0.047281412847951287))
  expect_equal(x$pval[1:3], c(0.13796858232532369, 0.9618345426592787, 0.23773620330180517))
  expect_equal(x$eaf[1:3], c(0.05, 0.8068, 0.6534), tolerance = 1e-6)
})

test_that("a Reference-Completed Dense release's subset holds its Imputed Associations, observed_only drops them", {
  skip_if_no_local()
  x <- og_variant_subset(local_source_of(), "contract:b", subset = "contract")
  expect_equal(nrow(x), 93L)
  expect_equal(as.vector(table(x$association_status)), c(19L, 74L))
  expect_equal(names(table(x$association_status)), c("imputed", "observed"))
  imputed <- x[x$association_status == "imputed", ][1:2, ]
  expect_equal(imputed$cpra, c("1:630281:T:C", "1:636287:C:G"))
  expect_equal(imputed$z, c(-0.337890625, -1.02734375))
  expect_equal(imputed$beta, c(-0.013366696795856114, -0.04437934905581642))
  # #57: ogquery's r2_pred and effective_n (`resolve`, as they are), NA on every observed row.
  expect_identical(imputed$r2_pred, c(0.6929133858267716, 0.6614173228346457))
  expect_identical(imputed$effective_n, c(6790.5511811023625, 6481.889763779527))  # r2_pred x 9800, b's completion_reference_n (ogquery 0.19)
  expect_true(all(is.na(x$r2_pred[x$association_status == "observed"])))
  expect_true(all(is.na(x$effective_n[x$association_status == "observed"])))
  seen <- og_variant_subset(local_source_of(), "contract:b", subset = "contract", observed_only = TRUE)
  expect_equal(nrow(seen), 74L)
  expect_equal(unique(seen$association_status), "observed")
})

test_that("a Hybrid release's subset comes from its Dense Component", {
  skip_if_no_local()
  x <- og_variant_subset(local_source_of(), "contract-hybrid:a", subset = "contract")
  expect_equal(nrow(x), 77L)
  expect_equal(unique(x$release_id), "hybrid_observed")
  expect_equal(x$cpra[1:3], c("1:600001:T:A", "1:606007:C:A", "1:609010:G:A"))
  expect_equal(x$z[1:3], c(1.4833984375, -1.642578125, 1.2060546875))
  expect_equal(x$beta[2], -0.081963086515315808)
  expect_equal(names(x), names(og_associations(local_source_of(), "1:600001:T:A", "contract-hybrid:a")))
})

test_that("an Analysis with no Association at the subset gives zero rows of the standard columns", {
  skip_if_no_local()
  columns <- names(og_associations(local_source_of(), "1:600001:T:A", "contract-hybrid:a"))
  # contract-hybrid:d holds no Association at the subset (a Local Source's answer, and the API's
  # in test-parity.R's variant-subset-hybrid-empty*).
  for (observed_only in c(FALSE, TRUE)) {
    x <- og_variant_subset(local_source_of(), "contract-hybrid:d", subset = "contract", observed_only = observed_only)
    expect_equal(nrow(x), 0L)
    expect_equal(names(x), columns)
  }
  both <- og_variant_subset(local_source_of(), c("contract-hybrid:a", "contract-hybrid:d"), subset = "contract")
  expect_equal(nrow(both), 77L)
  expect_equal(unique(both$id), "contract-hybrid:a")
})

test_that("several Analyses, in two GWAS Stores, are each read and their rows kept in the API's order", {
  skip_if_no_local()
  x <- og_variant_subset(local_source_of(), c("contract-hybrid:a", "contract:b", "contract:a"), subset = "contract")
  expect_equal(nrow(x), 77L + 93L + 98L)
  # The API's order: GWAS Store, Store Release, Analysis, then the genome.
  expect_equal(unique(x$id), c("contract:a", "contract:b", "contract-hybrid:a"))
})

test_that("the subset's name is in provenance", {
  skip_if_no_local()
  x <- og_variant_subset(local_source_of(), "contract:a", subset = "contract")
  expect_equal(og_provenance(x)$args$subset, "contract")
  expect_match(og_provenance(x)$query, "og_variant_subset", fixed = TRUE)
})

# Refusals --------------------------------------------------------------------------------------

test_that("the API refusal keeps its message and carries the indexed subset names", {
  e <- expect_error(
    og_variant_subset(fake_source(fake_subset), "OGS-00011:GCST003116", subset = "hm3",
                      releases = "OGS-00011/OGS-00011-completed"),
    class = "opengwasr_indexed_subset_unavailable")
  expect_s3_class(e, "opengwasr_refusal")
  expect_equal(e$indexed_subsets, "contract")
  expect_identical(conditionMessage(e),
                   "OGS-00011 holds no Indexed Variant Subset 'hm3'; it holds 'contract'")
})

test_that("a subset the Store Release doesn't index is refused, naming the ones it does", {
  skip_if_no_local()
  e <- expect_error(og_variant_subset(local_source_of(), "contract:a", subset = "hm3"),
                    class = "opengwasr_indexed_subset_unavailable")
  expect_s3_class(e, "opengwasr_refusal")
  expect_equal(e$indexed_subsets, "contract")
})

test_that("a Ragged release, which carries no subset, is refused as unavailable, with none named", {
  skip_if_no_local()
  e <- expect_error(og_variant_subset(local_source_of(), "contract-ragged:a", subset = "contract"),
                    class = "opengwasr_indexed_subset_unavailable")
  expect_s3_class(e, "opengwasr_refusal")
  expect_equal(e$indexed_subsets, character())
})

test_that("a name no subset can have is refused as unavailable too", {
  skip_if_no_local()
  expect_error(og_variant_subset(local_source_of(), "contract:a", subset = "bad name"),
               class = "opengwasr_indexed_subset_unavailable")
})

test_that("`subset` and `analyses` are checked as arguments", {
  skip_if_no_local()
  expect_error(og_variant_subset(local_source_of(), "contract:a", subset = NA_character_), class = "opengwasr_argument")
  expect_error(og_variant_subset(local_source_of(), "contract:a", subset = c("a", "b")), class = "opengwasr_argument")
  expect_error(og_variant_subset(local_source_of(), character(), subset = "contract"), class = "opengwasr_argument")
  expect_error(og_variant_subset(NULL, "contract:a", subset = "contract"), class = "opengwasr_source_required")
})

test_that("a corrupt subset is an unreadable Store Release, not an absent subset", {
  skip_if_no_local()
  path <- copy_release("dense", environment())
  meta <- file.path(path, "data.zarr", "indexed_subsets", "contract", "zarr.json")
  text <- readLines(meta, warn = FALSE)
  at <- grep("source_release_id", text, fixed = TRUE)
  expect_length(at, 1)
  writeLines(text[-at], meta)
  e <- expect_error(og_variant_subset(og_local(path), "contract:a", subset = "contract"),
                    class = "opengwasr_not_store_release")
  expect_false(inherits(e, "opengwasr_indexed_subset_unavailable"))
  expect_match(conditionMessage(e), "source_release_id", fixed = TRUE)
})

test_that("a Store Release's subset identities are decoded once, however many Analyses read it", {
  fake <- local_fake_api(n_synthetic = 0, parity = "three")
  real <- api_column_chunks
  local_mocked_bindings(api_column_chunks = function(chunks, columns, n, job_id, call) {
    seen <<- c(seen, columns[[1]])
    real(chunks, columns, n, job_id, call)
  })
  seen <- character()
  x <- og_variant_subset(fake_source(fake), c("contract-hybrid:d", "contract-hybrid:a"), subset = "contract")
  expect_equal(nrow(x), 77L)
  # Identity chunks lead with cpra; two statistics Jobs, one identities decode.
  expect_equal(sum(seen == "cpra"), 1L)
  expect_equal(length(seen), 3L)
})
