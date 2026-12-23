# Find each row's CPRA

`og_cpra()` names each variant of your table by its CPRA,
`chromosome:position:REF:ALT` on GRCh38, against a reference genome, and
says whether your effect allele `a1` is ALT. It leaves your statistics
alone: re-sign them with
[`og_flip()`](https://opengwas.github.io/opengwasr/reference/og_flip.md).

## Usage

``` r
og_cpra(
  data,
  chr = "chr",
  pos = "pos",
  a1 = "a1",
  a2 = "a2",
  ref = NULL,
  genome = NULL
)
```

## Arguments

- data:

  A data frame, one row per variant.

- chr, pos, a1, a2:

  The names of the columns holding the chromosome, the 1-based GRCh38
  position (whole numbers; with a Byte Genome (`genome`), `NA` keeps its
  row, with status `position_missing`; through the API, the default, a
  table with an `NA` position is refused, class `opengwasr_argument`,
  until ogdb-api#316), the effect allele and the other allele.

- ref:

  The name of a column holding the allele your table declares to be REF
  (`NA` or `""` for rows that declare none), or `NULL`. An indel's
  alleles alone don't say which is REF, so name it for indels.

- genome:

  The path of a Byte Genome file, or `NULL` (the default) to align
  through the API.

## Value

`data`, every row in its order, with five columns added: `cpra`, `ref`,
`alt`, `effect_is_alt` and `status`. Where `status` isn't `"ok"` the
first four are `NA`, and one warning (class `opengwasr_cpra_unaligned`,
with `w$counts`, the rows by status) says so. The Byte Genome's sequence
digest is in `og_provenance(x)$sequence_digest`. A `data` that already
has any of the five columns is refused, class
`opengwasr_cpra_column_clash`, with the clashing names in `e$columns`.

## Details

By default it aligns through the OpenGWAS API, with the same credentials
as
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md).
With a **Byte Genome** (`genome`, a path) it aligns offline, with the
Store Reader's alignment, and needs Python with ogquery as a Local
Source does (see
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)).

## See also

[`og_flip()`](https://opengwas.github.io/opengwasr/reference/og_flip.md)

## Examples

``` r
if (FALSE) { # \dontrun{
aligned <- og_cpra(my_gwas, ref = "ref_allele", genome = "grch38.bytes")
} # }
```
