# og_clump() with `rsid` and `pval` (or `z`) and no `cpra` (#96), as ieugwasr's ld_clump() took
# them. Seams: an API Source on the fake (LD Store path), a Local Source with the bundled LD Store and
# Store Releases, and an LD-only Local Source with the bundled PLINK Reference.
# Expected leads come from running the same data as `cpra` + `z` on origin/main's code (before #96),
# never from the new code; the literals are noted where they are used.

withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)

fake <- local_fake_api(n_synthetic = 1)
eur_id <- "OGL-00001"
cad <- "OGS-00011:GCST003116"

# The fake's variants of OGS-00011, plus rsIDs for the CPRAs of vignette_variants, so one clump
# has several variants (the fake's own table names three rsIDs, two of them multiallelic). rs107 is a
# CPRA the LD Store doesn't hold (its position ends in 999). Restored when the test ends.
more_rsids <- function(env = parent.frame()) {
  world <- fake$app$locals$world
  before <- world$variants
  extra <- list(rs101 = "7:105919152:C:T", rs102 = "7:105920689:A:G", rs103 = "7:110998200:C:T",
                rs104 = "7:117559403:A:G", rs105 = "16:53767042:T:C", rs106 = "16:53772541:A:G",
                rs107 = "7:105999:A:G")
  rows <- lapply(names(extra), function(rsid) {
    parts <- strsplit(extra[[rsid]], ":", fixed = TRUE)[[1]]
    list(alt = parts[[4]], chromosome = parts[[1]], cpra = extra[[rsid]], position = as.integer(parts[[2]]),
         ref = parts[[3]], release_id = "OGS-00011-completed", rsid = rsid, store_id = "OGS-00011")
  })
  fake$app$locals$world$variants <- c(before, rows)
  withr::defer(fake$app$locals$world$variants <- before, envir = env)
}
clump_bodies <- function() {
  all <- raw_api(fake$url(), fake_key, "_fake/bodies")
  lapply(Filter(function(b) identical(b$endpoint, "/api/ld/clump"), all), `[[`, "body")
}

rs <- paste0("rs", 101:107)
z <- c(5, -9, 3, 4, 6, 2.5, 8)
# 10^-|z|: -log10 gives |z| back, so the same ranking as `z`.
p <- 10^-abs(z)

test_that("API Source: rsid + pval sends -log10(p) as the scores, and clumps as the same data given as cpra + z", {
  more_rsids()
  src <- with_ld(fake_source(fake), eur_id)
  mine <- data.frame(id = cad, rsid = rs, pval = p)
  before <- length(clump_bodies())
  w <- expect_warning(got <- og_clump(src, mine), class = "opengwasr_ld_absent_variants")
  expect_equal(w$ids, "7:105999:A:G")
  sent <- clump_bodies()[[before + 1]]
  expect_equal(unlist(sent$variants), c("7:105919152:C:T", "7:105920689:A:G", "7:110998200:C:T", "7:117559403:A:G",
                                        "16:53767042:T:C", "16:53772541:A:G", "7:105999:A:G"))
  expect_equal(unlist(sent$scores), abs(z), tolerance = 1e-12)
  # origin/main, og_clump(src, data.frame(id = cad, cpra = <the CPRAs>, z = z)): leads rs102 (size 2),
  # rs103 (1), rs104 (1) and rs105 (2), at r2 0.0318654434250765 and 8,000 kb.
  expect_equal(got$rsid, c("rs102", "rs103", "rs104", "rs105"))
  expect_equal(got$clump_size, c(2L, 1L, 1L, 2L))
  expect_equal(unique(got$clump_r2), 0.0318654434250765)
  expect_equal(unique(got$clump_kb), 8000)
  # The rows given, with the clump columns: no cpra is invented.
  expect_equal(names(got)[1:3], c("id", "rsid", "pval"))
  expect_false("cpra" %in% names(got))
  expect_equal(got$pval, p[match(got$rsid, rs)])
})

