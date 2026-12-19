# Fill `beta` and `pval` from `z` and `se`

The API's Indexed Variant Subset answer is lean:
[`og_variant_subset()`](https://opengwas.github.io/opengwasr/reference/og_variant_subset.md)
on an API Source returns `z` and `se` but leaves `beta` and `pval` `NA`.
`og_statistics()` fills them with ogquery's own derivation
(`association_statistics`, ogquery ADR 0104): `beta` is `z * se`, and
`pval` is the two-sided `erfc(|z| / sqrt(2))`, to a relative 1e-12. It
fills only values that are `NA`, on rows where `z` and `se` are both
present and `se` is finite, leaves every other value and column as it
was, and computes nothing else. An infinite `z` with a finite `se` gives
`beta` of `+/-Inf` and `pval` of 0. `pval` is 0 beyond \|z\| of about
38.5.

## Usage

``` r
og_statistics(data)
```

## Arguments

- data:

  A data frame with `z` and `se` columns, such as the rows of
  [`og_associations()`](https://opengwas.github.io/opengwasr/reference/og_associations.md)
  or
  [`og_variant_subset()`](https://opengwas.github.io/opengwasr/reference/og_variant_subset.md).
  A missing `beta` or `pval` column is added.

## Value

`data`, with `beta` and `pval` filled where they were `NA`.

## See also

[`og_variant_subset()`](https://opengwas.github.io/opengwasr/reference/og_variant_subset.md)

## Examples

``` r
x <- data.frame(z = c(0, -1.25, 9), se = c(1, 0.02, 0.5), beta = NA_real_, pval = NA_real_)
og_statistics(x)
#>       z   se   beta         pval
#> 1  0.00 1.00  0.000 1.000000e+00
#> 2 -1.25 0.02 -0.025 2.112995e-01
#> 3  9.00 0.50  4.500 2.257177e-19
```
