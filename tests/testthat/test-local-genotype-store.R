# A downloaded Genotype Store on a Local Source (#60, ADR 0006): `og_local(gwas, ld = path)` and
# `og_local(ld = path)` with a Genotype Store, whose kind its root says (ogquery's `open_kind`). It
# is answered as an LD Store is (test-local-ld-store.R), by ogquery's LD operations
# (`ogquery.ld.operations`), which compute its LD from the genotypes it pins. The fixture is
# opengwasdb's contract Genotype Store (inst/ld/SOURCE): chromosomes 1, 2, X and MT, MT read from
# its own sample mask of 150 people, so its `t_far` is its own. Expected values are literals read
# from ogquery directly (`ogquery.ld.open(path)`, then `ogquery.ld.operations`' `validate`,
# `resolve` and `answer`), never through opengwasr.

withr::local_options(opengwasr.progress = FALSE)

bmi <- "contract:a"
t_far <- 0.10472361809045226     # the autosomes' and X's `t_far` (provenance `chromosomes`)
t_far_mt <- 0.13986577181208054  # MT's, from its own sample mask
label <- "store-reader-contract-EUR"

with_geno <- function() local_source_of("dense", ld = example_genotype_store())
geno_only <- function() local_source_of(character(), ld = example_genotype_store())

test_that("og_local(ld = ) opens a Genotype Store, its kind and each chromosome's t_far ogquery's", {
  skip_if_no_genotype()
  ld <- og_ld_resource(with_geno())
  expect_s3_class(ld, "og_local_ld_store")
  expect_identical(ld$kind, "genotype_store")
  expect_identical(ld$path, example_genotype_store())
  expect_identical(ld$label, label)
  expect_identical(ld$ld_id, NA_character_)
  expect_identical(ld$ancestry, "EUR")
  expect_identical(ld$t_far, t_far)
  expect_identical(ld$t_far_by_chromosome, c(`1` = t_far, `2` = t_far, X = t_far, MT = t_far_mt))
  expect_identical(ld[c("t_partner", "near_bp", "far_bp")], list(t_partner = 0.01, near_bp = 3e6, far_bp = 1e7))
  expect_true(paste0("\u2022 LD resource: Genotype Store ", example_genotype_store()) %in% format(with_geno()))
  expect_true(paste0("Genotype Store: ", example_genotype_store()) %in% format(og_local_check(geno_only())))
  expect_identical(og_ld_resource(geno_only()), ld)
  # An LD Store is still one.
  expect_identical(og_ld_resource(og_local(ld = example_ld_store()))$kind, "ld_store")
})

test_that("a root that names itself a Genotype Store but can't be read is no LD resource", {
  skip_if_no_genotype()
  geno <- withr::local_tempdir()
  writeLines('{"attributes":{"genotype_store":{}},"node_type":"group","zarr_format":3}', file.path(geno, "zarr.json"))
  e <- expect_error(og_local(example_releases("dense"), ld = geno), class = "opengwasr_argument")
  expect_identical(e$arg, "ld")
})

