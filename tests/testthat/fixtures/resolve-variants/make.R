# Makes resolve-variants.rds: resolve_variants()'s full output on the code BEFORE #88 (origin/main
# 210893d), for the inputs below, on the fake API Source (parity world "three") and on a Local
# Source over the bundled example Store Releases. Run from the package root on that commit:
#   R_LIBS=... RETICULATE_PYTHON=... Rscript tests/testthat/fixtures/resolve-variants/make.R
# The fake's second CPRA of rs34159589 has since been renamed in it, `5:75701728:AAAAT:AAAATAAAT` to its normal form's
# spelling, `5:75701728:A:AAAATAAAT` (ref `A`): the API refuses a CPRA not in normal form (#56). Nothing else changed.
# The Jobs' own fields (ids, times) aren't stable, so `jobs` is kept as its length.
suppressMessages({ pkgload::load_all(quiet = TRUE); library(testthat) })
source("tests/testthat/helper-fake-api.R"); source("tests/testthat/helper-local.R")
withr::local_options(opengwasr.poll_cap = 0.05, opengwasr.progress = FALSE)
take <- function(r) { r$jobs <- length(r$jobs); r }
run_all <- function(src, inputs, rel = resolve_releases(src, NULL)) {
  lapply(inputs, function(v) take(suppressMessages(resolve_variants(src, v, rel))))
}
# The fake's default world: rsIDs naming several CPRAs, an unresolved one, duplicates, mixed case.
world <- c("rs1421085", "rs34159589", "rs999999999")
inputs_api <- list(
  cpras = c("16:53767042:T:C", "5:75701728:A:AAAAT", "16:53767042:T:C"),
  several = c("rs1421085", "16:53767042:T:C"),
  unresolved = c("rs999999999", "16:53767042:T:C", "rs34159589"),
  mixed = c("RS1421085", "rs999999999", "16:53767042:T:C", "rs34159589", "rs1421085", "5:75701728:A:AAAAT"),
  # More rsIDs than one lookup Job takes (1,000): at least two Jobs.
  batches = c("rs1421085", sprintf("rs%d", 900000000 + 1:1500), "rs34159589", "16:53767042:T:C"))
fake <- local_fake_api(n_synthetic = 1, env = globalenv())
rel1 <- list(list(store_id = "OGS-00011", release_id = "OGS-00011-completed"))
out <- list(inputs_api = inputs_api, api = run_all(fake_source(fake), inputs_api, rel1))
# The parity world: a merged rsID (rs90001 is rs10030), a missing one, in the golden query's releases.
inputs_parity <- list(
  merged = c("rs90001", "rs30002"))
pfake <- local_fake_api(n_synthetic = 0, parity = "three", env = globalenv())
psrc <- fake_source(pfake)
out$inputs_parity <- inputs_parity
out$api_parity <- run_all(psrc, inputs_parity, list(list(store_id = "contract", release_id = "dense_completed")))
inputs_local <- list(
  cpras = c("1:619020:A:G", "1:629030:G:T", "1:619020:A:G"),
  rsid_several = c("rs5000", "1:619020:A:G"),
  merged = c("rs90001", "rs10030", "RS90001"),
  unresolved = c("rs99999999", "rs30002", "1:619020:A:G"),
  mixed = c("rs5000", "rs90001", "1:700000:A:AT", "rs99999999", "rs5000", "1:619020:A:G", "rs10030"))
skip_if_no_local()
out$inputs_local <- inputs_local
out$local <- run_all(local_source_of(), inputs_local)
saveRDS(out, "tests/testthat/fixtures/resolve-variants/resolve-variants.rds")
str(out$api_parity$merged, max.level = 1)
