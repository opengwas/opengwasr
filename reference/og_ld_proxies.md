# LD proxies

`og_ld_proxies()` finds the variants in LD with each of `variants`:
every variant within `kb` kilobases whose r² with it is at least `r2`,
strongest first. It is an LD lookup, for questions about LD itself. It
never substitutes one variant's Associations for another's (see
[`vignette("ld")`](https://opengwas.github.io/opengwasr/articles/ld.md)).

## Usage

``` r
og_ld_proxies(src, variants, r2 = NULL, kb = NULL)
```

## Arguments

- src:

  A Source, from
  [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md).

- variants:

  CPRAs and rsIDs, or a data frame of Associations.

- r2:

  The smallest r² of a proxy; `NULL` for the LD resource's own, 0.8.

- kb:

  The window, in kilobases either side of the variant; `NULL` for the LD
  resource's own.

## Value

A data frame with
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
attached (`ld`, `ld_choice`, `absent`), one row per proxy: `query` (the
variant given) and `proxy` (its LD proxy), both CPRAs, as the API names
them; `r` (signed, for the ALT of both), `r2` and `distance` (base
pairs). Ordered by `query` as asked, then by r² (strongest first).

## Details

`variants` are as for
[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md),
and the LD resource is chosen the same way: the Source's `ld`
(`og_api(ld = )`), else the default of the Assigned Ancestry of the
Associations' Analyses. A Local Source is refused: it reads no LD
resources yet. Variants the LD resource doesn't hold have no proxies,
and give a warning of class `opengwasr_ld_absent_variants`. Left out,
`r2` and `kb` are the LD resource's own: r² 0.8, within 10,000 kb or its
far reach (`far_bp`), whichever is less. Given, they are sent as given,
and the API refuses an `r2` and `kb` the LD resource can't answer
exactly (`opengwasr_ld_refusal`, with `reason` and the resource's
limits). One Job takes at most 1,000 variants; more are split.

## Examples

``` r
if (FALSE) { # \dontrun{
src <- og_api(ld = "EUR")
px <- og_ld_proxies(src, "16:53767042:T:C")
head(px)
} # }
```
