# A GWAS Store's Rho Matrix

`og_rho()` returns the Rho Matrix of a GWAS Store: Rho, the null
correlation of z-scores, for every pair of its Analyses, as opengwasdb
estimated it from their Observed null z-scores. A Local Source
([`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md))
reads it from the Store Release it holds, and gives the same matrix.

## Usage

``` r
og_rho(src, store)
```

## Arguments

- src:

  A Source, from
  [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
  or
  [`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md).

- store:

  A GWAS Store id, such as `"OGS-00009"`: the Rho Matrix of the one
  Store Release the Source serves (or, for a Local Source, holds) for
  it.

## Value

A symmetric numeric matrix, its rows and columns named by Analysis `id`,
with 1 on the diagonal, and `NA` for a pair with too few shared null
variants to estimate Rho.
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
is attached: the Store Release in `store_releases`, and `n_null`, the
matrix of how many null variants supported each pair (0 on the
diagonal).

## Details

Only a GWAS Store with a Dense Layout (a Dense Store Release, or the
Dense Component of a Hybrid's) carries a Rho Matrix. A Hybrid's leaves
out its Overflow-only Analyses, which have no Observed Associations to
estimate Rho from. One without it is refused, with class
`opengwasr_rho_unavailable`, a kind of `opengwasr_refusal`; the message
says why.

## Examples

``` r
if (FALSE) { # \dontrun{
rho <- og_rho(og_api(), store = "OGS-00009")
rho[1:3, 1:3]
og_provenance(rho)$n_null[1:3, 1:3]
} # }
```
