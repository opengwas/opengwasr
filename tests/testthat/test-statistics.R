# og_statistics(): the optional, user-called derivation of the two fields an API subset leaves NA.
# Expected values are ogquery 0.16's stats.association_statistics(z, se), run once, not opengwasr's.

# ogquery's p_value_from_z is held to a relative 1e-12 here, with an absolute floor of 1e-320 where
# its result is subnormal (below 2.2e-308 the relative error of any p is meaningless).
close_to_ogquery <- function(x, y) {
  if (length(x) != length(y) || !identical(is.na(x), is.na(y))) return(FALSE)
  at <- !is.na(x)
  all(abs(x[at] - y[at]) <= pmax(1e-12 * abs(y[at]), 1e-320))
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
  expect_true(close_to_ogquery(
    x$pval,
    c(0.25, 0.21129954733371056, 0.8, 2.6276789493364937e-289, 0, 0, NA_real_, NA_real_)))
  expect_identical(x$extra, data$extra)
  expect_identical(x$z, data$z)
  expect_identical(x$se, data$se)
})

test_that("og_statistics()'s pval is ogquery's to a relative 1e-12, from z = 3.5 to the underflow edge", {
  z <- c(3.505859375, 36.35, 37.25, 37.4677734375, 38.5)
  # ogquery 0.16 stats.p_value_from_z(z), run once.
  expected <- c(0.0004551356163180643, 2.6276789493364937e-289, 1.0595777559854789e-303,
                3.085200833741272e-307, 5e-324)
  x <- og_statistics(data.frame(z = z, se = 1))
  expect_true(close_to_ogquery(x$pval, expected))
  expect_identical(x$beta, z)
})
