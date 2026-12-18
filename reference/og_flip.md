# Re-sign rows for the other allele

`og_flip()` re-signs the rows where `flip` is `TRUE`: it negates `beta`
(and `z`, if you name one), takes `1 - eaf`, and swaps `a1` and `a2`.
Rows where `flip` is `FALSE` or `NA` are left alone, and a column you
set to `NULL` is skipped (the alleles are swapped only if neither is).
It knows nothing about CPRA. To make every effect for ALT after
[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md),
use `og_flip(x, !x$effect_is_alt)`; flipping the same rows twice gives
back your table.

## Usage

``` r
og_flip(data, flip, beta = "beta", z = NULL, eaf = "eaf", a1 = "a1", a2 = "a2")
```

## Arguments

- data:

  A data frame.

- flip:

  A logical vector, one per row of `data`.

- beta, z, eaf, a1, a2:

  The names of the columns to re-sign, or `NULL` to skip one.

## Value

`data`, with those rows re-signed. `a1` and `a2` keep their type: a
factor stays a factor, with its levels extended by any allele the swap
brings in.

## See also

[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)

## Examples

``` r
x <- data.frame(a1 = c("G", "T"), a2 = c("A", "C"), beta = c(0.5, -0.25), eaf = c(0.2, 0.9))
og_flip(x, c(FALSE, TRUE))
#>   a1 a2 beta eaf
#> 1  G  A 0.50 0.2
#> 2  C  T 0.25 0.1
```
