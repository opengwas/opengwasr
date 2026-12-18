# Running each acceptance test against both Data APIs.
#
# `test_api()` runs its code against the fake always, and against a real API too when `.Renviron`
# provides OPENGWAS_URL and a key, and the run is not CRAN or CI: the dev Data API with
# OPENGWAS_DEV_KEY, or the OpenGWAS Gateway with OPENGWAS_JWT alone (OPENGWAS_URL naming the
# Gateway's URL, such as https://api.opengwas.io/ogdb). OPENGWAS_URL must be given either way, so a
# user's own token never sends a test run to the Gateway unasked. Inside the code, `src` is the
# Source and `backend` is "fake" or "live". Error paths a real API can't produce on demand use
# `live = FALSE`.

live_available <- function() {
  nzchar(Sys.getenv("OPENGWAS_URL")) && any(nzchar(Sys.getenv(c("OPENGWAS_DEV_KEY", "OPENGWAS_JWT")))) &&
    identical(Sys.getenv("NOT_CRAN"), "true") && !nzchar(Sys.getenv("CI"))
}

test_api <- function(desc, code, live = TRUE) {
  code <- substitute(code)
  env <- parent.frame()
  run <- function(backend) {
    testthat::test_that(paste0(desc, " [", backend, "]"), {
      if (backend == "live") testthat::skip_on_cran()
      src <- if (backend == "fake") fake_source(get("fake", envir = env)) else og_api()
      eval(code, list(src = src, backend = backend), env)
    })
  }
  run("fake")
  if (live && live_available()) run("live")
  invisible()
}

# What observed_only does, as a live run can assert it whatever the dev Data API holds today: the
# observed rows are exactly the unfiltered rows whose status is "observed" (same Analysis and CPRA).
# The data itself (which rows are Imputed) is the fake's to assert.
expect_observed_subset <- function(observed, all) {
  testthat::expect_true(all(observed$association_status == "observed"))
  keys <- function(x) paste(x$id, x$cpra)
  testthat::expect_setequal(keys(observed), keys(all[all$association_status == "observed", , drop = FALSE]))
  testthat::expect_equal(nrow(observed), sum(all$association_status == "observed"))
}
