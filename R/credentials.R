# Reading credentials and the base URL: the only code that reads OPENGWAS_URL, OPENGWAS_JWT,
# OPENGWAS_DEV_KEY, OPENGWAS_DEV_USER and the `opengwasr.url` option.
#
# Two schemes (#18):
#   * OPENGWAS_JWT, the user's OpenGWAS token: sent as the Bearer token to the OpenGWAS Gateway
#     (`gateway_url`, unless a URL is given), which names the user to the Data API itself. No
#     X-OGDB-User is sent.
#   * OPENGWAS_DEV_KEY, a developer key for the Data API itself, at OPENGWAS_URL, naming the user in
#     X-OGDB-User: for developing opengwasr, its live tests and its recordings. When it is set it
#     wins, so a developer's own token in their .Renviron never reaches a test's dev Data API.

# The Gateway's public prefix for the Data API: every path opengwasr asks for is under it.
gateway_url <- "https://api.opengwas.io/ogdb"

#' @param url The base URL, or `NULL` to read it from the environment.
#' @return A list: `url`, `key`, `user` (`NULL` through the Gateway, which names the user itself),
#'   and `scheme`, the name of the setting that supplied the key.
#' @noRd
api_credentials <- function(url = NULL, call = rlang::caller_env()) {
  url <- url %||% Sys.getenv("OPENGWAS_URL")
  dev_key <- Sys.getenv("OPENGWAS_DEV_KEY")
  if (nzchar(dev_key)) {
    # Kept: with no URL there is no request to make, so no API answer to pass on. A developer key
    # is for a dev Data API, never sent to the Gateway by default.
    if (!nzchar(url)) {
      og_abort(
        c("No OpenGWAS API URL found for the developer key.",
          i = "Set `OPENGWAS_URL` in your .Renviron, or the `opengwasr.url` option, then restart R."),
        class = "opengwasr_auth", setting = "OPENGWAS_URL", call = call
      )
    }
    user <- Sys.getenv("OPENGWAS_DEV_USER")
    return(list(url = sub("/+$", "", url), key = dev_key, user = if (nzchar(user)) user else "opengwasr-dev",
                scheme = "OPENGWAS_DEV_KEY"))
  }
  jwt <- Sys.getenv("OPENGWAS_JWT")
  # Kept: with no token there is no request to make, so no API answer to pass on.
  if (!nzchar(jwt)) {
    og_abort(c("No OpenGWAS token found.", i = auth_advice("OPENGWAS_JWT")),
             class = "opengwasr_auth", setting = "OPENGWAS_JWT", call = call)
  }
  # Kept: a token past its own expiry is refused by the Gateway whatever is asked, so no request.
  expires <- token_expiry(jwt)
  if (!is.na(expires) && expires <= Sys.time()) {
    og_abort(c(paste0("Your OpenGWAS token expired at ", format_utc(expires), "."), i = auth_advice("OPENGWAS_JWT")),
             class = "opengwasr_auth", setting = "OPENGWAS_JWT", expires = expires, call = call)
  }
  list(url = sub("/+$", "", if (nzchar(url)) url else gateway_url), key = jwt, user = NULL,
       scheme = "OPENGWAS_JWT", expires = expires)
}

# When an OpenGWAS token expires: its `exp` claim, a POSIXct in UTC, or `NA` when the token isn't a
# JWT that says. Read only to show it and to refuse an expired token before any request. The
# signature is the Gateway's to check, and the Gateway also refuses a token that a newer one has
# replaced, whatever its `exp` says: a date here never promises the token is accepted.
token_expiry <- function(token) {
  exp <- tryCatch({
    parts <- strsplit(token, ".", fixed = TRUE)[[1]]
    stopifnot(length(parts) == 3)
    payload <- chartr("-_", "+/", parts[[2]])
    payload <- paste0(payload, strrep("=", (4 - nchar(payload) %% 4) %% 4))
    jsonlite::fromJSON(rawToChar(jsonlite::base64_dec(payload)))$exp
  }, error = function(e) NULL)
  if (!is.numeric(exp) || length(exp) != 1 || !is.finite(exp)) return(as.POSIXct(NA_real_, tz = "UTC"))
  as.POSIXct(exp, origin = "1970-01-01", tz = "UTC")
}

# A time as opengwasr shows one to the user: in UTC, to the minute.
format_utc <- function(time) format(time, "%Y-%m-%d %H:%M UTC", tz = "UTC")

# What to tell a user whose key is missing or refused, by the setting that supplied it.
auth_advice <- function(setting) {
  if (identical(setting, "OPENGWAS_DEV_KEY")) {
    return("Set `OPENGWAS_DEV_KEY` in your .Renviron to your developer key, then restart R.")
  }
  paste0("Get a token from your OpenGWAS profile, <https://api.opengwas.io/profile/>, set `OPENGWAS_JWT` ",
         "to it in your .Renviron, then restart R.")
}

#' Add this Source's authentication to a request: the Bearer key, and the named user with a
#' developer key (the Gateway names the user itself, and must never be sent one).
#' @noRd
api_authorise <- function(src, req) {
  creds <- src$credentials()
  req <- httr2::req_auth_bearer_token(req, creds$key)
  if (is.null(creds$user)) req else httr2::req_headers(req, `X-OGDB-User` = creds$user)
}

#' Replace this Source's key wherever it appears in `x` (a string, or a list of them, names included), so that a
#' server that echoes the key back can't put it into a condition.
#' @noRd
api_redact <- function(src, x) {
  key <- src$credentials()$key
  scrub <- function(text) gsub(key, "<redacted>", text, fixed = TRUE)
  if (is.character(x)) return(scrub(x))
  if (is.list(x)) {
    # Member names too: a server could echo the key as a JSON member name.
    nm <- names(x)
    x[] <- lapply(x, function(item) api_redact(src, item))
    if (!is.null(nm)) names(x) <- scrub(nm)
  }
  x
}