test_that("the four LD verbs answer from the Genotype Store, MT included, with and without Store Releases", {
  skip_if_no_genotype()
  four <- c("1:621022:G:A", "1:619020:A:G", "X:96827:C:T", "X:97828:A:C")
  # ogquery: operations matrix(four) and matrix(MT:5005:T:C, MT:6006:G:T), their `r`.
  r <- 0.5538160469667319
  rx <- 0.7279843444227005
  rmt <- 0.6536203522504892
  expected <- matrix(c(1, r, NA, NA, r, 1, NA, NA, NA, NA, 1, rx, NA, NA, rx, 1), 4, dimnames = list(four, four))
  mt <- c("MT:5005:T:C", "MT:6006:G:T")
  for (src in list(with_geno(), geno_only())) {
    m <- og_ld_matrix(src, four)
    expect_equal(unclass(m)[, ], expected, tolerance = 1e-15)
    expect_identical(og_provenance(m)[c("ld", "ld_choice", "ld_from")], list(ld = label, ld_choice = "user", ld_from = "source"))
    expect_equal(unclass(og_ld_matrix(src, mt))[, ], matrix(c(1, rmt, rmt, 1), 2, dimnames = list(mt, mt)), tolerance = 1e-15)
    # ogquery: operations proxies(["MT:5005:T:C"], r2 = 0.5, kb = 10).
    px <- og_ld_proxies(src, "MT:5005:T:C", r2 = 0.5, kb = 10)
    attr(px, "og_provenance") <- NULL
    expect_identical(px, data.frame(query = "MT:5005:T:C", proxy = c("MT:7257:T:C", "MT:3003:C:T"),
                                    r = c(0.7455968688845401, 0.7201565557729941),
                                    r2 = c(0.5559146908904301, 0.5186254648228216), distance = c(2252L, 2002L)))
    # 1:660561:T:A is at a multi-allelic site, which the Genotype Store doesn't hold.
    expect_identical(og_ld_reflookup(src, c("MT:5005:T:C", "1:660561:T:A"))$present, c(TRUE, FALSE))
  }
  # rsIDs are looked up in the Source's Store Releases, as for an LD Store: rs10020 is 1:619020:A:G.
  expect_equal(unclass(og_ld_matrix(with_geno(), c("rs10020", "1:621022:G:A")))[1, 2], r, tolerance = 1e-15)
  # An LD-only one has nothing to look an rsID up in, and says what it was made with.
  e <- expect_error(og_ld_matrix(geno_only(), c("rs10020", "1:621022:G:A")), class = "opengwasr_gwas_store_required")
  expect_match(conditionMessage(e), "made with only a Genotype Store (`og_local(ld = )`)", fixed = TRUE)
})

test_that("og_clump() clumps each variant at its own chromosome's t_far, in one request with r2 left to ogquery", {
  skip_if_no_genotype()
  hits <- og_tophits(with_geno(), bmi, clump = FALSE)
  expect_equal(nrow(hits), 8)
  # Sent as one request, whatever the chromosomes, its r2 unset (None): ogquery gives each
  # chromosome its own t_far (ogquery#60). Nothing is split by chromosome in R.
  bodies <- list()
  real <- local_request
  local_mocked_bindings(local_request = function(src, path, body, ...) {
    if (identical(path, "api/ld/clump")) bodies[[length(bodies) + 1]] <<- body
    real(src, path, body, ...)
  })
  # ogquery: operations clump() of the seven held, by |z|, r2 and kb unset.
  for (case in list(list(src = with_geno(), data = hits), list(src = geno_only(), data = hits[c("id", "cpra", "z")]))) {
    bodies <- list()
    w <- expect_warning(clumped <- og_clump(case$src, case$data), class = "opengwasr_ld_absent_variants")
    expect_identical(w$ids, "1:660561:T:A")
    expect_length(bodies, 1)
    expect_null(bodies[[1]]$r2)
    expect_identical(clumped$cpra, c("1:619020:A:G", "MT:5005:T:C", "X:96827:C:T", "1:664065:T:C"))
    expect_identical(clumped$clump_size, c(2L, 2L, 2L, 1L))
    expect_identical(clumped$clump_r2, c(t_far, t_far_mt, t_far, t_far))
    expect_identical(clumped$clump_kb, rep(8000, 4))
    expect_identical(unique(clumped$clump_ld), label)
    clump <- og_provenance(clumped)$clump
    expect_identical(clump$r2_source, "default")
    expect_identical(clump$r2_by_chromosome[[1]], c(`1` = t_far, MT = t_far_mt, X = t_far))
  }
  # An r2 at least every chromosome's t_far is used as given.
  given <- suppressWarnings(og_clump(geno_only(), hits[c("id", "cpra", "z")], r2 = 0.14, kb = 3000))
  expect_identical(unique(given$clump_r2), 0.14)
  expect_identical(given$clump_size, c(2L, 2L, 2L, 1L))
})

