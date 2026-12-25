# LD operations

Linkage disequilibrium (LD) is how strongly two variants are inherited
together, measured by their correlation r. Every Source carries at most
one **LD resource**, which answers LD for it: an **LD Store**, a
**Genotype Store**, or your own **PLINK Reference**. This vignette
covers choosing the LD, LD matrices, LD proxies, reflookup and clumping.

Variants are named by CPRA, as everywhere in opengwasr (see
[CPRA](https://opengwas.github.io/opengwasr/articles/opengwasr.html#cpra)),
and the sign of r is for ALT.

> **Status.** This is the tutorial for epic \#53. Each chunk stays
> `eval = FALSE` until the ticket named below builds what it shows and
> turns it on; until then its output block is hand-written, marked
> `# illustrative`, and shaped exactly as opengwasr will return it. The
> setup chunks always run (`credentials`, `setup`, `end-recordings`). An
> API chunk evaluates once it is recorded against a Data API that serves
> CPRA (ogdb-api#221, and the LD Resource Registry, ogdb-api#253): \#66
> recorded them on 25 December 2026, and “Recorded” below names the few
> that stay off. Local chunks turn on with their own ticket (#96’s three
> evaluate where Python with ogquery, or PLINK, is set up:
> `local_ready`, `plink_ready`). The `OGL-` ids, labels, thresholds and
> numbers shown may change when they are recorded; the interface may
> not.
>
> | Ticket | Chunks |
> |----|----|
> | \#96, [`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md) with rsID and p-value | `og-clump-rsid-data`, `og-clump-rsid-plink`, `og-clump-rsid-ld-store`, `og-clump-rsid-refused` and `og-clump-cpra` |
> | \#55, CPRA rows | `plink-reference`, `plink-api`, `plink-ld-only`, `plink-cpra-rsids` |
> | \#58, `og_api(ld = )` and the API’s LD verbs | `listing-ld-stores`, `ld-stores-t-far`, `ld-resource-api`, `ld-unknown`, `og-ld-resource`, `ld-resource-override`, `ld-store-matching`, `unassigned`, `unassigned-ld`, `ld-matrices`, `ld-matrices-matched`, `ld-matrix-fill`, `ld-proxies`, `ld-reflookup`, `refusals`, `refusals-catch`, `og-clump` |
> | \#61, stored Clumps | `default-clumping`, `stored-clumps`, `clump-on-the-fly`, `clumping-provenance` |
> | Setup, always evaluated | `credentials`, `setup`, `end-recordings` |
>
> Each ticket’s chunks run with only that ticket and the tickets it is
> blocked by merged: \#58’s chunks fetch top hits unclumped
> (`clump = FALSE`) or name variants, so they don’t need \#61’s stored
> Clumps, and the \#55 chunks make their own Source and data.
>
> The PLINK chunks need a PLINK binary, and turn on as
> `eval = plink_ready`. \#55’s four read top hits or rsIDs from the API
> Source (`plink-ld-only` reads `plink-reference`’s `ld_src`), so they
> are API chunks, recorded with the rest (below). LD from a Local
> Source’s LD Store or Genotype Store is in [Querying downloaded Store
> Releases](https://opengwas.github.io/opengwasr/articles/local-source.html#local-clumping).
>
> **Recorded (#66).** The API chunks were recorded on 25 December 2026
> against the development Data API (ogdb-api `a2eedc11`, catalogue
> `75455395a8881fb0`, ogquery 0.16.0, as its `/api/status` reports
> them). It serves GWAS Store OGS-00011 as the Reference-Completed Store
> Release `536bf512-6b62-4ff9-9378-3e32cdb613eb`. These API chunks
> evaluate, with real output: `listing-ld-stores`, `ld-stores-t-far`,
> `ld-resource-api`, `ld-unknown`, `og-ld-resource`,
> `ld-resource-override`, `ld-store-matching`, `unassigned`,
> `unassigned-ld`, `tophits-unserved`, `ld-matrices`,
> `ld-matrices-matched`, `ld-matrix-fill`, `ld-proxies`, `ld-reflookup`,
> `clump-on-the-fly`, `refusals`, `refusals-catch`, `og-clump`, and the
> four PLINK chunks where PLINK is found. Four stay `eval = FALSE`:
>
> - `default-clumping`, `stored-clumps` and `clumping-provenance`, until
>   ogdb-api#320: the API’s per-Analysis clump metadata gives the stored
>   Clumps’ LD resource by its registry label, where `ogquery.clumped`
>   gives the name the Store Release records, and opengwasr reports what
>   each gives. On the served OGS-00011 the API Source’s `clump_ld` is
>   `panukb-EUR-X-k15-cpra` and a Local Source’s `Pan-UKB-EUR`; the
>   leads, counts and `r2` agree (43 leads of `OGS-00011:GCST003116`’s
>   2,294 top hits, 23 absent, on both Sources). Their prose still
>   describes Clumps recorded with `hgdp1kgp-v2-EUR`, and OGS-00013’s at
>   10,000 kb (the served Store Releases record `Pan-UKB-EUR` and 8,000
>   kb); it is rewritten when they turn on.
> - `clump-pins-overlap`: the API serves one Store Release of each GWAS
>   Store, so no two pinned Store Releases hold one Analysis.
>
> *Developer note:* The API responses in this vignette are recorded
> against the development Data API, directly, with a developer key (see
> `vignettes/recordings.R`). The Gateway is now live (#18): re-recording
> through it, so the vignettes show the access users have, is \#66’s.

``` r

library(opengwasr)
```

## The LD Resource Registry

The API’s LD resources are listed in the **LD Resource Registry**. Each
has an `OGL-` id, unique across kinds, and is of one ancestry: the
Pan-UKB European LD Store, and a Genotype Store of HGDP and 1000 Genomes
for each ancestry.
[`og_ld_stores()`](https://opengwas.github.io/opengwasr/reference/og_ld_stores.md)
lists them:

``` r

src <- og_api()
stores <- og_ld_stores(src)
stores[, names(stores) != "t_far_by_chromosome"]
```

    ##       ld_id                 label           kind ancestry      t_far t_partner
    ## 1 OGL-00001   hgdp1kgp-v2-EUR-k10 genotype_store      EUR 0.03186544     0.010
    ## 2 OGL-00002   hgdp1kgp-v2-AFR-k10 genotype_store      AFR 0.03490787     0.010
    ## 3 OGL-00003   hgdp1kgp-v2-AMR-k10 genotype_store      AMR 0.06315152     0.010
    ## 4 OGL-00004   hgdp1kgp-v2-EAS-k10 genotype_store      EAS 0.02922861     0.010
    ## 5 OGL-00005   hgdp1kgp-v2-SAS-k10 genotype_store      SAS 0.03152799     0.010
    ## 6 OGL-00006 panukb-EUR-X-k15-cpra       ld_store      EUR 0.00100000     0.001
    ##   near_bp   far_bp format_version default
    ## 1   3e+06 10000000          0.3.0   FALSE
    ## 2   3e+06 10000000          0.3.0    TRUE
    ## 3   3e+06 10000000          0.3.0    TRUE
    ## 4   3e+06 10000000          0.3.0    TRUE
    ## 5   3e+06 10000000          0.3.0    TRUE
    ## 6   3e+06  8032456          0.3.0    TRUE

``` r

str(stores[1, ])
```

    ## 'data.frame':    1 obs. of  11 variables:
    ##  $ ld_id              : chr "OGL-00001"
    ##  $ label              : chr "hgdp1kgp-v2-EUR-k10"
    ##  $ kind               : chr "genotype_store"
    ##  $ ancestry           : chr "EUR"
    ##  $ t_far              : num 0.0319
    ##  $ t_far_by_chromosome:List of 1
    ##   ..$ : Named num  0.0319 0.0319 0.0319 0.0319 0.0319 ...
    ##   .. ..- attr(*, "names")= chr [1:25] "1" "2" "3" "4" ...
    ##  $ t_partner          : num 0.01
    ##  $ near_bp            : num 3e+06
    ##  $ far_bp             : num 1e+07
    ##  $ format_version     : chr "0.3.0"
    ##  $ default            : logi FALSE

The registry has one more column, `t_far_by_chromosome`, a list column,
so the first print leaves it out and
[`str()`](https://rdrr.io/r/utils/str.html) shows one row whole.

- `ld_id` is the LD resource’s id, and `label` its name in the registry
  (the API’s `store`). `kind` is `"ld_store"` or `"genotype_store"`.
- An LD resource doesn’t hold every pair of variants. Within `near_bp`
  (3 Mb) of each other, it holds every pair’s r. From `near_bp` to
  `far_bp` (10 Mb for the Genotype Stores, about 8 Mb for Pan-UKB), it
  holds r only for pairs whose r² reaches its **Far Threshold**,
  `t_far`; for the rest it knows only that r² is below `t_far`. Beyond
  `far_bp`, and across chromosomes, it holds nothing. `t_partner` is the
  smallest r² it holds at all.
- `default` marks each ancestry’s default LD resource today: the one
  used for an Analysis of that ancestry when you don’t choose and LD is
  computed. A Store Release’s stored Clumps are a different thing: they
  record the LD resource they were made with, which may have been an
  earlier default ([Stored Clumps](#stored-clumps)).
- A variant the LD resource doesn’t cover is **absent** from it. Every
  LD operation tells you how many variants were absent.

A Genotype Store’s Far Threshold differs by chromosome, because each
chromosome’s depends on how many people it holds (Y and MT, read from
fewer people, differ). The registry’s `t_far` is the autosomes’ value,
and `t_far_by_chromosome` holds each chromosome’s, named by chromosome.
The LD resource a Source carries gives the same in
[`og_ld_resource()`](https://opengwas.github.io/opengwasr/reference/og_ld_resource.md)
([below](#ld-resource)), the same way on either Source:

``` r

stores$t_far_by_chromosome[[1]]
```

    ##          1          2          3          4          5          6          7 
    ## 0.03186544 0.03186544 0.03186544 0.03186544 0.03186544 0.03186544 0.03186544 
    ##          8          9         10         11         12         13         14 
    ## 0.03186544 0.03186544 0.03186544 0.03186544 0.03186544 0.03186544 0.03186544 
    ##         15         16         17         18         19         20         21 
    ## 0.03186544 0.03186544 0.03186544 0.03186544 0.03186544 0.03186544 0.03186544 
    ##         22          X          Y         MT 
    ## 0.03186544 0.03186544 0.08237154 0.04143141

``` r

identical(stores$t_far_by_chromosome[[1]], og_ld_resource(og_api(ld = "OGL-00001"))$t_far_by_chromosome)
```

    ## [1] TRUE

## Choosing the LD

### The Source’s LD resource

A Source says where Associations come from, and which **LD resource**
answers LD for them. The LD is chosen on the Source, with its one `ld`
argument, and only there: no verb takes an LD argument.

| LD resource | On the API | On your machine |
|----|----|----|
| **LD Store**: the precomputed LD of one panel of people | `og_api(ld = "OGL-00006")`: its `OGL-` id, its label in the LD Resource Registry, or an ancestry code such as `"EUR"` | `og_local(gwas = ..., ld = path)`: a downloaded LD Store |
| **Genotype Store**: genotypes of one panel of people, from which LD is computed when asked | `og_api(ld = "OGL-00001")`, named the same ways | `og_local(gwas = ..., ld = path)`: a downloaded Genotype Store |
| **PLINK Reference**: your own PLINK binary fileset (`.bed`, `.bim`, `.fam`) | None: the API doesn’t read your files | `og_local(gwas = ..., bfile = prefix)`, and `plink =` the PLINK 1.9 or 2 binary if opengwasr can’t find it |
| None given | [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md): each Analysis’s Assigned Ancestry chooses its default LD resource | `og_local(gwas = ...)`: stored Clumps are read; anything else that needs LD stops and asks you to give one |

`og_api(ld = )` takes any of three things, resolved against the
registry:

- an `OGL-` id, such as `"OGL-00006"`;
- a registry label, such as `"panukb-EUR-X-k15-cpra"`;
- an ancestry code, such as `"EUR"`, for that ancestry’s default LD
  resource.

``` r

src_ogl <- og_api(ld = "OGL-00006")
src_label <- og_api(ld = "panukb-EUR-X-k15-cpra")
src_eur <- og_api(ld = "EUR")
m <- og_ld_matrix(src_eur, c("16:53767042:T:C", "16:53772541:A:G"))
og_provenance(m)[c("ld", "ld_choice")]
```

    ## $ld
    ## [1] "panukb-EUR-X-k15-cpra"
    ## 
    ## $ld_choice
    ## [1] "ancestry_default"

`ld` is the `label` of the LD resource that answered, its name in the
registry, and `ld_choice` how it was chosen: `"user"` for an id or
label, `"ancestry_default"` for an ancestry code, `"matched"` for an
Analysis’s own Assigned Ancestry, and `"recorded"` for stored Clumps
([below](#stored-clumps)).

A value that names nothing in the registry is refused, listing the
registry, when the Source is first used for LD:

``` r

og_ld_matrix(og_api(ld = "OGL-09999"), c("16:53767042:T:C", "18:60161902:T:C"))
```

    ## Error in `og_ld_matrix()`:
    ## ! The Source's `ld` = "OGL-09999" is neither an LD resource's id or label nor an ancestry code.
    ## ℹ Give the Source an LD resource, such as `og_api(inherit = src, ld = "EUR")`, from: "AFR", "AMR", "EAS", "EUR", "SAS" (see `og_ld_stores()`).

The error has class `opengwasr_ld_unmatched`, a kind of
`opengwasr_refusal`, with the registry in `e$ld_stores`.

[`og_ld_resource()`](https://opengwas.github.io/opengwasr/reference/og_ld_resource.md)
returns the LD resource a Source carries, as a list (`NULL` when it
carries none): what `ld` named, and the LD resource’s registry entry,
with each chromosome’s Far Threshold. Packages built on opengwasr, such
as TwoSampleMR, use it to honour the Source’s LD resource:

``` r

str(og_ld_resource(src_eur))
```

    ## List of 10
    ##  $ ld                 : chr "EUR"
    ##  $ ld_id              : chr "OGL-00006"
    ##  $ label              : chr "panukb-EUR-X-k15-cpra"
    ##  $ kind               : chr "ld_store"
    ##  $ ancestry           : chr "EUR"
    ##  $ t_far              : num 0.001
    ##  $ t_far_by_chromosome: Named num [1:23] 0.001 0.001 0.001 0.001 0.001 0.001 0.001 0.001 0.001 0.001 ...
    ##   ..- attr(*, "names")= chr [1:23] "1" "2" "3" "4" ...
    ##  $ t_partner          : num 0.001
    ##  $ near_bp            : num 3e+06
    ##  $ far_bp             : num 8032456

``` r

og_ld_resource(og_api())
```

    ## NULL

On a Local Source, `path` stands in place of `ld`, and `ld_id` is `NA`:
a downloaded LD resource has no registry id. Its `label` is its
reference panel’s name ([With an LD
Store](https://opengwas.github.io/opengwasr/articles/local-source.html#local-ld-store)).

### A different LD for one call is a different Source

To use other LD for one call, make a Source like the one you have, with
other LD. `inherit =` does it in one line: every argument you give
replaces the inherited one, and everything else (the URL, key, timeout
and `max_in_flight` of an API Source; the Store Releases of a Local
Source) comes from `inherit`. `ld` replaces the inherited LD resource as
a whole.

``` r

src_amr <- og_api(inherit = src_eur, ld = "AMR")
m <- og_ld_matrix(src_amr, c("16:53767042:T:C", "16:53772541:A:G"))
og_provenance(m)$ld
```

    ## [1] "hgdp1kgp-v2-AMR-k10"

`src_eur` is unchanged. `inherit` must be the same kind of Source:
`og_api(inherit = local)` is refused (class `opengwasr_argument`).

### Associations from one place, LD from another

A Source’s LD resource lives where the Source does. To take Associations
from one and LD from the other, fetch with one Source and clump with the
other, through
[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md)
on the data you already have:

| Associations | LD | How |
|----|----|----|
| API | API | `og_tophits(og_api(), ids)` (stored Clumps, or each Analysis’s Assigned Ancestry), or `og_tophits(og_api(ld = "EUR"), ids)` |
| Local | Local | `og_tophits(og_local(gwas = ..., ld = path), ids)`, or `bfile =` for a PLINK Reference |
| Local | API | `og_clump(og_api(), og_tophits(local, ids, clump = FALSE, limit = 10000))` |
| API | Local | `og_clump(og_local(ld = path), og_tophits(og_api(), ids, clump = FALSE, limit = 10000))`, or `og_local(bfile = ...)` with `r2` and `kb` |

[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md)
clumps each Analysis’s rows on their own, as
[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
does ([Clumping data you already have](#og-clump)). In the last two
rows, `limit = 10000` (the most) fetches every top hit to clump: `limit`
defaults to 1,000, and would cut the top hits off before they are
clumped (a warning of class `opengwasr_truncated` says when it does).

### Matching by Assigned Ancestry

With no LD resource on the API Source, opengwasr uses the default LD
resource of each Analysis’s **Assigned Ancestry**, the ancestry
opengwasdb inferred from the Analysis’s allele frequencies. Analyses of
different ancestries in one call each get their own. Here, two Analyses’
top hits are clumped with
[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md):

``` r

hits <- og_tophits(src, c("OGS-00011:GCST90836770", "OGS-00013:GCST90475313"),
                   clump = FALSE, limit = 10000)
both <- og_clump(src, hits)
unique(both[, c("id", "clump_ld", "clump_ld_choice", "clump_r2", "clump_kb")])
```

    ##                       id              clump_ld clump_ld_choice clump_r2
    ## 1 OGS-00011:GCST90836770 panukb-EUR-X-k15-cpra         matched   0.0010
    ## 7 OGS-00013:GCST90475313   hgdp1kgp-v2-AFR-k10         matched   0.0349
    ##   clump_kb
    ## 1     8000
    ## 7     8000

`OGS-00011:GCST90836770` (total cholesterol, Assigned Ancestry EUR) is
clumped against European LD, and `OGS-00013:GCST90475313` (ferritin,
Assigned Ancestry AFR) against African LD, at that LD resource’s own
`t_far`. A non-European Analysis is never given European LD unless you
ask for it. An LD matrix or LD proxies of a data frame of Associations
use one LD resource for all its Analyses: the Source’s, or, with none,
the one matched from its `id` column, which needs its Analyses to share
one Assigned Ancestry.
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
records the choice in `ld` and `ld_choice`. A plain vector of variants
has no ancestry to match, so
[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)
and
[`og_ld_proxies()`](https://opengwas.github.io/opengwasr/reference/og_ld_proxies.md)
need the Source’s LD resource when given one.

### Unassigned and mixed ancestry

An Analysis whose allele frequencies match no single ancestry
confidently is **Unassigned** (`assigned_ancestry` is `NA` in
[`og_analyses()`](https://opengwas.github.io/opengwasr/reference/og_analyses.md)).
opengwasr won’t guess an LD resource for it, and never falls back to
European LD:

``` r

og_clump(src, og_tophits(src, "OGS-00014:GCST90475125", clump = FALSE))
```

    ## Error in `og_clump()`:
    ## ! Can't choose an LD resource for OGS-00014:GCST90475125: its ancestry is Unassigned.
    ## ℹ Its allele frequencies match no single ancestry confidently.
    ## ℹ Give the Source an LD resource, such as `og_api(inherit = src, ld = "EUR")`, from: "AFR", "AMR", "EAS", "EUR", "SAS" (see `og_ld_stores()`).

The error has class `opengwasr_ld_unmatched`, a kind of
`opengwasr_refusal`, with the registry in `e$ld_stores`. If you decide
AMR LD is right for it, say so, with a Source whose LD resource is
AMR’s:

``` r

basophils <- og_clump(og_api(inherit = src, ld = "AMR"),
                      og_tophits(src, "OGS-00014:GCST90475125", clump = FALSE))
unique(basophils$clump_ld)
```

    ## [1] "hgdp1kgp-v2-AMR-k10"

With no LD resource on the API Source, the same refusal applies whenever
one LD resource is needed for several Analyses (an LD matrix, or
`og_clump(by_analysis = FALSE)`), and their ancestries differ or one of
them is Unassigned. Ancestry chooses only then: a Source that carries an
LD resource uses it for every Analysis, whatever their ancestries.

[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
meets the same refusal from the API itself. Its default call reads a
Store Release’s stored Clumps where they answer and clumps the rest on
the fly. `OGS-00014:GCST90475125` is Unassigned, but its Store Release
records the ancestry it was clumped as (`EUR`) and holds stored Clumps,
so the default call is answered from them. A threshold looser than the
stored tier (here `5e-6`) can’t use them: the top hits must be clumped
on the fly, which needs an LD resource, and an Unassigned Analysis has
none to match, so the API refuses it before any Clump is made:

``` r

og_tophits(src, "OGS-00014:GCST90475125", threshold = 5e-6)
```

    ## Error in `og_tophits()`:
    ## ! 1 analysis(es) need clumping on the fly but are Unassigned or of an ancestry with no served LD resource: OGS-00014:GCST90475125 (Unassigned). LD never falls back to another ancestry: name a `store` or `ancestry` in `clump`, or leave `clump` out
    ## ℹ Give the Source an LD resource, such as `og_api(inherit = src, ld = "EUR")`; or pass `clump = FALSE` for unclumped top hits.

The error has class `opengwasr_ld_ancestry_unserved`, a kind of
`opengwasr_ld_unmatched` (and so of `opengwasr_refusal`), and
`e$analyses` lists each Analysis with the ancestry it was refused for,
as `list(analysis = "OGS-00014:GCST90475125", ancestry = "Unassigned")`.
The same remedy applies: a Source whose LD resource you chose,
`og_api(inherit = src, ld = "AMR")`, clumps it.

## LD matrices

[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)
returns the signed LD correlation r between every pair of variants, here
from `src_eur`’s LD resource:

``` r

m <- og_ld_matrix(
  src_eur,
  c("18:60161902:T:C", "16:53767042:T:C", "16:53772541:A:G", "5:75701701:C:T")
)
round(m, 3)
```

    ##                 18:60161902:T:C 16:53767042:T:C 16:53772541:A:G 5:75701701:C:T
    ## 18:60161902:T:C               1              NA              NA             NA
    ## 16:53767042:T:C              NA           1.000           0.998             NA
    ## 16:53772541:A:G              NA           0.998           1.000             NA
    ## 5:75701701:C:T               NA              NA              NA              1

- **The rows and columns are in the order you gave the variants**, named
  by CPRA, so you can line the matrix up with your data.
- **r is for ALT**: positive when the two ALT alleles tend to be
  inherited together. Square it for r².
- Variants can be CPRAs or rsIDs. rsIDs are translated to CPRAs first,
  and every CPRA of an rsID is included, where the rsID stood.
- Absent variants are left out of the matrix, with a warning giving how
  many; `og_provenance(m)$absent` lists them.
- More than 500 variants are split into several Jobs, and the pieces are
  put back together so that every pair is included.

Given a data frame of Associations,
[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)
matches the LD resource by the Analyses’ Assigned Ancestry:

``` r

cad_hits <- og_tophits(src, "OGS-00011:GCST003116", clump = FALSE, limit = 50)
m <- og_ld_matrix(src, cad_hits)
og_provenance(m)$ld
```

    ## [1] "panukb-EUR-X-k15-cpra"

### Missing pairs, and filling them

A pair the LD resource doesn’t hold is `NA`, never 0 by default. `NA`
means one of two things:

- **Below the Far Threshold.** The two variants are on one chromosome,
  between `near_bp` and `far_bp` apart, and their r² is below `t_far`.
  The LD resource knows they are at most weakly linked, but not r
  itself.
- **Not measured.** The two variants are more than `far_bp` apart, or on
  different chromosomes. The LD resource holds nothing about them.

Many methods need a number for every pair. `fill` gives one: every pair
the LD resource doesn’t hold, of either kind, becomes that number, as
the LD resource’s own `fill` does. The two kinds aren’t told apart:

``` r

v <- c("7:105919152:C:T", "7:105920689:A:G", "7:110998200:C:T", "7:117559403:A:G", "16:53767042:T:C")
round(og_ld_matrix(src_eur, v), 3)
```

    ##                 7:105919152:C:T 7:105920689:A:G 7:110998200:C:T 7:117559403:A:G
    ## 7:105919152:C:T           1.000          -0.144              NA              NA
    ## 7:105920689:A:G          -0.144           1.000              NA              NA
    ## 7:110998200:C:T              NA              NA               1              NA
    ## 7:117559403:A:G              NA              NA              NA               1
    ## 16:53767042:T:C              NA              NA              NA              NA
    ##                 16:53767042:T:C
    ## 7:105919152:C:T              NA
    ## 7:105920689:A:G              NA
    ## 7:110998200:C:T              NA
    ## 7:117559403:A:G              NA
    ## 16:53767042:T:C               1

``` r

round(og_ld_matrix(src_eur, v, fill = 0), 3)
```

    ##                 7:105919152:C:T 7:105920689:A:G 7:110998200:C:T 7:117559403:A:G
    ## 7:105919152:C:T           1.000          -0.144               0               0
    ## 7:105920689:A:G          -0.144           1.000               0               0
    ## 7:110998200:C:T           0.000           0.000               1               0
    ## 7:117559403:A:G           0.000           0.000               0               1
    ## 16:53767042:T:C           0.000           0.000               0               0
    ##                 16:53767042:T:C
    ## 7:105919152:C:T               0
    ## 7:105920689:A:G               0
    ## 7:110998200:C:T               0
    ## 7:117559403:A:G               0
    ## 16:53767042:T:C               1

In the second matrix every `NA` of the first is 0, the pairs on
chromosome 7 below `t_far` and the pairs across chromosomes alike.
`fill` is `NULL` by default, leaving them `NA`, because 0 claims more
than the LD resource knows: for the first kind, only that r² is below
`t_far`; for the second, nothing. Fill only when your method needs it. A
matrix from a PLINK Reference has every pair, so `fill` has nothing to
fill.

## LD proxies

[`og_ld_proxies()`](https://opengwas.github.io/opengwasr/reference/og_ld_proxies.md)
finds the variants in LD with each variant you give: every variant
within `kb` kilobases whose r² with it is at least `r2` (left out, the
Data API’s proxies default: r² 0.8, within 10,000 kb or the LD
resource’s `far_bp`, whichever is less; not `t_far`, which clumping
uses). Strongest first:

``` r

px <- og_ld_proxies(src_eur, "16:53767042:T:C")
head(px, 3)
```

    ##             query           proxy         r        r2 distance
    ## 1 16:53767042:T:C 16:53768582:C:T 0.9995115 0.9990232     1540
    ## 2 16:53767042:T:C 16:53769311:G:A 0.9995115 0.9990232     2269
    ## 3 16:53767042:T:C 16:53769662:T:A 0.9995115 0.9990232     2620

- `query` is the variant you gave, and `proxy` its LD proxy, both CPRAs:
  the column names are the API’s and the Store Reader’s own. `r` is
  signed for the ALT of `query` and the ALT of `proxy`; `distance` is in
  base pairs.
- Variants can be CPRAs or rsIDs, or a data frame of Associations, whose
  Analyses’ Assigned Ancestry then chooses the LD resource.
- Absent variants have no LD proxies, and a warning (class
  `opengwasr_ld_absent_variants`) gives how many.
- `r2` and `kb` are refused outside the LD resource’s limits, as
  clumping is ([Limits are refused](#refusals)).

This is an LD lookup, for questions about LD itself. opengwasr never
swaps another variant’s Association in for a missing one;
Reference-Completed Store Releases hold Imputed Associations instead
(see [Imputed
Associations](https://opengwas.github.io/opengwasr/articles/opengwasr.html#imputed-associations)).

## Is a variant in the LD resource?

[`og_ld_reflookup()`](https://opengwas.github.io/opengwasr/reference/og_ld_reflookup.md)
says whether the LD resource holds each variant, so you can check
instruments before clumping or building an LD matrix. It returns one row
per variant asked, with `cpra`, `rsid` (when known) and `present`:

``` r

og_ld_reflookup(src_eur, c("16:53767042:T:C", "rs1421085", "16:53767042:T:G"))
```

    ##              cpra      rsid present
    ## 1 16:53767042:T:C      <NA>    TRUE
    ## 2 16:53767042:T:C rs1421085    TRUE
    ## 3 16:53767042:T:G      <NA>   FALSE

- An rsID stands for every CPRA it names, one row each. An rsID no GWAS
  Store holds has one row with `cpra` `NA` and `present` `FALSE`.
- A variant the LD resource doesn’t hold is a row, not a warning;
  [`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
  lists them as `absent`.

## Clumping

Clumping keeps one variant per independent signal. A set of **Clumps**
is always made with one configuration: an LD resource, `r2` and `kb`.

### Top hits are clumped by default, from stored Clumps

[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
clumps unless you pass `clump = FALSE`. A 0.4.0 Store Release holds
**stored Clumps**, made when it was built: its 5e-8 top hits, each
Analysis clumped with the LD resource of its ancestry that was the
default then, at that resource’s `t_far` on each chromosome, within a
window the Store Release records. The default call reads them, so no LD
is computed:

``` r

cad <- og_tophits(src, "OGS-00011:GCST003116")
head(cad[, c("cpra", "rsid", "beta", "pval", "clump_ld", "clump_ld_choice", "clump_size")], 3)
```

``` text
# illustrative
              cpra       rsid       beta         pval        clump_ld clump_ld_choice clump_size
1   9:22125504:G:C  rs1333049 -0.1872364 2.104553e-97 hgdp1kgp-v2-EUR        recorded        312
2  6:160589086:A:G rs55730499  0.2992417 2.950113e-41 hgdp1kgp-v2-EUR        recorded         38
3  1:109274968:G:T rs12740374 -0.1301144 6.001210e-27 hgdp1kgp-v2-EUR        recorded         61
```

`clump_size` counts the top hits each index variant stands for, itself
included. For stored Clumps, `clump_ld` is the name the Store Release
records for the LD resource it was clumped with: the name of that
resource’s panel, which is its `label` in the registry. Here it is
`hgdp1kgp-v2-EUR`, the HGDP and 1000 Genomes EUR Genotype Store, which
was EUR’s default when this Store Release was built; EUR’s default today
is `panukb-EUR-X-k15-cpra`. `clump_ld_choice` is `"recorded"`, and
`clump_r2` and `clump_kb` are the recorded configuration.

### Stored Clumps, and clumping on the fly

Stored Clumps answer a request only when all three of these hold. These
are the Store Reader’s rules, the same on either Source:

1.  **The threshold leaves the 5e-8 top hits whole.** `threshold` is
    `5e-8`, or tighter and cuts none of the Analysis’s 5e-8 top hits. A
    tighter threshold that cuts some is clumped on the fly; so is a
    looser one.
2.  **`r2` and `kb` are left out, or equal the recorded ones.** The
    recorded `r2` is the LD resource’s Far Threshold on each chromosome,
    so an `r2` you give must equal it on every chromosome. The recorded
    window, `kb`, is 8,000, or 10,000 for a Store Release clumped before
    the window changed; left out, `kb` is the recorded window whether
    the Clumps are read or computed.
3.  **The LD resource is the recorded one.** On the API Source with no
    `ld`, the recorded Clumps are read. On a Local Source with no LD
    resource, too. A Source with an LD resource matches only if it is
    the very LD resource the Store Release records: the same panel, the
    same build of it, and the same LD resources for Y and MT that the
    Clumps record, its **Y Store** and its MT one. A Genotype Store
    reads Y and MT from its own people, so for one it is the same
    Genotype Store throughout. Naming today’s default doesn’t match an
    earlier one: `og_api(ld = "EUR")` names `panukb-EUR-X-k15-cpra`,
    which isn’t the recorded `hgdp1kgp-v2-EUR`, so it clumps on the fly.

Otherwise the top hits are clumped on the fly, with the Source’s LD
resource, or, on the API Source with none, each Analysis’s ancestry
default. Clumps that are merely close to what you asked are never used.
A Store Release may record an ancestry its Unassigned Analyses were
clumped as; such an Analysis is matched like any other. An Analysis it
didn’t clump at all is clumped on the fly with the Source’s LD resource,
and, on a Local Source with none, refused ([Stored Clumps on a Local
Source](https://opengwas.github.io/opengwasr/articles/local-source.html#local-stored-clumps)).
Provenance says which happened:

If you pin two Store Releases of one GWAS Store that both hold an
Analysis, a clumped
[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
is refused, with the default LD resource or one you name, before any Job
runs: the API merges the clumping reports of the two releases and keeps
the first’s settings (ogdb-api#315), so it can’t say which release’s
Clumps each top hit is of. Query each release separately. Unclumped top
hits are unaffected:

``` r

og_tophits(src, "OGS-00011:GCST003116",
           releases = c("OGS-00011/example-release-1", "OGS-00011/example-release-2"))
```

``` text
# illustrative
Error in `og_tophits()`:
! `OGS-00011:GCST003116` is held by more than one of the Store Releases you pinned, and the API can't clump it for each release.
ℹ Query each release separately, one `releases` at a time. This waits on ogdb-api#315.
```

The error has class `opengwasr_clump_pins_overlap`, a kind of
`opengwasr_refusal`, with the Analyses in `e$analyses` and the pinned
Store Releases in `e$releases`.

``` r

og_provenance(cad)$clump
```

``` text
# illustrative
                    id              ld ld_choice         r2   kb  hits absent ambiguous leads clumps
1 OGS-00011:GCST003116 hgdp1kgp-v2-EUR  recorded 0.03186544 8000  2194      9         1    49 stored
```

``` r

cad_strict <- og_tophits(src_eur, "OGS-00011:GCST003116", r2 = 0.05, kb = 3000)
```

    ## Warning in og_tophits(src_eur, "OGS-00011:GCST003116", r2 = 0.05, kb = 3000):
    ## 23 of the 2,294 top hits of OGS-00011:GCST003116 are absent or ambiguous in LD
    ## resource panukb-EUR-X-k15-cpra, so they can't be clumped and were left out.

``` r

og_provenance(cad_strict)$clump[, c("id", "ld", "ld_choice", "r2", "kb", "leads", "clumps")]
```

    ##                     id                    ld        ld_choice   r2   kb leads
    ## 1 OGS-00011:GCST003116 panukb-EUR-X-k15-cpra ancestry_default 0.05 3000    51
    ##     clumps
    ## 1 computed

Top hits the LD resource doesn’t hold, absent from it or ambiguous in
it, are dropped from clumped results, stored or computed, and never made
index variants of their own. A warning (class `opengwasr_clump_absent`)
counts them for each Analysis, in `w$counts` (`id`, `absent`,
`ambiguous`).

### Default thresholds come from the LD resource

You don’t need to choose `r2` and `kb`. Clumping on the fly, opengwasr
clumps at the LD resource’s Far Threshold `t_far` (on a Genotype Store,
each chromosome’s own), within the window stored Clumps use: the one the
Store Release records, or 8,000 kb for
[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md),
whose rows have no Store Release. That window is inside every LD
resource’s far reach, so it is always a question the LD resource can
answer exactly.

ieugwasr’s default, r² 0.001 within 10,000 kb, is not: beyond `near_bp`
an LD resource keeps only pairs with r² ≥ `t_far`, so it can’t tell an
r² of 0.001 from one just below `t_far` there. If you ask for it,
opengwasr refuses.

### Limits are refused

Pass `r2` and `kb` to clump with your own thresholds, to
[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
or
[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md).
If the LD resource can answer them exactly, it does. If not, the request
is refused, and the error says why and what it can answer. It never
clumps at something close to what you asked. Here CAD’s 50 strongest top
hits, fetched unclumped, are clumped at ieugwasr’s default:

``` r

cad_top <- og_tophits(src, "OGS-00011:GCST003116", clump = FALSE, limit = 50)
og_clump(src_eur, cad_top, r2 = 0.001, kb = 10000)
```

    ## Error in `og_clump()`:
    ## ! a 10,000,000 bp window reaches past 8,032,456 bp, where pairs are Not Measured

The message is the LD resource’s own; the fields below hold its limits.

The error has class `opengwasr_ld_refusal`, a kind of
`opengwasr_refusal`. It carries the reason and the LD resource’s limits
as fields, so a script can ask again inside them:

- `e$reason`: `"threshold_below_t_far"` (an `r2` below `t_far` beyond
  `near_bp`), `"threshold_below_t_partner"` (an `r2` below the smallest
  r² the resource holds), `"window_over_far"` (a `kb` beyond `far_bp`),
  `"region_over_far"` (an LD region wider than `far_bp`) or
  `"chromosome_not_held"` (variants only on chromosomes the resource
  doesn’t hold, such as Y for Pan-UKB);
- the limits: `e$t_far`, `e$t_partner`, `e$near_bp` and `e$far_bp`, and
  the LD resource, `e$store` (its label), `e$ld_id`, `e$kind` and
  `e$ancestry`. A Genotype Store’s Y and MT are judged at their own
  `t_far`. When the request names them, as
  [`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md),
  [`og_ld_proxies()`](https://opengwas.github.io/opengwasr/reference/og_ld_proxies.md)
  and an LD matrix do, the refusal comes when it is sent, and
  `e$chromosome` names the chromosome and `e$t_far` is its own. Clumped
  top hits reach Y and MT only while their Job runs: that refusal names
  the chromosome and its `t_far` only in its message, its fields are the
  LD resource’s own limits (each resource the Job read is in
  `e$resources`), and it is also a failed Job (class
  `opengwasr_job_failed`).

A Local Source’s LD Store or Genotype Store refuses with the same class
and fields.
[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
and
[`og_ld_proxies()`](https://opengwas.github.io/opengwasr/reference/og_ld_proxies.md)
refuse in the same way. Here, the retry asks for the smallest `r2` the
LD resource holds within its near reach, which it always answers:

``` r

cad_strict <- tryCatch(
  og_clump(src_eur, cad_top, r2 = 0.001, kb = 10000),
  opengwasr_ld_refusal = function(e) {
    message("Refused (", e$reason, "); clumping at r2 = ", e$t_partner, " within ",
            e$near_bp / 1000, " kb instead.")
    og_clump(src_eur, cad_top, r2 = e$t_partner, kb = e$near_bp / 1000)
  }
)
```

    ## Refused (window_over_far); clumping at r2 = 0.001 within 3000 kb instead.

### Clumping data you already have

[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md)
clumps a data frame of Associations you already have, such as top hits
fetched unclumped from another Source. It takes `r2` and `kb` exactly as
[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
does, and uses the Source’s LD resource. It always clumps on the fly:
the rows are yours, not a Store Release’s top hits.

It needs a variant column, `cpra` or `rsid` (or both), and a score
column, `z` or `pval` (or both): see [Clumping with an rsID and a
p-value](#og-clump-rsid), as ieugwasr’s `ld_clump()` took them. The `id`
column, naming each row’s Analysis, is needed only to tell the Analyses
apart: any data frame a query function returned has one. Without it, the
rows are one set, whatever `by_analysis` says, and with no Analysis
there is no Assigned Ancestry to match, so the Source needs an LD
resource, such as `og_clump(src_eur, data)`. With it:

- **Each Analysis is clumped on its own** (`by_analysis = TRUE`, the
  default), as
  [`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
  does.
- **Each Analysis gets its own LD resource**: with none on the API
  Source, its Assigned Ancestry’s default.
- **The rows come back in their order in `data`**, with the [clumping
  columns](#clumping-provenance).

To clump several Analyses together, as one set whose index variants
compete, such as the instruments of a multivariable MR, pass
`by_analysis = FALSE`. One LD resource answers them all: the Source’s if
it carries one, whatever the Analyses’ ancestries; with none, the
default of their shared Assigned Ancestry, so their ancestries must
match. Here the top hits of total cholesterol and of free cholesterol,
two traits that share many signals, all fetched unclumped, are clumped
together:

``` r

total <- og_tophits(src, "OGS-00011:GCST90836770", clump = FALSE, limit = 10000)
free <- og_tophits(src, "OGS-00011:GCST90836769", clump = FALSE, limit = 10000)
joint <- og_clump(src, rbind(total, free), by_analysis = FALSE)
table(joint$id)
```

    ## 
    ## OGS-00011:GCST90836769 OGS-00011:GCST90836770 
    ##                     11                      6

### Clumping with an rsID and a p-value

Data from another tool often has an `rsid` column and a `pval`, and no
`cpra`:
[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md)
takes it as it is, as ieugwasr’s `ld_clump()` did. The variants are
ranked by `|z|` where `z` is given, else by `-log10(pval)` (`z` wins
when both are: `-log10(p)` loses precision for p below about 1e-308). A
`pval` outside (0, 1\], or missing, is refused, naming the rows (class
`opengwasr_argument`). Data with neither `rsid` nor `cpra`, or neither
`z` nor `pval`, is refused, naming the columns that would do.

On a **PLINK Reference** the rsIDs go to PLINK as they are, as
ieugwasr’s `ld_clump_local()` sent them: no CPRA and no Store Release is
needed, so an LD-only Local Source (`og_local(bfile = )`) will do:

``` r

mine <- data.frame(rsid = c("rs10020", "rs10213", "rs5000", "rs10070"),
                   pval = c(2.26e-19, 1.05e-11, 4.12e-11, 5.64e-10))
```

``` r

ref <- og_local(bfile = file.path(system.file("plink", package = "opengwasr"), "ref"))
og_clump(ref, mine, r2 = 0.001, kb = 10000)
```

    ## Warning in og_clump(ref, mine, r2 = 0.001, kb = 10000): LD from a PLINK Reference is computed from its genotypes without adjusting for population structure (principal components), unlike OpenGWAS LD Stores and Genotype Stores, so it may be less accurate.
    ## ℹ PLINK Reference: /home/runner/work/_temp/Library/opengwasr/plink/ref.
    ## This warning is displayed once per session.

    ##      rsid     pval                                            clump_ld
    ## 1 rs10020 2.26e-19 /home/runner/work/_temp/Library/opengwasr/plink/ref
    ## 2 rs10213 1.05e-11 /home/runner/work/_temp/Library/opengwasr/plink/ref
    ##   clump_ld_choice clump_r2 clump_kb clump_size
    ## 1            user    0.001    10000          3
    ## 2            user    0.001    10000          1

On an **LD Store**, a Local Source’s or the API’s, the rsIDs are
resolved to CPRAs first, as
[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)
resolves them, so the Source needs Store Releases to look them up in
(`og_local(gwas = , ld = )`, or the API Source). The CPRAs are then
clumped with the scores, and the rows come back as you gave them: no
`cpra` column is added.

``` r

stores <- system.file("stores", package = "opengwasr")
ld <- system.file("ld", package = "opengwasr")
with_ld <- og_local(gwas = file.path(stores, "dense_c"), ld = file.path(ld, "ld_store"))
og_clump(with_ld, mine[mine$rsid != "rs5000", ])
```

    ##      rsid     pval                  clump_ld clump_ld_choice  clump_r2 clump_kb
    ## 1 rs10020 2.26e-19 store-reader-contract-EUR            user 0.1047236     8000
    ## 2 rs10213 1.05e-11 store-reader-contract-EUR            user 0.1047236     8000
    ## 3 rs10070 5.64e-10 store-reader-contract-EUR            user 0.1047236     8000
    ##   clump_size
    ## 1          1
    ## 2          1
    ## 3          1

Three things can go wrong, each with its own class:

- **An rsID naming more than one CPRA** in the Store Release, such as a
  multi-allelic site, can’t be clumped from the rsID alone: opengwasr
  never picks one. Its rows are left out of the clumping, with one
  warning of class `opengwasr_clump_rsid_ambiguous` (the rsIDs in
  `rsids`, their number in `count`), and the rest of the call goes on. A
  `cpra` column keeps them ([below](#og-clump-cpra)).
- **A repeated `rsid`** (without a `cpra`) keeps its strongest row, with
  a message of class `opengwasr_clump_duplicates` and the number of rows
  dropped in `count`. When `by_analysis` is `TRUE`, repeats are counted
  within each `id`.
- **An LD-only Local Source with an LD Store** has no Store Release to
  resolve an rsID in, so it is refused with class
  `opengwasr_gwas_store_required`.

``` r

og_clump(with_ld, mine)  # rs5000 is multi-allelic: its row is left out, with a warning
```

    ## Warning in og_clump(with_ld, mine): 1 rsID names more than one CPRA in the Store Releases, so its rows were left out of the clumping: rs5000.
    ## ℹ Give a `cpra` column to keep them; `og_cpra()` converts your own data (`vignette("own-data")`).

    ##      rsid     pval                  clump_ld clump_ld_choice  clump_r2 clump_kb
    ## 1 rs10020 2.26e-19 store-reader-contract-EUR            user 0.1047236     8000
    ## 2 rs10213 1.05e-11 store-reader-contract-EUR            user 0.1047236     8000
    ## 3 rs10070 5.64e-10 store-reader-contract-EUR            user 0.1047236     8000
    ##   clump_size
    ## 1          1
    ## 2          1
    ## 3          1

``` r

dup <- rbind(mine[mine$rsid != "rs5000", ], mine[1, ])
invisible(og_clump(with_ld, dup))
```

    ## ℹ 1 row of 4 repeated an rsID, so only the strongest row of each was
    ## clumped.

``` r

og_clump(og_local(ld = file.path(ld, "ld_store")), mine[1:2, ])
```

    ## Error in `og_clump()`:
    ## ! This Local Source holds no Store Releases: it was made with only an LD Store (`og_local(ld = )`), for LD.
    ## ℹ Give it the Store Releases too: `og_local(gwas = , ld = )`, or `og_local(inherit = src, gwas = )`.

#### Giving each row its CPRA

With rsIDs only, a multi-allelic rsID such as `rs5000` can’t be clumped
on an LD Store and is left out with the warning above. Giving each row
its CPRA avoids that: the `cpra` says which variant the row is, so it is
kept. If your GWAS has chromosome, position and alleles,
[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)
finds each row’s CPRA against GRCh38 ([Aligning your own
data](https://opengwas.github.io/opengwasr/articles/own-data.html#cpra-api));
results from opengwasr already carry `cpra`.

``` r

genome <- system.file("genome", "grch38.bytes", package = "opengwasr")
my_gwas <- data.frame(chr = "1", pos = c(619020, 621022, 664065, 660561),
                      a1 = c("G", "a", "T", "T"), a2 = c("A", "g", "C", "A"),
                      pval = c(2.3e-19, 6.4e-14, 5.6e-10, 4.1e-11))
aligned <- og_cpra(my_gwas, genome = genome)      # adds `cpra`, among other columns
aligned$rsid <- c("rs10020", NA, "rs10070", "rs5000")
og_clump(with_ld, aligned)[, c("rsid", "cpra", "pval", "clump_size")]
```

    ## Warning in og_clump(with_ld, aligned): 1 variant is not in LD resource
    ## store-reader-contract-EUR, so it was left out: 1:660561:T:A.

    ##      rsid         cpra    pval clump_size
    ## 1 rs10020 1:619020:A:G 2.3e-19          2
    ## 2 rs10070 1:664065:T:C 5.6e-10          1

The `cpra` names each variant, so `rs5000`, which names two CPRAs, is no
longer ambiguous: it is clumped as the variant `1:660561:T:A` you gave,
instead of being dropped with the ambiguity warning. The row with no
rsID is clumped too (it joins `rs10020`’s clump, as `clump_size` 2
says). A CPRA the LD Store doesn’t hold is left out as usual, with a
warning of class `opengwasr_ld_absent_variants`, and this small bundled
LD Store holds neither CPRA of `rs5000`, so here that is where `rs5000`
ends. With an LD Store that holds the CPRA you gave, the row is kept.

### Clumping provenance

Every clumped data frame records how it was clumped, in columns that
survive subsetting, merging and binding:

| Column | Meaning |
|----|----|
| `clump_ld` | The LD resource, by the name it records for its panel, which is its `label` in the registry, whether it is the Source’s, an ancestry’s default or, for stored Clumps, the one the Store Release records; for a PLINK Reference, the fileset’s path |
| `clump_ld_choice` | How it was chosen: `"matched"` (the Analysis’s Assigned Ancestry’s default), `"ancestry_default"` (the Source’s `ld` is an ancestry code), `"user"` (the Source names an LD resource, or carries a PLINK Reference) or `"recorded"` (stored Clumps) |
| `clump_r2`, `clump_kb` | The r² and window applied to that row, whether defaults, recorded or yours |
| `clump_size` | How many top hits the index variant stands for |

[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
(defined in [Getting
started](https://opengwas.github.io/opengwasr/articles/opengwasr.html#provenance))
adds the counts behind them, one row per Analysis:

``` r

two <- og_tophits(src, c("OGS-00011:GCST003116", "OGS-00013:GCST90475090"))
og_provenance(two)$clump
```

``` text
# illustrative
                      id  store_id          release_id              ld ld_choice         r2    kb  hits absent ambiguous leads clumps
1   OGS-00011:GCST003116 OGS-00011 example-release-001 hgdp1kgp-v2-EUR  recorded 0.03186544  8000  2194      9         1    49 stored
2 OGS-00013:GCST90475090 OGS-00013 OGS-00013-completed hgdp1kgp-v2-AFR  recorded 0.02084932 10000   412      3         0    11 stored
```

Both requests are the default, and both are answered from stored Clumps.
`OGS-00013`’s Store Release was clumped before the window changed, at
10,000 kb: a request that leaves out `kb` takes the recorded window, so
it matches, and `kb` says which window each Analysis’s Clumps used.

`store_id` and `release_id` name the Store Release each row’s Clumps are
of, so an Analysis held by two Store Releases you pinned has two rows,
one for each, each with its own window. `hits` counts the top hits at
the threshold, `absent` and `ambiguous` those the LD resource doesn’t
hold, and `leads` the index variants. `imputed` and `not_clumped` are
reported beside them, but aren’t dropped rows and don’t contribute to
the warning. `clumps` says whether the Clumps were `"stored"`, read with
the Store Release, or `"computed"` on the fly. `r2` is `NA` where it
varies by chromosome; `r2_by_chromosome` is a list column giving those
chromosome-specific values, and `ld_id` identifies the LD resource as
well as its `label`. `r2_source` and `kb_source` say whether each
setting was `"user"`, `"default"` or, for stored Clumps, `"recorded"`.

The job-wide API metadata is kept beside this per-Analysis table as
`og_provenance(two)$clump_metadata`, one entry per Job. Its `source` is
`"stored"`, `"computed"` or `"mixed"`; `kb_capped` records any default
window capped by an LD resource’s reach, `configurations` the on-the-fly
configurations, and `stored` each Store Release’s stored-Clumps
configuration and counts. These are job-wide because the API doesn’t
attribute them to individual Analyses.

[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md)
has the same setting provenance for the Clumps it always computes:
`r2_source` and `kb_source` are `"user"` when you gave the setting and
`"default"` when the LD resource supplied it, and `r2_by_chromosome`
records any chromosome-specific defaults.

## Using a PLINK Reference

A **PLINK Reference** is a PLINK binary genotype fileset (`.bed`,
`.bim`, `.fam`) on your own machine, such as the 1000 Genomes files
ieugwasr users already have. It is the LD resource of a Local Source,
given as `bfile`, and PLINK 1.9 or PLINK 2 reads it on your machine, as
ieugwasr’s local functions did:

- `og_local(gwas = ..., bfile = prefix)`: Associations from your Store
  Releases, LD from your PLINK Reference ([Clumping and LD on a Local
  Source](https://opengwas.github.io/opengwasr/articles/local-source.html#local-clumping-plink)).
- `og_local(bfile = prefix)`: an **LD-only Local Source**, with no Store
  Releases. It answers
  [`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md)
  and
  [`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)
  for data you already have, such as top hits from the API Source.

Here, the small synthetic PLINK Reference that comes with opengwasr, 300
made-up people, clumps CAD’s 300 strongest top hits, fetched unclumped
from the API Source, and reads an LD matrix of rsIDs. Pass
`limit = 10000` to clump every top hit; 300 keeps the example small:

``` r

src <- og_api()
ld_src <- og_local(bfile = file.path(system.file("plink", package = "opengwasr"), "ref"))
og_ld_resource(ld_src)$plink_version
```

    ## [1] "1.90b6.21"

``` r

cad_hits <- og_tophits(src, "OGS-00011:GCST003116", clump = FALSE, limit = 300)
clumped_local <- og_clump(ld_src, cad_hits, r2 = 0.001, kb = 10000)
```

    ## ℹ 7 of 300 variants matched the PLINK Reference by rsID; 293 not in it
    ## were left out.

``` r

clumped_local[, c("id", "rsid", "cpra", "z", "clump_r2", "clump_kb", "clump_size")]
```

    ##                     id       rsid            cpra         z clump_r2 clump_kb
    ## 1 OGS-00011:GCST003116  rs2891168  9:22098620:A:G 21.049805    0.001    10000
    ## 2 OGS-00011:GCST003116  rs1333049  9:22125504:G:C 20.471680    0.001    10000
    ## 3 OGS-00011:GCST003116 rs55730499 6:160584578:C:T 13.062500    0.001    10000
    ## 4 OGS-00011:GCST003116  rs7528419 1:109274570:A:G -9.974609    0.001    10000
    ## 5 OGS-00011:GCST003116  rs4711863  6:12915185:G:C -9.527344    0.001    10000
    ##   clump_size
    ## 1          3
    ## 2          1
    ## 3          1
    ## 4          1
    ## 5          1

``` r

m_local <- og_ld_matrix(ld_src, c("rs4977574", "rs2891168", "rs1333049", "rs1421085"))
round(m_local, 3)
```

    ##               rs4977574_G_A rs2891168_G_A rs1333049_C_G rs1421085_C_T
    ## rs4977574_G_A         1.000         0.701         0.085        -0.011
    ## rs2891168_G_A         0.701         1.000         0.024         0.045
    ## rs1333049_C_G         0.085         0.024         1.000         0.033
    ## rs1421085_C_T        -0.011         0.045         0.033         1.000

- **Variants are matched by rsID,** because PLINK References are usually
  on GRCh37 while CPRAs are on GRCh38. Variants without an rsID match
  are left out, and the message says how many. A CPRA matched by rsID
  must also have the marker’s alleles (its REF and ALT are the marker’s
  A1 and A2, in either order), or it is left out the same way; a variant
  given as an rsID matches by rsID alone. The rows of an rsID on more
  than one marker of the reference are left out, with a warning (class
  `opengwasr_plink_duplicate_rsid`, with the rsIDs in `rsids` and their
  `count`), because PLINK extracts by rsID: keep the rsID on the
  intended marker, and rename or remove the competing markers (for
  example PLINK 2’s `--rm-dup`, or an `--exclude` list). An LD matrix
  from a PLINK Reference is named `<rsid>_<allele>_<allele>` with the
  PLINK Reference’s alleles, as ieugwasr named it, and the sign of r
  refers to the first allele in each name.
- **Its LD isn’t adjusted for principal components,** unlike an LD
  Store’s or a Genotype Store’s, so it may be less accurate. opengwasr
  warns of this once per PLINK Reference in a session (class
  `opengwasr_plink_unadjusted`).
- **`r2` and `kb` are required.** A PLINK Reference has no recorded
  defaults, so opengwasr won’t choose for you, and stored Clumps aren’t
  read through it.
- **PLINK itself** is PLINK 1.9, or PLINK 2 from build 2.0.0-a.6.0 on.
  `og_local(bfile = , plink = )` takes its path, or a command on your
  `PATH`; without `plink`, opengwasr looks in the genetics.binaRies
  package, then for `plink`, then `plink2`, on your `PATH`. If none is
  supported, the error (class `opengwasr_plink_not_found`) lists what it
  skipped. A PLINK you name that isn’t supported is refused (class
  `opengwasr_plink_unsupported`).
- [`og_ld_proxies()`](https://opengwas.github.io/opengwasr/reference/og_ld_proxies.md)
  and
  [`og_ld_reflookup()`](https://opengwas.github.io/opengwasr/reference/og_ld_reflookup.md)
  read LD Stores and Genotype Stores only, so a Source whose LD resource
  is a PLINK Reference refuses them.

### Top hits from the API, clumped with PLINK

BMI’s 300 strongest top hits from the API Source, unclumped, then
clumped with the PLINK Reference:

``` r

bmi_hits <- og_tophits(src, "OGS-00011:GCST90029007", clump = FALSE, limit = 300)
bmi_local <- og_clump(ld_src, bmi_hits, r2 = 0.001, kb = 10000)
```

    ## ℹ 5 of 300 variants matched the PLINK Reference by rsID; 295 not in it
    ## were left out.

``` r

og_provenance(bmi_local)$clump[, c("ld_choice", "r2", "kb", "hits", "absent", "leads", "clumps")]
```

    ##   ld_choice    r2    kb hits absent leads   clumps
    ## 1      user 0.001 10000  300    295     2 computed

### An LD-only Local Source with a PLINK Reference

An LD-only Local Source with a PLINK Reference has no Store Releases, so
it has nothing to look a CPRA’s rsID up in, and never calls the API.
Give it variants it can match by rsID: a data frame with an `rsid`
column, such as any top hits or Associations, or rsIDs. CPRAs alone are
refused (class `opengwasr_gwas_store_required`, with the CPRAs in
`e$cpras`), and the error names the ways round, in `e$forms`: give the
Source the Store Releases that hold them (`"gwas"`); pass a data frame
with an `rsid` column (`"rsid_column"`); or look their rsIDs up on the
API first (`"api_rsids"`). Every verb that reads Associations refuses it
with the same class:

``` r

og_ld_matrix(ld_src, c("9:22125504:G:C", "9:22098575:A:G"))
```

    ## Error in `og_ld_matrix()`:
    ## ! This Local Source holds no Store Releases to look up the rsIDs of 2 CPRAs (9:22125504:G:C, 9:22098575:A:G), which its PLINK Reference matches by rsID.
    ## ℹ Give it the Store Releases too: `og_local(gwas = , bfile = )`, or `og_local(inherit = src, gwas = )`.
    ## ℹ Or pass a data frame with an `rsid` column, such as top hits or Associations, or rsIDs.
    ## ℹ Or look the rsIDs up on the API first: `og_variants_chrpos(og_api(), positions)` gives each CPRA's `rsid`, for `positions` its "chromosome:position".

``` r

og_tophits(ld_src, "OGS-00011:GCST003116")
```

    ## Error in `og_tophits()`:
    ## ! This Local Source holds no Store Releases: it was made with only a PLINK Reference (`og_local(bfile = )`), for LD.
    ## ℹ Give it the Store Releases too: `og_local(gwas = , bfile = )`, or `og_local(inherit = src, gwas = )`.

To look the rsIDs up on the API, ask
[`og_variants_chrpos()`](https://opengwas.github.io/opengwasr/reference/og_variants_rsid.md)
for the CPRAs’ positions, and take the `rsid` of each CPRA; then read
the LD matrix of those rsIDs from the PLINK Reference:

``` r

cpras <- c("16:53767042:T:C")
positions <- sub(":[^:]+:[^:]+$", "", cpras)   # chromosome:position
found <- og_variants_chrpos(src, positions, releases = "OGS-00011")
rs <- found$rsid[match(cpras, found$cpra)]
og_ld_matrix(ld_src, c(rs, "rs9939609"))
```

    ##               rs1421085_C_T rs9939609_A_T
    ## rs1421085_C_T      1.000000      0.519285
    ## rs9939609_A_T      0.519285      1.000000

An LD-only Local Source with an LD Store or Genotype Store,
`og_local(ld = path)`, needs no such lookup: its keys are CPRAs ([With
an LD
Store](https://opengwas.github.io/opengwasr/articles/local-source.html#local-ld-store)).
