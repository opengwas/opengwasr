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
were none; its attribute `omitted`, when the Data API had misses it
didn't send, is at least how many, and `truncated` is `TRUE` when there
may be more (see above). As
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

Both Sources report them: a Local Source from the Store Reader, the API
Source from the Data API's Job. The Data API sends at most 1,000 misses
a Job. When it had more, the warning says so (`w$omitted`: at least how
many it didn't send), as does the attribute `omitted` of `og_misses()`;
the counts by reason are of the misses sent only. When a Job mixed your
CPRAs with ones opengwasr expanded from an rsID, the cut can't be split
between them: `w$truncated` and the attribute `truncated` say there may
be more, with no number.

## Examples

``` r
if (FALSE) { # \dontrun{
found <- og_associations(src, c("rs1421085", "16:53767042:C:T"), "OGS-00011:GCST003116")
og_misses(found)
} # }
```