test_that("an r2 below one chromosome's t_far is refused with that chromosome's limits", {
  skip_if_no_genotype()
  hits <- og_tophits(with_geno(), bmi, clump = FALSE)
  # 0.12 is above the autosomes' t_far, and below MT's: refused, never clumped approximately.
  e <- expect_error(suppressWarnings(og_clump(with_geno(), hits, r2 = 0.12, kb = 8000)), class = "opengwasr_ld_refusal")
  expect_identical(e$reason, "threshold_below_t_far")
  expect_identical(e$api_error, "ld_refusal")
  expect_identical(e[c("store", "kind", "chromosome", "t_far")],
                   list(store = label, kind = "genotype_store", chromosome = "MT", t_far = t_far_mt))
  expect_identical(conditionMessage(e), paste0(
    "chromosome MT, read from its own sample mask: r2=0.12 is below t_far=0.13986577181208054: beyond ",
    "3,000,000 bp the store holds only the Bound r\u00b2 < t_far for unstored pairs, which does not decide ",
    "r\u0302\u00b2 \u2265 r2"))
  # Without MT, 0.12 is answered.
  autosomal <- hits[!startsWith(hits$cpra, "MT:"), ]
  expect_identical(unique(suppressWarnings(og_clump(with_geno(), autosomal, r2 = 0.12, kb = 8000))$clump_r2), 0.12)
  # Below every chromosome's, the refusal names the store's t_far.
  e <- expect_error(og_ld_proxies(geno_only(), "1:619020:A:G", r2 = 0.05, kb = 10000), class = "opengwasr_ld_refusal")
  expect_identical(e$reason, "threshold_below_t_far")
  expect_identical(e$t_far, t_far)
})

test_that("a Source restored from disk opens its Genotype Store again", {
  skip_if_no_genotype()
  saved <- withr::local_tempfile(fileext = ".rds")
  saveRDS(geno_only(), saved)
  restored <- readRDS(saved)
  expect_identical(og_ld_reflookup(restored, "MT:5005:T:C")$present, TRUE)
})

test_that("og_tophits() clumps with a local Genotype Store through ogquery.clumped", {
  skip_if_no_genotype()
  # The Store Release's Clumps were made with this panel's Genotype Store at each chromosome's t_far,
  # so ogquery reads them for the default request, and clumps any other on the fly.
  top <- suppressWarnings(og_tophits(with_geno(), bmi))
  expect_identical(og_provenance(top)$clump$ld, label)
  fly <- suppressWarnings(og_tophits(with_geno(), bmi, r2 = 0.2, kb = 3000))
  expect_identical(og_provenance(fly)$clump$clumps, "computed")
  expect_identical(unique(fly$clump_r2), 0.2)
})

# The `genotype` extra -------------------------------------------------------------------------
# Asked for when a Genotype Store is first used, and never before: the Python boundary mocked, so
# the rule is tested whatever Python this run has (helper-local.R mock_python()).

# What ogquery 0.23.2's metadata says its `genotype` extra installs (`Requires-Dist`, `extra == "genotype"`).
genotype_packages <- c("pgenlib>=0.94", "threadpoolctl>=3.5")

local_ld_boundary <- function(kind, chosen_by, open = NULL, pip = TRUE, satisfied = c(FALSE, FALSE),
                              env = parent.frame()) {
  calls <- mock_python(config = automatic_python, env = env)
  python <- "/home/me/venvs/og/bin/python"
  opened <- list(store = NULL, facts = list(label = label, kind = kind), api_facts = list())
  testthat::local_mocked_bindings(
    local_ogquery_ld = function(call) list(info = list(python = python, chosen_by = chosen_by, ogquery = "0.24.0", pip = pip)),
    local_ld_kind = function(ogquery, path) kind,
    local_genotype_requirements = function(ogquery) list(requirement = genotype_packages, satisfied = satisfied),
    local_ld_open = function(ogquery, path) if (is.null(open)) opened else stop(open),
    .env = env
  )
  calls
}