test_that("API Source: rsid + z sends |z|; z wins over pval when both are given; the rsID's case does not matter", {
  more_rsids()
  src <- with_ld(fake_source(fake), eur_id)
  before <- length(clump_bodies())
  got <- suppressWarnings(og_clump(src, data.frame(id = cad, rsid = toupper(rs), z = z)))
  expect_equal(unlist(clump_bodies()[[before + 1]]$scores), abs(z))
  expect_equal(got$rsid, toupper(c("rs102", "rs103", "rs104", "rs105")))
  # A p-value that ranks the other way is ignored where z is given.
  against <- data.frame(id = cad, rsid = rs, z = z, pval = rev(p))
  both <- suppressWarnings(og_clump(src, against))
  expect_equal(unlist(utils::tail(clump_bodies(), 1)[[1]]$scores), abs(z))
  expect_equal(both$rsid, got$rsid |> tolower())
  # With pval alone, the reversed p-values rank the other way (the data's leads follow them).
  rev_only <- suppressWarnings(og_clump(src, data.frame(id = cad, rsid = rs, pval = rev(p))))
  expect_equal(unlist(utils::tail(clump_bodies(), 1)[[1]]$scores), rev(abs(z)), tolerance = 1e-12)
  expect_false(identical(rev_only$rsid, both$rsid))
})

test_that("API Source: an rsID that is no variant's is left out as absent; one naming several CPRAs is refused", {
  more_rsids()
  src <- with_ld(fake_source(fake), eur_id)
  w <- expect_warning(got <- og_clump(src, data.frame(id = cad, rsid = c(rs[2:3], "rs1"), pval = c(1e-9, 1e-3, 1e-4))),
                      class = "opengwasr_ld_absent_variants")
  expect_equal(w$ids, "rs1")
  expect_equal(og_provenance(got)$absent, "rs1")
  before <- length(clump_bodies())
  # Rows of rsIDs naming several CPRAs are left out, with one warning; the rest is clumped.
  w <- expect_warning(got <- og_clump(src, data.frame(id = cad, rsid = c("rs1421085", "rs102", "rs34159589", "rs103"), pval = c(1e-5, 1e-9, 1e-6, 1e-4))),
                      class = "opengwasr_clump_rsid_ambiguous")
  expect_equal(sort(w$rsids), c("rs1421085", "rs34159589"))
  expect_equal(w$count, 2)
  expect_match(conditionMessage(w), "cpra", fixed = TRUE)
  expect_match(conditionMessage(w), "og_cpra()", fixed = TRUE)
  expect_equal(got$rsid, c("rs102", "rs103"))
  expect_equal(unlist(utils::tail(clump_bodies(), 1)[[1]]$variants), c("7:105920689:A:G", "7:110998200:C:T"))
  # More than three: the first few, then "and N more", in one warning.
  map <- data.frame(rsid = rep(paste0("rs", 1:5), each = 2), cpra = paste0("1:", 1:10, ":A:G"))
  w <- expect_warning(kept <- drop_ambiguous_rsids(map, paste0("rs", 1:5), NULL), class = "opengwasr_clump_rsid_ambiguous")
  expect_equal(w$count, 5)
  expect_match(conditionMessage(w), "rs1, rs2, rs3 and 2 more", fixed = TRUE)
  expect_equal(nrow(kept), 0)
  # With a cpra column the same rsIDs are fine: the CPRA says which.
  ok <- suppressWarnings(og_clump(src, data.frame(id = cad, cpra = c("16:53767042:T:C", "7:105920689:A:G"),
                                                  rsid = c("rs1421085", "rs102"), z = c(6, 9))))
  expect_equal(ok$cpra, c("16:53767042:T:C", "7:105920689:A:G"))   # in the data's order
})

