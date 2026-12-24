# Is a variant in the LD resource?

`og_ld_reflookup()` says whether each of `variants` is held by an LD
resource, so you can check instruments before clumping or building an LD
matrix. See
[`vignette("ld")`](https://opengwas.github.io/opengwasr/articles/ld.md).

## Usage

``` r
og_ld_reflookup(src, variants)
```

## Arguments

- src:

  A Source, from
  [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
  or
  [`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md).

- variants:

  CPRAs and rsIDs, or a data frame of Associations.

## Value

A data frame with
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
attached (`ld`, `ld_choice`, `absent`), one row per variant asked, in
the order asked: `cpra`, `rsid` (`NA` where not known: a CPRA given
without an `rsid` column) and `present`.

## Details

`variants` and the LD resource are as for
[`og_ld_proxies()`](https://opengwas.github.io/opengwasr/reference/og_ld_proxies.md),
on a Local Source too. An rsID stands for every CPRA it names, one row
each; an rsID no GWAS Store holds has one row with `cpra` `NA` and
`present` `FALSE`. A variant the LD resource doesn't hold is a row, not
a warning. One Job takes at most 10,000 variants; more are split.

## Examples

``` r
if (FALSE) { # \dontrun{
src <- og_api(ld = "EUR")
og_ld_reflookup(src, c("16:53767042:T:C", "rs1421085"))
} # }
```