missing_extra <- python_error(c("ogquery.opening.GenotypeExtraMissing", "python.builtin.ImportError"),
                              "/x is a Genotype Store, and reading one needs pgenlib and threadpoolctl")

test_that("nothing asks for the genotype extra but a Genotype Store, and the automatic Python is asked once", {
  path <- example_ld_store()
  # An LD Store, in reticulate's automatic Python: ogquery only, never the extra.
  calls <- local_ld_boundary("ld_store", "automatic")
  local_ld_store(path)
  expect_false(genotype_requirement %in% calls$packages)
  # A Genotype Store there: the extra's packages, as ogquery's metadata names them, declared with
  # py_require() on first use as new requirements (reticulate refuses `ogquery[genotype]` once
  # Python has started with `ogquery`), and only once a session.
  calls <- local_ld_boundary("genotype_store", "automatic")
  local_ld_store(path)
  local_ld_store(path)
  expect_identical(calls$packages, genotype_packages)
  expect_false(any(grepl("^ogquery", calls$packages)))
  # Declared, but the Genotype Store still refused: not recorded, so the next use asks again.
  calls <- local_ld_boundary("genotype_store", "automatic", open = missing_extra)
  expect_error(local_ld_store(path), class = "opengwasr_local_unavailable")
  expect_error(local_ld_store(path), class = "opengwasr_local_unavailable")
  expect_identical(calls$required, 2)
  # Only what the running Python doesn't already satisfy is declared: reticulate refuses a batch
  # that changes any declaration already made (`threadpoolctl` to `threadpoolctl>=3.5`), pgenlib with it.
  calls <- local_ld_boundary("genotype_store", "automatic", satisfied = c(FALSE, TRUE))
  local_ld_store(path)
  expect_identical(calls$packages, "pgenlib>=0.94")
  # All of it satisfied: nothing declared, the Genotype Store just opened.
  calls <- local_ld_boundary("genotype_store", "automatic", satisfied = c(TRUE, TRUE))
  expect_s3_class(local_ld_store(path), "og_local_ld_store")
  expect_identical(calls$required, 0)
  # A Python the user chose is never changed.
  calls <- local_ld_boundary("genotype_store", "RETICULATE_PYTHON")
  local_ld_store(path)
  expect_identical(calls$required, 0)
})

test_that("a Genotype Store in a Python without the genotype extra is refused with the command that installs it", {
  path <- example_ld_store()
  local_ld_boundary("genotype_store", "RETICULATE_PYTHON", open = missing_extra)
  e <- expect_error(local_ld_store(path), class = "opengwasr_local_unavailable")
  expect_identical(e$need, "genotype_extra")
  expect_identical(e$chosen_by, "RETICULATE_PYTHON")
  expect_identical(e$python, "/home/me/venvs/og/bin/python")
  expect_identical(e$install, '/home/me/venvs/og/bin/python -m pip install "ogquery[genotype]>=0.24,<0.25"')
  expect_identical(e$required, ">=0.24,<0.25")
  expect_match(conditionMessage(e), "Reading a Genotype Store needs ogquery's `genotype` extra", fixed = TRUE)
  # A Python without pip: uv installs into it.
  local_ld_boundary("genotype_store", "VIRTUAL_ENV", open = missing_extra, pip = FALSE)
  e <- expect_error(local_ld_store(path), class = "opengwasr_local_unavailable")
  expect_identical(e$install, 'uv pip install --python /home/me/venvs/og/bin/python "ogquery[genotype]>=0.24,<0.25"')
  # reticulate's automatic Python, where py_require() couldn't add it (offline): the same class, with
  # what reticulate said, and the py_require() call that declares the packages before Python starts.
  calls <- local_ld_boundary("genotype_store", "automatic", open = missing_extra)
  testthat::local_mocked_bindings(local_py_require = function(packages) warning("uv: no network"))
  e <- expect_error(local_ld_store(path), class = "opengwasr_local_unavailable")
  expect_identical(e$need, "genotype_extra")
  expect_identical(e$install, 'reticulate::py_require(c("pgenlib>=0.94", "threadpoolctl>=3.5"))')
  expect_match(conditionMessage(e), "couldn't add pgenlib>=0.94 and threadpoolctl>=3.5", fixed = TRUE)
  expect_match(conditionMessage(e), "uv: no network", fixed = TRUE)
  expect_no_match(conditionMessage(e), "ogquery[genotype]", fixed = TRUE)
})