test_that("a repeated rsID keeps its strongest row, per Analysis, with a message counting the dropped rows", {
  more_rsids()
  src <- with_ld(fake_source(fake), eur_id)
  mine <- data.frame(id = cad, rsid = c("rs102", "rs103", "rs102", "RS103"), pval = c(1e-3, 1e-4, 1e-9, 1e-2))
  e <- expect_message(got <- suppressWarnings(og_clump(src, mine)), class = "opengwasr_clump_duplicates")
  expect_equal(c(e$count, e$total), c(2, 4))
  expect_equal(sort(got$pval), c(1e-9, 1e-4))
  expect_equal(got$rsid, c("rs103", "rs102"))   # rows in their order in `data`
  # By Analysis, the same rsID in two Analyses is two rows; as one set, it is one.
  two <- data.frame(id = c(cad, "OGS-00011:GCST90029007"), rsid = "rs102", pval = c(1e-3, 1e-5))
  expect_no_message(each <- suppressWarnings(og_clump(src, two)))
  expect_equal(nrow(each), 2)
  e <- expect_message(joint <- suppressWarnings(og_clump(src, two, by_analysis = FALSE)), class = "opengwasr_clump_duplicates")
  expect_equal(e$count, 1)
  expect_equal(joint$pval, 1e-5)
})

test_that("og_clump() refuses data without variants or scores, and a p-value outside (0, 1], naming them", {
  src <- with_ld(fake_source(fake), eur_id)
  e <- expect_error(og_clump(src, data.frame(id = cad, pval = 1e-5)), class = "opengwasr_argument")
  expect_match(conditionMessage(e), "`cpra` or an `rsid`", fixed = TRUE)
  e <- expect_error(og_clump(src, data.frame(id = cad, rsid = "rs102", beta = 1)), class = "opengwasr_argument")
  expect_match(conditionMessage(e), "`z` or a `pval`", fixed = TRUE)
  e <- expect_error(og_clump(src, data.frame(id = cad, cpra = "7:105920689:A:G", beta = 1)), class = "opengwasr_argument")
  expect_match(conditionMessage(e), "`z` or a `pval`", fixed = TRUE)
  for (bad in list(c(1e-5, 0), c(1e-5, 1.5), c(1e-5, NA), c(1e-5, -0.1))) {
    e <- expect_error(og_clump(src, data.frame(id = cad, rsid = c("rs102", "rs103"), pval = bad)), class = "opengwasr_argument")
    expect_equal(e$rows, 2)
    expect_match(conditionMessage(e), "rows 2", fixed = TRUE)
  }
  # Where z is given, pval isn't read, so a bad one is not refused.
  expect_error(suppressWarnings(og_clump(src, data.frame(id = cad, cpra = "7:105920689:A:G", z = 5, pval = 0))), NA)
  # rsID-only rows must be rsIDs.
  e <- expect_error(og_clump(src, data.frame(id = cad, rsid = c("rs102", NA, "7:1:A:G"), pval = 1e-5)), class = "opengwasr_argument")
  expect_equal(e$rows, 2:3)
})

# -- A Local Source with Store Releases and the bundled LD Store ---------------------------------
# origin/main, og_clump(<Source>, data.frame(cpra, z)) over the same six top hits of contract:a
# (rs10020 1:619020:A:G, rs10254 MT:5005:T:C, rs10213 X:96827:C:T, rs10070 1:664065:T:C, rs10214
# X:97828:A:C, rs10255 MT:6006:G:T), z = 9, 7.2, 6.8, 6.2, 6.1, 6: the LD Store leads rs10020 (size
# 1), rs10213 (2) and rs10070 (1), the MT variants absent; reversed (z = 6, 6.1, 6.2, 6.8, 7.2, 9):
# rs10020 (1), rs10070 (1), rs10214 (2).
six <- paste0("rs", c(10020, 10254, 10213, 10070, 10214, 10255))
six_z <- c(9, 7.2, 6.8, 6.2, 6.1, 6)

