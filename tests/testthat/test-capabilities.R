# inst/capabilities.yml is the package's capability table. These checks keep it
# honest: it must name real functions, vignette chunks and test files.

skip_if_not_installed("yaml")

caps_file <- system.file("capabilities.yml", package = "opengwasr")
if (!nzchar(caps_file)) caps_file <- file.path("..", "..", "inst", "capabilities.yml")
skip_if_not(file.exists(caps_file), "capabilities.yml not available")
caps <- yaml::read_yaml(caps_file)

# Vignette sources: the source tree when testing from source; under R CMD check
# the .Rmd copies in the installed package's doc/. Skip only when neither exists.
vignettes_dir <- Find(function(d) nzchar(d) && file.exists(file.path(d, "opengwasr.Rmd")),
                      c(file.path("..", "..", "vignettes"),
                        system.file("doc", package = "opengwasr")))

test_that("every status is one of the allowed values", {
  field <- function(name) lapply(caps, function(e) e[[name]])
  status <- vapply(field("implemented"), as.character, "")
  expect_equal(unique(status[!status %in% c("yes", "partial", "untested", "no")]),
               character())
  required <- c("area", "capability", "source", "planned")
  complete <- vapply(caps, function(e) all(required %in% names(e)), NA)
  expect_true(all(complete))
  # partial, untested and no say what is missing or what they wait on
  has_note <- vapply(field("note"), function(n) !is.null(n) && nzchar(n), NA)
  expect_equal(which(status != "yes" & !has_note), integer())
  # an entry with no chunks says whether the vignettes mention it at all
  no_chunks <- vapply(field("chunks"), is.null, NA)
  vig <- vapply(field("vignette"), function(v) if (is.null(v)) "" else v, "")
  expect_equal(which(no_chunks & !vig %in% c("prose", "absent")), integer())
})

test_that("every exported og_* function appears in a capability", {
  exports <- grep("^og_", getNamespaceExports("opengwasr"), value = TRUE)
  text <- paste(vapply(caps, function(e) e$capability, ""), collapse = "\n")
  mentioned <- unique(regmatches(text, gregexpr("og_[A-Za-z0-9_.]*[A-Za-z0-9]", text))[[1]])
  missing <- setdiff(exports, mentioned)
  expect_equal(missing, character())
})

test_that("every chunk names a vignette and chunk label that exist", {
  skip_if(is.null(vignettes_dir), "vignette sources not available")
  refs <- unlist(lapply(caps, function(e) e$chunks))
  parts <- strsplit(refs, "#", fixed = TRUE)
  expect_true(all(lengths(parts) == 2))
  vignette_names <- unique(vapply(parts, `[`, "", 1))
  labels <- lapply(vignette_names, function(v) {
    file <- file.path(vignettes_dir, paste0(v, ".Rmd"))
    if (!file.exists(file)) return(NULL)
    lines <- readLines(file, warn = FALSE)
    sub("^```\\{(r|bash|sh) ([^,}]+).*$", "\\2", grep("^```\\{(r|bash|sh) ", lines, value = TRUE))
  })
  names(labels) <- vignette_names
  expect_false(any(vapply(labels, is.null, NA)))
  found <- vapply(parts, function(p) p[2] %in% labels[[p[1]]], NA)
  expect_equal(refs[!found], character())
})

test_that("every tests entry names an existing test file", {
  files <- unique(sub(":.*$", "", unlist(lapply(caps, function(e) e$tests))))
  expect_equal(files[!file.exists(file.path(test_path(), files))], character())
})

test_that("og_alid() is not exported (capabilities.yml cites this test)", {
  expect_false("og_alid" %in% getNamespaceExports("opengwasr"))
})

test_that("every ogquery pin a vignette states is the one opengwasr requires", {
  skip_if(is.null(vignettes_dir), "vignette sources not available")
  pin <- paste0(">=", opengwasr:::ogquery_range[["lower"]], ",<", opengwasr:::ogquery_range[["upper"]])
  stated <- unlist(lapply(list.files(vignettes_dir, "\\.Rmd$", full.names = TRUE), function(file) {
    pins <- regmatches(readLines(file, warn = FALSE),
                       gregexpr(">= ?0\\.[0-9.]+, ?< ?0\\.[0-9.]+", readLines(file, warn = FALSE)))
    stats::setNames(gsub(" ", "", unlist(pins)), rep(basename(file), length(unlist(pins))))
  }))
  expect_gt(length(stated), 0)
  expect_equal(stated[stated != pin], stats::setNames(character(), character()))
})
