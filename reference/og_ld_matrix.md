# LD matrices

`og_ld_matrix()` returns the signed LD correlation r between every pair
of `variants`, read from an LD Store. See
[`vignette("ld")`](https://opengwas.github.io/opengwasr/articles/ld.md).

## Usage

``` r
og_ld_matrix(src, variants, fill = NULL)
```

## Arguments

- src:

  A Source, from
  [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
  or
  [`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md),
  which carries the LD resource.

- variants:

  CPRAs and rsIDs, or a data frame of Associations.

- fill:

  A number for every pair the LD resource doesn't hold, sent as the
  API's `fill`; `NULL` (the default) leaves them `NA`.

## Value

A numeric matrix (class `og_ld_matrix`, which is also a `matrix`) with
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
attached: `ld` (the LD Store that answered), `ld_choice` (`"user"`,
`"ancestry_default"` or `"matched"`), `ld_from` and `absent`.

## Details

From an LD Store, the matrix is named by CPRA, on both dimensions, and r
is for the ALT allele of each: a positive r means the ALT alleles of the
two variants go together, as `beta`, `z` and `eaf` are for ALT on every
Association (ADR 0007). From a PLINK Reference, r is for each variant's
`.bim` A1 allele instead, which is ALT only where the reference puts it
first (below). `variants` are CPRAs or rsIDs (an rsID stands for every
CPRA it names), or a data frame of Associations, whose `cpra` column
names the variants and whose Analyses' Assigned Ancestry chooses the LD
Store when the Source has no LD resource. A variant the LD Store doesn't
hold is left out of the matrix, with a warning of class
`opengwasr_ld_absent_variants` (`count`, `ids`); they are in
`og_provenance(m)$absent`.

An LD resource doesn't hold every pair: a pair it doesn't hold is `NA`,
whether its r² is below the resource's Far Threshold (`t_far`) or it
isn't measured at all (further apart than `far_bp`, or on different
chromosomes). `fill` gives a number for every such pair, of either kind,
as the LD resource's own `fill` does: see
[`vignette("ld")`](https://opengwas.github.io/opengwasr/articles/ld.md).
One Job takes at most 500 variants; more are split into several Jobs and
put back together, so the matrix covers every pair. The API judges each
Job on its own, so a Job of only variants on a chromosome the LD
resource doesn't hold, such as Y in Pan-UKB, is refused
(`chromosome_not_held`) even where the whole request, in one Job, would
have answered with them absent.

The LD is the Source's LD resource: on the API Source its `ld`
(`og_api(ld = )`), else the default LD resource of the Assigned Ancestry
of the Associations' Analyses (refused for Unassigned or mixed
ancestries, and for variants given without Analyses). For other LD, pass
another Source, such as `og_api(inherit = src, ld = "EUR")`.

On a Local Source, PLINK computes the matrix on your machine from its
PLINK Reference (`og_local(bfile = )`). Its LD isn't adjusted for
principal components, so the first call in a session to read each PLINK
Reference warns, with class `opengwasr_plink_unadjusted` (see
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)).
Variants are matched to the reference by rsID (a CPRA by its `rsid`
column, if `variants` is a data frame that has one, else by the Source's
Store Releases' variant table); those with no rsID, or not in the
reference, are left out, with a message (class
`opengwasr_plink_unmatched`, `count`). An LD-only Local Source
(`og_local(bfile = )` with no `gwas`) has nothing to look a CPRA up in,
so CPRAs without an `rsid` column are refused (class
`opengwasr_gwas_store_required`, with the CPRAs in `cpras`, and the ways
round in `forms`: see
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)).
A Local Source with no LD resource is refused
(`opengwasr_ld_resource_required`). The matrix holds every pair, in the
order of `variants`, and is named `<rsid>_<allele>_<allele>` with the
reference's alleles, A1 first: the sign of r refers to A1, the first
one, which is not necessarily ALT. Check it against the CPRA's ALT
before reading r with an Association's `beta`. `fill` has nothing to
fill. Provenance's `ld` is the reference's path.

A request the LD resource can't answer is refused by the API
(`opengwasr_ld_refusal`, with `reason` and the resource's limits); an
`ld` the registry doesn't know, or a choice of LD resource that can't be
made without guessing, is refused by opengwasr
(`opengwasr_ld_unmatched`, with the registry in `ld_stores`).

## Examples

``` r
if (FALSE) { # \dontrun{
src <- og_api(ld = "EUR")
m <- og_ld_matrix(src, c("16:53772541:A:G", "16:53767042:T:C"))
og_provenance(m)$ld
} # }
```
