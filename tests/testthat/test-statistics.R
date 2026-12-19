# og_statistics(): the optional, user-called derivation of the two fields an API subset leaves NA.
# Expected values are ogquery 0.16's stats.association_statistics(z, se), run once, not opengwasr's.

within_five_ulps <- function(x, y) {
  if (length(x) != length(y) || !identical(is.na(x), is.na(y))) return(FALSE)
  missing <- is.na(x)
  if (!identical(x[missing], y[missing])) return(FALSE)
  infinite <- is.infinite(x) | is.infinite(y)
  if (!identical(x[infinite], y[infinite])) return(FALSE)
  at <- !missing & !infinite
  all(abs(x[at] - y[at]) <= 5 * .Machine$double.eps * pmax(abs(x[at]), abs(y[at])))
}

test_that("og_statistics() fills only missing beta and pval, including an extreme z", {
  data <- data.frame(
    z = c(0, -1.25, 9, 36.35, 47.8, Inf, NA_real_, 1),
    se = c(1, 0.02, 0.5, 0.01, 0.01, 2, 1, Inf),
    beta = c(99, -7, NA, NA, NA, NA, NA, NA),
    pval = c(0.25, NA, 0.8, NA, NA, NA, NA, NA),
    extra = letters[1:8]
  )
  x <- og_statistics(data)
  expect_identical(x$beta, c(99, -7, 4.5, 0.36350000000000005, 0.478, Inf, NA_real_, NA_real_))
  expect_true(within_five_ulps(
    x$pval,
    c(0.25, 0.21129954733371056, 0.8, 2.6276789493364937e-289, 0, 0, NA_real_, NA_real_)))
  expect_identical(x$extra, data$extra)
  expect_identical(x$z, data$z)
  expect_identical(x$se, data$se)
})
