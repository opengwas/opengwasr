# Local Sources in tests: the example Store Releases bundled with opengwasr, and the skip.
#
# `inst/stores/` holds opengwasdb's 0.4.0 contract bundle (SOURCE there names the commit):
# six Store Releases of one GWAS Store, `contract`, each with Analyses `a`, `b` and `c`. Tests name
# a Store Release by its name below. Their release_id and format_version are written in the tests
# as literals, read from each manifest.json by eye, never through the code under test.
#
# A Local Source holds one Store Release of each GWAS Store, so the tests that federate several
# GWAS Stores read a copy of a release under a store_id of its own (`store_id` below, where it isn't
# `contract`), alone in a GWAS Store directory of its own: the copy's manifest.json differs in that
# one field, which only labels the rows.
# fixtures/parity/generate.py labels the same releases the same way.
#   name       directory  store_id         release_id        format_version
#   dense      dense_c    contract         dense_completed   0.4.0
#   dense-obs  dense_o    contract         dense_observed    0.4.0
#   ragged     ragged_c   contract-ragged  ragged_completed  0.4.0
#   ragged-obs ragged_o   contract-ragged  ragged_observed   0.4.0
#   hyb        hyb_o      contract-hybrid  hybrid_observed   0.4.0
#   hyb-c      hyb_c      contract-hybrid  hybrid_completed  0.4.0
example_layout <- c(dense = "dense_c", `dense-obs` = "dense_o", ragged = "ragged_c", `ragged-obs` = "ragged_o",
                    hyb = "hyb_o", `hyb-c` = "hyb_c")
example_store_ids <- c(dense = "contract", `dense-obs` = "contract", ragged = "contract-ragged",
                       `ragged-obs` = "contract-ragged", hyb = "contract-hybrid", `hyb-c` = "contract-hybrid")

# The directory of each named example Store Release: the bundle's own, or, for one read under a
# store_id of its own, its copy, made once per test process.
example_releases <- local({
  copies <- NULL
  function(...) {
    names <- c(...)
    stopifnot(all(names %in% names(example_layout)))
    bundle <- system.file("stores", package = "opengwasr", mustWork = TRUE)
    relabelled <- example_store_ids[names] != "contract"
    if (any(relabelled) && is.null(copies)) {
      copies <<- tempfile("opengwasr-stores-")
      dir.create(copies)
      for (name in names(example_layout)[example_store_ids != "contract"]) {
        dir <- file.path(copies, name)
        dir.create(dir)
        file.copy(file.path(bundle, example_layout[[name]]), dir, recursive = TRUE)
        set_manifest_field(file.path(dir, example_layout[[name]]), "store_id", "contract", example_store_ids[[name]])
      }
    }
    paths <- ifelse(relabelled, file.path(copies %||% "", names, example_layout[names]),
                    file.path(bundle, example_layout[names]))
    local_path(unname(paths))
  }
})

# Edit one string field of a Store Release's manifest.json, from `from` to `to`, on the JSON text
# so nothing else changes.
set_manifest_field <- function(path, field, from, to) {
  manifest <- file.path(path, "manifest.json")
  text <- readLines(manifest)
  line <- paste0('"', field, '": "', from, '"')
  at <- grep(line, text, fixed = TRUE)
  stopifnot(length(at) == 1)
  text[at] <- sub(line, paste0('"', field, '": "', to, '"'), text[at], fixed = TRUE)
  writeLines(text, manifest)
}

# The GWAS Store directory of each named example Store Release: inst/stores, the bundle's, which
# holds all six, for dense and dense-obs; for a copy, the directory holding that one alone.
example_stores <- function(...) {
  local_path(dirname(example_releases(...)))
}

# A copy of the named example Store Release in a new temporary directory: the copy's path.
copy_release <- function(from, env) {
  dir <- withr::local_tempdir(.local_envir = env)
  file.copy(example_releases(from), dir, recursive = TRUE)
  file.path(dir, basename(example_releases(from)))
}

# The example LD Store bundled with opengwasr, ogquery's contract LD Store (inst/ld/SOURCE).
example_ld_store <- function() local_path(system.file("ld", "ld_store", package = "opengwasr", mustWork = TRUE))

# The example Genotype Store bundled with opengwasr, opengwasdb's contract Genotype Store, with the
# genotypes it pins beside it (inst/ld/SOURCE).
example_genotype_store <- function() local_path(system.file("ld", "genotype_store", package = "opengwasr", mustWork = TRUE))

# The one way tests make a Local Source: over the named example Store Releases (by default dense,
# ragged and hyb, three GWAS Stores; or a parity source set, such as c("dense", "ragged", "hyb-c");
# none, `character()`, for an LD-only one), with `bfile` as its PLINK Reference or `ld` as its LD
# Store if given. Each is opened once per test process and shared by the tests that only read it.
# Call it after skip_if_no_local().
local_source_of <- local({
  opened <- list()
  function(names = c("dense", "ragged", "hyb"), bfile = NULL, ld = NULL) {
    key <- paste(c(names, bfile, ld), collapse = "+")
    gwas <- if (length(names) > 0) example_releases(names)
    if (is.null(opened[[key]])) opened[[key]] <<- og_local(gwas, bfile = bfile, ld = ld)
    opened[[key]]
  }
})

# A Local Source object that was never opened, so no Python: for refusals, which never read it,
# and for tests that mock the Python boundary. `releases` as og_local() keeps them.
unopened_source <- function(releases = data.frame(store_id = "contract", release_id = "dense_completed", format_version = "0.4.0",
                                                  path = "/nowhere", stringsAsFactors = FALSE)) {
  structure(list(releases = releases, handles = new.env()), class = "og_local_source")
}

