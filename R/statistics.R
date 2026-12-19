# og_statistics(): the optional, user-called derivation of the two fields an API subset leaves NA.
# The one deliberate exception to "opengwasr is thin" (CONTRIBUTING; ADR 0007, 19 December 2026):
# ogquery's own formula, ogquery/stats.py `association_statistics` (ADR 0104), not a new one.

#' Fill `beta` and `pval` from `z` and `se`
#'
#' The API's Indexed Variant Subset answer is lean: [og_variant_subset()] on an API Source returns
#' `z` and `se` but leaves `beta` and `pval` `NA`. `og_statistics()` fills them with ogquery's own
#' derivation (`association_statistics`, ogquery ADR 0104): `beta` is `z * se`, and `pval` is the
#' two-sided `erfc(|z| / sqrt(2))`, to a relative 1e-12. It fills only values that are `NA`, on
#' rows where `z` and `se` are both present and `se` is finite, leaves every other value and column as it was, and computes
#' nothing else. An infinite `z` with a finite `se` gives `beta` of `+/-Inf` and `pval` of 0. `pval` is
#' 0 beyond |z| of about 38.5.
#'
#' @param data A data frame with `z` and `se` columns, such as the rows of [og_associations()] or
#'   [og_variant_subset()]. A missing `beta` or `pval` column is added.
#' @return `data`, with `beta` and `pval` filled where they were `NA`.
#' @seealso [og_variant_subset()]
#' @examples
#' x <- data.frame(z = c(0, -1.25, 9), se = c(1, 0.02, 0.5), beta = NA_real_, pval = NA_real_)
#' og_statistics(x)
#' @export
og_statistics <- function(data) {
  call <- rlang::current_env()
  if (!is.data.frame(data)) {
    og_abort("`data` must be a data frame.", class = "opengwasr_argument", call = call)
  }
  missing <- setdiff(c("z", "se"), names(data))
  if (length(missing)) {
    og_abort(sprintf("`data` needs the column%s %s.", if (length(missing) > 1) "s" else "",
                     paste0("`", missing, "`", collapse = " and ")),
             class = "opengwasr_argument", call = call)
  }
  z <- as.numeric(data[["z"]])
  se <- as.numeric(data[["se"]])
  usable <- !is.na(z) & !is.na(se) & is.finite(se)
  # Exact names, and double columns (created when absent), with only the NA entries assigned.
  fill <- function(name, derived) {
    old <- if (name %in% names(data)) as.numeric(data[[name]]) else rep(NA_real_, nrow(data))
    at <- which(is.na(old) & usable)
    old[at] <- derived(at)
    old
  }
  data[["beta"]] <- fill("beta", function(at) z[at] * se[at])
  data[["pval"]] <- fill("pval", function(at) two_sided_p(z[at]))
  data
}

# ogquery's p_value_from_z, erfc(|z| / sqrt(2)), as 2 * pnorm(-|z|), to a relative 1e-12. pnorm
# gives 0 below about 1e-308, where ogquery's is still representable to |z| = 38.5, so there the
# log scale is exponentiated.
two_sided_p <- function(z) {
  p <- 2 * stats::pnorm(-abs(z))
  tiny <- which(is.finite(z) & p < 1e-300)
  p[tiny] <- 2 * exp(stats::pnorm(-abs(z[tiny]), log.p = TRUE))
  p
}
