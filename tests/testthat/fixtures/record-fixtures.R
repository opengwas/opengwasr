# Regenerates fixtures/world.json and fixtures/shapes.json from the dev Data API.
# Run by hand, with credentials in the environment:
#   R_ENVIRON_USER=/path/to/.Renviron Rscript tests/testthat/fixtures/record-fixtures.R
# The fixtures hold real Analysis rows (public metadata) and nothing about the caller's key.
source("tests/testthat/raw-api.R")
live <- live_credentials()
get <- function(path, body = NULL, parse = TRUE) raw_api(live$url, live$key, path, body, parse = parse)
# A Job's first page of rows. Polls while the Job is queued or running, for at most `deadline`
# seconds; stops on any other state but `succeeded` (failed, cancelled, expired).
job_rows <- function(endpoint, body, deadline = 300) {
  job <- get(endpoint, body)
  give_up <- Sys.time() + deadline
  repeat {
    state <- get(paste0("api/jobs/", job$job_id))
    if (!state$status %in% c("queued", "running")) break
    if (Sys.time() > give_up) stop("Job ", job$job_id, " for ", endpoint, " still ", state$status, " after ", deadline, " s")
    Sys.sleep(0.5)
  }
  if (!identical(state$status, "succeeded")) {
    stop("Job ", job$job_id, " for ", endpoint, " ended ", state$status,
         if (!is.null(state$error$message)) paste0(": ", state$error$message))
  }
  lapply(strsplit(get(paste0("api/jobs/", job$job_id, "/result"))$ndjson, "\n", fixed = TRUE)[[1]], jsonlite::parse_json)
}
keep <- c("OGS-00011:GCST90029007", "OGS-00011:GCST003116", "OGS-00009:ukb-b-19953",
          "OGS-00017:finngen-r13-I9_CHD", "OGS-00027:ENSG00000000419")
info <- get("api/gwasinfo", list(id = as.list(keep)))
status <- get("api/status")
batches <- get("api/batches")
# The Store Release the API serves for a GWAS Store, as `releases`.
served <- function(store) {
  row <- Filter(function(b) identical(b$store_id, store), batches$batches)[[1]]
  list(list(store_id = store, release_id = row$release_id))
}
world <- list(
  releases = lapply(batches$batches, `[`, c("store_id", "release_id")),
  analyses = info$analyses,
  legacy = list(
    `finn-b-I9_CHD` = list(catalog_ids = list("OGS-00017:finngen-r13-I9_CHD"), match = "successor"),
    `ebi-a-GCST003116` = list(catalog_ids = list("OGS-00011:GCST003116"), match = "exact"),
    `ieu-a-2` = list(catalog_ids = list(), reason = "OpenGWAS batch ieu-a is not held by any Store")
  ),
  user = get("api/user"),
  status = list(status = status$status, ready = status$ready,
                execution = list(limits = status$execution$limits))
)
jsonlite::write_json(world, "tests/testthat/fixtures/world.json", auto_unbox = TRUE, pretty = TRUE, null = "null")
# Key sets of the live responses: the contract the fake must keep (the OpenAPI response schemas are open objects).
shapes <- list(
  analysis_row = names(info$analyses[[1]]),
  gwasinfo_lookup = setdiff(names(get("api/gwasinfo", list(id = list("finn-b-I9_CHD", "ieu-a-2")))), c("opengwas", "retired")),
  gwasinfo_page = names(get("api/gwasinfo", list(limit = 1))),
  user = names(world$user),
  status = c("status", "ready", "execution"),
  status_limits = names(status$execution$limits),
  opengwas_entry = c("id", "batch", "catalog_ids"),
  retired_entry = c("id", "catalog_id", "superseded_by"),
  batches = "batches",
  batch_row = c("release_id", "store_id", "analysis_count"),
  # The keys every Association and variant Job row carries, over an Imputed and an Observed row of a
  # Reference-Completed release and an Observed row of an Observed-Only one (`r2_pred` and
  # `effective_n` are on every row, null where they don't apply).
  association_row = sort(Reduce(intersect, lapply(c(
    job_rows("api/associations", list(variants = list("16:53767042:T:C", "16:53701371:T:C"),
                                      analyses = list("OGS-00009:ukb-b-19953"), observed_only = FALSE,
                                      releases = served("OGS-00009"))),
    job_rows("api/associations", list(variants = list("16:53767042:T:C"), analyses = list("OGS-00011:GCST003116"),
                                      observed_only = FALSE, releases = served("OGS-00011")))), names))),
  variant_row = sort(Reduce(intersect, lapply(
    job_rows("api/variants/chrpos", list(positions = list("16:53767042", "5:75701728"), releases = served("OGS-00011"))),
    names)))
)
jsonlite::write_json(shapes, "tests/testthat/fixtures/shapes.json", auto_unbox = TRUE, pretty = TRUE)
# The OpenAPI snapshot, verbatim. (On 21 Dec 2026 the dev API's, at ogdb-api a2eedc11, was byte for
# byte the snapshot taken from ogdb-api main b1cd167.)
writeLines(get("openapi.json", parse = FALSE), "tests/testthat/fixtures/openapi.json")
# 1,001 real ids (one more than a lookup holds) from one GWAS Store, for the live batching test.
page <- get("api/gwasinfo", list(limit = 1000, releases = list(list(store_id = "OGS-00006", release_id = "OGS-00006-completed"))))
more <- get("api/gwasinfo", list(limit = 2, after = page$analyses[[1000]]$id, releases = list(list(store_id = "OGS-00006", release_id = "OGS-00006-completed"))))
ids <- c(vapply(page$analyses, function(a) a$id, ""), more$analyses[[1]]$id)
writeLines(ids, "tests/testthat/fixtures/live-ids.txt")
