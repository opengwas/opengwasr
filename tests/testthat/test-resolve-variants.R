# resolve_variants() is linear in the number of variants (#88), with the answers it always gave.

# The full output of resolve_variants() on the code before #88 (origin/main 210893d), for CPRAs, rsIDs
# naming several CPRAs, merged rsIDs, unresolved ones and duplicates, on the fake API Source and a
# bundled Local Source. Made by fixtures/resolve-variants/make.R (its header says how); the new code
# must reproduce it exactly (`jobs` is kept as its count: a Job's id and times aren't stable).
resolved_before <- readRDS(test_path("fixtures", "resolve-variants", "resolve-variants.rds"))
withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)

same_as_before <- function(src, rel, inputs, expected) {
  for (name in names(inputs)) {
    got <- suppressMessages(resolve_variants(src, inputs[[name]], rel))
    got$jobs <- length(got$jobs)
    expect_identical(got, expected[[name]], info = name)
  }
}

test_that("the fake API Source resolves as it did before", {
  fake <- local_fake_api(n_synthetic = 1)
  rel <- list(list(store_id = "OGS-00011", release_id = "OGS-00011-completed"))
  same_as_before(fake_source(fake), rel, resolved_before$inputs_api, resolved_before$api)
})

test_that("the fake API Source resolves a merged rsID and a missing one as it did before", {
  fake <- local_fake_api(n_synthetic = 0, parity = "three")
  rel <- list(list(store_id = "contract", release_id = "dense_completed"))
  same_as_before(fake_source(fake), rel, resolved_before$inputs_parity, resolved_before$api_parity)
})

test_that("a Local Source resolves as it did before", {
  skip_if_no_local()
  src <- local_source_of()
  same_as_before(src, resolve_releases(src, NULL), resolved_before$inputs_local, resolved_before$local)
})

# Resolution with the lookup stubbed: `n` rsIDs, each naming two CPRAs, a tenth of them merged
# (alias) ones and a tenth held by none, and `n` CPRAs, with every rsID twice. Only the matching
# of identifiers to answers is timed.
stub_lookup <- function(n) {
  held <- sprintf("rs%d", seq_len(n))
  rows <- data.frame(alt = "G", chromosome = "1", position = 1L, ref = "A", release_id = "r", store_id = "s",
                     cpra = c(sprintf("1:%d:A:G", seq_len(n)), sprintf("1:%d:A:T", seq_len(n))),
                     rsid = rep(held, 2), stringsAsFactors = FALSE)
  rows <- rows[order(rows$rsid), c("alt", "chromosome", "cpra", "position", "ref", "release_id", "rsid", "store_id")]
  merged <- sprintf("rs%d", n + seq_len(n %/% 10))
  aliases <- data.frame(identifier = merged, rsid = held[seq_along(merged)], stringsAsFactors = FALSE)
  list(rows = rows, aliases = aliases,
       variants = c(sprintf("1:%d:C:G", seq_len(n)), rep(c(held, merged, sprintf("rs%d", 3 * n + seq_len(n %/% 10))), 2)))
}

# The time of resolve_variants() over `n` variants whose rsID lookup is many small Jobs (`batch` rsIDs
# each, as 200,000 rsIDs are 200 Jobs at the API's 1,000). Every Job's reply is built before the timer
# starts, by matching the lookup's keys once and slicing by Job: the stub only hands a reply back.
resolve_stubbed <- function(n, batch = 20) {
  s <- stub_lookup(n)
  limits <- job_limits()
  limits$rsids <- batch
  releases <- list(list(store_id = "s", release_id = "r"))
  kinds <- classify_variants(s$variants)
  requests <- testthat::with_mocked_bindings(
    lookup_requests("api/variants/rsid", "rsids", kinds$rsids, releases, "rsids"),
    job_limits = function(...) limits, .package = "opengwasr")
  rows_of <- split(seq_len(nrow(s$rows)), s$rows$rsid)
  alias_of <- stats::setNames(seq_len(nrow(s$aliases)), s$aliases$identifier)
  replies <- lapply(requests, function(r) {
    asked <- unlist(r$body$rsids)
    list(rows = s$rows[unlist(rows_of[asked], use.names = FALSE), , drop = FALSE], job = list(),
         diagnostics = list(misses = empty_misses(), omitted = 0L, aliases_omitted = 0L,
                            aliases = s$aliases[alias_of[asked[asked %in% names(alias_of)]], , drop = FALSE]))
  })
  testthat::with_mocked_bindings(
    system.time(resolve_variants(list(timeout = 60), kinds, releases))[["elapsed"]],
    run_window = function(...) replies, job_limits = function(...) limits, .package = "opengwasr")
}

test_that("resolution takes time linear in the variants, over many lookup Jobs too", {
  # Timing on GitHub's shared Windows runners is too noisy for a ratio; the structural test below is
  # the guard there.
  skip_on_os("windows")
  resolve_stubbed(200)  # untimed: loads what the first call loads
  small <- resolve_stubbed(2000)
  big <- resolve_stubbed(20000)
  # Ten times the variants (and the Jobs) cost up to about 12 times as much (memory, caches); the
  # original quadratic code costs hundreds, and rebuilding the diagnostics for every Job about 25 to
  # 50 (measured over repeated runs). The absolute budget is measured on a real store (#88's report).
  expect_lt(big, 20 * max(small, 0.01))
})

test_that("the lookup Jobs' diagnostics are collected over all the Jobs at once, not rebuilt for each", {
  # Every rsID a resolution lookup sends is the user's, so collect_diagnostics() is given no per-Job
  # requests: with them it builds a table of every identifier for each Job, quadratic in the Jobs.
  seen <- NULL
  s <- stub_lookup(60)
  testthat::with_mocked_bindings(
    resolve_variants(list(timeout = 60), s$variants, list(list(store_id = "s", release_id = "r"))),
    run_window = function(src, requests, ...) lapply(requests, function(r) list(
      rows = s$rows[s$rows$rsid %in% unlist(r$body$rsids), ], job = list(),
      diagnostics = list(misses = empty_misses(), aliases = empty_aliases(), omitted = 0L, aliases_omitted = 0L))),
    collect_diagnostics = function(results, kinds, releases = NULL, requests = NULL, ...) {
      seen <<- list(requests = requests, jobs = length(results))
      list(misses = empty_misses(), aliases = empty_aliases())
    },
    .package = "opengwasr")
  expect_null(seen$requests)
})
