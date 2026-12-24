#' Start the fake OpenGWAS Data API, for tests
#'
#' A testing helper, for a package that calls opengwasr (TwoSampleMR, say). It starts a fake of
#' the OpenGWAS Data API that opengwasr installs (`system.file("fake-api", package = "opengwasr")`),
#' so API code can be tested offline against one definition of the API. The fake serves real
#' Analysis rows recorded from the dev API and answers errors with the API's real bodies; it
#' checks each request against the API's OpenAPI document. It is a fake: it answers what was
#' recorded, not whatever the real API would. See `vignette("testing-against-the-fake-api")`.
#'
#' The fake is served by webfakes from a second R process, over a socket on 127.0.0.1, and stops
#' when `env` finishes. It needs the suggested packages webfakes, callr and withr; nothing else
#' in opengwasr loads them, and a missing one is refused with an `opengwasr_fake_api_missing_package`
#' error that names it.
#'
#' @param ... Passed to the fake's world: `n_synthetic`, how many synthetic Analyses to add to the
#'   recorded ones (default 1001; `n_synthetic = 1` is quick).
#' @param parity_dir A directory holding the parity answers (`answers.json`), or `NULL`. Only
#'   opengwasr's own tests use it.
#' @param env The environment whose end stops the fake. The default is the calling frame, as in
#'   withr's `local_*()` functions. In a test file, pass `testthat::teardown_env()` to start it
#'   once for the file.
#' @return A list: `url()`, the URL to give [og_api()] as `url`; `key`, a placeholder developer key
#'   the fake accepts (`OPENGWAS_DEV_KEY`); and `process`, the webfakes process.
#' @export
#' @examplesIf requireNamespace("webfakes", quietly = TRUE) && requireNamespace("callr", quietly = TRUE) && requireNamespace("withr", quietly = TRUE)
#' local({
#'   fake <- og_fake_api(n_synthetic = 1)
#'   src <- withr::with_envvar(
#'     c(OPENGWAS_DEV_KEY = fake$key, OPENGWAS_DEV_USER = NA, OPENGWAS_JWT = NA),
#'     og_api(url = fake$url())
#'   )
#'   head(og_analyses(src), 3)
#' })
og_fake_api <- function(..., parity_dir = NULL, env = parent.frame()) {
  for (package in c("webfakes", "callr", "withr")) fake_api_needs(package)
  server <- fake_server_env()
  app <- server$fake_api(server$fake_world(..., parity_dir = parity_dir))
  process <- webfakes::local_app_process(app, .local_envir = env)
  list(url = function(path = "/") process$url(path), key = server$fake_key, process = process)
}

fake_api_needs <- function(package) {
  if (!requireNamespace(package, quietly = TRUE)) {
    cli::cli_abort(c(
      "The fake Data API needs the {.pkg {package}} package.",
      i = "Install it with {.code install.packages(\"{package}\")}."
    ), class = "opengwasr_fake_api_missing_package", package = package)
  }
}

# The fake's server code, sourced from the installed inst/fake-api into a plain environment whose
# parent is the global environment: webfakes serialises the app's handlers into a second process,
# and an environment chain through a package namespace can't be loaded there. Sourced once.
fake_server_env <- function() {
  if (is.null(fake_state$server)) {
    dir <- system.file("fake-api", package = "opengwasr")
    if (!nzchar(dir)) {
      cli::cli_abort("opengwasr's {.path fake-api} directory is not installed.",
                     class = "opengwasr_fake_api_missing")
    }
    for (package in c("jsonlite", "rlang")) fake_api_needs(package)
    server <- new.env(parent = globalenv())
    server$fixture_dir <- normalizePath(dir)
    sys.source(file.path(dir, "fake-server.R"), server)
    fake_state$server <- server
  }
  fake_state$server
}

fake_state <- new.env()
