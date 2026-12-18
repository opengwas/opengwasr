# Variant Misses of a query's result

`og_misses(x)` lists the identifiers a query asked for that named no
variant, and why. A Variant Miss is never a row: a missing variant isn't
a Missing Association. The Store Reader gives each miss one reason:

## Usage

``` r
og_misses(x)
```

## Arguments

- x:

  A data frame returned by a query function such as
  [`og_associations()`](https://opengwas.github.io/opengwasr/reference/og_associations.md).

## Value

A data frame with `identifier` (as the Store Reader spells it: an rsID
in lower case), `reason`, and the `store_id` and `release_id` of the
Store Release that missed it, in the order you asked; no rows when there
were none. As
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
does, it stops (class `opengwasr_no_provenance`) for a data frame that
carries none, and warns (class `opengwasr_provenance_stale`) and returns
`NULL` for one whose rows have changed.

## Details

- `swapped_alleles`: a CPRA with REF and ALT the wrong way round. It is
  never answered by its swap, whose effects would be for the other
  allele.

- `position_absent`: a CPRA, not swapped, at a position where the Store
  Release holds no variant.

- `cpra_absent`: a CPRA, not swapped, at a position where it holds a
  variant with other alleles.

- `indel_absent`: an indel the Store Release doesn't hold.

- `rsid_absent`: an rsID the Store Release doesn't hold.

A call that had misses also warns once, with class
`opengwasr_variant_misses` and the counts by reason in `w$counts`. Like
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md),
`og_misses()` describes the rows a query function returned, so read it
before you combine or subset the data frame.

A Local Source
([`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md))
reports Variant Misses. The API Source reports none yet, so its
`og_misses()` is an empty data frame.

## Examples

``` r
if (FALSE) { # \dontrun{
found <- og_associations(src, c("rs1421085", "16:53767042:C:T"), "OGS-00011:GCST003116")
og_misses(found)
} # }
```
