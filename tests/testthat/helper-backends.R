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
      # A file's `rel` pins the fake's Store Release; a live run pins the one the API serves.
      bound <- list(src = src, backend = backend, served = function(pins) served_pins(pins, backend))
      if (exists("rel", envir = env, inherits = FALSE)) bound$rel <- served_pins(get("rel", envir = env), backend)
      eval(code, bound, env)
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

# Pins of the fake's Store Releases (`"<store>/<release>"`, or the API's `list(store_id, release_id)`
# form), as a live run asks for them: each GWAS Store's release becomes the one the dev Data API
# serves (`/api/batches`), so a live test reads today's release instead of failing on a pin the API
# no longer serves. The fake's are returned unchanged.
served_pins <- function(pins, backend) {
  if (backend != "live" || is.null(pins)) return(pins)
  served <- live_served_releases()
  if (is.list(pins)) {
    return(lapply(pins, function(p) { p$release_id <- served[[p$store_id]] %||% p$release_id; p }))
  }
  store <- sub("/.*$", "", pins)
  ifelse(grepl("/", pins, fixed = TRUE) & store %in% names(served),
         paste0(store, "/", unlist(served[store])), pins)
}

# The Store Releases the dev Data API serves (`/api/batches`), read once per test run.
live_batches <- local({
  batches <- NULL
  function() {
    if (is.null(batches)) {
      source(testthat::test_path("raw-api.R"), local = TRUE)
      live <- live_credentials()
      batches <<- raw_api(live$url, live$key, "api/batches")$batches
    }
    batches
  }
})

# The release the dev Data API serves for each GWAS Store.
live_served_releases <- function() {
  batches <- live_batches()
  stats::setNames(lapply(batches, `[[`, "release_id"), vapply(batches, `[[`, "", "store_id"))
}

# Skips a live test that needs a capability (a key of `carries` in `/api/batches`, such as
# `stored_clumps`) when the release the dev Data API serves for `store` doesn't carry it, naming
# both. The fake's releases carry what its tests need.
skip_unless_carries <- function(backend, capability, store = "OGS-00011") {
  if (backend != "live") return(invisible())
  batch <- Filter(function(b) identical(b$store_id, store), live_batches())
  if (length(batch) == 0 || is.null(batch[[1]]$carries[[capability]])) {
    release <- if (length(batch) > 0) batch[[1]]$release_id else "no release"
    testthat::skip(paste0("the dev Data API serves ", store, " as ", release, ", which doesn't carry `",
                          capability, "`; #66"))
  }
}
