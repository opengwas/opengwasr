# Migrating from ieugwasr

opengwasr replaces ieugwasr as the way R reaches OpenGWAS data. ieugwasr
talks to **Legacy OpenGWAS**, the OpenGWAS service in production today,
which is being retired. opengwasr talks to the new OpenGWAS API.
ieugwasr stays installable, frozen, until Legacy OpenGWAS is retired, so
published analyses can still be rerun.

**If you use TwoSampleMR,** you may not need to change your code.
`extract_instruments()`, `extract_outcome_data()`, `clump_data()`,
`available_outcomes()`, `ld_matrix()` and `add_metadata()` keep working,
and call opengwasr underneath from TwoSampleMR 0.8.0. Two things change
what you see: `SNP` is now the variant’s [CPRA](#cpra), with the rsID in
its own `rsid` column, and `effect_allele` is always ALT. Your numbers
will move too, for the reasons in [What changed
scientifically](#what-changed). Read that section.

opengwasr is not a drop-in replacement for ieugwasr. Its functions are
named after the new API’s own terms (Analysis, Association, GWAS Store,
LD resource), and they behave differently where the new data differ.
Familiar names that quietly behaved differently would be worse.

> **Status.** This is the tutorial for epic \#53. Every chunk is
> `eval = FALSE` until the ticket named below turns it on. Only the
> setup chunks run. The API chunks evaluate only once they are recorded
> against a Data API that serves CPRA (ogdb-api#221): \#66 records them,
> or a ticket that lands after the API serves them. Until then a
> ticket’s API chunks stay `eval = FALSE`, even when its code is merged.
> \#56’s `swapped-miss` needs ogquery 0.16, which gives every CPRA that
> names no row a reason; \#55 set the pin and \#60 raised it, and \#70
> raised it again: `>=0.25,<0.26`. The API Source reports Variant Misses
> now (ogdb-api#251 is done; \#56 built it); it stays off until \#66
> records it against a Data API. Output blocks are hand-written, marked
> `# illustrative`, and shaped exactly as opengwasr will return them.
> ieugwasr code is shown for comparison only, and isn’t run.
>
> | Ticket | Chunks |
> |----|----|
> | \#55, CPRA rows | `cpra-vs-rsid`, `alt-effects`, `no-proxies`, `per-sd`, `derived-beta-pval` |
> | \#56, Variant Misses | `swapped-miss` |
> | \#58, `og_api(ld = )` | `ld-by-ancestry` |
> | \#61, stored Clumps | `workflow`, `clumping-defaults` |
> | \#65, [`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md) through the API | `saved-table-to-cpra` |
> | Setup, always evaluated | `recordings`, `end-recordings` |
>
> Each ticket’s chunks run with only that ticket and the tickets it is
> blocked by merged: the \#55 chunks fetch their own top hits,
> unclumped, rather than read `workflow`’s stored Clumps (#61).
>
> **Recorded (#66).** `ld-by-ancestry` evaluates. Recorded by \#66 on 21
> December 2026 against the development Data API (ogdb-api `a2eedc11`,
> catalogue `97f1fcdd64f82b49`, ogquery 0.16.0); they show real output.
> The other API chunks read OGS-00011, directly or through
> `ebi-a-GCST003116`, and stay `eval = FALSE`. On 21 December 2026 the
> development Data API served GWAS Store OGS-00011 as the Observed-Only
> Store Release `OGS-00011-n-20261213T143225Z`, not the
> Reference-Completed release these chunks were written against, so
> their Imputed rows, stored Clumps, rsIDs and pinned release would not
> have shown as the text says (#72). Since 25 December it serves the
> Reference-Completed Store Release
> `536bf512-6b62-4ff9-9378-3e32cdb613eb`; these chunks are not
> re-recorded against it yet. `saved-table-to-cpra` also needs
> `/api/align`, which the development Data API reports unavailable
> (`OGDB_GENOME is not set`).
>
> *Developer note:* The API responses in this vignette are recorded
> against the development Data API, directly, with a developer key (see
> `vignettes/recordings.R`). The Gateway is now live (#18): re-recording
> through it, so the vignettes show the access users have, is \#66’s.

## A typical workflow, before and after

With ieugwasr:

``` r

library(ieugwasr)
exposure <- tophits("ukb-b-19953")                       # clumped: r2 0.001, 10,000 kb, EUR
outcome <- associations(exposure$rsid, "ebi-a-GCST003116") # LD proxies for missing variants
```

With opengwasr:

``` r

library(opengwasr)
src <- og_api()                                          # reads OPENGWAS_JWT
exposure <- og_tophits(src, "ukb-b-19953", limit = 100)  # the Store Release's stored Clumps
outcome <- og_associations(src, exposure$cpra, "ebi-a-GCST003116")
table(outcome$association_status)                        # Imputed Associations, labelled
```

``` text
# illustrative
observed  imputed
      93        7
```

`limit = 100` keeps this example small: it returns the 100 strongest of
the index variants.

Every call takes a Source first:
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
here. Legacy OpenGWAS identifiers still work where they name one
Analysis, but opengwasr returns the new ones (`OGS-00009:ukb-b-19953`,
`OGS-00011:GCST003116`). Use those in new code. Join exposure and
outcome by `cpra`, never by `rsid` alone: one rsID can name several
variants.

## Function by function

Every ieugwasr function that TwoSampleMR calls:

| ieugwasr | Used by TwoSampleMR in | opengwasr | What changed |
|----|----|----|----|
| `get_opengwas_jwt()` | every data function, as `opengwas_jwt =` | [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md) | The token is read once, from the same `OPENGWAS_JWT`, and travels with the Source. No function takes a token argument. |
| `legacy_ids(ids)` | `extract_instruments()`, `extract_outcome_data()`, `mv_extract_exposures()` | `og_analyses(src, ids)$id` | Analyses are named `<store_id>:<analysis_id>`. Legacy identifiers are accepted everywhere if they name exactly one Analysis. Unknown ones are an error, not a silent drop. |
| `gwasinfo()` | `available_outcomes()` | `og_analyses(src)` | Reads the whole catalogue, page by page. Columns differ: `analysis_label` rather than `trait`, `id` in the new form, and `assigned_ancestry`, `stored_effect_scale` and `sample_size_kind` are new. |
| `gwasinfo(id)` | `add_metadata()` | `og_analyses(src, ids)` | Metadata keeps the API’s names: `sample_size`, `n_cases` and `n_controls` (Associations carry them as `n`, `ncase` and `ncontrol`). `sd` is now `original_sd`. |
| `tophits(id, pval, clump, r2, kb, force_server)` | `extract_instruments()` | `og_tophits(src, analyses, threshold = 5e-8, limit = 1000, clump = TRUE, r2 = NULL, kb = NULL)` | Still clumped by default, now from the Store Release’s stored Clumps, made with each ancestry’s default LD resource. r² 0.001 within 10,000 kb is refused. `threshold` can be at most 5e-4. `force_server` is gone. |
| `associations(variants, id, proxies, r2, align_alleles, palindromes, maf_threshold)` | `extract_outcome_data()`, `ldsc_rg()` | `og_associations(src, variants, analyses, observed_only = FALSE)` | No LD proxies: Imputed Associations are included and labelled instead, so `proxies`, `r2`, `align_alleles`, `palindromes` and `maf_threshold` have no equivalent. Variants are CPRAs or rsIDs. Large queries are split automatically. |
| `ld_clump(dat, clump_kb, clump_r2, clump_p, pop, bfile, plink_bin)` | `clump_data()` | `og_clump(src, data, r2 = NULL, kb = NULL, by_analysis = TRUE)` | Ranks by \|z\|, not p. `pop` becomes the Source’s LD resource, `og_api(ld = "EUR")`, or `og_api(inherit = src, ld = "EUR")` from a Source you have. `clump_r2`/`clump_kb` become `r2`/`kb`, defaulting to the LD resource’s own. `bfile` and `plink_bin` become a Local Source’s LD resource: `og_clump(og_local(bfile = bfile, plink = plink_bin), data, r2 = , kb = )`. For `clump_p`, filter `data` before clumping. |
| `ld_matrix(variants, with_alleles, pop)` | `ld_matrix()` | `og_ld_matrix(src, variants, fill = NULL)` | `pop` becomes the Source’s LD resource. Named by CPRA, which carries the alleles, so `with_alleles` is gone; r from an LD Store is for ALT (from a PLINK Reference, for its `.bim` A1), and rows and columns keep your order. Pairs the LD resource doesn’t hold are `NA`, not 0 ([missing pairs](https://opengwas.github.io/opengwasr/articles/ld.html#ld-matrix-fill)). |
| `ld_reflookup(rsid, pop)` | the help for `clump_data()` and `ld_matrix()` | `og_ld_reflookup(src, variants)` | One row per CPRA asked, or per CPRA an rsID names, with `present`. |
| `fill_n(d)` | `ldsc_h2()`, `ldsc_rg()` | none needed | Every Association already has `n`, `ncase` and `ncontrol`, with `sample_size_kind`, and Imputed ones an `effective_n`. |
| `afl2_list()`, `infer_ancestry()` | `ldsc_h2()`, `ldsc_rg()` | none | The new API holds no allele-frequency reference data. To choose LD, the Analysis’s Assigned Ancestry replaces inferring it. For LD score regression, [`og_variant_subset()`](https://opengwas.github.io/opengwasr/reference/og_variant_subset.md) reads HapMap3 Associations. |

Other ieugwasr functions:

| ieugwasr | opengwasr | What changed |
|----|----|----|
| `api_status()`, `user()` | `og_status(src)`, `og_user(src)` | [`og_user()`](https://opengwas.github.io/opengwasr/reference/og_status.md) reports your allowance. |
| `phewas(variants, pval = 1e-5, batch)` | `og_phewas(src, variants, threshold = 1e-8, releases)` | `variants` are CPRAs and rsIDs. The default threshold is 1e-8; pass `threshold = 1e-5` for ieugwasr’s. `batch` becomes `releases` (GWAS Store ids). |
| `variants_rsid()`, `variants_chrpos(chrpos, radius)` | `og_variants_rsid(src, rsids)`, `og_variants_chrpos(src, positions)` | Return CPRAs from the GWAS Stores’ own variant tables, not dbSNP records. Positions are on GRCh38 and exact: there is no `radius`. |
| `ld_clump_local(dat, clump_kb, clump_r2, clump_p, bfile, plink_bin)`, `ld_matrix_local()` | `og_clump(og_local(bfile = bfile, plink = plink_bin), data, r2 = , kb = )` and `og_ld_matrix(og_local(bfile = bfile), variants)` | The same functions as for the API’s LD. `r2` and `kb` are required: a PLINK Reference has no defaults. Downloaded LD Stores and Genotype Stores work too, as `og_local(ld = path)` ([Clumping and LD](https://opengwas.github.io/opengwasr/articles/local-source.html#local-clumping)). |
| `variants_gene()` | none | The new API has no gene annotation. |

## What changed scientifically

These are the reasons the same analysis can give different numbers
through opengwasr. None of them happens silently. Each is either a
documented default or a refusal that tells you what to ask for instead.

### Variants are CPRAs, not rsIDs

Legacy OpenGWAS identified variants by rsID, with GRCh37 positions. The
new GWAS Stores identify each variant by its **CPRA**,
`chromosome:position:REF:ALT` on GRCh38, normalised as VCF normalises it
([CPRA](https://opengwas.github.io/opengwasr/articles/opengwasr.html#cpra)
explains it in full):

- **A CPRA names exactly one variant.** An rsID can name several (a site
  with several ALTs, or a name dbSNP gave twice), and some variants have
  none. Every Association has both `cpra` and `rsid`, and opengwasr
  accepts either. An rsID gives every CPRA it names, never one chosen
  for you, so join by `cpra`.
- **Positions are GRCh38,** so they differ from the ones in old outputs.
  PLINK References, usually GRCh37, are still matched by rsID.
- **REF is the GRCh38 reference genome’s allele** at that position, and
  ALT the other. That is a fact about the genome, not about any source,
  so the same variant has the same CPRA in every GWAS Store and LD
  resource.

``` r

og_variants_rsid(src, "rs1421085", releases = "OGS-00011")[, c("rsid", "cpra", "ref", "alt")]
```

``` text
# illustrative
       rsid            cpra ref alt
1 rs1421085 16:53767042:T:C   T   C
```

### Effects are for ALT

ieugwasr returned each source’s own effect allele (`ea`), whichever
allele that source reported. opengwasr returns every effect for **ALT**:
`beta`, `z` and `eaf` are for the `alt` allele on every row, and the
sign of an LD r from an LD Store is for ALT too; from a PLINK Reference
it is for the `.bim` A1 allele (see
[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)).
The columns are `ref` and `alt`; there is no `effect_allele` column.

So where a source reported the REF allele as its effect allele, the sign
of `beta` and `z` is the opposite of what ieugwasr gave you, and `eaf`
is one minus it. `rs1421085`’s ALT is `C`, the allele that raises BMI,
so its `beta` for BMI is positive:

``` r

og_associations(src, "rs1421085", "OGS-00011:GCST90029007")[, c("cpra", "ref", "alt", "eaf", "beta")]
```

``` text
# illustrative
             cpra ref alt       eaf       beta
1 16:53767042:T:C   T   C 0.4170123 0.07613210
```

TwoSampleMR 0.8.0 maps `alt` to its `effect_allele` and `ref` to its
`other_allele`, so harmonising works as before. To bring your own
summary statistics to CPRA, with effects for ALT, see [Your own
data](https://opengwas.github.io/opengwasr/articles/own-data.md).

### Notes for scripts written for opengwasr 0.3

Before 0.4.0 Store Releases, opengwasr named variants by **ALID**,
`chromosome:position:A1:A2`, with the alleles of an SNV in alphabetical
order and `A1` the effect allele. The ALID is gone: opengwasr no longer
returns it, `og_alid()` is removed, and the `alid`, `effect_allele` and
`other_allele` columns are now `cpra`, `alt` and `ref`. An ALID and a
CPRA spell an SNV the same way only when REF sorts before ALT; otherwise
the alleles are swapped, and so is the sign of every effect.

opengwasr never answers an ALID by swapping its alleles. An ALID with
REF second is a Variant Miss with reason `swapped_alleles`, so an old
list of ALIDs finds only some of its variants, with a warning counting
the rest:

``` r

old <- og_associations(src, c("16:53767042:C:T", "18:60161902:C:T"), "OGS-00011:GCST003116")
og_misses(old)
```

``` text
# illustrative
Warning message:
In `og_associations()`: 2 Variant Misses: 2 `swapped_alleles`.
ℹ `og_misses()` lists them.
       identifier          reason  store_id          release_id
1 16:53767042:C:T swapped_alleles OGS-00011 example-release-001
2 18:60161902:C:T swapped_alleles OGS-00011 example-release-001
```

An ALID that misses for another reason has its own: `position_absent` or
`cpra_absent` for an SNV the Store Release doesn’t hold in either
spelling, `indel_absent` for an indel ([Variant
Misses](https://opengwas.github.io/opengwasr/articles/opengwasr.html#variant-misses)).

To bring a saved table keyed by ALID to CPRA, split each ALID into its
parts and align them with
[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md),
then re-sign the effects with
[`og_flip()`](https://opengwas.github.io/opengwasr/reference/og_flip.md).
An ALID’s `A1` is its effect allele, and an indel’s ALID puts REF first,
so `A1` is REF for an indel:

``` r

saved <- data.frame(alid = c("16:53767042:C:T", "5:75701728:A:AAAAT"), beta = c(-0.076, -0.025),
                    eaf = c(0.58, 0.13))
parts <- do.call(rbind, strsplit(saved$alid, ":", fixed = TRUE))
saved$chr <- parts[, 1]
saved$pos <- as.integer(parts[, 2])
saved$a1 <- parts[, 3]
saved$a2 <- parts[, 4]
saved$ref_allele <- ifelse(nchar(saved$a1) != nchar(saved$a2), saved$a1, NA)
aligned <- og_cpra(saved, ref = "ref_allele")
og_flip(aligned, flip = !aligned$effect_is_alt)[, c("alid", "cpra", "a1", "beta", "eaf")]
```

``` text
# illustrative
                alid               cpra    a1   beta  eaf
1    16:53767042:C:T    16:53767042:T:C     C -0.076 0.58
2 5:75701728:A:AAAAT 5:75701728:A:AAAAT AAAAT  0.025 0.87
```

`16:53767042:C:T`’s effect allele `C` is ALT, so it is left alone. The
insertion’s effect allele `A` is REF, so its effect is re-signed for ALT
and its alleles swapped.

[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)’s
`fill_below_t_far` is gone. It set to 0 only the pairs below the Far
Threshold, but the LD resource’s own fill, on the API and in the Store
Reader, fills every missing pair alike, and the API doesn’t say which
kind of missing pair each one is. Use `fill = 0`, which fills every pair
the LD resource doesn’t hold, pairs across chromosomes included, or
leave `fill` out to keep them `NA` ([missing
pairs](https://opengwas.github.io/opengwasr/articles/ld.html#ld-matrix-fill)).

### No proxies: Imputed Associations instead

ieugwasr’s `associations()` asked for an LD proxy by default when an
outcome Analysis lacked a variant. opengwasr has no proxy lookup. The
new Store Releases are Reference-Completed: beside the Associations each
source reported, they hold an **Imputed Association** for most variants
the source didn’t report, built once, consistently, when the GWAS Store
was built.

So a variant the source didn’t report comes back as itself, as an
Imputed Association labelled `association_status == "imputed"`, rather
than as a different variant, with its r2_pred Score and Effective N
([Imputed
Associations](https://opengwas.github.io/opengwasr/articles/opengwasr.html#imputed-associations)).
Imputed Associations are included by default; `observed_only = TRUE`
leaves them out. Report how many of your outcome Associations were
Imputed.

``` r

instruments <- og_tophits(src, "ukb-b-19953", clump = FALSE, limit = 100)
observed <- og_associations(src, instruments$cpra, "ebi-a-GCST003116", observed_only = TRUE)
nrow(observed)
```

### Continuous traits are per SD

ieugwasr returned effects on whatever scale each source published.
opengwasr returns continuous traits **per SD** by default, so effects
are comparable across Analyses. `effect_scale` on every Association says
which scale its `beta` is on: check it, because an Analysis whose SD
nobody knows stays in its source’s unit (`"source_units"`, with the unit
in `effect_unit`). For natural units, pass `original_units = TRUE`.
opengwasr rescales by the Analysis’s recorded phenotype SD, and refuses
when there isn’t one.

``` r

og_associations(src, "rs1421085", "OGS-00011:GCST90624700",
                original_units = TRUE)[, c("beta", "se", "effect_scale")]
```

### Clumping comes from the Store Release and the LD resource

ieugwasr and TwoSampleMR clumped at r² 0.001 within 10,000 kb, in
European LD. opengwasr’s default reads the Store Release’s **stored
Clumps**: its 5e-8 top hits, clumped when it was built with each
ancestry’s default LD resource, at that resource’s Far Threshold `t_far`
and the window it records. Nothing is computed, and the same request
always gives the same Clumps. A request the stored Clumps don’t answer,
by the Store Reader’s rules in [Stored
Clumps](https://opengwas.github.io/opengwasr/articles/ld.html#stored-clumps),
is clumped on the fly.

The new LD resources hold every r² only within 3,000 kb. Beyond that,
they hold only pairs with r² of at least their `t_far`, so they can’t
answer r² 0.001 at 10,000 kb exactly. If you ask for it, opengwasr
refuses, and the error says what the LD resource can answer. Expect
different instrument counts from before. Each clumped data frame records
the LD resource, r² and window it used, and whether the Clumps were
stored or computed ([clumping
provenance](https://opengwas.github.io/opengwasr/articles/ld.html#clumping-provenance)).

``` r

unique(exposure[, c("clump_ld", "clump_ld_choice", "clump_r2", "clump_kb")])
og_provenance(exposure)$clump[, c("id", "ld", "kb", "leads", "clumps")]
```

### LD matches the Analysis’s ancestry

ieugwasr clumped against European LD unless you set `pop`. opengwasr
uses each Analysis’s Assigned Ancestry’s default LD resource, from the
LD Resource Registry, unless you choose one on the Source:
`og_api(ld = "EUR")`, an `OGL-` id, or a registry label. Stored Clumps
need no choice: a Store Release that recorded them answers
[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
from them, even for an Analysis with no confident ancestry (Unassigned),
because the release records the ancestry it clumped it as. You choose
only when LD must be computed. For an Unassigned Analysis whose top hits
are clumped on the fly (a release without stored Clumps, or a request
they don’t answer), and for an operation that needs one common LD
resource for Analyses whose ancestries differ or include an Unassigned
one (an LD matrix, `og_clump(by_analysis = FALSE)`), opengwasr refuses
unless you choose. There is no fallback to European LD.

``` r

og_ld_stores(src)[, c("ld_id", "label", "kind", "ancestry", "t_far", "default")]
```

    ##       ld_id                 label           kind ancestry      t_far default
    ## 1 OGL-00001   hgdp1kgp-v2-EUR-k10 genotype_store      EUR 0.03186544   FALSE
    ## 2 OGL-00002   hgdp1kgp-v2-AFR-k10 genotype_store      AFR 0.03490787    TRUE
    ## 3 OGL-00003   hgdp1kgp-v2-AMR-k10 genotype_store      AMR 0.06315152    TRUE
    ## 4 OGL-00004   hgdp1kgp-v2-EAS-k10 genotype_store      EAS 0.02922861    TRUE
    ## 5 OGL-00005   hgdp1kgp-v2-SAS-k10 genotype_store      SAS 0.03152799    TRUE
    ## 6 OGL-00006 panukb-EUR-X-k15-cpra       ld_store      EUR 0.00100000    TRUE

### `beta` and `pval` come with every Association

The new API stores `z` and `se`. Every Association carries `beta`
(`z * se`) and `pval` too, computed by the Store Reader, the same on
either Source. When \|z\| is above about 38.5, `pval` underflows to 0,
the limit of R’s numbers, while `z` stays exact.

``` r

head(instruments[, c("cpra", "rsid", "z", "se", "beta", "pval")], 2)
```