test_that("Local Source with an LD Store: rsid + pval and rsid + z give the leads of the same data as cpra + z", {
  skip_if_no_local()
  src <- local_source_of("dense", ld = example_ld_store())
  mine <- data.frame(id = "contract:a", rsid = six, pval = 10^-six_z)
  w <- expect_warning(got <- og_clump(src, mine), class = "opengwasr_ld_absent_variants")
  expect_equal(w$ids, c("MT:5005:T:C", "MT:6006:G:T"))
  expect_equal(got$rsid, c("rs10020", "rs10213", "rs10070"))
  expect_equal(got$clump_size, c(1L, 2L, 1L))
  expect_equal(unique(got$clump_ld), "store-reader-contract-EUR")
  expect_false("cpra" %in% names(got))
  by_z <- suppressWarnings(og_clump(src, data.frame(id = "contract:a", rsid = six, z = -six_z)))
  expect_equal(by_z$rsid, got$rsid)
  expect_equal(by_z$clump_size, got$clump_size)
  # z wins over a pval that ranks the other way; pval alone ranks by itself.
  against <- suppressWarnings(og_clump(src, data.frame(rsid = six, z = six_z, pval = 10^-rev(six_z))))
  expect_equal(against$rsid, got$rsid)
  rev_p <- suppressWarnings(og_clump(src, data.frame(rsid = six, pval = 10^-rev(six_z))))
  expect_equal(rev_p$rsid, c("rs10020", "rs10070", "rs10214"))
  expect_equal(rev_p$clump_size, c(1L, 1L, 2L))
  # An rsID naming two CPRAs (rs5000: 1:660561:T:A and :T:C) is refused; with a cpra column it is not.
  w <- expect_warning(amb <- suppressWarnings(og_clump(src, data.frame(rsid = c("rs5000", "rs10020", "rs10213"), pval = c(1e-9, 1e-12, 1e-10))), classes = "opengwasr_ld_absent_variants"),
                      class = "opengwasr_clump_rsid_ambiguous")
  expect_equal(w$rsids, "rs5000")
  expect_false("rs5000" %in% amb$rsid)
  e <- expect_message(dup <- suppressWarnings(og_clump(src, rbind(mine, mine[1, ]))), class = "opengwasr_clump_duplicates")
  expect_equal(e$count, 1)
  expect_equal(dup$rsid, got$rsid)
})

test_that("an LD-only Local Source with an LD Store has no Store Release to resolve an rsID in", {
  skip_if_no_local()
  src <- local_source_of(character(), ld = example_ld_store())
  e <- expect_error(og_clump(src, data.frame(rsid = six, pval = 10^-six_z)), class = "opengwasr_gwas_store_required")
  expect_s3_class(e, "opengwasr_refusal")
  # CPRAs need none.
  ok <- suppressWarnings(og_clump(src, data.frame(cpra = c("1:619020:A:G", "X:96827:C:T"), pval = c(1e-9, 1e-7))))
  expect_equal(ok$cpra, c("1:619020:A:G", "X:96827:C:T"))
})