test_that("the genotype extra's requirements are read from ogquery's metadata, each checked against the running Python", {
  skip_if_no_local()
  util <- reticulate::import("importlib.util")
  found <- vapply(c("pgenlib", "threadpoolctl"), function(m) !is.null(util$find_spec(m)), NA, USE.NAMES = FALSE)
  expect_identical(local_genotype_requirements(local_ogquery_ld()),
                   list(requirement = genotype_packages, satisfied = found))
})

# reticulate's automatic Python, for real, in a fresh R process (RETICULATE_PYTHON=managed): the kind
# is read with plain ogquery, so the extra is added to a Python already running. Needs uv and the
# internet, as the automatic Python itself does, so it runs only when asked for
# (OPENGWASR_TEST_MANAGED_PYTHON=true), checked before anything looks for either.
test_that("reticulate's automatic Python reads a Genotype Store first, after a Store Release, and after one of its packages", {
  skip_if_not(identical(Sys.getenv("OPENGWASR_TEST_MANAGED_PYTHON"), "true"),
              "reticulate's automatic Python needs the internet: set OPENGWASR_TEST_MANAGED_PYTHON=true to test it")
  skip_on_cran()
  skip_if_not_installed("callr")
  skip_if_not_installed("reticulate", "1.41")
  skip_if(is.null(tryCatch(reticulate:::uv_binary(bootstrap_install = FALSE), error = function(e) NULL)), "no uv")
  online <- tryCatch({ con <- url("https://pypi.org/simple/pgenlib/"); open(con); close(con); TRUE },
                     error = function(e) FALSE, warning = function(w) FALSE)
  skip_if_not(online, "no internet")
  run_managed <- function(release_first, declared = NULL) {
    callr::r(function(path, geno, release, release_first, declared) {
      if (file.exists(file.path(path, "R", "local-source.R"))) {
        getExportedValue("pkgload", "load_all")(path, helpers = FALSE, quiet = TRUE)
      } else {
        library(opengwasr, lib.loc = dirname(path))
      }
      options(opengwasr.progress = FALSE)
      if (!is.null(declared)) reticulate::py_require(declared)
      if (release_first) og_tophits(og_local(release), "contract:a", clump = FALSE)
      m <- og_ld_matrix(og_local(ld = geno), c("MT:5005:T:C", "MT:6006:G:T"))
      unclass(m)[1, 2]
    }, args = list(getNamespaceInfo("opengwasr", "path"), example_genotype_store(), example_releases("dense"),
                   release_first, declared),
    env = c(callr::rcmd_safe_env(), RETICULATE_PYTHON = "managed"))
  }
  expect_equal(run_managed(FALSE), 0.6536203522504892, tolerance = 1e-15)
  expect_equal(run_managed(TRUE), 0.6536203522504892, tolerance = 1e-15)
  # One of the extra's packages declared already, without a version: it isn't declared again.
  expect_equal(run_managed(TRUE, declared = "threadpoolctl"), 0.6536203522504892, tolerance = 1e-15)
})

