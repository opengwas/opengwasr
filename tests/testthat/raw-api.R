# Test-only raw transport: an authenticated call to a Data API that doesn't go through opengwasr, so
# contract checks and fixture recording stay independent of the package's own decoding. Self-contained
# (httr2 only); sourced by helper-contract.R and fixtures/record-fixtures.R.

# The live API's URL and key from the environment: the only reader the tests and the fixture script
# share. The developer key when there is one (the dev Data API), as og_api() chooses; else the
# user's token, for the Gateway at OPENGWAS_URL, which ignores the X-OGDB-User sent below.
live_credentials <- function() {
  dev_key <- Sys.getenv("OPENGWAS_DEV_KEY")
  list(url = Sys.getenv("OPENGWAS_URL"), key = if (nzchar(dev_key)) dev_key else Sys.getenv("OPENGWAS_JWT"))
}

# `parse = FALSE` returns the body text, for fixtures kept verbatim.
raw_api <- function(url, key, path, body = NULL, user = "opengwasr-dev", parse = TRUE) {
  req <- httr2::request(url) |>
    httr2::req_url_path_append(path) |>
    httr2::req_auth_bearer_token(key) |>
    httr2::req_headers(`X-OGDB-User` = user) |>
    httr2::req_error(is_error = function(resp) FALSE)
  if (!is.null(body)) req <- httr2::req_body_json(req, body)
  resp <- httr2::req_perform(req)
  if (parse) httr2::resp_body_json(resp) else httr2::resp_body_string(resp)
}

# A fixture written to `path` at full precision: 17 significant digits, so a double read back is the
# double the API sent (`digits = NA` keeps only 15). Used by fixtures/record-fixtures.R.
write_fixture_json <- function(x, path) {
  jsonlite::write_json(x, path, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = I(17))
}