# -- An LD-only Local Source with the bundled PLINK Reference ------------------------------------
# origin/main, og_clump(og_local(bfile = ), data.frame(cpra, rsid, z), r2 = 0.001, kb = 10000): rs10020
# (size 2) and rs10213 (2); reversed z: rs10070 (2) and rs10214 (2). rs10254 and rs10255 aren't in
# the reference.
test_that("PLINK Reference: rsID + p-value rows clump as the same data with a cpra and z, with no Store Release", {
  src <- local_plink_source()
  mine <- data.frame(rsid = six, pval = 10^-six_z)
  e <- expect_message(got <- og_clump(src, mine, r2 = 0.001, kb = 10000), class = "opengwasr_plink_unmatched")
  expect_equal(c(e$count, e$total), c(2, 6))
  expect_equal(got$rsid, c("rs10020", "rs10213"))
  expect_equal(got$clump_size, c(2L, 2L))
  expect_false("cpra" %in% names(got))
  expect_equal(unique(got$clump_ld_choice), "user")
  expect_equal(og_provenance(got)$clump$hits, 6)
  expect_equal(og_provenance(got)$clump$absent, 2)
  by_z <- suppressMessages(og_clump(src, data.frame(rsid = six, z = six_z), r2 = 0.001, kb = 10000))
  expect_equal(by_z$rsid, got$rsid)
  # z wins; pval alone follows itself.
  against <- suppressMessages(og_clump(src, data.frame(rsid = six, z = six_z, pval = 10^-rev(six_z)), r2 = 0.001, kb = 10000))
  expect_equal(against$rsid, got$rsid)
  rev_p <- suppressMessages(og_clump(src, data.frame(rsid = six, pval = 10^-rev(six_z)), r2 = 0.001, kb = 10000))
  expect_equal(rev_p$rsid, c("rs10070", "rs10214"))
  expect_equal(rev_p$clump_size, c(2L, 2L))
  # A repeated rsID keeps its strongest row, with the message.
  e <- expect_message(dup <- og_clump(src, rbind(mine, data.frame(rsid = "rs10020", pval = 0.5)), r2 = 0.001, kb = 10000),
                      class = "opengwasr_clump_duplicates")
  expect_equal(e$count, 1)
  expect_equal(dup$pval, got$pval)
  expect_error(og_clump(src, mine), class = "opengwasr_plink_settings_required")
})

# -- Fix 2: exact columns, tied p-values, the scores sent, provenance ---------------------------

test_that("columns are read by exact name: z_adjusted is not z, and zscore is no score", {
  src <- with_ld(fake_source(fake), eur_id)
  more_rsids()
  mine <- data.frame(id = cad, rsid = rs[1:3], pval = 10^-c(5, 9, 3), z_adjusted = c(1, 1, 99))
  before <- length(clump_bodies())
  suppressWarnings(og_clump(src, mine))
  expect_equal(unlist(clump_bodies()[[before + 1]]$scores), c(5, 9, 3), tolerance = 1e-12)  # -log10 p, not z_adjusted
  e <- expect_error(og_clump(src, data.frame(id = cad, rsid = rs[1:3], zscore = c(5, 9, 3))), class = "opengwasr_argument")
  expect_match(conditionMessage(e), "`z` or a `pval`", fixed = TRUE)
  e <- expect_error(og_clump(src, data.frame(id = cad, cpra = "7:105920689:A:G", zscore = 5)), class = "opengwasr_argument")
  expect_match(conditionMessage(e), "`z` or a `pval`", fixed = TRUE)
  # A partial `rsid_x` or `cpra_x` is no variant column either.
  expect_error(og_clump(src, data.frame(id = cad, rsid_x = rs[1:3], pval = 1e-5)), class = "opengwasr_argument")
})

test_that("PLINK: the values written to PLINK's input are the original p-values (the smallest per marker), or ranks for z", {
  src <- local_plink_source()
  orig <- plink_run
  seen <- NULL
  local_mocked_bindings(plink_run = function(ref, files, flags, read, call) {
    seen <<- files$scores
    orig(ref, files, flags, read, call)
  })
  p <- c(rs10020 = 1e-19, rs10213 = 1e-11, rs10070 = 5.6e-10, rs10214 = 1.1e-9)
  suppressMessages(og_clump(src, data.frame(rsid = names(p), pval = unname(p)), r2 = 0.001, kb = 10000))
  expect_equal(seen, c("SNP P", sprintf("%s %s", names(p), c("9.9999999999999998e-20", "9.9999999999999994e-12", "5.6000000000000003e-10", "1.0999999999999999e-09"))))
  # 17 significant digits, so PLINK reads the values given. A repeated rsID (with a cpra) is given its smallest p-value.
  dup <- data.frame(cpra = c("1:619020:A:G", "1:619020:A:G", "X:96827:C:T"), rsid = c("rs10020", "rs10020", "rs10213"),
                    pval = c(1e-5, 1e-9, 1e-7))
  suppressMessages(og_clump(src, dup, r2 = 0.001, kb = 10000))
  expect_equal(seen, c("SNP P", "rs10020 1.0000000000000001e-09", "rs10213 9.9999999999999995e-08"))
  # z: ranks over n + 1, strongest first (the existing path).
  suppressMessages(og_clump(src, data.frame(rsid = names(p), z = c(9, 6.8, 6.2, 6.1)), r2 = 0.001, kb = 10000))
  expect_equal(seen, c("SNP P", sprintf("%s %.15g", names(p), c(1, 2, 3, 4) / 5)))
})

