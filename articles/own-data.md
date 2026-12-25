# Your own data: bringing summary statistics to CPRA

Every variant in OpenGWAS is named by its **CPRA**,
`chromosome:position:REF:ALT` on GRCh38, and every effect is for ALT
(see
[CPRA](https://opengwas.github.io/opengwasr/articles/opengwasr.html#cpra)).
Your own summary statistics usually name a variant by its chromosome,
position, effect allele and other allele, and their effect is for the
effect allele their source reported, which may be REF or ALT. To join
them to OpenGWAS data you need two steps, each its own function:

1.  **[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)**
    finds each row’s CPRA, against the GRCh38 reference genome, and says
    whether your effect allele is ALT. It leaves your statistics alone.
2.  **[`og_flip()`](https://opengwas.github.io/opengwasr/reference/og_flip.md)**
    re-signs the statistics of the rows whose effect allele isn’t ALT.

Neither is a query on a Source: they work on your table, and the rows of
a Store Release are already CPRAs. This vignette follows one journey:
align a table through the API, work offline with a Byte Genome, re-sign
the effects, and join the result to a GWAS Store.

> **Status.** This is the tutorial for epic \#53. Every chunk is
> `eval = FALSE` until the ticket named below builds what it shows and
> turns it on, and every output block is hand-written, marked
> `# illustrative`, and shaped exactly as opengwasr will return it,
> except that the four chunks \#64 turned on (`cpra-offline`,
> `cpra-column-clash`, `cpra-flip`, `cpra-join`) and the three \#70
> turned on (`byte-genome`, `byte-genome-not-grch38`,
> `byte-genome-missing`) show real output; `cpra-join`’s includes the
> Variant Miss warning \#56 added. Only the setup chunks run, and the
> chunks a ticket has turned on (as `eval = local_ready`, with real
> output). The offline chunks read the Byte Genome of opengwasdb’s 0.4.0
> contract bundle, which comes with the package: a small synthetic
> genome, so the offline example’s positions are made up. The API chunks
> (`cpra-api`, `cpra-api-ref`) evaluate only once they are recorded
> against a Data API that serves `/align` (ogdb-api#217): \#66 records
> them, or a ticket that lands after the API serves it. Until then they
> stay `eval = FALSE`, even when \#65 is merged. The offline chunks turn
> on with their own ticket.
>
> | Ticket | Chunks |
> |----|----|
> | \#64, [`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md) offline, and [`og_flip()`](https://opengwas.github.io/opengwasr/reference/og_flip.md) | `cpra-offline`, `cpra-column-clash`, `cpra-flip`, `cpra-join` |
> | \#65, [`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md) through the API | `cpra-api`, `cpra-api-ref` |
> | \#70, [`og_byte_genome()`](https://opengwas.github.io/opengwasr/reference/og_byte_genome.md) | `byte-genome`, `byte-genome-not-grch38`, `byte-genome-missing` |
> | Setup, always evaluated | `recordings`, `library`, `end-recordings` |
>
> **Not recorded yet (#66).** `cpra-api` and `cpra-api-ref` stay
> `eval = FALSE`: on 21 December 2026 the development Data API (ogdb-api
> `a2eedc11`) reports `/api/align` unavailable
> (`OGDB_GENOME is not set`).
>
> Each ticket’s chunks run with only that ticket and the tickets it is
> blocked by merged: `byte-genome` (#70) reads the table `cpra-offline`
> (#64) makes. It builds a Byte Genome from `inst/genome/mini.fa`, which
> \#70 bundles: the example Byte Genome’s sequence as a FASTA, so the
> chunk evaluates (the synthetic genome needs `check_assembly = FALSE`).
> `cpra-join` (#64) reads the example Store Release through \#55’s
> reader (#55 blocks \#64), and its output shows the Variant Miss
> warning for its last row (#56, on ogquery 0.16).

``` r

library(opengwasr)
```

## Aligning through the API

`og_cpra(data, chr = "chr", pos = "pos", a1 = "a1", a2 = "a2", ref = NULL, genome = NULL)`
takes your table first, then the names of its columns: the chromosome,
the GRCh38 position, the effect allele `a1` and the other allele `a2`.
By default it aligns through the OpenGWAS API, with the same credentials
as
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
(see
[Credentials](https://opengwas.github.io/opengwasr/articles/opengwasr.html#credentials)),
so you need nothing downloaded. Here `my_gwas` is a small made-up table
standing in for yours:

``` r

my_gwas <- data.frame(
  chr  = c("16", "chr18", "5", "1"),
  pos  = c(53767042, 60161902, 75701736, 827587),
  a1   = c("T", "c", "TAAAT", "G"),
  a2   = c("C", "T", "T", "GGGGCC"),
  beta = c(-0.076, 0.055, -0.025, 0.12),
  se   = c(0.0029, 0.0035, 0.0032, 0.021),
  eaf  = c(0.58, 0.24, 0.13, 0.04)
)
aligned <- og_cpra(my_gwas)
aligned[, c("chr", "pos", "a1", "a2", "cpra", "ref", "alt", "effect_is_alt", "status")]
```

``` text
# illustrative
Warning message:
In `og_cpra()`: 2 of 4 rows weren't aligned: 2 `indel_unresolved`.
ℹ Their `cpra`, `ref`, `alt` and `effect_is_alt` are `NA`; `status` says why.
    chr      pos     a1     a2            cpra  ref  alt effect_is_alt           status
1    16 53767042      T      C 16:53767042:T:C    T    C         FALSE               ok
2 chr18 60161902      c      T 18:60161902:T:C    T    C          TRUE               ok
3     5 75701736  TAAAT      T            <NA> <NA> <NA>            NA indel_unresolved
4     1   827587      G GGGGCC            <NA> <NA> <NA>            NA indel_unresolved
```

[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)
returns your table, every row in its order, with five columns added:

- `cpra`, `ref` and `alt`: the variant’s CPRA, its REF from the
  reference genome, and its ALT.
- `effect_is_alt`: `TRUE` where your `a1` is ALT, `FALSE` where it is
  REF.
- `status`: `"ok"`, or why the row couldn’t be aligned. The other four
  columns are `NA` where it isn’t `"ok"`.

`chr18` and the lower-case `c` are normalised. Your `beta`, `se` and
`eaf` are untouched: they are still for `a1`. One warning (class
`opengwasr_cpra_unaligned`) counts the rows that weren’t aligned, by
status, in `w$counts`. No row is dropped: drop them yourself, knowing
why.

The statuses are the Store Reader’s:

| `status` | Meaning |
|----|----|
| `ok` | Aligned |
| `ref_mismatch` | The REF you declared isn’t the reference genome’s |
| `allele_not_reference` | Neither allele of an SNV is the reference genome’s base: a different strand, or a different build |
| `indel_unresolved` | An indel whose REF can’t be told from its alleles alone; declare it with `ref` |
| `off_sequence` | The position is beyond the end of the chromosome |
| `contig_not_primary` | The chromosome isn’t one of GRCh38’s 25 primary ones |
| `invalid_allele` | An allele that isn’t made of `A`, `C`, `G` and `T` |
| `position_missing` | The row has no position (`NA`): the row is kept, with no CPRA, as for any other status. Offline only for now: through the API a table with a missing position is refused before any request (ogdb-api#316) |

**Indels need their REF declared.** The alleles of an indel alone can’t
say which one is REF: at a repeat, an insertion and a deletion can have
the same two alleles. If your data came from a VCF, or otherwise says
which allele is REF, name that column as `ref`.
[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)
then trims the alleles and moves the indel to its leftmost position, as
VCF normalisation does, so its CPRA is the one a GWAS Store holds:

``` r

my_gwas$ref_allele <- c(NA, NA, "T", "GGGGCC")
aligned <- og_cpra(my_gwas, ref = "ref_allele")
aligned[3:4, c("a1", "a2", "cpra", "effect_is_alt", "status")]
```

``` text
# illustrative
     a1     a2                cpra effect_is_alt status
3 TAAAT      T  5:75701728:A:AAAAT          TRUE     ok
4     G GGGGCC  1:827587:GGGGCC:G          TRUE     ok
```

Row 3 is an insertion of `AAAT` written at the right end of a run of
`AAAT` repeats, at position 75,701,736. Inserting the same four bases
anywhere in that run gives the same sequence, so the normal form is the
leftmost spelling:
[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)
moves it 8 bases left, to `5:75701728:A:AAAAT`, the CPRA a GWAS Store
holds. Its alleles change with it, from `T`/`TAAAT` to `A`/`AAAAT`. Row
4 is already in its normal form, so it is unchanged.

The API aligns up to the limits it states for one request, a number of
rows and a size in bytes; a larger table is sent in several, in order,
and put back together. If any request fails, the call fails, with the
API’s error, and returns nothing: never part of a table. The reference
genome the rows were aligned against is recorded by its sequence digest,
in `og_provenance(aligned)$sequence_digest`.

Every batch must carry the same Byte Genome sequence digest. If a digest
is missing or differs, the call is refused with class
`opengwasr_cpra_digest_mismatch`, and `e$digests` holds the digests the
API returned.

## Working offline, with a Byte Genome

To align with no network calls, as on an air-gapped machine, give
[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)
a **Byte Genome**: GRCh38’s 25 primary contigs as one file of one byte
per base, with a sequence digest. Every CPRA is formed against one. You
can [build one from your own GRCh38 FASTA](#byte-genome) once.

opengwasr comes with a small synthetic Byte Genome, the one the example
Store Releases were built against, and this example table uses positions
on it. It has one row of each status:

``` r

genome <- system.file("genome", "grch38.bytes", package = "opengwasr")
example <- data.frame(
  chr  = c("1", "chr1", "1", "1", "1", "1", "1", "1", "GL000220.1", "1", "1"),
  pos  = c(619020, 621022, 664065, 690590, 690590, 619020, 664065, 999999999, 5, 621022, 690590),
  a1   = c("G", "a", "T", "GC", "GC", "T", "C", "A", "A", "G", "G"),
  a2   = c("A", "g", "C", "GCATG", "GCATG", "C", "T", "G", "G", "N", "GCATG"),
  ref_allele = c(NA, NA, NA, "GCATG", NA, NA, "C", NA, NA, NA, "GCATG"),
  beta = c(0.45, -0.19, -0.12, 0.002, 0.002, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1),
  eaf  = c(0.66, 0.82, 0.86, 0.28, 0.28, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5)
)
aligned <- og_cpra(example, ref = "ref_allele", genome = genome)
```

    ## Warning in og_cpra(example, ref = "ref_allele", genome = genome): 6 of 11 rows weren't aligned: 1 `ref_mismatch`, 1 `allele_not_reference`, 1 `indel_unresolved`, 1 `off_sequence`, 1 `contig_not_primary`, 1 `invalid_allele`.
    ## ℹ Their `cpra`, `ref`, `alt` and `effect_is_alt` are `NA`; `status` says why.

``` r

aligned[, c("chr", "pos", "a1", "a2", "cpra", "effect_is_alt", "status")]
```

    ##           chr       pos a1    a2            cpra effect_is_alt
    ## 1           1    619020  G     A    1:619020:A:G          TRUE
    ## 2        chr1    621022  a     g    1:621022:G:A          TRUE
    ## 3           1    664065  T     C    1:664065:T:C         FALSE
    ## 4           1    690590 GC GCATG 1:690591:CATG:C          TRUE
    ## 5           1    690590 GC GCATG            <NA>            NA
    ## 6           1    619020  T     C            <NA>            NA
    ## 7           1    664065  C     T            <NA>            NA
    ## 8           1 999999999  A     G            <NA>            NA
    ## 9  GL000220.1         5  A     G            <NA>            NA
    ## 10          1    621022  G     N            <NA>            NA
    ## 11          1    690590  G GCATG     1:1:TGCAT:T          TRUE
    ##                  status
    ## 1                    ok
    ## 2                    ok
    ## 3                    ok
    ## 4                    ok
    ## 5      indel_unresolved
    ## 6  allele_not_reference
    ## 7          ref_mismatch
    ## 8          off_sequence
    ## 9    contig_not_primary
    ## 10       invalid_allele
    ## 11                   ok

``` r

og_provenance(aligned)$sequence_digest
```

    ## [1] "de4cc2da34ccd27c9d3f81f4b39df7439d5f88566d4ce49fc9bb9748d9b36032"

The answers are the same as through the API, for the same reference
genome: both call the Store Reader’s alignment. Row 4 is a deletion
whose REF, `GCATG` at position 690,590, is declared. Its two alleles
share their first base, `G`, which the normal form trims, so its CPRA
starts one base later, at 690,591, with alleles `CATG` and `C`: its
position and both alleles changed. Row 5 is the same deletion
undeclared. Row 11 deletes a whole `CATG`, one unit of the `GCAT` repeat
the synthetic chromosome 1 is made of, so deleting any one unit gives
the same sequence:
[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)
left-aligns it to the leftmost spelling, which on this synthetic
chromosome is its very start, `1:1:TGCAT:T`. On GRCh38 the same rule
moves an indel only to the start of its own repeat, as [through the
API](#cpra-api) above. The digest names the Byte Genome the rows were
aligned against. A Store Release records the digest of the one it was
built with, so the two can be compared.

[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)
never overwrites a column of yours. If `data` already has any of the
columns it adds, `cpra`, `ref`, `alt`, `effect_is_alt` or `status`, it
refuses and names them, as when a table is aligned twice:

``` r

og_cpra(aligned, ref = "ref_allele", genome = genome)
```

    ## Error in `og_cpra()`:
    ## ! `data` already has columns `og_cpra()` adds: `cpra`, `ref`, `alt`, `effect_is_alt` and `status`.
    ## ℹ Rename or drop them first; `og_cpra()` never overwrites them.

The error has class `opengwasr_cpra_column_clash`, with the clashing
columns in `e$columns`. A table whose REF column is called `ref`, as one
read from a VCF may be, is refused the same way: rename it, and name the
new column as `ref`.

## Re-signing for ALT

`og_flip(data, flip, beta = "beta", z = NULL, eaf = "eaf", a1 = "a1", a2 = "a2")`
re-signs the rows where `flip` is `TRUE`: it negates `beta` (and `z`, if
you name one), takes `1 - eaf`, and swaps `a1` and `a2`. Rows where
`flip` is `FALSE` or `NA` are left alone, and a column you set to `NULL`
is skipped. To make every effect for ALT, flip the rows whose effect
allele isn’t:

``` r

for_alt <- og_flip(aligned, flip = !aligned$effect_is_alt)
for_alt[1:5, c("cpra", "a1", "a2", "beta", "eaf")]
```

    ##              cpra a1    a2   beta  eaf
    ## 1    1:619020:A:G  G     A  0.450 0.66
    ## 2    1:621022:G:A  a     g -0.190 0.82
    ## 3    1:664065:T:C  C     T  0.120 0.14
    ## 4 1:690591:CATG:C GC GCATG  0.002 0.28
    ## 5            <NA> GC GCATG  0.002 0.28

Row 3’s effect allele `T` was REF, so its `beta` and `eaf` are now for
`C`, its ALT, and `a1` is `C`. Row 5 wasn’t aligned, so `flip` is `NA`
and it is left as it was. Flipping the same rows twice gives back your
table.
[`og_flip()`](https://opengwas.github.io/opengwasr/reference/og_flip.md)
knows nothing about CPRA: it serves any flip you need when harmonising.

[`og_flip()`](https://opengwas.github.io/opengwasr/reference/og_flip.md)
leaves `effect_is_alt` alone, so it still describes each row as
[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)
found it, before the flip: row 3’s is still `FALSE`, though its effect
is now for ALT. After the flip, every aligned row’s effect is oriented
to ALT, which is why the print leaves `effect_is_alt` out. Your `a1` and
`a2` keep your spelling: row 4’s `a1` is still `GC`, the deletion’s ALT
as you wrote it, while `cpra`, `ref` and `alt` give the Store’s
spelling, `1:690591:CATG:C`. Join and compare by `cpra`, not by `a1`.

## Joining to OpenGWAS data

With a `cpra` on every aligned row and effects for ALT, your table joins
to Associations from either Source by `cpra`, and its effects have the
same sign convention. Here, the aligned rows looked up in an Analysis of
the example Store Release:

``` r

mine <- subset(for_alt, status == "ok")
local <- og_local(file.path(system.file("stores", package = "opengwasr"), "dense_c"))
theirs <- og_associations(local, mine$cpra, "contract:a")
```

    ## Warning in og_associations(local, mine$cpra, "contract:a"): 1 Variant Miss: 1 `indel_absent`.
    ## ℹ `og_misses()` lists them.

``` r

joined <- merge(mine[, c("cpra", "beta")], theirs[, c("cpra", "beta")], by = "cpra",
                suffixes = c("_mine", "_store"))
joined
```

    ##              cpra beta_mine   beta_store
    ## 1    1:619020:A:G     0.450  0.449354231
    ## 2    1:621022:G:A    -0.190 -0.187662933
    ## 3    1:664065:T:C     0.120  0.123598230
    ## 4 1:690591:CATG:C     0.002  0.002465994

Row 11’s CPRA, `1:1:TGCAT:T`, is an indel the example Store Release
doesn’t hold, so it is a Variant Miss with reason `indel_absent`
([Variant
Misses](https://opengwas.github.io/opengwasr/articles/opengwasr.html#variant-misses)),
which the warning counts, and has no row to join to. `og_misses(theirs)`
lists it.

TwoSampleMR users: TwoSampleMR 0.8.0’s `align_data()` does both steps
for exposure and outcome data, and sets `SNP` to the CPRA.

## A Byte Genome from your own FASTA

OpenGWAS may publish a Byte Genome for download; until then, build one
from your own GRCh38 FASTA, plain or bgzipped, once, such as
`og_byte_genome("/data/ref/GRCh38.primary_assembly.fa.gz", "/data/ref/grch38.bytes")`.
`og_byte_genome(fasta, path)` writes it to `path`, and returns `path`,
invisibly, with its sequence digest. It checks that the FASTA is GRCh38
by its contigs’ lengths. Here, the small synthetic genome above, which
comes with opengwasr as a FASTA too, becomes a Byte Genome with the same
digest, and aligns the example table as before. Its contigs are not
GRCh38’s lengths, so the example passes `check_assembly = FALSE`; use
that only for a part of GRCh38 or your own test sequence, and keep the
check for a real FASTA:

``` r

fasta <- system.file("genome", "mini.fa", package = "opengwasr")
genome <- og_byte_genome(fasta, tempfile(fileext = ".bytes"), check_assembly = FALSE)
og_provenance(genome)$sequence_digest
```

    ## [1] "de4cc2da34ccd27c9d3f81f4b39df7439d5f88566d4ce49fc9bb9748d9b36032"

``` r

aligned <- og_cpra(example, ref = "ref_allele", genome = genome)
```

    ## Warning in og_cpra(example, ref = "ref_allele", genome = genome): 6 of 11 rows weren't aligned: 1 `ref_mismatch`, 1 `allele_not_reference`, 1 `indel_unresolved`, 1 `off_sequence`, 1 `contig_not_primary`, 1 `invalid_allele`.
    ## ℹ Their `cpra`, `ref`, `alt` and `effect_is_alt` are `NA`; `status` says why.

``` r

table(aligned$status)
```

    ## 
    ## allele_not_reference   contig_not_primary     indel_unresolved 
    ##                    1                    1                    1 
    ##       invalid_allele         off_sequence                   ok 
    ##                    1                    1                    5 
    ##         ref_mismatch 
    ##                    1

A FASTA of another assembly, or one that lacks any of GRCh38’s 25
primary contigs, is refused, with the Store Reader’s reason, and nothing
is written. A GRCh37 FASTA is recognised by its contig lengths. The
synthetic example is refused the same way when the check is left on,
because its contigs are not GRCh38’s lengths:

``` r

refused <- tryCatch(og_byte_genome(fasta, tempfile(fileext = ".bytes")), error = identity)
class(refused)[1]
```

    ## [1] "opengwasr_byte_genome_refused"

``` r

refused$reason
```

    ## [1] "not_grch38"

and one with a single chromosome by the contigs it lacks (here, the
synthetic genome’s mitochondrial record, whose length is GRCh38’s):

``` r

records <- readLines(fasta)
mt_only <- tempfile(fileext = ".fa")
writeLines(records[match(">MT", records):length(records)], mt_only)
refused <- tryCatch(og_byte_genome(mt_only, tempfile(fileext = ".bytes")), error = identity)
class(refused)[1]
```

    ## [1] "opengwasr_byte_genome_refused"

``` r

refused$reason
```

    ## [1] "missing_contigs"

The message of each names the FASTA and says what is wrong with it. Both
errors have class `opengwasr_byte_genome_refused`, with the Store
Reader’s reason in `e$reason` (`not_grch38`, `missing_contigs`,
`repeated_contig` or `not_fasta`). The remedy is the same: a FASTA of
all of GRCh38’s primary contigs, plain or bgzipped. A Byte Genome of
part of a genome would align some rows against nothing, so none is
written. A `path` that exists is never overwritten (class
`opengwasr_argument`). Building a Byte Genome reads the whole FASTA, and
takes a few minutes; aligning against it afterwards is fast.
