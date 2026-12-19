# Row order: every query that returns Associations gives its rows in the API's order, whatever the
# number of Jobs and whatever order the Analyses or variants were asked in. That is ogdb-api's
# ordering.py `row_key`: `source_key` (GWAS Store, Store Release, Analysis, compared as text), then
# `genome_key`. Top hits keep their own upstream order (query_operations.py:257): `source_key`,
# each Analysis's strongest first, then `genome_key`.
#
# Each query runs once in one Job and once split into several by lower Job limits; the two must be
# identical(). The expected orders are literals, computed once by sorting the rows with ogdb-api's
# own ordering.py (a3553ac, ogdb-api#221), never by opengwasr.
fake <- local_fake_api(n_synthetic = 11)
withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)

syn <- sprintf("OGS-00006:SYN%05d", 1:3)
many <- sprintf("OGS-%05d:MANY%02d", 2000 + 1:2, 1:2)
api_releases <- c("OGS-00006/OGS-00006-completed", sprintf("OGS-%05d/OGS-%05d-r", 2000 + 1:2, 2000 + 1:2))
local_ids <- c("contract-hybrid:a", "contract:b", "contract:a")

bare <- function(x) {
  attr(x, "og_provenance") <- NULL
  x
}

# `run()` in one Job and in several (Job limits `limits`): the same rows, in `expected`'s order
# (each row's `id` and `cpra`). `jobs(run)` counts the Jobs a run took.
expect_row_order <- function(run, limits, expected, jobs) {
  one <- NULL
  expect_equal(jobs(function() one <<- run()), 1)
  several <- NULL
  withr::with_options(list(opengwasr.job_limits = limits), {
    expect_gt(jobs(function() several <<- run()), 1)
  })
  expect_identical(paste(one$id, one$cpra), expected)
  expect_identical(bare(several), bare(one))
}

api_jobs <- function(run) length(og_provenance(run())$job_ids)
local_jobs <- function(run) {
  n <- 0
  request <- local_request
  local_mocked_bindings(local_request = function(...) {
    n <<- n + 1
    request(...)
  })
  run()
  n
}

# The API Source ---------------------------------------------------------------------------------

test_that("og_associations() on the API Source: the API's order, in one Job or several", {
  fake_set(fake, "many_stores", "true", "false")
  src <- fake_source(fake)
  expect_row_order(
    function() suppressWarnings(og_associations(src, c("4:101:A:G", "3:2002:A:G", "3:1000:A:C", "3:2001:A:G"),
                                                c(many[[2]], syn[[2]], many[[1]], syn[[1]]), releases = api_releases),
                                classes = "opengwasr_variant_misses"),
    list(analyses = 1, variants = 1),
    c("OGS-00006:SYN00001 3:1000:A:C", "OGS-00006:SYN00001 3:2001:A:G",
      "OGS-00006:SYN00002 3:1000:A:C", "OGS-00006:SYN00002 3:2002:A:G",
      "OGS-02001:MANY01 3:1000:A:C", "OGS-02001:MANY01 4:101:A:G",
      "OGS-02002:MANY02 3:1000:A:C"),
    api_jobs
  )
})

test_that("og_range() on the API Source: the API's order, in one Job or several", {
  src <- fake_source(fake)
  expect_row_order(
    function() og_range(src, syn[c(3, 1)], chromosome = "3", start = 1, end = 3000, releases = api_releases[[1]]),
    list(range_window = 1500, range_analyses = 1),
    c("OGS-00006:SYN00001 3:1000:A:C", "OGS-00006:SYN00001 3:2001:A:G",
      "OGS-00006:SYN00003 3:1000:A:C", "OGS-00006:SYN00003 3:2003:A:G"),
    api_jobs
  )
})

test_that("og_tophits() on the API Source: each Analysis's strongest first, Analyses in the API's order", {
  fake_set(fake, "many_stores", "true", "false")
  src <- fake_source(fake)
  expect_row_order(
    function() og_tophits(src, c(many[[2]], syn[[3]], many[[1]], syn[[1]]), threshold = 5e-4, clump = FALSE,
                          releases = api_releases),
    list(analyses = 1),
    c("OGS-00006:SYN00001 3:1000:A:C", "OGS-00006:SYN00001 3:2001:A:G",
      "OGS-00006:SYN00003 3:1000:A:C", "OGS-00006:SYN00003 3:2003:A:G",
      "OGS-02001:MANY01 3:1000:A:C", "OGS-02001:MANY01 4:101:A:G",
      "OGS-02002:MANY02 3:1000:A:C", "OGS-02002:MANY02 4:102:A:G"),
    api_jobs
  )
})