# The same through real Pythons, each in a fresh R process: the package as this run has it.
run_fresh <- function(python, lines) {
  path <- getNamespaceInfo("opengwasr", "path")
  load <- if (file.exists(file.path(path, "R", "local-source.R"))) {
    sprintf("pkgload::load_all(%s, helpers = FALSE, quiet = TRUE)", deparse(path))
  } else {
    sprintf("library(opengwasr, lib.loc = %s)", deparse(dirname(path)))
  }
  script <- withr::local_tempfile(fileext = ".R")
  writeLines(c(load, "options(opengwasr.progress = FALSE)", lines), script)
  withr::with_envvar(c(RETICULATE_PYTHON = python),
                     system2(file.path(R.home("bin"), "Rscript"), script, stdout = TRUE, stderr = FALSE))
}

test_that("an LD Store never imports the genotype extra's modules", {
  skip_if_no_local()
  util <- reticulate::import("importlib.util")
  extra <- !is.null(util$find_spec("pgenlib")) && !is.null(util$find_spec("threadpoolctl"))
  out <- run_fresh(Sys.getenv("RETICULATE_PYTHON"), c(
    sprintf("src <- og_local(ld = %s)", deparse(example_ld_store())),
    "m <- og_ld_matrix(src, c('1:619020:A:G', '1:621022:G:A'))",
    "cl <- og_clump(src, data.frame(id = 'contract:a', cpra = c('1:619020:A:G', '1:621022:G:A'), z = c(9, 8)))",
    "modules <- names(reticulate::import('sys')$modules)",
    "cat(any(c('pgenlib', 'threadpoolctl', 'ogquery.ld.genotypes') %in% modules), sep = '\\n')",
    # Where the extra is there, a Genotype Store's first use imports it.
    if (extra) c(sprintf("geno <- og_local(ld = %s)", deparse(example_genotype_store())),
                 "m <- og_ld_matrix(geno, c('MT:5005:T:C', 'MT:6006:G:T'))",
                 "cat('pgenlib' %in% names(reticulate::import('sys')$modules), sep = '\\n')")
  ))
  expect_identical(utils::tail(out, if (extra) 2 else 1), if (extra) c("FALSE", "TRUE") else "FALSE")
})

# A Python with ogquery but not its genotype extra: the executable OPENGWASR_PLAIN_PYTHON names, else none
# (never the run's own Python). CI's Windows job sets it to its own, which has no pgenlib wheel.
plain_python <- function() {
  named <- Sys.getenv("OPENGWASR_PLAIN_PYTHON")
  if (nzchar(named) && file.exists(named) && !dir.exists(named) && file.access(named, 1) == 0) named
}

test_that("OPENGWASR_PLAIN_PYTHON must name an executable file: a directory, or nothing, is no Python", {
  withr::local_envvar(OPENGWASR_PLAIN_PYTHON = withr::local_tempdir())
  expect_null(plain_python())
  withr::local_envvar(OPENGWASR_PLAIN_PYTHON = file.path(withr::local_tempdir(), "nope"))
  expect_null(plain_python())
  withr::local_envvar(OPENGWASR_PLAIN_PYTHON = NA)
  expect_null(plain_python())
})

test_that("in a real Python with plain ogquery, a Genotype Store is refused by class, and an LD Store still read", {
  skip_if_no_local()
  plain <- plain_python()
  skip_if(is.null(plain), "set OPENGWASR_PLAIN_PYTHON to a Python with ogquery but not its genotype extra")
  out <- run_fresh(plain, c(
    sprintf("e <- tryCatch(og_local(ld = %s), error = identity)", deparse(example_genotype_store())),
    sprintf("ld <- og_local(ld = %s)", deparse(example_ld_store())),
    "cat(class(e)[[1]], e$need, e$chosen_by, e$install, og_ld_resource(ld)$kind, sep = '\\n')"
  ))
  # The Python's path may be spelt with either separator on Windows (as given, or as Python reports it).
  slashes <- function(x) gsub("\\\\", "/", x)
  expect_identical(slashes(utils::tail(out, 5)), slashes(c(
    "opengwasr_local_unavailable", "genotype_extra", "RETICULATE_PYTHON",
    ogquery_install(plain, NULL, genotype_requirement), "ld_store")))
})