test_that("PLINK: two markers with equal p-values lead as PLINK 2's --clump leads, whatever their order", {
  plink2 <- Sys.getenv("OPENGWASR_TEST_PLINK2")
  skip_if_not(nzchar(plink2) && file.exists(plink2), "set OPENGWASR_TEST_PLINK2 to a plink2 binary")
  src <- tryCatch(og_local(bfile = plink_fixture(), plink = plink2), error = function(e) NULL)
  skip_if(is.null(src), "plink2 isn't usable")
  suppressWarnings(rlang::warn("", .frequency = "once", .frequency_id = plink_fixture()))
  for (order in list(c("rs10070", "rs10020"), c("rs10020", "rs10070"))) {
    file <- withr::local_tempfile()
    writeLines(c("SNP P", paste(order, "1e-08")), paste0(file, ".txt"))
    out <- system2(plink2, c("--bfile", shQuote(plink_fixture()), "--clump", shQuote(paste0(file, ".txt")), "--clump-p1", "1",
                             "--clump-p2", "1", "--clump-r2", "0.001", "--clump-kb", "10000", "--threads", "1", "--out", shQuote(file)),
                   stdout = TRUE, stderr = TRUE)
    want <- utils::read.table(paste0(file, ".clumps"), header = TRUE, comment.char = "", stringsAsFactors = FALSE)[["ID"]]
    got <- og_clump(src, data.frame(rsid = order, pval = 1e-8), r2 = 0.001, kb = 10000)
    expect_equal(got$rsid, want)
  }
})

test_that("the scores sent to the LD Store's clump are |z|, or -log10 p, as ogquery receives them", {
  skip_if_no_local()
  src <- local_source_of("dense", ld = example_ld_store())
  orig <- local_ld_stages
  sent <- NULL
  local_mocked_bindings(local_ld_stages = function(ogquery, opened, operation, fields) {
    if (operation == "clump") sent <<- fields
    orig(ogquery, opened, operation, fields)
  })
  rsids <- c("rs10020", "rs10213", "rs10070")
  suppressWarnings(og_clump(src, data.frame(rsid = rsids, z = c(-9, 6.8, 6.2))))
  expect_equal(unlist(sent$scores), c(9, 6.8, 6.2))
  suppressWarnings(og_clump(src, data.frame(rsid = rsids, pval = c(1e-9, 1e-7, 1e-3))))
  expect_equal(unlist(sent$scores), c(9, 7, 3), tolerance = 1e-12)
  suppressWarnings(og_clump(src, data.frame(rsid = rsids, pval = 0.5, z = c(-9, 6.8, 6.2))))
  expect_equal(unlist(sent$scores), c(9, 6.8, 6.2))
})

test_that("rsID-only results subset and bind with provenance as CPRA ones do: another row set gives the stale warning", {
  src <- local_plink_source()
  a <- suppressMessages(og_clump(src, data.frame(rsid = six, pval = 10^-six_z), r2 = 0.001, kb = 10000))
  b <- suppressMessages(og_clump(src, data.frame(rsid = six, pval = 10^-rev(six_z)), r2 = 0.001, kb = 10000))
  expect_equal(nrow(a), nrow(b))
  expect_false(identical(a$rsid, b$rsid))
  expect_no_warning(og_provenance(a))
  both <- rbind(a, b)
  expect_warning(og_provenance(both[nrow(a) + seq_len(nrow(b)), ]), class = "opengwasr_provenance_stale")
  expect_warning(og_provenance(a[1, ]), class = "opengwasr_provenance_stale")
})

