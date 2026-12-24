# og_fake_api(): the starter downstream packages use, run the way they would: from a temporary
# working directory, with only what the installed package provides, never `tests/` paths.

test_that("the fake ships in the package", {
  dir <- system.file("fake-api", package = "opengwasr")
  expect_true(nzchar(dir))
  expect_true(all(file.exists(file.path(dir, c("fake-server.R", "world.json",
    "errors.json", "openapi.json", "shapes.json", "align-table.csv", "align-expected.csv")))))
})

test_that("og_fake_api() starts the fake from a temp dir and answers an og_api() query", {
  skip_on_cran()
  withr::local_dir(withr::local_tempdir())
  fake <- og_fake_api(n_synthetic = 1)
  expect_match(fake$url(), "^http://127\\.0\\.0\\.1:")
  expect_type(fake$key, "character")
  src <- withr::with_envvar(
    c(OPENGWAS_DEV_KEY = fake$key, OPENGWAS_DEV_USER = NA, OPENGWAS_JWT = NA),
    og_api(url = fake$url())
  )
  analyses <- og_analyses(src)
  expect_s3_class(analyses, "data.frame")
  expect_gt(nrow(analyses), 0)
})

test_that("og_fake_api() stops the fake when `env` ends", {
  skip_on_cran()
  process <- local({
    fake <- og_fake_api(n_synthetic = 1, env = environment())
    fake$url()
    expect_equal(fake$process$get_state(), "live")
    fake$process
  })
  expect_equal(process$get_state(), "not running")
})

test_that("a missing server package is refused with a classed condition naming it, for each", {
  for (missing in c("webfakes", "callr", "withr")) {
    local_mocked_bindings(requireNamespace = function(package, ...) !identical(package, missing), .package = "base")
    e <- expect_error(og_fake_api(env = environment()), class = "opengwasr_fake_api_missing_package")
    expect_equal(e$package, missing)
    expect_match(conditionMessage(e), missing)
  }
})

test_that("a proxy in the environment is bypassed for the fake, and NO_PROXY is restored", {
  skip_on_cran()
  # On Windows NO_PROXY and no_proxy are one variable (names there ignore case).
  windows <- .Platform$OS.type == "windows"
  withr::local_envvar(c(http_proxy = "http://127.0.0.1:9", HTTP_PROXY = "http://127.0.0.1:9"))
  withr::local_envvar(if (windows) c(NO_PROXY = "example.org") else c(NO_PROXY = "example.org", no_proxy = NA))
  local({
    fake <- og_fake_api(n_synthetic = 1, env = environment())
    expect_equal(Sys.getenv("NO_PROXY"), "example.org,127.0.0.1,localhost")
    if (!windows) expect_equal(Sys.getenv("no_proxy"), "127.0.0.1,localhost")
    src <- withr::with_envvar(c(OPENGWAS_DEV_KEY = fake$key, OPENGWAS_DEV_USER = NA, OPENGWAS_JWT = NA),
                              og_api(url = fake$url()))
    expect_gt(nrow(og_analyses(src)), 0)
  })
  expect_equal(Sys.getenv("NO_PROXY"), "example.org")
  if (!windows) expect_false(nzchar(Sys.getenv("no_proxy")))
})
