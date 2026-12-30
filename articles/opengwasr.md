# Getting started with opengwasr

opengwasr gives you OpenGWAS data in R: Analysis metadata, top hits,
Associations and LD. Every query function takes a **Source** as its
first argument, which says where the query is answered. This vignette
uses the API Source,
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md),
which queries the OpenGWAS API over the network. A Local Source reads
Store Releases downloaded to your own machine instead (see
[Sources](#sources)). Its verbs, arguments and columns are the same.

You never handle the API’s Jobs, polling, paging or variant encodings
yourself. Each call waits for its answer and returns a plain
`data.frame`. When a query can’t be answered exactly as you asked,
opengwasr stops with an error that says why. It never quietly gives you
a different answer.

> **Status.** This is the tutorial for epic \#53: CPRA, 0.4.0 Store
> Releases and the new LD resources. Each chunk stays `eval = FALSE`
> until the ticket named below builds what it shows and turns it on;
> until then its output block is hand-written, marked `# illustrative`,
> and shaped exactly as opengwasr will return it. The setup chunks
> always run (`recordings`, `library`, `end-recordings`); they set up
> replay and load the package. An API chunk evaluates once it is
> recorded against a Data API that serves CPRA (ogdb-api#221): \#66
> recorded them on 25 December 2026 (below), and the paragraphs below
> name the few that stay off. Local chunks turn on with their own
> ticket: \#55’s `sources-local-plink` and \#59’s `sources-local` are
> on. The Analyses and numbers shown may change when they are
> re-recorded; the interface may not.
>
> | Ticket | Chunks |
> |----|----|
> | \#55, CPRA rows on both Sources, 0.4.0 only | `sources-local-plink`, `og-api`, `og-api-options`, `og-status`, `analyses-by-id`, `legacy-ids`, `legacy-unknown`, `legacy-successor`, `pinning-releases`, `browsing-the-catalogue`, `variants-by-rsid`, `tophits-unclumped`, `tophits-threshold`, `associations`, `phewas`, `range`, `variants`, `effects-and-p-values`, `effect-scale-original`, `original-units-refused`, `sample-size`, `imputed-associations`, `provenance`, `errors` |
> | \#56, Variant Misses | `variant-misses`, `og-misses`, `rsid-alias`, `identity-errors` |
> | \#57, `r2_pred` and `effective_n` | `r2-pred`, `imputed-associations` |
> | \#58, `og_api(ld = )` | `sources-api` |
> | \#59, `og_local(ld = <LD Store>)` | `sources-local` |
> | \#62, [`og_rho()`](https://opengwas.github.io/opengwasr/reference/og_rho.md) | `rho-matrix` |
> | Effect labels, off until a recording has the columns | `effect-meaning`, `effect-meaning-filter` |
> | Setup, always evaluated | `recordings`, `library`, `end-recordings` |
>
> \#62’s `rho-matrix` calls the API, and is recorded (below); the same
> [`og_rho()`](https://opengwas.github.io/opengwasr/reference/og_rho.md)
> runs on a Local Source in `local-source.Rmd` (`local-rho`, on).
>
> Each ticket’s chunks run with only that ticket and the tickets it is
> blocked by merged, so no chunk reads an object made in a chunk of a
> later ticket. \#56’s chunks need ogquery 0.16, which gives every CPRA
> that names no row a reason (`position_absent`, `cpra_absent`); \#55
> set the pin and \#60 raised it, and \#70 raised it again:
> `>=0.25,<0.26`. On the API Source, Variant Misses and rsID aliases
> (`variant-misses`, `og-misses`, `rsid-alias`) are built: ogdb-api#251
> is done and the API Source reads them from the Job’s metadata, as a
> Local Source reads them from the Store Reader (`local-misses` of
> [Querying downloaded Store
> Releases](https://opengwas.github.io/opengwasr/articles/local-source.html#local-misses)).
> `variant-misses`, `og-misses` and `rsid-alias` are recorded and on.
> `rsid-alias` asks for `rs17817021`, which dbSNP merged into
> `rs1421085`: the served OGS-00011 records the merge
> (`variant_rsid_alias_merged.npy`), and both Sources answer it through
> `rs1421085` with the same alias report. `identity-errors` waits on
> more: the API sends every identity refusal as a generic
> `400 invalid_query`, and a missing sample size as null, until
> ogdb-api#311 gives them codes; its API handling is unchanged.
>
> **\#57.** `browsing-the-catalogue`, `imputed-associations` and
> `r2-pred` are on, recorded against OGS-00011’s Reference-Completed
> Store Release. Effective N differs between the Sources until
> ogdb-api#316: the API Source multiplies `r2_pred` by the Analysis’s
> sample size (ogquery 0.16), and a Local Source by the completion’s
> reference N (`completion_reference_n`, ogquery 0.19 and later). They
> agree wherever the two Ns are equal, as for CAD
> (`OGS-00011:GCST003116`, 187,599): the 110 Imputed rows recorded here
> are the same on both Sources.
>
> **Recorded (#66, \#57).** The API chunks were recorded on 25 December
> 2026 against the development Data API (ogdb-api `a2eedc11`, catalogue
> `75455395a8881fb0`, ogquery 0.16.0, as its `/api/status` reports
> them). It serves GWAS Store OGS-00011 as the Reference-Completed Store
> Release `536bf512-6b62-4ff9-9378-3e32cdb613eb` (Store Release ids are
> now UUIDs, and `pinning-releases` pins this one). Every built API
> chunk evaluates, with real output, except one. `identity-errors` stays
> off until ogdb-api#311: the API refuses `16:53767041:CT:CC` with HTTP
> 400 and the generic code `invalid_request` (class
> `opengwasr_invalid_request`), not `opengwasr_cpra_not_normal`.
> `rho-matrix` reads OGS-00033, whose Rho Matrix covers 193 Analyses.
>
> *Developer note:* The API responses in this vignette are recorded
> against the development Data API, directly, with a developer key (see
> `vignettes/recordings.R`). The Gateway is now live (#18): re-recording
> through it, so the vignettes show the access users have, is \#66’s.

The examples follow one Mendelian randomization question: does body mass
index (BMI) affect coronary artery disease (CAD)?

``` r

library(opengwasr)
```

## Sources

A **Source** says two things: where Associations come from, and which
**LD resource** answers LD for them (clumping, LD matrices, LD proxies
and reflookup). There are two kinds of Source:

- [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md),
  the **API Source**, reads the OpenGWAS API over the network.
- `og_local(gwas = ...)`, a **Local Source**, reads Store Releases you
  have downloaded (see [Querying downloaded Store
  Releases](https://opengwas.github.io/opengwasr/articles/local-source.md)).
  `og_local(ld = ...)` or `og_local(bfile = ...)` alone is a Local
  Source with LD only.

A Source carries at most one LD resource, named with one argument, `ld`.
An LD resource is an **LD Store** (the precomputed LD of one panel of
people), a **Genotype Store** (the genotypes of one panel, from which LD
is computed when asked) or your own **PLINK Reference** (a PLINK binary
fileset, given as `bfile`). On the API, `ld` names one from the LD
Resource Registry; on your machine, it is a path. With none,
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
lets each Analysis’s Assigned Ancestry choose. [The Source’s LD
resource](https://opengwas.github.io/opengwasr/articles/ld.html#ld-resource)
tabulates every form, on the API and on your machine.

``` r

src <- og_api()                          # LD: each Analysis's Assigned Ancestry chooses
src_eur <- og_api(ld = "EUR")            # LD: EUR's default LD resource in the registry
src_ogl <- og_api(ld = "OGL-00006")      # LD: one LD resource, by its id
```

With Store Releases you have downloaded, such as
`og_local(gwas = "/data/opengwas/OGS-00011", ld = "/data/ld/OGL-00006")`.
Here, the small example Store Release and LD Store that come with
opengwasr:

``` r

stores <- system.file("stores", package = "opengwasr")
ld <- system.file("ld", package = "opengwasr")
local <- og_local(gwas = file.path(stores, "dense_c"),
                  ld = file.path(ld, "ld_store"))
og_ld_resource(local)$kind
```

    ## [1] "ld_store"

Your own PLINK Reference works as before, matched to your Associations
by rsID:

``` r

stores <- system.file("stores", package = "opengwasr")
bfile <- file.path(system.file("plink", package = "opengwasr"), "ref")
local_plink <- og_local(gwas = file.path(stores, "dense_c"), bfile = bfile)
```

Every verb that needs LD
([`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
when it clumps on the fly,
[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md),
[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md),
[`og_ld_proxies()`](https://opengwas.github.io/opengwasr/reference/og_ld_proxies.md)
and
[`og_ld_reflookup()`](https://opengwas.github.io/opengwasr/reference/og_ld_reflookup.md))
uses the Source’s LD resource; no verb takes an LD argument. For other
LD in one call, make a Source like yours with other LD: `inherit =`
keeps everything you don’t give, such as
`og_ld_matrix(og_api(inherit = src_eur, ld = "AFR"), variants)`, or
`og_local(inherit = local, ld = "/data/ld/OGL-00004")`.

A Source’s LD lives where the Source does. To take Associations from one
place and LD from another, fetch with one Source and clump with the
other ([Associations from one place, LD from
another](https://opengwas.github.io/opengwasr/articles/ld.html#mixing)).

## Credentials

### Your OpenGWAS token

opengwasr signs in to the OpenGWAS Gateway with the same token ieugwasr
uses. Get it from your [OpenGWAS
profile](https://api.opengwas.io/profile/) and add it to your
`.Renviron` file, which you can open with `usethis::edit_r_environ()`:

``` text
OPENGWAS_JWT=<your token>
```

Restart R so the new setting is read.
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
then sends your token to the OpenGWAS Gateway,
`https://api.opengwas.io/ogdb`, which passes your queries on to the
OpenGWAS API. opengwasr never prints your token, and never writes it
into errors or logs.

A token is valid for 14 days. Printing the Source shows until when;
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
refuses one that has already expired, and tells you where to get a new
one. Generating a new token retires the old one at once, whatever its
date.

### Developer access (development and tests only)

opengwasr’s developers can also reach the Data API directly, bypassing
the Gateway, with a developer key. This is for developing opengwasr,
running its live tests and recording these vignettes. Don’t use it for
analyses.

``` text
OPENGWAS_URL=http://localhost:6433
OPENGWAS_DEV_KEY=<developer key>
OPENGWAS_DEV_USER=opengwasr-dev
```

When `OPENGWAS_DEV_KEY` is set,
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
uses it instead of `OPENGWAS_JWT`: it sends it to `OPENGWAS_URL`, naming
`OPENGWAS_DEV_USER` (default `opengwasr-dev`) as the user, and never to
the Gateway. Keep these settings in a `.Renviron` that is never
committed, such as one in the package’s own directory.

The live tests run against a real API only when `OPENGWAS_URL` is set:
the dev Data API with `OPENGWAS_DEV_KEY`, or the Gateway with
`OPENGWAS_JWT` alone and `OPENGWAS_URL=https://api.opengwas.io/ogdb`. A
token in your own `.Renviron` never sends a test run to the Gateway
unasked.

### Creating the API Source

``` r

src <- og_api()
src
```

    ## <og_api_source>
    ## • URL: http://localhost:6433
    ## • Signed in with: OPENGWAS_DEV_KEY (as opengwasr-dev)
    ## • Timeout: 3600 s
    ## • Jobs in flight: at most 4

[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
takes `url`, `timeout` (seconds to wait for any one call before giving
up), `max_in_flight` (how many Jobs one call may run at once) and `ld`
(its LD resource). The first three default to an option
(`opengwasr.url`, `opengwasr.timeout`, `opengwasr.max_in_flight`), so
you can set them once for a session. A fourth option,
`opengwasr.progress`, turns the progress display off when `FALSE`; it is
on in interactive sessions by default.

``` r

options(opengwasr.timeout = 600)
src <- og_api()
```

Without a token,
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
stops straight away:

``` text
# illustrative
Error in `og_api()`:
! No OpenGWAS token found.
ℹ Get a token from your OpenGWAS profile, <https://api.opengwas.io/profile/>, set `OPENGWAS_JWT` to it in your .Renviron, then restart R.
```

That error has class `opengwasr_auth`, as has the one for a token that
has expired. A token the Gateway doesn’t accept is reported on the first
call, with the Gateway’s own message followed by the same advice, and
class `opengwasr_unauthorized`. Printing the Source shows the setting
that supplied the key and, for a token, when it expires; never the key.

### Checking your access

[`og_status()`](https://opengwas.github.io/opengwasr/reference/og_status.md)
reports whether the API is up.
[`og_user()`](https://opengwas.github.io/opengwasr/reference/og_status.md)
reports who you are signed in as and your allowance, and is the call
that checks your key. Through the Gateway, your allowance is a number of
requests in a ten-minute window:
[`og_user()`](https://opengwas.github.io/opengwasr/reference/og_status.md)
shows how many are left, when the window resets (`allowance_remaining`,
`allowance_limit`, `allowance_reset`) and when your token expires
(`token_expires`). A call made when the allowance is used up stops with
class `opengwasr_rate_limited`, which carries the same fields; wait
until `allowance_reset`.

``` r

og_status(src)
```

    ## ── OpenGWAS API ──
    ## ✔ Ready
    ## • Most Associations one Job returns: 100,000
    ## • Unread Job results kept for: 1 h
    ## • Jobs one user may have queued: 100

``` r

og_user(src)
```

    ## ── Signed in ──
    ## • User: opengwasr-dev
    ## • Tier: gateway
    ## • Allowance: 1,000
    ## • Jobs running at once: 10

Both return a list, so scripts can read the fields. You can have up to
10 Jobs running and up to 100 queued at any time; opengwasr keeps within
both.

## Finding Analyses

An **Analysis** is one statistical analysis of one trait. Each lives in
a **GWAS Store**, a published collection of harmonised GWAS summary
statistics with an `OGS-*` id, and is named `<store_id>:<analysis_id>`,
such as `OGS-00011:GCST90029007`.

### By identifier

``` r

info <- og_analyses(src, c("OGS-00011:GCST90029007", "OGS-00011:GCST003116"))
info[, c("id", "analysis_label", "assigned_ancestry", "sample_size",
         "outcome_type", "stored_effect_scale")]
```

    ##                       id          analysis_label assigned_ancestry sample_size
    ## 1 OGS-00011:GCST90029007         Body mass index               EUR      532396
    ## 2   OGS-00011:GCST003116 Coronary artery disease               EUR      187599
    ##   outcome_type stored_effect_scale
    ## 1   continuous                  sd
    ## 2       binary              log_or

Analyses come back in the order you gave them, one per identifier. The
metadata includes the trait (`analysis_label`, `trait_ontology_id`), the
Assigned Ancestry, sample sizes (`sample_size`, `sample_size_kind`,
`n_cases`, `n_controls`), how effects are scaled (`stored_effect_scale`,
`original_sd`, `original_sd_method`), [what they
describe](#effect-meaning) (`effect_unit`, `effect_type`,
`effect_exposure`, `effect_exposure_unit`, `effect_derivation`), the
publication and the licence.

### Legacy OpenGWAS identifiers

Identifiers from **Legacy OpenGWAS**, the OpenGWAS service ieugwasr
calls, are accepted where they name exactly one Analysis. The
`requested_id` column shows what you asked for:

``` r

og_analyses(src, c("ukb-b-19953", "ebi-a-GCST003116"))[, c("requested_id", "id", "analysis_label")]
```

    ##       requested_id                    id          analysis_label
    ## 1      ukb-b-19953 OGS-00009:ukb-b-19953   Body mass index (BMI)
    ## 2 ebi-a-GCST003116  OGS-00011:GCST003116 Coronary artery disease

An identifier that names no Analysis is an error, of class
`opengwasr_analysis_not_found`. Where the API gives a reason, as it does
for a Legacy OpenGWAS family it doesn’t hold, the message quotes it and
`e$api_reasons` keeps it:

``` r

og_analyses(src, "ieu-a-2")
```

    ## Error in `og_analyses()`:
    ## ! Identifiers that name no Analysis:
    ## ✖ ieu-a-2: OpenGWAS batch ieu-a is not held by any Store

Some legacy identifiers now point to a later release of the same
analysis. For example, `finn-b-I9_CHD` points to FinnGen release 13,
`OGS-00017:finngen-r13-I9_CHD`. opengwasr answers with the successor,
and warns you, because its numbers differ from the ones Legacy OpenGWAS
served:

``` r

og_analyses(src, "finn-b-I9_CHD")[, c("requested_id", "id", "analysis_label")]
```

    ## Warning in og_analyses(src, "finn-b-I9_CHD"): `finn-b-I9_CHD` now points to a later release of that analysis, "OGS-00017:finngen-r13-I9_CHD", whose numbers differ from the ones Legacy OpenGWAS served.
    ## ℹ Ask for "OGS-00017:finngen-r13-I9_CHD" by name to silence this warning.

    ##    requested_id                           id                     analysis_label
    ## 1 finn-b-I9_CHD OGS-00017:finngen-r13-I9_CHD Major coronary heart disease event

The warning has class `opengwasr_legacy_successor`, and carries the
identifier you gave in `w$requested_id` and the successor in `w$id`.
Every query function that takes Analyses does the same. If an identifier
could name more than one Analysis, opengwasr stops and lists them, with
class `opengwasr_ambiguous_analysis`.

### Pinning a Store Release

Each GWAS Store is published as a series of immutable **Store
Releases**. Without `releases`, opengwasr uses the one Store Release the
API serves for each GWAS Store. You can pin Store Releases with
`releases`, which every query function accepts: a GWAS Store id, such as
`"OGS-00011"`, or `"<store_id>/<release_id>"` for a particular one.
opengwasr reads only Store Releases of format 0.4.0, and the API serves
only those.

``` r

og_analyses(src, "OGS-00011:GCST90029007",
            releases = "OGS-00011/536bf512-6b62-4ff9-9378-3e32cdb613eb")[, c("id", "release_id")]
```

    ##                       id                           release_id
    ## 1 OGS-00011:GCST90029007 536bf512-6b62-4ff9-9378-3e32cdb613eb

To reproduce an analysis later, record the `store_id` and `release_id`
columns that come back with every Association (see
[Provenance](#provenance)).

### Browsing the catalogue

Without identifiers,
[`og_analyses()`](https://opengwas.github.io/opengwasr/reference/og_analyses.md)
reads the whole catalogue, page by page, with a progress bar. This
example reads one GWAS Store, `OGS-00009`, by pinning it with
`releases`:

``` r

catalogue <- og_analyses(src, releases = "OGS-00009")
bmi <- subset(catalogue, grepl("body mass index", analysis_label, ignore.case = TRUE) &
                assigned_ancestry %in% "EUR" & outcome_type == "continuous")
head(bmi[, c("id", "analysis_label", "sample_size")], 3)
```

    ##                         id        analysis_label sample_size
    ## 1345 OGS-00009:ukb-b-19953 Body mass index (BMI)      461460
    ## 1479  OGS-00009:ukb-b-2303 Body mass index (BMI)      454884

``` r

print(bmi[bmi$id == "OGS-00009:ukb-b-19953",
          c("id", "completion_observed_maf_floor", "completion_n_below_floor_total",
            "n_loci_5e8", "n_unclumped_5e8")], digits = 16)
```

    ##                         id completion_observed_maf_floor
    ## 1345 OGS-00009:ukb-b-19953         0.0009920839220285416
    ##      completion_n_below_floor_total n_loci_5e8 n_unclumped_5e8
    ## 1345                        7006298        715             243

Both Sources return these five fields, in the same order and of the same
types. Besides the identifiers, labels, ancestry, sample sizes and
effect scale, they include the completion’s MAF floor and how many
variants fell below it (`completion_observed_maf_floor`,
`completion_n_below_floor_total`), `observed_maf_floor` (an observed
build’s own floor), and the counts of the 5e-8 top hits: `n_loci_5e8`
(their Clumps) and `n_unclumped_5e8` (those the LD resource didn’t
hold). A value the catalogue doesn’t know is `NA`: here
`observed_maf_floor` is `NA` for every Analysis. `n_hits_5e8`,
`n_hits_5e6` and `n_hits_5e4` are Local-only: a Local Source reads them
from each Store Release’s `analyses.tsv` ([Naming
Analyses](https://opengwas.github.io/opengwasr/articles/local-source.html#local-names)),
and the API’s catalogue doesn’t carry them, so don’t select them on an
API Source.

## Variants are named by CPRA

opengwasr names every variant by its **CPRA**,
`chromosome:position:REF:ALT`, as every GWAS Store and LD resource does.
For example, the FTO variant `rs1421085` is `16:53767042:T:C`:

- `chromosome` is `1` to `22`, `X`, `Y` or `MT`, with no `chr` prefix.
- `position` is on GRCh38, one-based, as in a VCF file.
- `REF` is the base, or bases, of the GRCh38 reference genome at that
  position, and `ALT` is the other allele. They are upper case.
- Indels are normalised as VCF normalises them: alleles trimmed of the
  bases they share, and the indel moved as far left as it can go. An
  indel’s position is that of the first base of its alleles, such as the
  insertion `5:75701728:A:AAAAT`.
- A CPRA names one ALT. A site with several ALTs is several CPRAs at one
  position, and one rsID can name several of them.

**Every effect and allele frequency is for ALT.** `beta`, `z` and `eaf`
on every Association are for the `alt` allele of its `cpra`, and the
sign of an LD r from an LD Store is for ALT too. From a PLINK Reference,
r is for each variant’s `.bim` A1 allele instead (see
[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)).
A CPRA is the same in every GWAS Store and LD resource, so the same
variant joins across Analyses, Store Releases and LD.

Every Association also carries an `rsid` where dbSNP names the variant.
You can ask for variants by CPRA or by rsID, mixed.
[`og_variants_rsid()`](https://opengwas.github.io/opengwasr/reference/og_variants_rsid.md)
gives the CPRAs an rsID names:

``` r

og_variants_rsid(src, "rs1421085", releases = "OGS-00011")
```

    ##   alt chromosome            cpra position ref
    ## 1   C         16 16:53767042:T:C 53767042   T
    ##                             release_id      rsid  store_id
    ## 1 536bf512-6b62-4ff9-9378-3e32cdb613eb rs1421085 OGS-00011

To bring your own summary statistics to CPRA, so that they join to
OpenGWAS data, see [Your own
data](https://opengwas.github.io/opengwasr/articles/own-data.md).

## Top hits

[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
returns each Analysis’s Associations at or below a p-value `threshold`
(default `5e-8`), strongest first. It **clumps them by default**,
keeping one variant per independent signal, from the Store Release’s
stored Clumps where it can; the [LD
operations](https://opengwas.github.io/opengwasr/articles/ld.html#clumping)
vignette explains how. Here, `clump = FALSE` shows every top hit:

``` r

top <- og_tophits(src, "OGS-00011:GCST003116", clump = FALSE, limit = 5)
```

    ## Warning in og_tophits(src, "OGS-00011:GCST003116", clump = FALSE, limit = 5): OGS-00011:GCST003116 has more than 5 top hits at p <= 5e-08; only the strongest 5 were returned.
    ## ℹ Raise `limit` (at most 10,000) for more.

``` r

head(top[, c("cpra", "rsid", "beta", "se", "pval", "association_status")], 3)
```

    ##             cpra       rsid      beta          se         pval
    ## 1 9:22098620:A:G  rs2891168 0.1933591 0.009185791 2.296241e-98
    ## 2 9:22098575:A:G  rs4977574 0.1929106 0.009185791 6.425124e-98
    ## 3 9:22123767:A:C rs10738610 0.1936836 0.009292603 1.772656e-96
    ##   association_status
    ## 1           observed
    ## 2           observed
    ## 3           observed

- `limit` (default 1,000, here 5) caps the top hits returned per
  Analysis. When it cuts any off, you get a warning of class
  `opengwasr_truncated`.
- `threshold` must be one the GWAS Store indexes. Each GWAS Store
  indexes `5e-8`, `5e-6` and `5e-4`, and the API refuses anything
  looser:

``` r

og_tophits(src, "OGS-00011:GCST003116", threshold = 1e-3, clump = FALSE, limit = 5)
```

    ## Error in `og_tophits()`:
    ## ! threshold must be at most 0.0005, the loosest p-value the Top-Hit Index of OGS-00011 holds

That error has class `opengwasr_unsupported_threshold`, a kind of
`opengwasr_refusal`, and carries the thresholds the GWAS Store indexes,
as the API listed them, in `e$indexed_thresholds`.

## Associations

[`og_associations()`](https://opengwas.github.io/opengwasr/reference/og_associations.md)
returns the Associations for a set of variants in a set of Analyses: for
example, the outcome data for your instruments. Variants can be CPRAs or
rsIDs, mixed.

``` r

assoc <- og_associations(
  src,
  variants = c("rs1421085", "16:53767042:T:C", "rs6567160", "5:75701728:A:AAAAT"),
  analyses = c("OGS-00011:GCST90029007", "OGS-00011:GCST003116")
)
```

    ## These Analyses' effects aren't all of one kind, so compare `z` or `pval` between them, not `beta`.
    ## • 1 Analysis: log_or, effect type not recorded
    ## • 1 Analysis: sd, effect type not recorded
    ## ℹ See `effect_scale`, `effect_unit` and `effect_type`. No row is left out.

``` r

assoc[, c("id", "cpra", "rsid", "beta", "se", "pval", "association_status")]
```

    ##                       id            cpra      rsid       beta          se
    ## 1   OGS-00011:GCST003116 16:53767042:T:C rs1421085 0.02966531 0.009628296
    ## 2   OGS-00011:GCST003116 18:60161902:T:C rs6567160 0.05773467 0.010559082
    ## 3 OGS-00011:GCST90029007 16:53767042:T:C rs1421085 0.07583438 0.001968384
    ## 4 OGS-00011:GCST90029007 18:60161902:T:C rs6567160 0.05465825 0.002292633
    ##            pval association_status
    ## 1  2.062688e-03           observed
    ## 2  4.557239e-08           observed
    ## 3  0.000000e+00           observed
    ## 4 1.260915e-125           observed

- `rs1421085` and `16:53767042:T:C` name the same variant, so it appears
  once per Analysis.
- `5:75701728:A:AAAAT` has no row. The Store Release holds the variant,
  but neither Analysis has an Association for it, Observed or Imputed.
  It isn’t a Variant Miss either, so no warning is given.
- An rsID can name several CPRAs, and opengwasr asks for every one of
  them. It never picks one for you.
- Every Association has a `cpra`, so you can always join by it. It has
  an `rsid` too, except where dbSNP names no variant there: `rsid` is
  then `NA`.
- Rows come in the API’s order: by GWAS Store, Store Release and
  Analysis, then genome order within each Analysis, as the Store Reader
  orders CPRAs. That doesn’t depend on the order you gave the Analyses
  or variants in, or on how many Jobs the query took.
- **Imputed Associations are included**
  (`association_status == "imputed"`). Pass `observed_only = TRUE` to
  leave them out. See [Imputed Associations](#imputed-associations).

There is no LD-proxy option. Reference-Completed Store Releases already
hold an Imputed Association for most variants a source didn’t report.

### Variants that match nothing: Variant Misses

An identifier that names no variant in a Store Release is a **Variant
Miss**. opengwasr never retries it in another spelling, and never makes
it a row, because a missing variant isn’t a Missing Association. Each
Variant Miss has a reason from the Store Reader, one of these:

- `swapped_alleles`: a CPRA written with REF and ALT the wrong way
  round, such as `16:53767042:C:T`, as identifiers saved by opengwasr
  before 0.4.0 often are
  ([Migrating](https://opengwas.github.io/opengwasr/articles/migrating-from-ieugwasr.html#notes-0-3)).
  Retrying it as `16:53767042:T:C` would flip the sign of its effect, so
  opengwasr doesn’t.
- `position_absent`: a CPRA, not swapped, at a position where the Store
  Release holds no variant.
- `cpra_absent`: a CPRA, not swapped, at a position where the Store
  Release holds a variant with other alleles, such as `16:53767042:T:G`
  where it holds `16:53767042:T:C`.
- `indel_absent`: an indel the Store Release doesn’t hold, often because
  it isn’t left-aligned.
- `rsid_absent`: an rsID the Store Release doesn’t hold.

Every identifier that names no row is one of these, so an empty answer
always says why. The Data API sends at most 1,000 Variant Misses a Job.
When it had more, the warning says so (`w$omitted`), the counts are of
the misses it sent, and
[`og_misses()`](https://opengwas.github.io/opengwasr/reference/og_misses.md)
carries the attribute `omitted`. When a request mixed your CPRAs with
ones opengwasr expanded from an rsID, the Data API’s cut can’t be split
between them: `w$truncated` and the attribute `truncated` say there may
be more, with no number.

One warning counts the Variant Misses of a call by reason:

``` r

assoc <- og_associations(src, c("16:53767042:C:T", "rs1421085", "rs999999999", "16:53767042:T:G"),
                         "OGS-00011:GCST003116")
```

    ## Warning in og_associations(src, c("16:53767042:C:T", "rs1421085", "rs999999999", : 3 Variant Misses: 1 `swapped_alleles`, 1 `cpra_absent`, 1 `rsid_absent`.
    ## ℹ `og_misses()` lists them.

The warning has class `opengwasr_variant_misses`, with the counts, named
by reason, in `w$counts`.
[`og_misses()`](https://opengwas.github.io/opengwasr/reference/og_misses.md)
reads the full list from the result, one row per Variant Miss in each
Store Release:

``` r

og_misses(assoc)
```

    ##        identifier          reason  store_id
    ## 1 16:53767042:C:T swapped_alleles OGS-00011
    ## 2     rs999999999     rsid_absent OGS-00011
    ## 3 16:53767042:T:G     cpra_absent OGS-00011
    ##                             release_id
    ## 1 536bf512-6b62-4ff9-9378-3e32cdb613eb
    ## 2 536bf512-6b62-4ff9-9378-3e32cdb613eb
    ## 3 536bf512-6b62-4ff9-9378-3e32cdb613eb

It has the `identifier` you gave, its `reason`, and the `store_id` and
`release_id` of the Store Release that missed it, in the order you
asked.
[`og_misses()`](https://opengwas.github.io/opengwasr/reference/og_misses.md)
gives a data frame with no rows when a call had none. Like
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md),
it describes the rows a query function returned, so read it before you
combine data frames.

An rsID that dbSNP has merged into another is answered through the
current one, with a message saying so. The row’s `rsid` is the current
rsID:

``` r

og_associations(src, "rs17817021", "OGS-00011:GCST003116")[, c("cpra", "rsid")]
```

    ## rs17817021 was merged into rs1421085, and is answered by it.

    ##              cpra      rsid
    ## 1 16:53767042:T:C rs1421085

That message has class `opengwasr_rsid_alias`, with `m$aliases`, a data
frame of the `identifier` you gave and the `rsid` that answered.

An identifier that isn’t a CPRA or an rsID at all is an error, before
anything is read, and so is a CPRA that isn’t in its normal form: one
whose alleles share bases the normal form trims. The error names the
CPRA it would be:

``` r

og_associations(src, "16:53767041:CT:CC", "OGS-00011:GCST003116")
```

``` text
# illustrative
Error in `og_associations()`:
! "16:53767041:CT:CC" is not a normal CPRA: its alleles share bases that the normal form trims, which would name "16:53767042:T:C".
ℹ Bring your own variants to CPRA with `og_cpra()`.
```

The classes are `opengwasr_identity_malformed` (not a CPRA or an rsID,
or an unsupported chromosome) and `opengwasr_cpra_not_normal` (with the
CPRA it would be in `e$trimmed`). Both are kinds of
`opengwasr_identity`, and carry the identifier you asked in
`e$identifier`.

The third identity error is about the data, not your identifiers. Every
Imputed Association’s `effective_n` is its `r2_pred` times the
completion’s reference N (the `completion_reference_n` the Store Release
records), so a Store Release with Imputed Associations for an Analysis
that has no reference N ogquery can state is damaged. The read stops
rather than give `effective_n` as `NA`, naming the Analyses:

``` text
# illustrative
Error in `og_associations()`:
! OGS-00011:GCST003116 has Imputed Associations but records no sample size, so their `effective_n` can't be given.
ℹ The Store Release OGS-00011/example-damaged-release is damaged: report it to OpenGWAS, and pass `observed_only = TRUE` meanwhile.
```

That error has class `opengwasr_sample_size_missing`, with the Analyses
in `e$ids`. You shouldn’t meet it: opengwasdb never completes such an
Analysis.

## PheWAS, regions and variant lookups

[`og_phewas()`](https://opengwas.github.io/opengwasr/reference/og_phewas.md)
returns the Associations of one or more variants (CPRAs and rsIDs)
across Analyses, at p ≤ `threshold` (default `1e-8`). By default it
searches every Analysis of every GWAS Store; `releases` narrows the
search, and `analyses` names the Analyses to look in. Here, the
Associations of `rs1421085` at p ≤ 1e-50 in one GWAS Store:

``` r

ph <- og_phewas(src, "rs1421085", threshold = 1e-50, releases = "OGS-00011")
head(ph[, c("id", "analysis_label", "cpra", "beta", "pval")], 3)
```

    ##                       id       analysis_label            cpra       beta
    ## 1 OGS-00011:GCST90025994      Body mass index 16:53767042:T:C 0.08162382
    ## 2 OGS-00011:GCST90029007      Body mass index 16:53767042:T:C 0.07583438
    ## 3 OGS-00011:GCST90029025 Basal metabolic rate 16:53767042:T:C 0.06529874
    ##            pval
    ## 1 2.766768e-322
    ## 2  0.000000e+00
    ## 3 8.830158e-242

`pval` is 0 where it underflows; `z` stays exact. `limit` (default
1,000, at most 10,000) applies to each variant. When it cuts a PheWAS
off you get a warning, as for top hits.

[`og_range()`](https://opengwas.github.io/opengwasr/reference/og_range.md)
returns every Association in a stretch of one chromosome. Positions are
on GRCh38, one-based and inclusive. A range over 10 Mb, or over more
than 10 Analyses, is split into several Jobs for you:

``` r

locus <- og_range(src, "OGS-00011:GCST003116", chromosome = "9",
                  start = 22090000, end = 22130000)
table(locus$association_status)
```

    ## 
    ##  imputed observed 
    ##       26       85

[`og_variants_rsid()`](https://opengwas.github.io/opengwasr/reference/og_variants_rsid.md)
and
[`og_variants_chrpos()`](https://opengwas.github.io/opengwasr/reference/og_variants_rsid.md)
translate rsIDs and GRCh38 positions into CPRAs, using the GWAS Stores’
own variant tables. You get each CPRA once for every GWAS Store that
holds it:

``` r

og_variants_rsid(src, "rs139286076", releases = "OGS-00011")
```

    ##     alt chromosome               cpra position   ref
    ## 1 AAAAT          5 5:75701728:A:AAAAT 75701728     A
    ## 2     A          5 5:75701728:AAAAT:A 75701728 AAAAT
    ##                             release_id        rsid  store_id
    ## 1 536bf512-6b62-4ff9-9378-3e32cdb613eb rs139286076 OGS-00011
    ## 2 536bf512-6b62-4ff9-9378-3e32cdb613eb rs139286076 OGS-00011

``` r

og_variants_chrpos(src, "16:53767042", releases = "OGS-00011")
```

    ##   alt chromosome            cpra position ref
    ## 1   C         16 16:53767042:T:C 53767042   T
    ##                             release_id      rsid  store_id
    ## 1 536bf512-6b62-4ff9-9378-3e32cdb613eb rs1421085 OGS-00011

Both return `cpra`, `chromosome`, `position`, `ref`, `alt`, `rsid`,
`store_id` and `release_id`. Every match is returned: one position can
hold several CPRAs, and one rsID can name several.

## Correlation between Analyses: the Rho Matrix

Analyses in one GWAS Store often share participants, and their traits
can be correlated, so their z-scores are correlated even at variants
with no effect on either trait. **Rho** is that correlation under the
null: the traits’ phenotypic correlation times the Analyses’ proportion
of sample overlap. A GWAS Store with a Dense Layout can carry a **Rho
Matrix**: Rho for every pair of its Analyses, estimated by opengwasdb
from their Observed null z-scores. That is a Dense Store Release, or the
Dense Component of a Hybrid one, whose Rho Matrix leaves out its
Overflow-only Analyses: they have no Observed Associations to estimate
Rho from. OGS-00033 is Hybrid. Methods that combine Analyses and must
allow for sample overlap, such as multivariable MR, can use it rather
than estimate it again.

[`og_rho()`](https://opengwas.github.io/opengwasr/reference/og_rho.md)
returns a GWAS Store’s whole Rho Matrix:

``` r

rho <- og_rho(src, store = "OGS-00033")
rho[1:3, 1:3]
```

    ##                        OGS-00033:GCST90002248 OGS-00033:GCST90002291
    ## OGS-00033:GCST90002248            1.000000000             0.01551056
    ## OGS-00033:GCST90002291            0.015510559             1.00000000
    ## OGS-00033:GCST90002297           -0.009506226             0.15258789
    ##                        OGS-00033:GCST90002297
    ## OGS-00033:GCST90002248           -0.009506226
    ## OGS-00033:GCST90002291            0.152587891
    ## OGS-00033:GCST90002297            1.000000000

- It returns a symmetric matrix, its rows and columns named by Analysis
  `id`, with 1 on the diagonal. A pair with too few shared null variants
  to estimate Rho is `NA`.
- `og_provenance(rho)` gives the Store Release it came from, and the
  matching matrix of how many null variants supported each pair,
  `n_null`.
- A GWAS Store without a Rho Matrix is refused, with class
  `opengwasr_rho_unavailable`, a kind of `opengwasr_refusal`. Only a
  GWAS Store with a Dense Layout (a Dense Store Release, or a Hybrid’s
  Dense Component) carries one, so the message says so; for Analyses in
  a GWAS Store without one, or a Hybrid’s Overflow-only Analyses,
  estimate the null correlation yourself, for example from the intercept
  of cross-trait LD score regression on their
  [`og_variant_subset()`](https://opengwas.github.io/opengwasr/reference/og_variant_subset.md)
  Associations.
- A Local Source gives the same matrix from the same Store Release ([the
  same Rho from either
  Source](https://opengwas.github.io/opengwasr/articles/local-source.html#local-parity)).

## What the columns mean

Every function that returns Associations
([`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md),
[`og_associations()`](https://opengwas.github.io/opengwasr/reference/og_associations.md),
[`og_phewas()`](https://opengwas.github.io/opengwasr/reference/og_phewas.md),
[`og_range()`](https://opengwas.github.io/opengwasr/reference/og_range.md)
and
[`og_variant_subset()`](https://opengwas.github.io/opengwasr/reference/og_variant_subset.md))
returns the same columns, in this order, on either Source:

| Column | Meaning |
|----|----|
| `id` | The Analysis, as `<store_id>:<analysis_id>` |
| `store_id`, `analysis_id`, `analysis_label` | Its GWAS Store, its identifier within the GWAS Store, and its trait |
| `cpra`, `chromosome`, `position`, `ref`, `alt` | The variant, on GRCh38 (see [CPRA](#cpra)) |
| `rsid` | Its rsID, or `NA` where dbSNP names none |
| `eaf` | The frequency of ALT |
| `beta`, `se` | The effect of one copy of ALT, and its standard error |
| `z`, `pval` | The z-score, for ALT, and the p-value |
| `effect_scale` | The scale `beta` and `se` are on: `"sd"`, `"log_or"`, `"log_hazard"`, `"source_units"`, or `"original"` when you ask for `original_units = TRUE` |
| `effect_unit` | For `"source_units"`, the unit, such as `"mmHg"`; `NA` on any other scale |
| `effect_type`, `effect_exposure` | What `beta` describes: `"additive"`, `"interaction"` or `"main_effect_in_interaction_model"`, and the exposure of an interaction. `NA` is not known (see [What an effect describes](#effect-meaning)) |
| `n`, `sample_size_kind`, `ncase`, `ncontrol` | Sample size, and what kind of count it is |
| `r2_pred`, `effective_n` | For an Imputed Association, its r2_pred Score and Effective N; `NA` on every other Association (see [Imputed Associations](#imputed-associations)) |
| `association_status` | The Association Status: `"observed"`, `"imputed"` or `"missing"` |
| `release_id` | The Store Release the Association came from |

Clumped top hits add the [clumping
columns](https://opengwas.github.io/opengwasr/articles/ld.html#clumping-provenance).

### Effects and p-values

`z` and `se` are the GWAS Store’s own, and `beta` = `z * se` and `pval`
are the Store Reader’s, so both Sources give the same numbers.

``` r

top <- og_tophits(src, "OGS-00011:GCST90029007", clump = FALSE, limit = 3)
```

    ## Warning in og_tophits(src, "OGS-00011:GCST90029007", clump = FALSE, limit = 3): OGS-00011:GCST90029007 has more than 3 top hits at p <= 5e-08; only the strongest 3 were returned.
    ## ℹ Raise `limit` (at most 10,000) for more.

``` r

top[, c("cpra", "z", "se", "beta", "pval")]
```

    ##              cpra        z          se       beta pval
    ## 1 16:53772541:A:G 38.53421 0.001968384 0.07585011    0
    ## 2 16:53768582:C:T 38.53265 0.001968384 0.07584705    0
    ## 3 16:53769311:G:A 38.52727 0.001968384 0.07583645    0

When \|z\| is above about 38.5, the p-value is smaller than R can
represent (about 1e-323), so `pval` underflows to 0. `z` stays exact, so
rank or filter the strongest signals by `abs(z)`, not by `pval`.

### Effect scale and original units

The `effect_scale` column says what `beta` and `se` mean: `"sd"`, per
standard deviation of the trait (continuous traits are stored this way,
so effects are comparable across Analyses), or `"log_or"`, log odds, for
binary traits. Some binary Analyses are stored per SD rather than as log
odds. `effect_scale` says which, so check it rather than assuming from
the trait.

For a continuous trait in its original units, pass
`original_units = TRUE`. opengwasr multiplies `beta` and `se` by the
Analysis’s recorded phenotype SD (`original_sd` in
[`og_analyses()`](https://opengwas.github.io/opengwasr/reference/og_analyses.md)),
and `effect_scale` becomes `"original"`:

``` r

per_sd <- og_tophits(src, "OGS-00011:GCST90624700", clump = FALSE, limit = 5)
original <- og_tophits(src, "OGS-00011:GCST90624700", clump = FALSE, limit = 5,
                       original_units = TRUE)
head(per_sd[, c("cpra", "beta", "se", "effect_scale")], 3)
```

    ##              cpra       beta         se effect_scale
    ## 1 16:53767042:T:C 0.09583174 0.00312233           sd
    ## 2 16:53775211:C:T 0.09583174 0.00312233           sd
    ## 3 16:53768582:C:T 0.09581344 0.00312233           sd

``` r

head(original[, c("cpra", "beta", "se", "effect_scale")], 3)
```

    ##              cpra      beta       se effect_scale
    ## 1 16:53767042:T:C 0.4667082 0.015206     original
    ## 2 16:53775211:C:T 0.4667082 0.015206     original
    ## 3 16:53768582:C:T 0.4666191 0.015206     original

When an Analysis stored per SD isn’t a continuous trait with a recorded
phenotype SD, opengwasr refuses rather than guess:

``` r

og_tophits(src, "OGS-00009:ukb-b-19953", clump = FALSE, original_units = TRUE)
```

    ## Error in `og_tophits()`:
    ## ! Can't give this Analysis in original units.
    ## ✖ `OGS-00009:ukb-b-19953`: it has no recorded phenotype SD (`original_sd`).
    ## ℹ Use `original_units = FALSE` (the default) for per-SD effects.

That error has class `opengwasr_original_units_unavailable`, a kind of
`opengwasr_refusal`. Its `ids` field lists the Analyses it refused, and
`reason` says why for each: `"binary_per_sd"`, `"no_original_sd"` or
`"unknown_trait_type"`. Each has the same way out: use the per-SD
effects (leave out `original_units`), and, if you need original units
for a continuous trait, multiply `beta` and `se` by a phenotype SD you
have from elsewhere, such as the source publication.

### What an effect describes

Most Analyses estimate the effect of one copy of ALT on the trait. A few
estimate something else, and a few are in a unit of their own. They are
in every answer that asks for them, labelled:

| Column | What it says |
|----|----|
| `effect_scale` is `"source_units"` | `beta` is in the source’s own unit, because the trait’s standard deviation is not known. `effect_unit` names the unit |
| `effect_type` is `"interaction"` | `beta` is how much the effect of ALT changes with `effect_exposure`, not the effect of ALT on the trait |
| `effect_type` is `"main_effect_in_interaction_model"` | `beta` is the effect of ALT where the exposure is zero, from a model that also holds the interaction |

[`og_analyses()`](https://opengwas.github.io/opengwasr/reference/og_analyses.md)
also gives `effect_exposure_unit`, and `effect_derivation`: `"direct"`,
or how the effects were made from other GWAS (`"mtag"`,
`"genomic_sem"`).

``` r

info <- og_analyses(src, c("OGS-00011:GCST90014240", "OGS-00011:GCST90029007"))
info[, c("id", "stored_effect_scale", "effect_type", "effect_exposure")]
# illustrative
#>                        id stored_effect_scale effect_type effect_exposure
#> 1 OGS-00011:GCST90014240                  sd interaction             sex
#> 2 OGS-00011:GCST90029007                  sd        <NA>            <NA>
```

`NA` means that nobody has recorded it, not that the effect is additive.

`z` and `pval` can be compared across all of these, but `beta` only
between Analyses with the same scale, unit and type. When an answer
mixes them, opengwasr says so once, with a message of class
`opengwasr_effects_differ` that counts the Analyses of each scale, unit
and type. Its `counts` field holds the same table. No row is left out.
To leave out the ones recorded as something other than an additive
effect, or in their source’s unit:

``` r

hits <- og_phewas(src, "16:53767042:T:C")
kept <- hits[!hits$effect_type %in% c("interaction", "main_effect_in_interaction_model") &
               !hits$effect_scale %in% "source_units", ]
```

This keeps the Analyses whose `effect_type` is `NA`, which is most of
them.

With `original_units = TRUE`, an Analysis in source units comes back as
it is: its `beta` is already in the source’s unit, and `effect_scale`
stays `"source_units"`.

### Sample size

[`og_analyses()`](https://opengwas.github.io/opengwasr/reference/og_analyses.md)
returns the API’s own metadata names (`sample_size`, `n_cases`,
`n_controls`). Associations carry the names MR methods expect: `n`,
`ncase` and `ncontrol`. `n` is the per-Association sample size where the
GWAS Store holds one, and otherwise the Analysis’s `sample_size`.
`sample_size_kind` says what kind of count the Analysis’s is: `"total"`,
`"case_control"` or `"variant_level"`.

``` r

out <- og_tophits(src, c("OGS-00011:GCST003116", "OGS-00027:ENSG00000000419"),
                  clump = FALSE, limit = 5)
```

    ## These Analyses' effects aren't all of one kind, so compare `z` or `pval` between them, not `beta`.
    ## • 1 Analysis: log_or, effect type not recorded
    ## • 1 Analysis: sd, effect type not recorded
    ## ℹ See `effect_scale`, `effect_unit` and `effect_type`. No row is left out.

``` r

out[c(1, 6:8), c("id", "n", "sample_size_kind", "ncase", "ncontrol", "effect_scale")]
```

    ##                          id      n sample_size_kind ncase ncontrol effect_scale
    ## 1      OGS-00011:GCST003116 187599     case_control 61289   126310       log_or
    ## 6 OGS-00027:ENSG00000000419  30895    variant_level    NA       NA           sd
    ## 7 OGS-00027:ENSG00000000419  30694    variant_level    NA       NA           sd
    ## 8 OGS-00027:ENSG00000000419  30508    variant_level    NA       NA           sd

### Imputed Associations

A Reference-Completed Store Release holds, beside the Associations its
source reported (Observed), an Imputed Association for most variants the
source didn’t report. opengwasr includes them by default, and labels
each Association in `association_status`. Here are BMI’s 1,000 strongest
top hits looked up in CAD:

``` r

bmi_top <- og_tophits(src, "OGS-00011:GCST90029007", clump = FALSE)
```

    ## Warning in og_tophits(src, "OGS-00011:GCST90029007", clump = FALSE): OGS-00011:GCST90029007 has more than 1,000 top hits at p <= 5e-08; only the strongest 1,000 were returned.
    ## ℹ Raise `limit` (at most 10,000) for more.

``` r

outcome <- og_associations(src, bmi_top$cpra, "OGS-00011:GCST003116")
table(outcome$association_status)
```

    ## 
    ##  imputed observed 
    ##      110      890

``` r

observed <- og_associations(src, bmi_top$cpra, "OGS-00011:GCST003116",
                            observed_only = TRUE)
nrow(observed)
```

    ## [1] 890

Report how many of the Associations you used were Imputed.

Every Imputed Association carries two more numbers:

- `r2_pred`, its **r2_pred Score**: how well it is predicted, the r² of
  the target from the Analysis’s observed variants nearby, from 0 to 1.
  It is opengwasdb’s own, not the source’s imputation quality. Nothing
  is withheld for a low one.
- `effective_n`, its **Effective N**: the sample size its standard error
  corresponds to, `r2_pred` times the completion’s reference N (the
  `completion_reference_n` its Store Release records), not the
  Analysis’s sample size. It is not a count of participants. Until the
  Data API moves to ogquery 0.19 (ogdb-api#316), the API Source still
  gives the Analysis’s sample size times `r2_pred`, as ogquery 0.16 did;
  a Local Source gives the completion’s reference N. For CAD the two are
  the same, 187,599, so both Sources give the numbers below.

Both are `NA` on an Observed Association. opengwasr applies no filter on
either; choose your own threshold:

``` r

imputed <- outcome[outcome$association_status == "imputed", ]
head(imputed[, c("cpra", "se", "n", "r2_pred", "effective_n", "association_status")], 3)
```

    ##                  cpra         se      n   r2_pred effective_n
    ## 21 1:177906824:GCTA:G 0.01155853 187599 0.9724409    182428.9
    ## 50       2:605176:T:A 0.01291656 187599 0.9212598    172827.4
    ## 53     2:613046:C:CAT 0.01255798 187599 0.9606299    180213.2
    ##    association_status
    ## 21            imputed
    ## 50            imputed
    ## 53            imputed

``` r

well_predicted <- subset(outcome, association_status == "observed" | r2_pred >= 0.8)
```

### Provenance

Every Association carries the `store_id` and `release_id` it came from,
and clumped data frames carry their clumping in columns too (see
[clumping
provenance](https://opengwas.github.io/opengwasr/articles/ld.html#clumping-provenance)).

`og_provenance(x)` gives the details of the call that produced `x`,
which no single Association can hold: the call and its arguments, the
Store Releases that answered, the Job ids, and the API’s counts,
including whether `limit` cut anything off (`total`, `truncated`). For
clumped top hits it adds, for each Analysis, whether its Clumps were
stored or computed, and with which configuration. It is attached to the
data frame a query function returns and describes exactly those rows.
After you combine data frames
([`rbind()`](https://rdrr.io/r/base/cbind.html),
[`merge()`](https://rdrr.io/r/base/merge.html)) or subset rows,
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
warns (class `opengwasr_provenance_stale`) and returns `NULL` when the
rows no longer match, and stops with class `opengwasr_no_provenance` if
the operation dropped the attribute altogether.

``` r

og_provenance(top)
```

    ## ── opengwasr provenance ─────────────────
    ## • Query: og_tophits(threshold = 5e-08, limit = 3, observed_only = FALSE, clump = FALSE, original_units = FALSE)
    ## • Store Releases: OGS-00011/536bf512-6b62-4ff9-9378-3e32cdb613eb
    ## • Jobs: 916a3f79
    ## • Rows: 3 returned (truncated)
    ## • Retrieved: 2026-12-30 22:12:27 UTC

Record the Store Releases alongside your analysis. They identify exactly
which data answered.

## When a query can’t be answered

opengwasr never quietly returns a different answer from the one you
asked for. An option is either honoured or refused with an error saying
why. Every error is a classed condition, so scripts and packages can
handle particular failures.

When the API refuses a request, the error’s message is the API’s own,
and its class is the API’s error code with `opengwasr_` in front: the
API’s `unsupported_threshold` is `opengwasr_unsupported_threshold`, and
so on for every code it sends. The code itself is in `e$api_error`. A
Local Source raises the same class for the same refusal. These are the
ones you are most likely to meet:

| Class | When |
|----|----|
| `opengwasr_unauthorized` | The API didn’t accept your key |
| `opengwasr_release_not_found` | A Store Release you pinned isn’t served |
| `opengwasr_unsupported_threshold`, `opengwasr_request_too_large`, `opengwasr_ld_refusal`, `opengwasr_rho_unavailable`, `opengwasr_indexed_subset_unavailable` | The API can’t answer exactly what you asked. These also have class `opengwasr_refusal` |
| `opengwasr_user_queue_full`, `opengwasr_server_busy`, … | The API stayed busy until the call’s timeout. These also have class `opengwasr_busy` |
| `opengwasr_result_expired` | A Job’s result had already been read, or had expired ([Large queries and Jobs](https://opengwas.github.io/opengwasr/articles/large-queries-and-jobs.md)) |
| `opengwasr_invalid_request`, `opengwasr_invalid_query` | The API couldn’t accept the request as sent, such as a `threshold` above 1 |
| `opengwasr_api_error` | The API answered with an error but no code |

Identifiers are looked up first. For those, opengwasr writes the
message, quoting the API’s reason where it gives one:

| Class | When |
|----|----|
| `opengwasr_analysis_not_found` | An identifier names no Analysis. A retired one also has class `opengwasr_analysis_retired` |
| `opengwasr_ambiguous_analysis` | An identifier names more than one Analysis |
| `opengwasr_release_not_found`, `opengwasr_release_selection_required` | A GWAS Store id in `releases` isn’t served, or a GWAS Store serves several Store Releases and you must pin one |
| `opengwasr_identity_malformed`, `opengwasr_cpra_not_normal` | A variant isn’t a CPRA or an rsID, or is a CPRA not in its normal form. Both also have class `opengwasr_identity` |
| `opengwasr_sample_size_missing` | A damaged Store Release has Imputed Associations for an Analysis with no sample size |

Elsewhere opengwasr writes its own message only where the API can’t
speak:

| Class | When |
|----|----|
| `opengwasr_auth` | No key, or no API URL, is set |
| `opengwasr_argument` | An argument is the wrong kind, such as `analyses` that aren’t character |
| `opengwasr_original_units_unavailable` | `original_units = TRUE` can’t be honoured. Also `opengwasr_refusal` |
| `opengwasr_cpra_column_clash` | The table given to [`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md) already has a column it adds ([Your own data](https://opengwas.github.io/opengwasr/articles/own-data.html#cpra-offline)) |
| `opengwasr_ld_unmatched`, `opengwasr_ld_resource_required` | No LD resource can be chosen without guessing, or a Local Source has none for what you asked ([LD operations](https://opengwas.github.io/opengwasr/articles/ld.md)). Also `opengwasr_refusal` |
| `opengwasr_timeout`, `opengwasr_job_failed`, `opengwasr_interrupted` | A Job didn’t finish in time, failed (with the API’s reason as the message), or you interrupted the wait ([Large queries and Jobs](https://opengwas.github.io/opengwasr/articles/large-queries-and-jobs.md)) |
| `opengwasr_unreachable` | The API couldn’t be reached |

All of them also have class `opengwasr_error`. Catch one by its class:

``` r

info <- tryCatch(
  og_analyses(src, c("ukb-b-19953", "ieu-a-2")),
  opengwasr_analysis_not_found = function(e) {
    message("Skipping: ", paste(e$ids, collapse = ", "))
    og_analyses(src, setdiff(c("ukb-b-19953", "ieu-a-2"), e$ids))
  }
)
```

    ## Skipping: ieu-a-2

Each condition carries the details as fields, such as `e$ids` here. A
condition raised from an API error response carries the API’s error code
and message as `e$api_error` and `e$api_message`, the HTTP status as
`e$status`, the whole body as `e$api_body`, and every other field of the
body under its own name, such as `e$indexed_thresholds` above.

Every warning and message is classed too, and none has class
`opengwasr_error`, because opengwasr does answer. These are the ones you
are most likely to meet:

| Class | When |
|----|----|
| `opengwasr_legacy_successor` (warning) | A legacy identifier is answered by a later release of its analysis ([Legacy OpenGWAS identifiers](#legacy-ids)) |
| `opengwasr_variant_misses` (warning) | Identifiers named no variant; counted by reason ([Variant Misses](#variant-misses)) |
| `opengwasr_rsid_alias` (message) | A merged rsID was answered by its current one |
| `opengwasr_truncated` (warning) | `limit` cut rows off |
| `opengwasr_clump_absent` (warning) | Top hits the LD resource doesn’t hold were left out of clumped results ([Clumping](https://opengwas.github.io/opengwasr/articles/ld.html#clumping)) |
