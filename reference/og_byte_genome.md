# Build a Byte Genome from your own GRCh38 FASTA

`og_byte_genome()` writes a **Byte Genome**, the reference
[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)
aligns against offline (`genome = path`), from a GRCh38 FASTA, plain or
bgzipped, with no index. It is a call to the Store Reader's FASTA writer
(ogquery 0.24), which reads the FASTA once, keeps the 25 primary contigs
(`1` to `22`, `X`, `Y`, `MT`, in any order, named `chr1` or `1`) and
passes the rest over. Building one from the whole genome takes a few
minutes and needs about twice the genome's size (3.1 GB) free beside
`path` while it runs.

## Usage

``` r
og_byte_genome(fasta, path, check_assembly = TRUE)
```

## Arguments

- fasta:

  The path of a GRCh38 FASTA, plain or gzipped.

- path:

  Where to write the Byte Genome. Its sidecar, `<path>.json`, is written
  beside it.

- check_assembly:

  Whether to refuse a FASTA whose contigs are not GRCh38's lengths and a
  FASTA lacking a primary contig. `FALSE` is for a part of GRCh38 or
  your own test sequence, which is then called GRCh38: a real FASTA
  keeps the check.

## Value

`path`, invisibly, with the Byte Genome's sequence digest in
`og_provenance(x)$sequence_digest`.

## Details

A FASTA that is not GRCh38 (a contig of another length), or lacks a
primary contig, is refused with class `opengwasr_byte_genome_refused`
(also `opengwasr_refusal`), and nothing is written. `e$reason` is the
Store Reader's: `"not_grch38"`, `"missing_contigs"`, `"repeated_contig"`
or `"not_fasta"`. A `path` that exists is never overwritten (class
`opengwasr_argument`).

## Examples

``` r
if (FALSE) { # \dontrun{
og_byte_genome("/data/ref/GRCh38.primary_assembly.fa.gz", "/data/ref/grch38.bytes")
} # }
```
