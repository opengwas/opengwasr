#' Check the API and your access
#'
#' `og_status()` reports whether the API is up and the limits it applies. `og_user()` reports who
#' you are signed in as, and your allowance.
#'
#' A Local Source has no API to ask: both refuse it (`opengwasr_local_unsupported`); check its
#' setup with [og_local_check()].
#'
#' @param src A Source, from [og_api()].
#' @return A list (class `og_status` or `og_user`, with a print method). Read its fields in scripts:
#'   `status$ready`, `status$execution$limits`; `user$user`, `user$tier`, `user$allowance`,
#'   `user$concurrency_budget`. Through the OpenGWAS Gateway, `user$allowance_limit` and
#'   `user$allowance_remaining` are the requests your allowance holds and has left, and
#'   `user$allowance_reset` when it resets; an error for a used-up allowance (class
#'   `opengwasr_rate_limited`) carries the same three fields. Signed in with `OPENGWAS_JWT`,
#'   `user$token_expires` is when your token expires, read from the token (`NA` if it doesn't say).
#' @examples
#' \dontrun{
#' src <- og_api()
#' og_status(src)
#' og_user(src)
#' }
#' @export
og_status <- function(src) UseMethod("og_status")

#' @rdname og_status
#' @export
og_user <- function(src) UseMethod("og_user")

#' @export
og_status.og_api_source <- function(src) {
  structure(api_perform(src, "api/status"), class = c("og_status", "list"))
}

#' @export
og_user.og_api_source <- function(src) {
  resp <- api_response(src, "api/user")
  # Through the Gateway, the allowance that limits you is the Gateway's, in its X-Allowance-* headers;
  # when your token expires is the token's own.
  structure(c(api_parse(resp), resp_allowance(resp), if (!is.null(src$token_expires)) list(token_expires = src$token_expires)),
            class = c("og_user", "list"))
}

#' @export
print.og_status <- function(x, ...) {
  limits <- x$execution$limits
  cat("\u2500\u2500 OpenGWAS API \u2500\u2500\n")
  cat(if (isTRUE(x$ready)) "\u2714 Ready\n" else "\u2716 Not ready\n")
  if (!is.null(limits$result_rows)) {
    cat("\u2022 Most Associations one Job returns: ", big_number(limits$result_rows), "\n", sep = "")
  }
  if (!is.null(limits$result_unread_seconds)) {
    cat("\u2022 Unread Job results kept for: ", format_duration(limits$result_unread_seconds), "\n", sep = "")
  }
  queue <- limits$admission$principal_queue_capacity
  if (!is.null(queue)) cat("\u2022 Jobs one user may have queued: ", queue, "\n", sep = "")
  invisible(x)
}

#' @export
print.og_user <- function(x, ...) {
  cat("\u2500\u2500 Signed in \u2500\u2500\n")
  cat("\u2022 User: ", sub("^user:", "", x$user), "\n", sep = "")
  # Through the Gateway, the Data API's tier and allowance are the Gateway's own, not yours.
  if (is.null(x$allowance_limit)) {
    cat("\u2022 Tier: ", x$tier, "\n", sep = "")
    cat("\u2022 Allowance: ", big_number(x$allowance), "\n", sep = "")
  } else {
    cat("\u2022 ", allowance_text(x), "\n", sep = "")
  }
  cat("\u2022 Jobs running at once: ", x$concurrency_budget, "\n", sep = "")
  if (!is.null(x$token_expires)) cat("\u2022 Token ", token_validity(x$token_expires), "\n", sep = "")
  invisible(x)
}

# "valid until <time>", or that the token doesn't say.
token_validity <- function(expires) {
  if (is.na(expires)) "expiry unknown (the token doesn't say)" else paste0("valid until ", format_utc(expires))
}

format_duration <- function(seconds) {
  if (seconds %% 3600 == 0) paste0(seconds / 3600, " h")
  else if (seconds %% 60 == 0) paste0(seconds / 60, " min")
  else paste0(seconds, " s")
}