# -- Fix 3: ancestry from the rows as given; exact p-values ------------------------------------

test_that("a joint rsID clump chooses its LD resource from every row given: EUR and AFR Analyses are refused, as with a cpra", {
  fake_set(fake, "afr_analysis", "true", "false")
  src <- fake_source(fake)
  afr_analysis <- "OGS-00011:GCST90475090"
  more_rsids()
  by_rsid <- data.frame(id = c(cad, afr_analysis), rsid = "rs102", z = c(9, 3))  # the EUR row is stronger
  by_cpra <- data.frame(id = c(cad, afr_analysis), cpra = "7:105920689:A:G", z = c(9, 3))
  before <- length(clump_bodies())
  e_cpra <- expect_error(og_clump(src, by_cpra, by_analysis = FALSE), class = "opengwasr_ld_unmatched")
  e_rsid <- expect_error(og_clump(src, by_rsid, by_analysis = FALSE), class = "opengwasr_ld_unmatched")
  expect_equal(conditionMessage(e_rsid), conditionMessage(e_cpra))
  expect_length(clump_bodies(), before)
  # Per Analysis each is clumped in the LD Store of its own ancestry, and the repeats are not cut.
  expect_no_message(each <- suppressWarnings(og_clump(src, by_rsid)))
  expect_equal(each$id, c(cad, afr_analysis))
})

test_that("PLINK is given p-values at full precision: values 1e-24 apart lead as plink2 --clump leads", {
  plink2 <- Sys.getenv("OPENGWASR_TEST_PLINK2")
  skip_if_not(nzchar(plink2) && file.exists(plink2), "set OPENGWASR_TEST_PLINK2 to a plink2 binary")
  src <- tryCatch(og_local(bfile = plink_fixture(), plink = plink2), error = function(e) NULL)
  skip_if(is.null(src), "plink2 isn't usable")
  suppressWarnings(rlang::warn("", .frequency = "once", .frequency_id = plink_fixture()))
  p <- c(rs10070 = 1.111111111111096e-8, rs10020 = 1.111111111111104e-8)
  file <- withr::local_tempfile()
  writeLines(c("SNP P", sprintf("%s %.17g", names(p), p)), paste0(file, ".txt"))
  system2(plink2, c("--bfile", shQuote(plink_fixture()), "--clump", shQuote(paste0(file, ".txt")), "--clump-p1", "1",
                    "--clump-p2", "1", "--clump-r2", "0.001", "--clump-kb", "10000", "--threads", "1", "--out", shQuote(file)),
          stdout = TRUE, stderr = TRUE)
  want <- utils::read.table(paste0(file, ".clumps"), header = TRUE, comment.char = "", stringsAsFactors = FALSE)[["ID"]]
  expect_equal(want, "rs10070")
  got <- og_clump(src, data.frame(rsid = names(p), pval = unname(p)), r2 = 0.001, kb = 10000)
  expect_equal(got$rsid, want)
})

test_that("a repeated rsID keeps the row with the smallest original p-value, or the largest |z|, not the larger log score", {
  src <- local_plink_source()
  rows <- data.frame(rsid = c("rs10020", "rs10020", "rs10213"), pval = c(1.0000000000000008e-8, 1.0000000000000002e-8, 1e-5))
  got <- suppressMessages(og_clump(src, rows, r2 = 0.001, kb = 10000))
  expect_identical(got$pval[got$rsid == "rs10020"], 1.0000000000000002e-8)
  z <- data.frame(rsid = c("rs10020", "rs10020", "rs10213"), z = c(6.000000000000001, 6.000000000000002, 3))
  got <- suppressMessages(og_clump(src, z, r2 = 0.001, kb = 10000))
  expect_identical(got$z[got$rsid == "rs10020"], 6.000000000000002)
})
