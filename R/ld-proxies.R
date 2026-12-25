#' LD proxies
#'
#' `og_ld_proxies()` finds the variants in LD with each of `variants`: every variant within `kb`
#' kilobases whose r² with it is at least `r2`, strongest first. It is an LD lookup, for questions
#' about LD itself. It never substitutes one variant's Associations for another's (see
#' `vignette("ld")`).
#'
#' `variants` are as for [og_ld_matrix()], and the LD resource is chosen the same way: the Source's
#' `ld` (`og_api(ld = )`), else the default of the Assigned Ancestry of the Associations' Analyses.
#' A Local Source answers from its LD Store or Genotype Store (`og_local(ld = )`), by the same rules; one whose LD
#' resource is a PLINK Reference, or that has none, is refused (class
#' `opengwasr_local_unsupported`). Variants the LD resource doesn't hold
#' have no proxies, and give a warning of class `opengwasr_ld_absent_variants`. Left out, `r2` and
#' `kb` are the proxies defaults of the Data API and of ogquery, on either Source: r² 0.8 (not the LD
#' resource's `t_far`, which clumping uses), within 10,000 kb or the LD resource's far reach
#' (`far_bp`), whichever is less. Given, they are sent as given, and the API refuses an `r2` and `kb` the LD resource can't
#' answer exactly (`opengwasr_ld_refusal`, with `reason` and the resource's limits). One Job takes at
#' most 1,000 variants; more are split.
#'
#' @inheritParams og_ld_matrix
#' @param src A Source, from [og_api()] or [og_local()].
#' @param r2 The smallest r² of a proxy; `NULL` for the proxies default, 0.8 (not `t_far`).
#' @param kb The window, in kilobases either side of the variant; `NULL` for the proxies default,
#'   10,000 kb or the LD resource's `far_bp`, whichever is less.
#' @return A data frame with [og_provenance()] attached (`ld`, `ld_choice`, `absent`), one row per
#'   proxy: `query` (the variant given) and `proxy` (its LD proxy), both CPRAs, as the API names
#'   them; `r` (signed, for the ALT of both), `r2` and `distance` (base pairs). Ordered by `query`
#'   as asked, then by r² (strongest first).
#' @examples
#' \dontrun{
#' src <- og_api(ld = "EUR")
#' px <- og_ld_proxies(src, "16:53767042:T:C")
#' head(px)
#' }
#' @export
og_ld_proxies <- function(src, variants, r2 = NULL, kb = NULL) UseMethod("og_ld_proxies")

#' @export
og_ld_proxies.og_api_source <- function(src, variants, r2 = NULL, kb = NULL) {
  check_local_ld_store(src, "og_ld_proxies")
  # Kept: R argument types. Which r2 and kb the LD resource can answer is the API's to say.
  check_clump_settings(r2, kb)
  ld_query(src, "api/ld/proxies", variants, list(
    pieces = function(n, limits) dim_chunks(split_dim(n, limits$ld_proxies)),
    body = given_settings(r2, kb),
    assemble = ld_proxies_assemble))
}

ld_proxies_assemble <- function(results, ctx) {
  rows <- result_rows(results)
  if (nrow(rows) == 0) {
    return(data.frame(query = character(), proxy = character(), r = numeric(), r2 = numeric(),
                      distance = integer(), stringsAsFactors = FALSE))
  }
  out <- data.frame(query = rows$query, proxy = rows$proxy, r = rows$r, r2 = rows$r2,
                    distance = rows$distance, stringsAsFactors = FALSE)
  out <- out[order(match(out$query, ctx$cpras), -out$r2, method = "radix"), , drop = FALSE]
  rownames(out) <- NULL
  out
}
