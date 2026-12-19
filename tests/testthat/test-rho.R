# og_rho(): a GWAS Store's Rho Matrix, on both Sources (#62).
#
# The API Source is tested over the fake's `POST /api/rho` (fake-server.R: OGS-00011's Store Release
# holds a 3 x 3 matrix with one NaN pair; OGS-00009's holds none). The Local Source is tested over the
# example Store Releases: dense_completed, hybrid_observed and hybrid_completed carry a Rho Matrix,
# ragged_completed doesn't. The expected values are literals from ogquery 0.16's
# `StoreQuery.rho_matrix()` on those releases (run once, written in), never from opengwasr.

fake <- local_fake_api(n_synthetic = 0)
withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)

# The bodies the fake was sent to `endpoint` (oldest first).
fake_bodies <- function(endpoint) {
  Filter(function(b) identical(b$endpoint, endpoint), raw_api(fake$url(), fake_key, "_fake/bodies"))
}

fake_ids <- c("OGS-00011:GCST003116", "OGS-00011:GCST90029007", "OGS-00011:GCST90000001")
# The fake stores 0.7036133 (a decimal no float32 holds) and sends the float32's own double, as ogdb-api's
# `float32_values` does (ogdb-api#255): 0.70361328125, as ogquery gives it.
fake_rho <- rbind(c(1, 0.70361328125, -0.25), c(0.70361328125, 1, NA), c(-0.25, NA, 1))
fake_n_null <- rbind(c(0L, 120L, 40L), c(120L, 0L, 3L), c(40L, 3L, 0L))

# ogquery 0.16 `rho_matrix()` of the example Dense and Hybrid releases (identical in all three).
local_ids <- c("contract:a", "contract:b", "contract:c")
local_rho <- rbind(c(1, 0.70361328125, 0.60205078125),
                   c(0.70361328125, 1, 0.2305908203125),
                   c(0.60205078125, 0.2305908203125, 1))
local_n_null <- rbind(c(0L, 148L, 20L), c(148L, 0L, 17L), c(20L, 17L, 0L))

test_api("og_rho() returns a symmetric matrix named by Analysis id, NA where Rho wasn't estimated", {
  rho <- og_rho(src, "OGS-00011")
  expect_identical(dimnames(rho), list(fake_ids, fake_ids))
  expect_identical(unclass(rho)[, ], fake_rho, ignore_attr = TRUE)
  expect_true(isSymmetric(unclass(rho)[, ]))
  expect_identical(unname(diag(rho)), c(1, 1, 1))
  expect_true(is.na(rho[2, 3]))
  expect_false(is.nan(rho[2, 3]))
}, live = FALSE)

test_api("a GWAS Store with one Analysis gives a 1 x 1 matrix", {
  rho <- og_rho(src, "OGS-00012")
  expect_identical(dimnames(rho), list("OGS-00012:GCST90000001", "OGS-00012:GCST90000001"))
  expect_identical(unclass(rho)[, ], matrix(1, 1, 1), ignore_attr = TRUE)
}, live = FALSE)

test_that("the fake answers a Store Release it doesn't serve as the API does, before checking for Rho", {
  body <- list(releases = list(list(store_id = "OGS-77777", release_id = "OGS-77777-x")))
  answer <- raw_api(fake$url(), fake_key, "api/rho", body)
  expect_identical(answer$error, "release_not_found")
  expect_identical(answer$message, "unknown release: OGS-77777/OGS-77777-x")
})

test_that("the fake sends `rho` and `n_null` as JSON arrays, even for one Analysis", {
  body <- list(releases = list(list(store_id = "OGS-00012", release_id = "OGS-00012-completed")))
  submitted <- raw_api(fake$url(), fake_key, "api/rho", body)
  page <- raw_api(fake$url(), fake_key, paste0("api/jobs/", submitted$job_id, "/result"))
  row <- jsonlite::parse_json(strsplit(page$ndjson, "\n", fixed = TRUE)[[1]][[1]])
  expect_true(is.list(row$rho) && is.list(row$n_null))
  expect_identical(unlist(row$rho), 1)
  # As text too: `"rho":[1.0]`, never `"rho":1.0`.
  expect_match(page$ndjson, '"rho":[1', fixed = TRUE)
})

test_api("og_rho() provenance names the Store Release and gives the n_null matrix", {
  prov <- og_provenance(og_rho(src, "OGS-00011"))
  expect_identical(prov$store_releases, "OGS-00011/OGS-00011-completed")
  expect_identical(prov$n_null, structure(fake_n_null, dimnames = list(fake_ids, fake_ids)))
  expect_length(prov$job_ids, 1)
}, live = FALSE)

test_api("og_rho() sends the one Store Release the GWAS Store resolves to, and no analyses", {
  og_rho(src, "OGS-00011")
  sent <- fake_bodies("/api/rho")
  expect_gte(length(sent), 1)
  expect_identical(sent[[length(sent)]]$body, list(releases = list(list(store_id = "OGS-00011", release_id = "OGS-00011-completed"))))
}, live = FALSE)

