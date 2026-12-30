# What an effect describes: the label columns on every Association row and in og_analyses(), and the
# one message when an answer mixes scales, units or effect types (vignette("opengwasr"), "What an
# effect describes"). Labels are written into a copy of a bundled Store Release's analyses.tsv.

real_scope <- getFromNamespace("query_scope", "opengwasr")

labelled <- function(env = parent.frame()) {
  release_with_analyses(function(table) {
    table$effect_unit <- c("mmHg", "", "")
    table$effect_type <- c("main_effect_in_interaction_model", "interaction", "")
    table$effect_exposure <- c("sex", "sex", "")
    table$effect_exposure_unit <- c("", "male or female", "")
    table$effect_derivation <- c("", "", "mtag")
    table$stored_effect_scale[table$analysis_id == "a"] <- "source_units"
    table$original_sd_method[table$analysis_id == "a"] <- "unavailable"
    table
  }, env = env)
}

shape <- function(...) {
  rows <- getFromNamespace("shape_associations", "opengwasr")(...)
  getFromNamespace("inform_effects_differ", "opengwasr")(rows)
  rows
}

test_that("a Local Source gives an Analysis's effect labels, blank as NA", {
  skip_if_no_local()
  x <- og_analyses(og_local(labelled()), c("contract:a", "contract:b", "contract:c"))
  expect_identical(x$stored_effect_scale, c("source_units", "sd", "sd"))
  expect_identical(x$effect_unit, c("mmHg", NA, NA))
  expect_identical(x$effect_type, c("main_effect_in_interaction_model", "interaction", NA))
  expect_identical(x$effect_exposure, c("sex", "sex", NA))
  expect_identical(x$effect_exposure_unit, c(NA, "male or female", NA))
  expect_identical(x$effect_derivation, c(NA, NA, "mtag"))
})

test_that("every Association row carries its Analysis's labels, and a mixed answer says so once", {
  skip_if_no_local()
  src <- og_local(labelled())
  said <- list()
  x <- withCallingHandlers(
    og_associations(src, "1:619020:A:G", c("contract:a", "contract:b", "contract:c")),
    opengwasr_effects_differ = function(m) {
      said <<- c(said, list(m))
      rlang::cnd_muffle(m)
    })
  expect_length(said, 1)
  at <- match(x$id, c("contract:a", "contract:b", "contract:c"))
  expect_true(length(unique(at)) > 1)
  expect_identical(x$effect_scale, c("source_units", "sd", "sd")[at])
  expect_identical(x$effect_unit, c("mmHg", NA, NA)[at])
  expect_identical(x$effect_type, c("main_effect_in_interaction_model", "interaction", NA)[at])
  expect_identical(x$effect_exposure, c("sex", "sex", NA)[at])
  expect_equal(sum(said[[1]]$counts$n_analyses), length(unique(x$id)))
})

test_that("original_units = TRUE leaves an Analysis in source units as it is", {
  skip_if_no_local()
  src <- og_local(labelled())
  plain <- og_associations(src, "1:619020:A:G", "contract:a")
  x <- og_associations(src, "1:619020:A:G", "contract:a", original_units = TRUE)
  expect_identical(x$effect_scale, "source_units")
  expect_identical(x$beta, plain$beta)
  expect_identical(x$se, plain$se)
})

# `counts` and the triggers, on rows shaped from made-up metadata.
rows_of <- function(ids) {
  one <- rep(1, length(ids))
  data.frame(store_id = rep("S", length(ids)), analysis_id = ids, z = one, se = one, beta = one, pval = one)
}
info_of <- function(ids, scale = "sd", unit = NA, type = NA, exposure = NA) {
  data.frame(id = paste0("S:", ids), stored_effect_scale = scale, effect_unit = unit, effect_type = type,
             effect_exposure = exposure)
}

test_that("the message counts the Analyses of each scale, unit and type, commonest first", {
  ids <- c("a", "b", "c", "d")
  info <- info_of(ids, c("source_units", "sd", "sd", "log_or"), c("mmHg", NA, NA, NA), c(NA, "interaction", "interaction", NA),
                  c(NA, "sex", "smoking", NA))
  # Two rows of one Analysis count once.
  m <- expect_message(shape(rows_of(c("a", "a", "b", "c", "d")), info), class = "opengwasr_effects_differ")
  expect_equal(m$counts, data.frame(
    effect_scale = c("sd", "source_units", "log_or"), effect_unit = c(NA, "mmHg", NA),
    effect_type = c("interaction", NA, NA), n_analyses = c(2L, 1L, 1L)))
})

