# An Analysis's Associations at an Indexed Variant Subset, such as HapMap3

A GWAS Store can hold an **Indexed Variant Subset**: every Analysis's
Associations at a standard set of variants, such as the roughly 1.2
million HapMap3 variants that LD score regression reads, stored so that
one Analysis's can be read quickly. `og_variant_subset()` returns them,
one row per variant of the subset that the Analysis holds, with the
columns of
[`og_associations()`](https://opengwas.github.io/opengwasr/reference/og_associations.md)
and the rows in its order. See
[`vignette("large-queries-and-jobs")`](https://opengwas.github.io/opengwasr/articles/large-queries-and-jobs.md).

## Usage

``` r
og_variant_subset(
  src,
  analyses,
  subset,
  observed_only = FALSE,
  original_units = FALSE,
  releases = NULL
)
```

## Arguments

- src:

  A Source from
  [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
  or
  [`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md).

- analyses:

  Analysis identifiers, such as `"OGS-00013:GCST90475090"`.

- subset:

  The name of the Indexed Variant Subset, such as `"hm3"`.

- observed_only:

  Leave out Imputed Associations (`association_status == "imputed"`).

- original_units:

  Give `beta` and `se` in the trait's original units, as in
  [`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md).

- releases:

  Store Releases to use, as in
  [`og_analyses()`](https://opengwas.github.io/opengwasr/reference/og_analyses.md).

## Value

A data frame with the columns of
[`og_associations()`](https://opengwas.github.io/opengwasr/reference/og_associations.md)
and
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
attached.

## Details

On a Local Source
([`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md))
the Store Release answers from its named subset: a Dense Store Release,
or a Hybrid one through its Dense Component. Each Analysis is read as
its own Job, so several Analyses run as several Jobs. The subset's name
is in
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md).

A subset the Store Release doesn't index, and any subset of a Ragged
Store Release, which carries none, is refused, with class
`opengwasr_indexed_subset_unavailable`, a kind of `opengwasr_refusal`.
The subsets the Store Release does index are in `e$indexed_subsets`.

On the API Source
([`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md))
the Data API sends the subset's statistics as columns and its variant
identities once per Store Release. The answer has the same rows and
columns as a Local Source's, except that the lean payload carries no
`beta` or `pval`, so those are `NA`. Call
[`og_statistics()`](https://opengwas.github.io/opengwasr/reference/og_statistics.md)
to fill them from `z` and `se` with ogquery's own derivation.

## Examples

``` r
if (FALSE) { # \dontrun{
src <- og_local("/data/opengwas/OGS-00013")
hm3 <- og_variant_subset(src, "OGS-00013:GCST90475090", subset = "hm3")
} # }
```
