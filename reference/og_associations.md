# Associations of variants in Analyses

Returns the Associations of `variants` in `analyses`: for example, the
outcome data for your instruments. Variants are rsIDs or CPRAs (see
[`vignette("opengwasr")`](https://opengwas.github.io/opengwasr/articles/opengwasr.md)),
mixed. The query runs as Jobs on the API, and `og_associations()` waits
for them (see
[`vignette("large-queries-and-jobs")`](https://opengwas.github.io/opengwasr/articles/large-queries-and-jobs.md)).

## Usage

``` r
og_associations(
  src,
  variants,
  analyses,
  observed_only = FALSE,
  original_units = FALSE,
  releases = NULL
)
```

## Arguments

- src:

  A Source, from
  [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
  or
  [`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md).

- variants:

  rsIDs and CPRAs (GRCh38 `chromosome:position:REF:ALT`), such as
  `c("rs1421085", "16:53767042:T:C")`.

- analyses:

  Analysis identifiers (see
  [`og_analyses()`](https://opengwas.github.io/opengwasr/reference/og_analyses.md)).

- observed_only:

  Leave out Imputed Associations (`association_status == "imputed"`).

- original_units:

  Give `beta` and `se` in the trait's original units, as in
  [`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md).

- releases:

  Store Releases to use, as in
  [`og_analyses()`](https://opengwas.github.io/opengwasr/reference/og_analyses.md).

## Value

A data frame with
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
attached.

## Details

An rsID is resolved to every CPRA it names in the Analyses' GWAS Stores
(a multiallelic site names several), and you get every match; opengwasr
never picks one. An rsID no GWAS Store holds has no Associations. A
Local Source
([`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md))
reports it as a Variant Miss (reason `rsid_absent`): one warning of
class `opengwasr_variant_misses`, counted by reason in `counts`, and
[`og_misses()`](https://opengwas.github.io/opengwasr/reference/og_misses.md)
lists it; an rsID dbSNP has merged is answered by its current one, with
a message of class `opengwasr_rsid_alias`. The API Source gives, until
the Data API reports Variant Misses (ogdb-api#251), a warning of class
`opengwasr_unresolved_variants`, with the number as `count` and the
rsIDs as `ids`, and an empty
[`og_misses()`](https://opengwas.github.io/opengwasr/reference/og_misses.md).
A variant an Analysis doesn't hold has no row. There is no LD-proxy
option (ADR 0004): Reference-Completed Store Releases already hold an
Imputed Association for most variants a source didn't report.

The columns are those of
[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md).
Every row has a `cpra`; its `rsid` is `NA` for a variant that has no
rsID (the API sends `"."`).

One Job takes at most 1,000 distinct variants (CPRAs, after rsIDs are
resolved), 100 Analyses and Analyses from 10 GWAS Stores. A larger
request is split into several Jobs, run a few at a time
(`og_api(max_in_flight = )`), and put back together: you get the rows an
unsplit request would give, with every Job in
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md).
The rows come in the API's order, however many Jobs answered and
whatever order you gave the Analyses and variants in: by GWAS Store,
Store Release and Analysis, then genome order (chromosome 1-22, X, Y, MT
and other contigs by name; then position; then REF and ALT, as the Store
Reader orders CPRAs). A request the API refuses as too costly
(`opengwasr_request_too_large`) is never split to get round that: see
[`vignette("large-queries-and-jobs")`](https://opengwas.github.io/opengwasr/articles/large-queries-and-jobs.md).

## Examples

``` r
if (FALSE) { # \dontrun{
src <- og_api()
og_associations(src, c("rs1421085", "16:53767042:T:C"), "OGS-00011:GCST003116")
} # }
```
