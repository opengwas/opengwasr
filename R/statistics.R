# og_statistics(): the optional, user-called derivation of the two fields an API subset leaves NA.
# The one deliberate exception to "opengwasr is thin" (CONTRIBUTING; ADR 0007, 19 December 2026):
# ogquery's own formula, ogquery/stats.py `association_statistics` (ADR 0104), not a new one.

#' Fill `beta` and `pval` from `z` and `se`
#'
#' The API's Indexed Variant Subset answer is lean: [og_variant_subset()] on an API Source returns
#' `z` and `se` but leaves `beta` and `pval` `NA`. `og_statistics()` fills them with ogquery's own
#' derivation (`association_statistics`, ogquery ADR 0104): `beta` is `z * se`, and `pval` is the
#' two-sided `erfc(|z| / sqrt(2))`. It fills only values that are `NA`, on rows where `z` and `se`
#' are both present and `se` is finite, leaves every other value and column as it was, and computes
#' nothing else. An infinite `z` with a finite `se` gives `beta` of `+/-Inf` and `pval` of 0. A
#' `pval` below about 1e-308 is 0, as in ogquery.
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
  z <- as.numeric(data$z)
  se <- as.numeric(data$se)
  usable <- !is.na(z) & !is.na(se) & is.finite(se)
  beta <- ifelse(usable, z * se, NA_real_)
  pval <- ifelse(usable, erfc_of_z(z), NA_real_)
  fill <- function(old) if (is.null(old)) rep(NA_real_, nrow(data)) else as.numeric(old)
  old_beta <- fill(data$beta)
  old_pval <- fill(data$pval)
  data$beta <- ifelse(is.na(old_beta), beta, old_beta)
  data$pval <- ifelse(is.na(old_pval), pval, old_pval)
  data
}

# ogquery's p_value_from_z: erfc(|z| / sqrt(2)), where y = |z| / sqrt(2) is rounded first. R has no
# erfc, so it is 2 * pnorm(-y * sqrt(2)); y * sqrt(2) is carried as a double-double (Dekker's exact
# product, plus sqrt(2)'s low part) and pnorm's argument is corrected by exp(-x_hi * x_lo), so a
# tail value agrees with libm's erfc to a few ulps rather than the 1e-14 a plain pnorm(-|z|) loses.
erfc_of_z <- function(z) {
  y <- abs(z) / sqrt(2)
  root2_lo <- -9.667293313452913e-17 # sqrt(2) minus its double
  split <- function(a) { t <- 134217729 * a; hi <- t - (t - a); list(hi = hi, lo = a - hi) }
  a <- split(y)
  b <- split(sqrt(2))
  x_hi <- y * sqrt(2)
  x_lo <- ((a$hi * b$hi - x_hi) + a$hi * b$lo + a$lo * b$hi) + a$lo * b$lo + y * root2_lo
  x_lo[!is.finite(x_lo)] <- 0
  p <- 2 * stats::pnorm(-x_hi) * exp(-x_hi * x_lo)
  # pnorm gives 0 below p = 1e-308 and loses subnormal bits; ogquery's erfc keeps them to |z| = 38.5.
  tiny <- which(is.finite(z) & (!is.finite(p) | p < 1e-300))
  p[tiny] <- 2 * exp(stats::pnorm(-x_hi[tiny], log.p = TRUE) - x_hi[tiny] * x_lo[tiny])
  p[is.infinite(z)] <- 0
  p
}