test_api("a GWAS Store with no Rho Matrix is refused with the API's message", {
  e <- expect_error(og_rho(src, "OGS-00009"), class = "opengwasr_rho_unavailable")
  expect_s3_class(e, "opengwasr_refusal")
  expect_match(conditionMessage(e), "OGS-00009 holds no Rho Matrix", fixed = TRUE)
  expect_identical(e$api_error, "rho_unavailable")
}, live = FALSE)

test_that("og_rho() takes one GWAS Store id, as a character string", {
  src <- fake_source(fake)
  expect_error(og_rho(src, c("OGS-00011", "OGS-00009")), class = "opengwasr_argument")
  expect_error(og_rho(src, 1), class = "opengwasr_argument")
})

# A Local Source ---------------------------------------------------------------------------------

test_that("a Local Source gives the Dense Store Release's Rho Matrix, named by Analysis id", {
  skip_if_no_local()
  rho <- og_rho(local_source_of(), "contract")
  expect_identical(dimnames(rho), list(local_ids, local_ids))
  expect_identical(unclass(rho)[, ], local_rho, ignore_attr = TRUE)
  prov <- og_provenance(rho)
  expect_identical(prov$store_releases, "contract/dense_completed")
  expect_identical(prov$n_null, structure(local_n_null, dimnames = list(local_ids, local_ids)))
  expect_identical(prov$job_ids, character())
})

test_that("a Local Source gives a Hybrid's Rho Matrix from its Dense Component, without its Overflow-only Analyses", {
  skip_if_no_local()
  rho <- og_rho(local_source_of(c("dense", "hyb")), "contract-hybrid")
  hyb_ids <- sub("contract", "contract-hybrid", local_ids, fixed = TRUE)
  expect_identical(dimnames(rho), list(hyb_ids, hyb_ids))
  expect_identical(unclass(rho)[, ], local_rho, ignore_attr = TRUE)
  expect_identical(og_provenance(rho)$store_releases, "contract-hybrid/hybrid_observed")
})

test_that("a Local Source refuses a Ragged Store Release with the API's class", {
  skip_if_no_local()
  e <- expect_error(og_rho(local_source_of(), "contract-ragged"), class = "opengwasr_rho_unavailable")
  expect_s3_class(e, "opengwasr_refusal")
  expect_identical(e$api_error, "rho_unavailable")
  expect_identical(e$reason_code, "no_rho_matrix")
})

test_that("a Local Source refuses a GWAS Store it doesn't hold", {
  skip_if_no_local()
  expect_error(og_rho(local_source_of(), "OGS-00011"), class = "opengwasr_release_not_found")
})

test_that("a Dense Store Release with no Rho Matrix is refused, as a Ragged one is", {
  skip_if_no_local()
  path <- copy_release("dense", environment())
  unlink(file.path(path, "data.zarr", "rho"), recursive = TRUE)
  e <- expect_error(og_rho(og_local(path), "contract"), class = "opengwasr_rho_unavailable")
  expect_s3_class(e, "opengwasr_refusal")
})

test_that("a Local Source gives NA, not NaN, for a pair whose Rho wasn't estimated, as the API does", {
  skip_if_no_local()
  path <- copy_release("dense", environment())
  # The packed triangle of the example matrix holds a, b; a, c; b, c. Make a, c missing.
  reticulate::py_run_string(sprintf(paste0(
    "import zarr, numpy as np\n",
    "zarr.open_group(r'%s', mode='r+')['rho'][1] = np.float16('nan')"), file.path(path, "data.zarr", "rho")))
  rho <- og_rho(og_local(path), "contract")
  expect_true(is.na(rho[1, 3]) && is.na(rho[3, 1]))
  expect_false(is.nan(rho[1, 3]))
  expect_false(anyNA(rho[1, 2]))
})

test_that("a missing Source is refused with the class every verb gives", {
  expect_error(og_rho(NULL, "contract"), class = "opengwasr_source_required")
})

test_that("an Overflow-only Analysis named to ogquery is passed on as a refusal with its reason", {
  skip_if_no_local()
  src <- local_source_of(c("dense", "hyb"))
  facade <- local_facade(src, "contract-hybrid")
  # `d` is the Hybrid's Overflow-only Analysis: its Rho Matrix holds no Rho for it, and ogquery
  # refuses a read that names it. og_rho() never names one (the whole matrix leaves it out).
  e <- expect_error(local_read_rho(facade, "contract-hybrid", list("d"), rlang::current_env()),
                    class = "opengwasr_rho_unavailable")
  expect_s3_class(e, "opengwasr_refusal")
  expect_identical(e$reason_code, "overflow_only")
  # The Hybrid has a Rho Matrix; it is the named Analysis that has no row in it.
  expect_no_match(conditionMessage(e), "holds no Rho Matrix", fixed = TRUE)
  expect_match(conditionMessage(e), "contract-hybrid:d", fixed = TRUE)
  # `reason` is ogquery's own, from the same read made directly.
  direct <- tryCatch(facade$rho_matrix(list("d")), error = function(err) conditionMessage(err))
  expect_identical(e$reason, direct)
})