test_that("each of scale, unit and type is a difference; an exposure alone, or no metadata, is not", {
  two <- c("a", "b")
  differs <- function(...) expect_message(shape(rows_of(two), info_of(two, ...)), class = "opengwasr_effects_differ")
  same <- function(...) expect_no_message(shape(rows_of(two), info_of(two, ...)), class = "opengwasr_effects_differ")
  differs(scale = c("sd", "log_or"))
  differs(scale = "source_units", unit = c("mmHg", "kg"))
  differs(type = c("interaction", "additive"))
  # Not recorded isn't additive.
  differs(type = c(NA, "additive"))
  same()
  same(type = "interaction", exposure = c("sex", "smoking"))
  same(scale = c("sd", NA))
  expect_no_message(shape(rows_of(character()), info_of(two, scale = c("sd", "log_or"))), class = "opengwasr_effects_differ")
})

test_that("a Source that sends no labels gives them as NA", {
  info <- info_of("a")[c("id", "stored_effect_scale")]
  x <- shape(rows_of("a"), info)
  expect_identical(c(x$effect_unit, x$effect_type, x$effect_exposure), rep(NA_character_, 3))
})

test_that("the message names every kind it counts, however many", {
  ids <- letters[1:8]
  m <- expect_message(shape(rows_of(ids), info_of(ids, "source_units", paste0("unit", 1:8))), class = "opengwasr_effects_differ")
  expect_equal(nrow(m$counts), 8)
  for (unit in paste0("unit", 1:8)) expect_match(conditionMessage(m), paste0("(", unit, ")"), fixed = TRUE)
})

test_that("og_analyses() has the label columns from a catalogue that predates them, as NA text", {
  labels <- c("effect_unit", "effect_type", "effect_exposure", "effect_exposure_unit", "effect_derivation")
  old <- data.frame(store_id = "S", analysis_id = c("a", "b"), stored_effect_scale = "sd")
  x <- finish_analyses(old, c("S:a", "S:b"))
  for (name in labels) expect_identical(x[[name]], rep(NA_character_, 2), label = name)
  expect_true(all(labels %in% names(finish_analyses(old[0, ], character()))))
  # In the place a catalogue that has them gives them, so the columns' order never depends on it.
  old$n_unclumped_5e8 <- 1L
  old$outcome_type <- "continuous"
  new <- cbind(old[1:4], effect_unit = c("mmHg", NA), effect_type = c("interaction", NA), effect_exposure = c("sex", NA),
               effect_exposure_unit = NA, effect_derivation = NA, old["outcome_type"])
  x <- finish_analyses(old, c("S:a", "S:b"))
  y <- finish_analyses(new, c("S:a", "S:b"))
  expect_identical(names(x), names(y))
  expect_identical(y$effect_unit, c("mmHg", NA))
  expect_identical(match("outcome_type", names(x)), match("effect_derivation", names(x)) + 1L)
})

test_that("both Sources give an Analysis's columns in one order, from a catalogue without the labels", {
  skip_if_no_local()
  fake <- local_fake_api(n_synthetic = 0, parity = "three")
  api <- names(og_analyses(fake_source(fake), "contract:a"))
  here <- names(og_analyses(local_source_of(), "contract:a"))
  expect_true("effect_unit" %in% api)
  both <- intersect(api, here)
  expect_identical(intersect(here, api), both)
  expect_identical(api[seq_len(match("outcome_type", api))], here[seq_len(match("outcome_type", here))])
})

test_that("a Variant Subset of mixed Analyses says so once, from either Source", {
  skip_if_no_local()
  fake <- local_fake_api(n_synthetic = 0, parity = "three")
  mixed <- c("contract:a", "contract-hybrid:a")
  real <- getFromNamespace("shape_associations", "opengwasr")
  local_mocked_bindings(shape_associations = function(rows, analyses, ...) {
    analyses$effect_type <- ifelse(analyses$id == "contract:a", "interaction", NA)
    real(rows, analyses, ...)
  })
  for (src in list(local_source_of(), fake_source(fake))) {
    said <- list()
    withCallingHandlers(og_variant_subset(src, mixed, subset = "contract"),
                        opengwasr_effects_differ = function(m) {
                          said <<- c(said, list(m))
                          rlang::cnd_muffle(m)
                        })
    expect_length(said, 1)
    expect_identical(said[[1]]$counts$n_analyses, c(1L, 1L))
  }
})

test_that("Analyses whose rows clumping dropped are not counted", {
  skip_if_no_local()
  rows <- shape_associations(rows_of(c("a", "b")), info_of(c("a", "b"), c("sd", "log_or")))
  expect_no_message(inform_effects_differ(rows[rows$id == "S:a", ]), class = "opengwasr_effects_differ")
  # The engine says it after every contribution has finished with the rows.
  src <- og_local(labelled())
  kept <- "contract:b"
  local_mocked_bindings(query_scope = function(...) {
    scope <- real_scope(...)
    scope$finish <- function(rows, ...) list(value = rows[rows$id == kept, , drop = FALSE])
    scope
  })
  expect_no_message(x <- og_associations(src, "1:619020:A:G", c("contract:a", "contract:b")), class = "opengwasr_effects_differ")
  expect_identical(unique(x$id), kept)
})