# A path as og_local() and og_local_check() store and report it: the one place tests normalise a
# path, through the package's own normaliser (whose separators test-local-source.R checks with
# literals), so a test compares like with like on Windows too.
local_path <- function(path) normalise_path(path)

# Skip unless this session can read Store Releases: never on CRAN, and only with a Python the run
# chose itself (`RETICULATE_PYTHON`), so a test never sets one up with uv or touches the network.
# The cheap checks come first: skip_if_not_installed() loads reticulate's namespace, about a second,
# which a run without Python needn't pay to skip.
skip_if_no_local <- function() {
  testthat::skip_on_cran()
  if (!nzchar(Sys.getenv("RETICULATE_PYTHON"))) {
    testthat::skip("RETICULATE_PYTHON isn't set; local tests never set Python up themselves.")
  }
  testthat::skip_if_not_installed("reticulate")
  found <- tryCatch(local_ogquery(), opengwasr_local_unavailable = function(e) NULL)
  if (is.null(found)) testthat::skip("The Python in RETICULATE_PYTHON has no ogquery.")
  invisible(found)
}

# Skip unless this session can also read a Genotype Store: its Python has ogquery's `genotype` extra
# (pgenlib and threadpoolctl), found as ogquery finds it, without importing it.
skip_if_no_genotype <- function() {
  skip_if_no_local()
  util <- reticulate::import("importlib.util")
  have <- !is.null(util$find_spec("pgenlib")) && !is.null(util$find_spec("threadpoolctl"))
  if (!have) testthat::skip("The Python in RETICULATE_PYTHON has no ogquery `genotype` extra.")
}

# A copy of an example Store Release in a temporary directory, its manifest's format_version set to
# `format_version` (the one edit, made on the JSON text so nothing else changes): such as a
# release of format 0.3.0, which opengwasr refuses whatever its files hold.
release_with_format <- function(format_version, from = "dense", env = parent.frame()) {
  path <- copy_release(from, env)
  set_manifest_field(path, "format_version", "0.4.0", format_version)
  path
}

# Run with the Python boundary of R/local-source.R in a clean state, put back afterwards, so a test
# that mocks it neither sees nor leaves a Python another test found.
local_fresh_python <- function(env = parent.frame()) {
  saved <- as.list(local_state, all.names = TRUE)
  rm(list = ls(local_state, all.names = TRUE), envir = local_state)
  withr::defer({
    rm(list = ls(local_state, all.names = TRUE), envir = local_state)
    list2env(saved, envir = local_state)
  }, envir = env)
}

# A condition shaped as reticulate raises a Python exception: its classes are the exception's
# (`classes`, most specific first, such as "python.builtin.ModuleNotFoundError").
python_error <- function(classes, message) {
  structure(class = c(classes, "python.builtin.Exception", "error", "condition"),
            list(message = message, call = NULL))
}

# The Python boundary mocked at its primitives, with none of reticulate's settings set, so a test
# drives the rule above it with `withr::local_envvar()`: whether Python has started, reticulate's
# config of it (or an error, when no Python starts), what the Python in use has of ogquery
# (`ogquery`: whether it is installed, its version, whether it has `ogquery.release`, and whether
# the Python has pip; an error, when `import` is one, as when no Python starts), and what importing
# ogquery gives (or an error). Returns an environment counting the calls of py_require()
# (`required`) and holding the requirements each was given (`packages`).
mock_python <- function(started = FALSE,
                        config = list(python = "/opt/py/bin/python", forced = "PATH", ephemeral = FALSE),
                        import = list(), ogquery = list(installed = TRUE, version = "0.24.0", release = TRUE, pip = TRUE),
                        env = parent.frame()) {
  local_fresh_python(env)
  withr::local_envvar(c(RETICULATE_PYTHON = NA, RETICULATE_PYTHON_ENV = NA, VIRTUAL_ENV = NA,
                        RETICULATE_USE_MANAGED_VENV = NA), .local_envir = env)
  calls <- new.env()
  calls$required <- 0
  calls$packages <- character()
  testthat::local_mocked_bindings(
    local_reticulate_installed = function() TRUE,
    local_py_started = function() started,
    local_py_config = function() if (inherits(config, "condition")) stop(config) else config,
    local_py_require = function(packages) {
      calls$required <- calls$required + 1
      calls$packages <- c(calls$packages, packages)
    },
    local_find_ogquery = function() if (inherits(import, "condition")) stop(import) else ogquery,
    local_import_ogquery = function() if (inherits(import, "condition")) stop(import) else import,
    local_ogquery_reads = function(modules) c("0.3", "0.4"),
    .env = env
  )
  calls
}

# reticulate's config of its automatic environment, as reticulate 1.47 reports it.
automatic_python <- list(python = "/home/me/.cache/R/reticulate/uv/env/bin/python", forced = "py_require()",
                         ephemeral = TRUE)

# A copy of an example Store Release in a temporary directory, its analyses.tsv edited by
# `edit(table)` (a data frame of text, every cell as written; "" for none), written back as the
# same tab-separated text.
release_with_analyses <- function(edit, from = "dense", env = parent.frame()) {
  path <- copy_release(from, env)
  file <- file.path(path, "analyses.tsv")
  table <- utils::read.delim(file, colClasses = "character", na.strings = character(), check.names = FALSE,
                             quote = "")
  utils::write.table(edit(table), file, sep = "\t", quote = FALSE, row.names = FALSE, na = "")
  path
}

# A copy of an example Store Release in a temporary directory, without the file or directory at
# `drop` (relative to the release).
release_without <- function(drop, from = "ragged", env = parent.frame()) {
  path <- copy_release(from, env)
  stopifnot(file.exists(file.path(path, drop)))
  unlink(file.path(path, drop), recursive = TRUE)
  path
}