test_that("og_phewas() on the API Source: the API's order, in one Job or several, whatever the variants' order", {
  fake_set(fake, "many_stores", "true", "false")
  src <- fake_source(fake)
  expect_row_order(
    function() og_phewas(src, "3:1000:A:C", threshold = 1, releases = api_releases),
    list(releases = 1),
    c(sprintf("OGS-00006:SYN%05d 3:1000:A:C", 1:11), "OGS-02001:MANY01 3:1000:A:C", "OGS-02002:MANY02 3:1000:A:C"),
    api_jobs
  )
  # Several variants are several Jobs (one each), merged in the API's order, not the order asked.
  several <- suppressWarnings(og_phewas(src, c("4:102:A:G", "3:2002:A:G", "3:1000:A:C"), threshold = 1, releases = api_releases),
                              classes = "opengwasr_variant_misses")
  expect_identical(paste(several$id, several$cpra),
                   c("OGS-00006:SYN00001 3:1000:A:C", "OGS-00006:SYN00002 3:1000:A:C",
                     "OGS-00006:SYN00002 3:2002:A:G", sprintf("OGS-00006:SYN%05d 3:1000:A:C", 3:11),
                     "OGS-02001:MANY01 3:1000:A:C", "OGS-02002:MANY02 3:1000:A:C",
                     "OGS-02002:MANY02 4:102:A:G"))
})

# A Local Source -----------------------------------------------------------------------------------

test_that("og_associations() on a Local Source: the API's order, in one Job or several", {
  skip_if_no_local()
  expect_row_order(
    function() og_associations(local_source_of(), c("1:660561:T:A", "1:619020:A:G"), local_ids),
    list(analyses = 1, variants = 1),
    c("contract:a 1:619020:A:G", "contract:a 1:660561:T:A", "contract:b 1:619020:A:G",
      "contract:b 1:660561:T:A", "contract-hybrid:a 1:619020:A:G", "contract-hybrid:a 1:660561:T:A"),
    local_jobs
  )
})

test_that("og_range() on a Local Source: the API's order, in one Job or several", {
  skip_if_no_local()
  expect_row_order(
    function() og_range(local_source_of(), local_ids, chromosome = "1", start = 660000, end = 661000),
    list(range_window = 400, range_analyses = 1),
    c("contract:a 1:660061:T:A", "contract:a 1:660561:T:A", "contract:a 1:660561:T:C",
      "contract:a 1:660561:T:G", "contract:b 1:660061:T:A", "contract:b 1:660561:T:A",
      "contract:b 1:660561:T:C", "contract-hybrid:a 1:660061:T:A", "contract-hybrid:a 1:660561:T:A",
      "contract-hybrid:a 1:660561:T:C", "contract-hybrid:a 1:660561:T:G"),
    local_jobs
  )
})

test_that("og_tophits() on a Local Source: each Analysis's strongest first, Analyses in the API's order", {
  skip_if_no_local()
  expect_row_order(
    function() suppressWarnings(og_tophits(local_source_of(), local_ids, threshold = 5e-4, limit = 3, clump = FALSE),
                                classes = "opengwasr_truncated"),
    list(analyses = 1),
    c("contract:a 1:619020:A:G", "contract:a 1:621022:G:A", "contract:a MT:5005:T:C",
      "contract:b 1:619020:A:G", "contract:b 1:701102:G:T", "contract:b 2:44035:C:G",
      "contract-hybrid:a 1:619020:A:G", "contract-hybrid:a 1:621022:G:A", "contract-hybrid:a MT:5005:T:C"),
    local_jobs
  )
})

test_that("og_phewas() on a Local Source: the API's order, in one Job or several, whatever the variants' order", {
  skip_if_no_local()
  expect_row_order(
    function() og_phewas(local_source_of(), "1:660561:T:A", threshold = 1),
    list(releases = 1),
    paste(c("contract:a", "contract:b", "contract:c", "contract-hybrid:a", "contract-hybrid:b",
            "contract-hybrid:c", "contract-ragged:a", "contract-ragged:b", "contract-ragged:c"), "1:660561:T:A"),
    local_jobs
  )
  several <- og_phewas(local_source_of(), c("1:660561:T:A", "1:619020:A:G"), threshold = 1)
  expect_identical(paste(several$id, several$cpra),
                   c("contract:a 1:619020:A:G", "contract:a 1:660561:T:A", "contract:b 1:619020:A:G",
                     "contract:b 1:660561:T:A", "contract:c 1:660561:T:A", "contract-hybrid:a 1:619020:A:G",
                     "contract-hybrid:a 1:660561:T:A", "contract-hybrid:b 1:619020:A:G",
                     "contract-hybrid:b 1:660561:T:A", "contract-hybrid:c 1:660561:T:A",
                     "contract-ragged:a 1:619020:A:G", "contract-ragged:a 1:660561:T:A",
                     "contract-ragged:b 1:619020:A:G", "contract-ragged:b 1:660561:T:A",
                     "contract-ragged:c 1:660561:T:A"))
})
