# Querying downloaded Store Releases

A **Local Source** answers your queries from **Store Releases** you have
downloaded to your own machine, without calling the OpenGWAS API. It
suits large queries: thousands of variants in thousands of Analyses,
which the API Source would split into many Jobs. You create it with
`og_local(gwas)`, and then pass it where you passed
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md).
The verbs, arguments and columns are the same (see [Getting
started](https://opengwas.github.io/opengwasr/articles/opengwasr.md)),
and so are the answers: both Sources read Store Releases through the
same Store Reader.

This vignette follows one journey: set up Python, open your Store
Releases, run your script against them, clump what you fetched, and give
the Source LD of its own.

> **Status.** This is the tutorial for epic \#53. Every chunk is
> `eval = FALSE` until the ticket named below builds what it shows and
> turns it on (as `eval = local_ready`, `eval = plink_ready` for the
> PLINK chunks, or `eval = genotype_ready` for the Genotype Store
> chunks); until then its output block is hand-written, marked
> `# illustrative`, and shaped exactly as opengwasr will return it.
> \#55’s, \#56’s, \#57’s, \#59’s, \#60’s, \#61’s and \#63’s chunks are
> on, with real output, except those named below that stay off. The
> setup chunks always run (`setup`, `library`). The examples read
> opengwasdb’s 0.4.0 contract bundle: its six Store Releases, of one
> GWAS Store, `contract`, with Analyses `a`, `b` and `c`, which \#55
> bundles with the package; and its Byte Genome, LD Store and Genotype
> Store, which the tickets that read them bundle.
>
> | Ticket | Chunks |
> |----|----|
> | \#55, CPRA rows, 0.4.0 only | `local-python-hpc-shell`, `local-python-conda-shell`, `local-python-conda`, `local-check`, `local-open`, `local-several`, `local-duplicate`, `local-format-refused`, `local-switch`, `local-tophits`, `local-associations`, `local-phewas-range`, `local-lookups`, `local-refusals`, `local-names`, `local-pin`, `local-legacy`, `local-translate`, `local-clumping-plink`, `local-plink-settings`, `local-og-clump`, `local-ld-matrix-plink` |
> | \#56, Variant Misses | `local-misses` |
> | \#57, `r2_pred` and `effective_n` | `local-switch-columns`, `local-r2-pred`, `local-release-columns` |
> | \#58, `og_api(ld = )` | `local-ld-api` |
> | \#59, `og_local(ld = <LD Store>)` | `local-ld-store`, `local-ld-verbs`, `local-ld-only`, `local-ld-limits`, `local-ld-inherit` |
> | \#60, `og_local(ld = <Genotype Store>)` | `local-genotype-store`, `local-genotype-verbs`, `local-genotype-limits`, `local-genotype-extra-shell` |
> | \#61, stored Clumps (ogquery 0.23’s `ogquery.clumped`) | `local-stored-clumps`, `local-clump-refused`, `local-clump-on-the-fly` |
> | \#62, [`og_rho()`](https://opengwas.github.io/opengwasr/reference/og_rho.md) | `local-rho`, `local-rho-parity` |
> | \#63, [`og_variant_subset()`](https://opengwas.github.io/opengwasr/reference/og_variant_subset.md) | `local-variant-subset`, `local-subset-parity` |
> | Setup, always evaluated | `setup`, `library` |
>
> \#56’s `local-misses` needs ogquery 0.16, which gives every CPRA that
> names no row a reason (`position_absent`, `cpra_absent`); \#55 set the
> pin, `>=0.25,<0.26`. It is on, with real output. \#56’s API chunks
> (`variant-misses`, `og-misses`, `rsid-alias`, `identity-errors` and
> `swapped-miss`) stay off until \#66 records them against a Data API
> (the Variant Misses and aliases are built: the API Source reads them
> from the Job’s metadata, ogdb-api#251, done); `identity-errors` also
> waits for ogdb-api#311.
>
> The PLINK chunks read the bundled PLINK Reference, `inst/plink/ref`,
> matched by rsID. \#55 regenerated it (`inst/plink/make-reference.R`)
> with the top-hit rsIDs of the contract Store Releases, such as
> `rs10020`, `rs10070` and `rs10213`, each with ALT as its first allele.
>
> Each ticket’s chunks run with only that ticket and the tickets it is
> blocked by merged: \#59’s and \#60’s chunks clump with
> [`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md)
> on top hits fetched unclumped, so they don’t need \#61’s stored
> Clumps.
>
> \#60’s chunks read the bundled Genotype Store, opengwasdb’s contract
> Genotype Store (chromosomes 1, 2, X and MT, MT’s `t_far` its own),
> with ogquery 0.23.2 or later, which opens a Genotype Store whatever
> its files’ modification times (ogquery#63). They run as
> `eval = genotype_ready`: only where the Python in `RETICULATE_PYTHON`
> has ogquery’s `genotype` extra, as in CI, since a vignette never
> installs anything. Its refusal without the extra is shown as text, not
> run: it needs a second Python without the extra
> (test-local-genotype-store.R runs it against one).
>
> \#62’s `local-rho` is on, with real output; its `local-rho-parity` and
> `opengwasr.Rmd`’s `rho-matrix` call the API, so they stay off until
> \#66 records them.
>
> These stay `eval = FALSE` once their ticket is done, and say why:
> `local-python-hpc-shell`, `local-python-conda-shell`,
> `local-python-conda` and `local-genotype-extra-shell` set up Python on
> your machine; `local-translate`, `local-ld-api`, `local-rho-parity`
> and `local-subset-parity` call the OpenGWAS API, and this vignette
> never touches the network (the parity tests compare the two Sources on
> the example Store Releases); `local-format-refused` needs a Store
> Release of format 0.3.0, which the package doesn’t carry.

``` r

library(opengwasr)
```

## What you need

- **Store Releases on disk, of format 0.4.0.** Each GWAS Store you
  download is a directory, such as `/data/opengwas/OGS-00011`, holding
  one Store Release, such as `/data/opengwas/OGS-00011/OGS-00011-v3`.
  opengwasr reads only format 0.4.0, whose variants are CPRAs with
  effects for ALT, and refuses an older Store Release, naming its
  format. opengwasr doesn’t download Store Releases for you.
- **Python, with ogquery.** ogquery is the **Store Reader**, the library
  every consumer uses to read a Store Release. It is on PyPI and runs on
  Linux, macOS and Windows, with Python 3.12 to 3.14. opengwasr calls it
  through reticulate. You never use ogquery by name from R.
- **For LD on your machine, optionally:** a downloaded LD Store or
  Genotype Store, or your own PLINK Reference ([Clumping and
  LD](#local-clumping)).

API users never need Python, reticulate or ogquery.

## Setting up Python

opengwasr looks for Python in this order, and your choice always wins
over the automatic setup:

1.  **`RETICULATE_PYTHON`**, if set, names the Python to use.
2.  **An environment you name to reticulate**: a conda environment or
    virtualenv
    ([`reticulate::use_condaenv()`](https://rstudio.github.io/reticulate/reference/use_python.html),
    [`reticulate::use_virtualenv()`](https://rstudio.github.io/reticulate/reference/use_python.html),
    or `RETICULATE_PYTHON_ENV`), an activated virtualenv
    (`VIRTUAL_ENV`), or a Python reticulate has already started in this
    R session.
3.  **Automatic setup.** Otherwise reticulate makes an environment with
    ogquery in it, using uv.

opengwasr reads **ogquery 0.25** (`"ogquery>=0.25,<0.26"`, as pip writes
it), and every install below asks for that range. Any other ogquery is
refused before anything is read (class `opengwasr_local_unavailable`,
with `e$need` `"ogquery_version"` and the version found in `e$found`).

If the Python you chose doesn’t have a supported ogquery, opengwasr
stops and says how to install one there. It never swaps your Python for
the automatic one.

### On a laptop

Nothing is installed with opengwasr: reticulate is a suggested package.
On your first
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)
call, opengwasr offers to install reticulate if it is missing.
reticulate then sets up Python and ogquery for you, automatically, using
uv. You have nothing else to do.

### On an HPC cluster

Compute nodes often have no internet, so prepare the environment on a
login node and tell R where it is. In a shell on the login node:

``` bash
module load python/3.12
python3 -m venv /home/me/venvs/ogquery
/home/me/venvs/ogquery/bin/pip install "ogquery>=0.25,<0.26"
```

Then, in your `.Renviron`, with an absolute path, because R doesn’t
expand `~` there:

``` text
RETICULATE_PYTHON=/home/me/venvs/ogquery/bin/python
```

If you use conda, make the environment on the login node instead:

``` bash
conda create -n ogquery python=3.13
conda activate ogquery
pip install "ogquery>=0.25,<0.26"
```

Then either set `RETICULATE_PYTHON` to that environment’s `python` in
`.Renviron`, as above, or name the environment in R before the first
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)
call:

``` r

reticulate::use_condaenv("ogquery")
```

To compute LD from a downloaded Genotype Store, ogquery needs its
`genotype` extra too ([With a Genotype Store](#local-genotype-store)).

### Checking the setup

[`og_local_check()`](https://opengwas.github.io/opengwasr/reference/og_local_check.md)
takes the same directories as
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)’s
`gwas`, or a Local Source. It reports the Python opengwasr found and how
it was chosen, the reticulate and ogquery versions, and, for each path,
the Store Release it found there, its format version, and whether
opengwasr can read it. It reports problems rather than stopping on them,
so it is where to start when
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)
refuses.

opengwasr comes with six small example Store Releases, opengwasdb’s
0.4.0 contract bundle, all of one GWAS Store, `contract`, in one GWAS
Store directory. This vignette uses them:

``` r

stores <- system.file("stores", package = "opengwasr")
og_local_check(file.path(stores, c("dense_c", "ragged_c")))
```

    ## <og_local_check>
    ## Python:     /opt/hostedtoolcache/Python/3.13.18/x64/bin/python (chosen by RETICULATE_PYTHON)
    ## reticulate: 1.48.0
    ## ogquery:    0.25.0, reads format 0.4.x
    ## 
    ## Store Releases:
    ##   /home/runner/work/_temp/Library/opengwasr/stores/dense_c
    ##     contract/dense_completed, format 0.4.0: readable
    ##   /home/runner/work/_temp/Library/opengwasr/stores/ragged_c
    ##     contract/ragged_completed, format 0.4.0: readable
    ## 
    ## ! GWAS Store contract has 2 Store Releases here (dense_completed, ragged_completed); a Local Source holds one of each GWAS Store.

Without Python, or without ogquery in it, a Local Source stops with an
error of class `opengwasr_local_unavailable` that says what to do:

``` text
# illustrative
Error in `og_local()`:
! The Python in use, /home/me/venvs/ogquery/bin/python (RETICULATE_PYTHON), can't import ogquery.
ℹ Install ogquery into that Python: `/home/me/venvs/ogquery/bin/python -m pip install "ogquery>=0.25,<0.26"`, then restart R.
```

## Opening Store Releases

Give
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)
the directory of each GWAS Store you want to query, one element per GWAS
Store, such as
`og_local(c("/data/opengwas/OGS-00009", "/data/opengwas/OGS-00011"))`. A
GWAS Store directory holds one Store Release, and
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)
opens it: it looks one level down, for the directory holding a
`manifest.json`, and never deeper. A Store Release’s own directory works
too, and that is how the examples are named here:

``` r

local <- og_local(file.path(stores, "dense_c"))
local
```

    ## <og_local_source>
    ## • Store Releases: 1
    ## • contract/dense_completed: /home/runner/work/_temp/Library/opengwasr/stores/dense_c
    ## • LD resource: none

[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)
reads no Associations: it checks that each path is, or holds, a Store
Release that opengwasr can read. A GWAS Store directory holding several
Store Releases is refused (`opengwasr_several_releases`), listing each,
so you can give the one you want:

``` r

og_local(stores)
```

    ## Error in `og_local()`:
    ## ! A GWAS Store directory holds one Store Release, and this one holds several: /home/runner/work/_temp/Library/opengwasr/stores
    ## ✖ contract/dense_completed: /home/runner/work/_temp/Library/opengwasr/stores/dense_c
    ## ✖ contract/dense_observed: /home/runner/work/_temp/Library/opengwasr/stores/dense_o
    ## ✖ contract/hybrid_completed: /home/runner/work/_temp/Library/opengwasr/stores/hyb_c
    ## ✖ contract/hybrid_observed: /home/runner/work/_temp/Library/opengwasr/stores/hyb_o
    ## ✖ contract/ragged_completed: /home/runner/work/_temp/Library/opengwasr/stores/ragged_c
    ## ✖ contract/ragged_observed: /home/runner/work/_temp/Library/opengwasr/stores/ragged_o
    ## ℹ Give `og_local()` the directory of the Store Release you want instead, one of those listed.

A Local Source holds at most one Store Release of each GWAS Store, so
two Store Releases of the same GWAS Store are refused
(`opengwasr_duplicate_store`):

``` r

og_local(file.path(stores, c("dense_c", "ragged_c")))
```

    ## Error in `og_local()`:
    ## ! A Local Source holds one Store Release of each GWAS Store, and these are both of GWAS Store `contract`:
    ## ✖ contract/dense_completed: /home/runner/work/_temp/Library/opengwasr/stores/dense_c
    ## ✖ contract/ragged_completed: /home/runner/work/_temp/Library/opengwasr/stores/ragged_c
    ## ℹ Give `og_local()` the path of only the one you want to query.

A Store Release of a format before 0.4.0 is refused, with its format
named. Its variants aren’t named by CPRA, and its effects are for
another allele, so opengwasr never reads it alongside CPRA rows:

``` r

og_local("/data/opengwas/OGS-00011-old")
```

``` text
# illustrative
Error in `og_local()`:
! opengwasr reads Store Releases of format 0.4.0, not this one:
✖ /data/opengwas/OGS-00011-old/OGS-00011-v2 (format 0.3.0)
ℹ Download the GWAS Store's current Store Release, of format 0.4.0.
```

That error has class `opengwasr_format_unsupported`, a kind of
`opengwasr_refusal`, with the version found in `e$format_version`.
[`og_local_check()`](https://opengwas.github.io/opengwasr/reference/og_local_check.md)
reports the same Store Release as not readable, without stopping.

## Changing one line

A script written for the API Source runs on the Local Source by changing
the line that makes the Source. Everything after it is the same:

``` r

# src <- og_api()
src <- og_local(file.path(stores, "dense_c"))

top <- og_tophits(src, "contract:a", clump = FALSE)
head(top[, c("cpra", "rsid", "beta", "se", "pval", "association_status")], 4)
```

    ##           cpra    rsid       beta         se         pval association_status
    ## 1 1:619020:A:G rs10020  0.4493542 0.04992825 2.257177e-19           observed
    ## 2 1:621022:G:A    <NA> -0.1876629 0.02502172 6.381783e-14           observed
    ## 3  MT:5005:T:C rs10254  0.2153957 0.02991526 6.012637e-13           observed
    ## 4  X:96827:C:T rs10213  0.2380830 0.03501321 1.047611e-11           observed

With your own, give their GWAS Store directories, such as
`og_local("/data/opengwas/OGS-00011")`, and name your Analyses, such as
`"OGS-00011:GCST003116"`. The data frame has the columns of the API
Source’s, in the same order (see [What the columns
mean](https://opengwas.github.io/opengwasr/articles/opengwasr.html#columns)):

``` r

names(top)
```

    ##  [1] "id"                 "store_id"           "analysis_id"       
    ##  [4] "analysis_label"     "cpra"               "chromosome"        
    ##  [7] "position"           "ref"                "alt"               
    ## [10] "rsid"               "eaf"                "beta"              
    ## [13] "se"                 "z"                  "pval"              
    ## [16] "effect_scale"       "effect_unit"        "effect_type"       
    ## [19] "effect_exposure"    "n"                  "sample_size_kind"  
    ## [22] "ncase"              "ncontrol"           "r2_pred"           
    ## [25] "effective_n"        "association_status" "release_id"

`beta`, `z` and `eaf` are for `alt`. The numbers, the choice of top hits
and their order all come from the same Store Reader the API uses, so a
Store Release gives the same answer from either Source.

When `limit` cuts an Analysis’s top hits off, you get the warning the
API Source gives (`opengwasr_truncated`):

``` r

cols <- c("id", "cpra", "rsid", "beta", "se", "pval", "association_status")
top <- og_tophits(local, "contract:a", clump = FALSE, limit = 5)
```

    ## Warning in og_tophits(local, "contract:a", clump = FALSE, limit = 5): contract:a has more than 5 top hits at p <= 5e-08; only the strongest 5 were returned.
    ## ℹ Raise `limit` (at most 10,000) for more.

``` r

top[, cols]
```

    ##           id         cpra    rsid       beta         se         pval
    ## 1 contract:a 1:619020:A:G rs10020  0.4493542 0.04992825 2.257177e-19
    ## 2 contract:a 1:621022:G:A    <NA> -0.1876629 0.02502172 6.381783e-14
    ## 3 contract:a  MT:5005:T:C rs10254  0.2153957 0.02991526 6.012637e-13
    ## 4 contract:a  X:96827:C:T rs10213  0.2380830 0.03501321 1.047611e-11
    ## 5 contract:a 1:660561:T:A  rs5000  0.1647320 0.02496087 4.122425e-11
    ##   association_status
    ## 1           observed
    ## 2           observed
    ## 3           observed
    ## 4           observed
    ## 5           observed

``` r

og_provenance(top)
```

    ## ── opengwasr provenance ─────────────────
    ## • Query: og_tophits(threshold = 5e-08, limit = 5, observed_only = FALSE, clump = FALSE, original_units = FALSE)
    ## • Store Releases: contract/dense_completed
    ## • Jobs: none
    ## • Rows: 5 returned (truncated)
    ## • Retrieved: 2026-12-30 22:12:15 UTC

A local result’s provenance names the Store Releases read, and no Jobs:
a Local Source answers at once.

The other verbs work the same way. The Associations of variants in
Analyses, by CPRA or rsID: `rs5000` names two variants at `1:660561`,
both of which these Analyses hold, and the deletion `1:690591:CATG:C`
has no rsID:

``` r

og_associations(local, c("rs5000", "1:690591:CATG:C"), c("contract:a", "contract:b"))[, cols]
```

    ##           id            cpra   rsid          beta         se         pval
    ## 1 contract:a    1:660561:T:A rs5000  0.1647320034 0.02496087 4.122425e-11
    ## 2 contract:a    1:660561:T:C rs5000  0.0007647035 0.03011755 9.797434e-01
    ## 3 contract:a 1:690591:CATG:C   <NA>  0.0024659944 0.02004110 9.020700e-01
    ## 4 contract:b    1:660561:T:A rs5000  0.0134986846 0.02504104 5.898437e-01
    ## 5 contract:b    1:660561:T:C rs5000 -0.0240488191 0.02995863 4.221283e-01
    ## 6 contract:b 1:690591:CATG:C   <NA>  0.0131041719 0.01996826 5.116633e-01
    ##   association_status
    ## 1           observed
    ## 2           observed
    ## 3           observed
    ## 4           observed
    ## 5           observed
    ## 6           observed

### Variant Misses

Variant Misses come from the Store Reader. A Local Source reports them,
and so does the API Source, from the Data API’s Job ([Variant
Misses](https://opengwas.github.io/opengwasr/articles/opengwasr.html#variant-misses)).
Here `1:619020:G:A` has REF and ALT swapped, `1:700000:A:AT` is an indel
the Store Release doesn’t hold, `1:799999:C:T` is at a position where it
holds no variant, `1:619020:A:T` is at a position where it holds other
alleles (`1:619020:A:G`), `rs30002` is an rsID it doesn’t hold, and
`rs90001` has been merged into `rs10030`:

``` r

asked <- c("1:619020:G:A", "1:700000:A:AT", "1:799999:C:T", "1:619020:A:T", "rs30002", "rs90001")
found <- og_associations(local, asked, "contract:a")
```

    ## Warning in og_associations(local, asked, "contract:a"): 5 Variant Misses: 1 `swapped_alleles`, 1 `indel_absent`, 1 `position_absent`, 1 `cpra_absent`, 1 `rsid_absent`.
    ## ℹ `og_misses()` lists them.

    ## rs90001 was merged into rs10030, and is answered by it.

``` r

found[, c("cpra", "rsid")]
```

    ##           cpra    rsid
    ## 1 1:629030:G:T rs10030

``` r

og_misses(found)
```

    ##      identifier          reason store_id      release_id
    ## 1  1:619020:G:A swapped_alleles contract dense_completed
    ## 2 1:700000:A:AT    indel_absent contract dense_completed
    ## 3  1:799999:C:T position_absent contract dense_completed
    ## 4  1:619020:A:T     cpra_absent contract dense_completed
    ## 5       rs30002     rsid_absent contract dense_completed

`1:619020:G:A` is not answered as `1:619020:A:G`: its effect would be
for the other allele.

### PheWAS, ranges and lookups

A PheWAS of one variant across every Analysis the Local Source holds,
and the Associations of an Analysis in a range:

``` r

og_phewas(local, "1:619020:A:G", threshold = 1e-9)[, cols]
```

    ##           id         cpra    rsid      beta         se         pval
    ## 1 contract:a 1:619020:A:G rs10020 0.4493542 0.04992825 2.257177e-19
    ## 2 contract:b 1:619020:A:G rs10020 0.4008668 0.05010835 1.244192e-15
    ##   association_status
    ## 1           observed
    ## 2           observed

``` r

og_range(local, "contract:a", chromosome = "X", start = 90000, end = 100000)[, cols]
```

    ##           id        cpra    rsid         beta         se         pval
    ## 1 contract:a X:94825:T:A    <NA>  0.015075198 0.02497897 5.461657e-01
    ## 2 contract:a X:95075:C:G    <NA> -0.002246918 0.04036569 9.556094e-01
    ## 3 contract:a X:95826:G:C rs10212  0.028414670 0.02999652 3.435034e-01
    ## 4 contract:a X:96827:C:T rs10213  0.238082990 0.03501321 1.047611e-11
    ## 5 contract:a X:97828:A:C rs10214  0.243909543 0.03998773 1.063280e-09
    ## 6 contract:a X:98078:G:C    <NA>  0.123184067 0.04547242 6.748952e-03
    ## 7 contract:a X:98829:T:C rs10215  0.091383837 0.04505395 4.252757e-02
    ## 8 contract:a X:99830:G:T rs10216 -0.039154596 0.04999290 4.335078e-01
    ##   association_status
    ## 1           observed
    ## 2            imputed
    ## 3           observed
    ## 4           observed
    ## 5           observed
    ## 6            imputed
    ## 7           observed
    ## 8           observed

The variant lookups run the same way. `rs5000` names two CPRAs, and
`1:660561` holds three:

``` r

og_variants_rsid(local, "rs5000")
```

    ##   alt chromosome         cpra position ref      release_id   rsid store_id
    ## 1   A          1 1:660561:T:A   660561   T dense_completed rs5000 contract
    ## 2   C          1 1:660561:T:C   660561   T dense_completed rs5000 contract

``` r

og_variants_chrpos(local, "1:660561")
```

    ##   alt chromosome         cpra position ref      release_id   rsid store_id
    ## 1   A          1 1:660561:T:A   660561   T dense_completed rs5000 contract
    ## 2   C          1 1:660561:T:C   660561   T dense_completed rs5000 contract
    ## 3   G          1 1:660561:T:G   660561   T dense_completed   <NA> contract

[`og_status()`](https://opengwas.github.io/opengwasr/reference/og_status.md),
[`og_user()`](https://opengwas.github.io/opengwasr/reference/og_status.md),
[`og_submit()`](https://opengwas.github.io/opengwasr/reference/og_submit.md)
and the `og_job_*` functions mean nothing for a Local Source: there is
no API to ask, and nothing to queue. Each refuses it with an error of
class `opengwasr_local_unsupported`.
[`og_local_check()`](https://opengwas.github.io/opengwasr/reference/og_local_check.md)
is where to look at a Local Source instead:

``` r

og_status(local)
```

    ## Error in `og_status()`:
    ## ! A Local Source has no API whose status to report.
    ## ℹ Check its Python, ogquery and Store Releases with `og_local_check(src)`.

### Imputed Associations

`dense_completed` is a Reference-Completed Store Release, so its Imputed
Associations carry an r2_pred Score and an Effective N, as on the API
Source ([Imputed
Associations](https://opengwas.github.io/opengwasr/articles/opengwasr.html#imputed-associations)).
The completion’s reference N for `contract:a` is 10,000, so
`effective_n` is 10,000 times `r2_pred`. (`effective_n` is `r2_pred`
times the completion’s reference N, which ogquery 0.19 gives a Local
Source. Until the Data API moves to ogquery 0.19 (ogdb-api#316), the API
Source still uses the Analysis’s sample size times `r2_pred`, so the two
Sources can differ for an Analysis whose reference N is not its sample
size.) This window holds 11 Associations of `contract:a`: 3 are Imputed,
with a score in both columns, and the 8 Observed ones have `NA` in both:

``` r

near <- og_range(local, "contract:a", chromosome = "1", start = 630000, end = 637000)
near[, c("cpra", "n", "r2_pred", "effective_n", "association_status")]
```

    ##                        cpra     n   r2_pred effective_n association_status
    ## 1              1:630031:C:A 10000        NA          NA           observed
    ## 2              1:630281:T:C 10000 0.7125984    7125.984            imputed
    ## 3  1:630531:C:CGATCGATCGATA 10000        NA          NA           observed
    ## 4              1:631032:A:G 10000        NA          NA           observed
    ## 5              1:632033:T:G 10000        NA          NA           observed
    ## 6              1:633034:G:A 10000        NA          NA           observed
    ## 7              1:633284:A:G 10000 0.7047244    7047.244            imputed
    ## 8              1:634035:C:G 10000        NA          NA           observed
    ## 9              1:635036:A:T 10000        NA          NA           observed
    ## 10             1:636037:T:A 10000        NA          NA           observed
    ## 11             1:636287:C:G 10000 0.6929134    6929.134            imputed

## Naming Analyses

An Analysis is named `<store_id>:<analysis_id>`, such as `contract:a`,
as with the API Source, and a bare `analysis_id` is accepted where it
names one Analysis. An Analysis name that matches nothing is refused
(`opengwasr_analysis_not_found`).
[`og_analyses()`](https://opengwas.github.io/opengwasr/reference/og_analyses.md)
lists every Analysis the Local Source holds, or the ones you name:

``` r

og_analyses(local)[, c("id", "analysis_label", "assigned_ancestry", "sample_size", "release_id")]
```

    ##           id analysis_label assigned_ancestry sample_size      release_id
    ## 1 contract:a              a               EUR       10000 dense_completed
    ## 2 contract:b              b               EUR       10000 dense_completed
    ## 3 contract:c              c              <NA>       10000 dense_completed

The rows have the catalogue’s columns, in the same order, read from each
Store Release’s `analyses.tsv` with their types as opengwasdb defines
them ([Browsing the
catalogue](https://opengwas.github.io/opengwasr/articles/opengwasr.html#browsing-the-catalogue)).
Among them are the completion’s MAF floor and how many variants fell
below it (`completion_observed_maf_floor`, a number from 0 to 1, and
`completion_n_below_floor_total`, a whole number), and the clumping
counts of the 5e-8 top hits: `n_loci_5e8`, the Clumps, and
`n_unclumped_5e8`, the top hits the LD resource didn’t hold, both whole
numbers. A Store Release of observed Associations records the floor of
its own build as `observed_maf_floor`, which is typed the same way. The
two floors, `completion_observed_maf_floor` and `observed_maf_floor`,
are frequencies (doubles), and `completion_n_below_floor_total` is a
count (an integer). A blank is `NA` of its column’s type. The API Source
returns the five fields too (`completion_observed_maf_floor`,
`completion_n_below_floor_total`, `observed_maf_floor`, `n_loci_5e8`,
`n_unclumped_5e8`; opengwasdb-stores#616), in the same order and types.
`n_hits_5e8`, `n_hits_5e6` and `n_hits_5e4` are Local-only: the API’s
catalogue doesn’t carry them. This example selects `n_hits_5e8`, so it
runs on a Local Source only:

``` r

str(og_analyses(local)[, c("id", "completion_observed_maf_floor", "completion_n_below_floor_total",
                           "n_hits_5e8", "n_loci_5e8", "n_unclumped_5e8")])
```

    ## 'data.frame':    3 obs. of  6 variables:
    ##  $ id                            : chr  "contract:a" "contract:b" "contract:c"
    ##  $ completion_observed_maf_floor : num  0.05 0.05 NA
    ##  $ completion_n_below_floor_total: int  0 0 0
    ##  $ n_hits_5e8                    : int  8 2 1
    ##  $ n_loci_5e8                    : int  4 2 NA
    ##  $ n_unclumped_5e8               : int  1 0 NA

`contract:c` is Unassigned, so the completion didn’t impute it and the
Store Release didn’t clump it.

### Store Releases

`releases` works as on the API Source, in every query function that
takes Analyses: give a GWAS Store id, such as `"OGS-00011"`, or
`"<store_id>/<release_id>"`, naming a Store Release the Source holds.
One it doesn’t hold is refused, as the API Source refuses an unknown
Store Release:

``` r

og_analyses(local, releases = "contract/dense_completed")[, c("id", "release_id")]
```

    ##           id      release_id
    ## 1 contract:a dense_completed
    ## 2 contract:b dense_completed
    ## 3 contract:c dense_completed

``` r

og_analyses(local, releases = "contract/ragged_completed")
```

    ## Error in `og_analyses()`:
    ## ! This Local Source holds no Store Release `contract/ragged_completed`.
    ## ℹ It holds `contract/dense_completed`.

### Legacy OpenGWAS ids

Store Releases don’t carry the ids **Legacy OpenGWAS** used
(`ukb-b-19953`, `ebi-a-GCST003116`), so a Local Source refuses one
rather than guess (class `opengwasr_legacy_id_local`). It stays on your
machine and never calls the API for you:

``` r

og_analyses(local, "ukb-b-19953")
```

    ## Error in `og_analyses()`:
    ## ! `ukb-b-19953` names no Analysis here, and a Local Source holds only canonical ids (`<store_id>:<analysis_id>`): it can't translate a Legacy OpenGWAS id.
    ## ℹ Translate with the API Source, `og_analyses(og_api(), "ukb-b-19953")`, then use the `id` it returns.

Translate once, with the API Source, and keep the canonical id from then
on:

``` r

og_analyses(og_api(), "ukb-b-19953")[, c("requested_id", "id")]
```

## Clumping and LD

A Source carries an **LD resource**, which answers LD for its
Associations (see
[Sources](https://opengwas.github.io/opengwasr/articles/opengwasr.html#sources)).
A Local Source has none unless you give it one, and it never uses the
API’s LD: a local query makes no network calls. It carries at most one,
and never chooses one by ancestry: one LD resource answers every
Analysis, so it is always clear which LD answered.

| LD resource | On your machine |
|----|----|
| **LD Store** | `og_local(gwas = ..., ld = path)`, a downloaded LD Store |
| **Genotype Store** | `og_local(gwas = ..., ld = path)`, a downloaded Genotype Store; needs ogquery’s `genotype` extra |
| **PLINK Reference** | `og_local(gwas = ..., bfile = prefix)`, and `plink =` the PLINK 1.9 or 2 binary if opengwasr can’t find it |
| None given | `og_local(gwas = ...)`: stored Clumps are read; anything else that needs LD stops and asks you to give an LD resource |

`ld` is a path, and opengwasr reads from the resource’s manifest whether
it is an LD Store or a Genotype Store. Giving `ld` and `bfile` together
is refused (`opengwasr_ld_resource_mixed`). With `ld` or `bfile` and no
`gwas`, a Local Source answers LD only, for variants you already have.
Everything an LD Store or Genotype Store answers is computed by ogquery,
exactly as the API computes it; only a PLINK Reference is read by PLINK.

### Stored Clumps, with no LD resource

[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
clumps by default (`clump = TRUE`). A 0.4.0 Store Release holds **stored
Clumps** made when it was built: its 5e-8 top hits, clumped with the LD
resource it records, at that resource’s `t_far` on each chromosome,
within the window it records. The default call reads them, so it needs
no LD resource:

``` r

top <- og_tophits(local, "contract:a")
```

    ## Warning in og_tophits(local, "contract:a"): 1 of the 8 top hits of contract:a
    ## are absent or ambiguous in LD resource store-reader-contract-EUR, so they can't
    ## be clumped and were left out.

``` r

top[, c("cpra", "rsid", "z", "clump_ld", "clump_ld_choice", "clump_r2", "clump_kb", "clump_size")]
```

    ##           cpra    rsid        z                  clump_ld clump_ld_choice
    ## 1 1:619020:A:G rs10020 9.000000 store-reader-contract-EUR        recorded
    ## 2  MT:5005:T:C rs10254 7.200195 store-reader-contract-EUR        recorded
    ## 3  X:96827:C:T rs10213 6.799805 store-reader-contract-EUR        recorded
    ## 4 1:664065:T:C rs10070 6.200195 store-reader-contract-EUR        recorded
    ##    clump_r2 clump_kb clump_size
    ## 1 0.1047236     8000          2
    ## 2 0.1398658     8000          2
    ## 3 0.1047236     8000          2
    ## 4 0.1047236     8000          1

``` r

og_provenance(top)$clump
```

    ##           id store_id      release_id                        ld ld_choice r2
    ## 1 contract:a contract dense_completed store-reader-contract-EUR  recorded NA
    ##     kb hits absent ambiguous leads clumps imputed not_clumped ld_id r2_source
    ## 1 8000    8      1         0     4 stored       0           0  <NA>  recorded
    ##   kb_source r2_by_chromosome
    ## 1  recorded        0.1398658

- The Clumps are the Store Release’s own, made with the LD resource it
  records, here a Genotype Store whose panel is named
  `store-reader-contract-EUR`, at its Far Threshold on each chromosome:
  MT’s `t_far` is its own. `clump_ld` is that recorded name, and
  `clump_r2` the `r2` each row was clumped at.
- `1:660561:T:A` is a top hit the LD resource doesn’t hold (a
  multi-allelic site), so it can’t stand for, or be stood for by, any
  other. It is left out, never made an index variant of its own, and the
  warning (class `opengwasr_clump_absent`) counts it, per Analysis, in
  `w$counts` (`id`, `absent`, `ambiguous`). The counts match
  `n_unclumped_5e8` in
  [`og_analyses()`](https://opengwas.github.io/opengwasr/reference/og_analyses.md).
- `og_provenance(top)$clump` says, for each Analysis, whether its Clumps
  were `"stored"` or `"computed"`, and with which LD resource, `r2` and
  `kb`. `r2` is `NA` here because it varies by chromosome; each row’s is
  in `clump_r2`.

Stored Clumps answer only a request that matches the configuration the
Store Release records, by the Store Reader’s rules, which are the same
on either Source: [Stored Clumps, and clumping on the
fly](https://opengwas.github.io/opengwasr/articles/ld.html#stored-clumps).
Anything else is clumped on the fly with the Source’s LD resource; never
with something merely close.

An Analysis the Store Release didn’t clump, such as the Unassigned
`contract:c`, has no stored Clumps. With no LD resource to clump it on
the fly, it is refused, naming the Analyses, and offering
`clump = FALSE`:

``` r

og_tophits(local, c("contract:a", "contract:c"))
```

    ## Error in `og_tophits()`:
    ## ! `contract:c` needs clumping on the fly, and this Local Source has no LD resource: the Store Release's stored Clumps don't answer it (it didn't clump it, or `r2` or `kb` aren't the ones it records).
    ## ℹ Give the Source a downloaded LD Store or Genotype Store: `og_local(inherit = src, ld = "<path>")` keeps its Store Releases.
    ## ℹ Or a PLINK Reference: `og_local(inherit = src, bfile = "<prefix>")`, and `plink =` names the PLINK binary if it isn't found.
    ## ℹ Or, for the API's LD Stores, clump in two steps on the API Source: `og_clump(og_api(), og_tophits(src, ids, clump = FALSE))`.
    ## ℹ Or pass `clump = FALSE` for every top hit, unclumped.

The error has the API Source’s class for the same refusal,
`opengwasr_ld_ancestry_unserved`, a kind of `opengwasr_ld_unmatched` and
of `opengwasr_refusal`, and also `opengwasr_ld_resource_required`, the
class of every Local Source refusal for want of an LD resource.
`e$analyses` lists each Analysis with the ancestry it was refused for,
as on the API Source:
`list(analysis = "contract:c", ancestry = "Unassigned")`.

### With an LD Store

Give the Source a downloaded LD Store as `ld`. opengwasr comes with a
small one, from the same contract bundle, covering chromosomes 1, 2 and
X:

``` r

ld <- system.file("ld", package = "opengwasr")
with_ld <- og_local(gwas = file.path(stores, "dense_c"),
                    ld = file.path(ld, "ld_store"))
og_ld_resource(with_ld)[c("kind", "path", "t_far", "near_bp", "far_bp")]
```

    ## $kind
    ## [1] "ld_store"
    ## 
    ## $path
    ## [1] "/home/runner/work/_temp/Library/opengwasr/ld/ld_store"
    ## 
    ## $t_far
    ## [1] 0.1047236
    ## 
    ## $near_bp
    ## [1] 3e+06
    ## 
    ## $far_bp
    ## [1] 1e+07

Now any request other than the recorded configuration is clumped on the
fly with it, as the API clumps with an LD Store you name. Its default
`r2` is the LD Store’s own `t_far`, and its default window the one the
Store Release records, or the LD Store’s far reach where that is less:

``` r

top <- og_tophits(with_ld, c("contract:a", "contract:c"), r2 = 0.2, kb = 3000)
```

    ## Warning in og_tophits(with_ld, c("contract:a", "contract:c"), r2 = 0.2, : 3 of
    ## the 8 top hits of contract:a are absent or ambiguous in LD resource
    ## store-reader-contract-EUR, so they can't be clumped and were left out.

``` r

og_provenance(top)$clump[, c("id", "ld", "ld_choice", "r2", "kb", "hits", "absent", "leads", "clumps")]
```

    ##           id                        ld ld_choice  r2   kb hits absent leads
    ## 1 contract:a store-reader-contract-EUR      user 0.2 3000    8      3     3
    ## 2 contract:c store-reader-contract-EUR      user 0.2 3000    1      0     1
    ##     clumps
    ## 1 computed
    ## 2 computed

`contract:c`, which the Store Release didn’t clump, is clumped on the
fly too. The LD Store doesn’t cover MT, so `contract:a`’s MT top hits
are among the `absent`, and the warning counts them. Even the default
call clumps on the fly here: the Store Release’s Clumps were made with a
Genotype Store, and an LD Store of the same panel is a different LD
resource, so they aren’t its stored Clumps (`ld_choice` is `"user"`, and
`clumps` `"computed"`).

You can also clump in two steps: take the top hits unclumped,
`og_tophits(clump = FALSE)`, and clump them with
[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md),
as the last line below does.
[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md)
answers from the LD Store as the Data API does. Its default `r2` is each
chromosome’s `t_far`, and its default window is 8,000 kb, or the LD
Store’s far reach (`far_bp`) where that is less. A `kb` beyond `far_bp`
is refused, never clipped. Here `far_bp` is 10,000 kb, so the window is
8,000 kb.

The LD verbs answer from the LD Store, with no network calls.
[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)
returns r for ALT, named by CPRA, in the order you gave the variants:

``` r

m <- og_ld_matrix(with_ld, c("1:621022:G:A", "1:619020:A:G", "X:96827:C:T", "X:97828:A:C"))
round(m, 3)
```

    ##              1:621022:G:A 1:619020:A:G X:96827:C:T X:97828:A:C
    ## 1:621022:G:A        1.000        0.554          NA          NA
    ## 1:619020:A:G        0.554        1.000          NA          NA
    ## X:96827:C:T            NA           NA       1.000       0.728
    ## X:97828:A:C            NA           NA       0.728       1.000

``` r

og_ld_proxies(with_ld, "1:619020:A:G", r2 = 0.3, kb = 1000)
```

    ##          query        proxy          r        r2 distance
    ## 1 1:619020:A:G 1:621272:A:G  0.7749511 0.6005492     2252
    ## 2 1:619020:A:G 1:620021:T:G  0.6849315 0.4691312     1001
    ## 3 1:619020:A:G 1:624025:T:A  0.6438356 0.4145243     5005
    ## 4 1:619020:A:G 1:622023:C:G  0.5851272 0.3423738     3003
    ## 5 1:619020:A:G 1:618019:C:A  0.5831703 0.3400875     1001
    ## 6 1:619020:A:G 1:609010:G:A -0.5694716 0.3242979    10010
    ## 7 1:619020:A:G 1:626027:C:T  0.5636008 0.3176458     7007
    ## 8 1:619020:A:G 1:621022:G:A  0.5538160 0.3067122     2002

``` r

og_ld_reflookup(with_ld, c("1:619020:A:G", "1:660561:T:A", "rs10213"))
```

    ##           cpra    rsid present
    ## 1 1:619020:A:G    <NA>    TRUE
    ## 2 1:660561:T:A    <NA>   FALSE
    ## 3  X:96827:C:T rs10213    TRUE

``` r

og_clump(with_ld, og_tophits(with_ld, "contract:a", clump = FALSE))
```

    ## Warning in og_clump(with_ld, og_tophits(with_ld, "contract:a", clump = FALSE)):
    ## 3 variants are not in LD resource store-reader-contract-EUR, so they were left
    ## out: MT:5005:T:C, 1:660561:T:A, MT:6006:G:T.

    ##           id store_id analysis_id analysis_label         cpra chromosome
    ## 1 contract:a contract           a              a 1:619020:A:G          1
    ## 2 contract:a contract           a              a  X:96827:C:T          X
    ## 3 contract:a contract           a              a 1:664065:T:C          1
    ##   position ref alt    rsid    eaf      beta         se        z         pval
    ## 1   619020   A   G rs10020 0.3364 0.4493542 0.04992825 9.000000 2.257177e-19
    ## 2    96827   C   T rs10213 0.5511 0.2380830 0.03501321 6.799805 1.047611e-11
    ## 3   664065   T   C rs10070 0.1420 0.1235982 0.01993457 6.200195 5.639313e-10
    ##   effect_scale effect_unit effect_type effect_exposure     n sample_size_kind
    ## 1           sd        <NA>        <NA>            <NA> 10000             <NA>
    ## 2           sd        <NA>        <NA>            <NA> 10000             <NA>
    ## 3           sd        <NA>        <NA>            <NA> 10000             <NA>
    ##   ncase ncontrol r2_pred effective_n association_status      release_id
    ## 1    NA       NA      NA          NA           observed dense_completed
    ## 2    NA       NA      NA          NA           observed dense_completed
    ## 3    NA       NA      NA          NA           observed dense_completed
    ##                    clump_ld clump_ld_choice  clump_r2 clump_kb clump_size
    ## 1 store-reader-contract-EUR            user 0.1047236     8000          2
    ## 2 store-reader-contract-EUR            user 0.1047236     8000          2
    ## 3 store-reader-contract-EUR            user 0.1047236     8000          1

Left out,
[`og_ld_proxies()`](https://opengwas.github.io/opengwasr/reference/og_ld_proxies.md)’s
`r2` is 0.8, the proxies default of the Data API and of ogquery, and its
window 10,000 kb or the LD Store’s `far_bp`, whichever is less.
Clumping’s default `r2` is the LD Store’s `t_far` instead. This example
passes `r2 = 0.3`.

A pair the LD Store doesn’t hold is `NA`, as on the API Source ([Missing
pairs](https://opengwas.github.io/opengwasr/articles/ld.html#ld-matrix-fill)):
here, pairs on different chromosomes.

With `ld` and no `gwas`, the Source answers LD only. An LD Store is
keyed by CPRA, so it takes CPRAs, as they are. An rsID needs Store
Releases to look it up, so an LD-only Source refuses one
(`opengwasr_gwas_store_required`):

``` r

ld_src <- og_local(ld = file.path(ld, "ld_store"))
og_ld_matrix(ld_src, c("1:619020:A:G", "1:621022:G:A"))
```

    ##              1:619020:A:G 1:621022:G:A
    ## 1:619020:A:G     1.000000     0.553816
    ## 1:621022:G:A     0.553816     1.000000

### Limits are refused

An LD Store holds every pair’s r only within its near reach (`near_bp`).
From there to its far reach (`far_bp`), it holds r only for pairs whose
r² reaches its Far Threshold, `t_far`. A request it can’t answer exactly
is refused, with the same class, reason and limits as on the API Source,
never answered approximately:

``` r

hits <- og_tophits(with_ld, "contract:a", clump = FALSE)
og_clump(with_ld, hits, r2 = 0.001, kb = 10000)
```

    ## Error in `og_clump()`:
    ## ! r2=0.001 is below t_far=0.10472361809045226: beyond 3,000,000 bp the store holds only the Bound r² < t_far for unstored pairs, which does not decide r̂² ≥ r2

The error has class `opengwasr_ld_refusal`, a kind of
`opengwasr_refusal`, and its message is the Store Reader’s own, as the
API sends it: the Local Source and the Data API judge a request by the
same rules, in ogquery. `e$reason` is the Store Reader’s:
`"threshold_below_t_far"` here; `"threshold_below_t_partner"`,
`"window_over_far"`, `"chromosome_not_held"` (none of the variants is on
a chromosome the LD Store holds) and `"par_variant_on_y"` (a variant
named on Y in a pseudoautosomal region, held on X) are the others. The
LD Store’s limits are fields: `e$t_far`, `e$t_partner`, `e$near_bp` and
`e$far_bp`, with `e$store`, `e$kind` and `e$ancestry`. `e$t_far` is the
LD Store’s full value, 0.10472361809045226.

### With a Genotype Store

A Genotype Store holds genotypes, and its LD is computed when you ask
for it, adjusted for population structure as an LD Store’s is. Reading
one needs ogquery’s `genotype` extra. When reticulate manages your
Python (the automatic setup), opengwasr asks for it the first time you
use a Genotype Store, and never before. When you manage your own Python,
install it there:

``` bash
/home/me/venvs/ogquery/bin/pip install "ogquery[genotype]>=0.25,<0.26"
```

Without it, a Genotype Store is refused, with the command:

``` text
Error in `og_local()`:
! Reading a Genotype Store needs ogquery's `genotype` extra, which the Python in use, /home/me/venvs/ogquery/bin/python (RETICULATE_PYTHON), doesn't have.
✖ ogquery.opening.GenotypeExtraMissing: /home/me/ld/genotype_store is a Genotype Store, and reading one needs pgenlib and threadpoolctl, which ogquery installs only with its `genotype` extra: pip install 'ogquery[genotype]' (not importable: pgenlib, threadpoolctl)
ℹ Install it into that Python: `/home/me/venvs/ogquery/bin/python -m pip install "ogquery[genotype]>=0.25,<0.26"`, then restart R.
```

That error has class `opengwasr_local_unavailable`, with `e$need`
`"genotype_extra"` and the command in `e$install`. In the automatic
setup opengwasr adds the extra’s packages itself, the first time a
Genotype Store is used; if reticulate can’t add them (offline, say), the
error is the same, with what reticulate said, and `e$install` is the
[`reticulate::py_require()`](https://rstudio.github.io/reticulate/reference/py_require.html)
call that declares them.

A Genotype Store’s Far Threshold differs by chromosome: each
chromosome’s depends on how many people it holds. By default each
variant is clumped at its own chromosome’s `t_far`. The example Genotype
Store covers chromosomes 1, 2, X and MT, and MT’s `t_far` is higher:

``` r

geno <- og_local(gwas = file.path(stores, "dense_c"),
                 ld = file.path(ld, "genotype_store"))
og_ld_resource(geno)$t_far_by_chromosome
```

    ##         1         2         X        MT 
    ## 0.1047236 0.1047236 0.1047236 0.1398658

``` r

clumped <- og_clump(geno, og_tophits(geno, "contract:a", clump = FALSE))
```

    ## Warning in og_clump(geno, og_tophits(geno, "contract:a", clump = FALSE)): 1
    ## variant is not in LD resource store-reader-contract-EUR, so it was left out:
    ## 1:660561:T:A.

``` r

clumped[, c("cpra", "clump_r2", "clump_kb", "clump_size")]
```

    ##           cpra  clump_r2 clump_kb clump_size
    ## 1 1:619020:A:G 0.1047236     8000          2
    ## 2  MT:5005:T:C 0.1398658     8000          2
    ## 3  X:96827:C:T 0.1047236     8000          2
    ## 4 1:664065:T:C 0.1047236     8000          1

opengwasr sends the clump as one request with `r2` left out, and ogquery
uses each chromosome’s own `t_far`.
`og_provenance(clumped)$clump$r2_by_chromosome` lists them.
`1:660561:T:A` is left out with a warning: it sits at a multi-allelic
site, which the Genotype Store doesn’t hold.

The Genotype Store answers all four LD verbs, as an LD Store does,
including MT, which the example LD Store doesn’t cover:

``` r

round(og_ld_matrix(geno, c("MT:5005:T:C", "MT:6006:G:T")), 3)
```

    ##             MT:5005:T:C MT:6006:G:T
    ## MT:5005:T:C       1.000       0.654
    ## MT:6006:G:T       0.654       1.000

``` r

og_ld_proxies(geno, "MT:5005:T:C", r2 = 0.5, kb = 10)
```

    ##         query       proxy         r        r2 distance
    ## 1 MT:5005:T:C MT:7257:T:C 0.7455969 0.5559147     2252
    ## 2 MT:5005:T:C MT:3003:C:T 0.7201566 0.5186255     2002

``` r

og_ld_reflookup(geno, c("MT:5005:T:C", "1:660561:T:A"))
```

    ##           cpra rsid present
    ## 1  MT:5005:T:C <NA>    TRUE
    ## 2 1:660561:T:A <NA>   FALSE

An explicit `r2` below any chromosome’s `t_far` is refused, as above,
with that chromosome’s limits:

``` r

og_clump(geno, og_tophits(geno, "contract:a", clump = FALSE), r2 = 0.12, kb = 8000)
```

    ## Error in `og_clump()`:
    ## ! chromosome MT, read from its own sample mask: r2=0.12 is below t_far=0.13986577181208054: beyond 3,000,000 bp the store holds only the Bound r² < t_far for unstored pairs, which does not decide r̂² ≥ r2

Here 0.12 is above the `t_far` of chromosomes 1, 2 and X and below MT’s,
so the refusal names MT: `e$chromosome` is `"MT"`, `e$t_far` is MT’s
own, 0.13986577181208054, and `e$kind` is `"genotype_store"`. Leave `r2`
out, or give one at least every chromosome’s `t_far`.

### With a PLINK Reference

Give
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)
the fileset’s prefix as `bfile`, as ieugwasr’s local functions took it.
LD from a PLINK Reference is computed from its genotypes without
adjusting for population structure (principal components), unlike an LD
Store’s or a Genotype Store’s, so it may be less accurate; opengwasr
warns of this once per PLINK Reference in a session (class
`opengwasr_plink_unadjusted`). opengwasr comes with a small synthetic
PLINK Reference, 300 made-up people, whose rsIDs include the example
Store Release’s top hits:

``` r

bfile <- file.path(system.file("plink", package = "opengwasr"), "ref")
src <- og_local(gwas = file.path(stores, "dense_c"), bfile = bfile)
top <- og_tophits(src, "contract:a", r2 = 0.001, kb = 10000)
```

    ## Warning in og_tophits(src, "contract:a", r2 = 0.001, kb = 10000): LD from a PLINK Reference is computed from its genotypes without adjusting for population structure (principal components), unlike OpenGWAS LD Stores and Genotype Stores, so it may be less accurate.
    ## ℹ PLINK Reference: /home/runner/work/_temp/Library/opengwasr/plink/ref.
    ## This warning is displayed once per session.

    ## ℹ 5 of 8 top hits matched the PLINK Reference by rsID; 3 not in it were
    ## left out.

``` r

top[, c("cpra", "rsid", "z", "clump_r2", "clump_kb", "clump_size")]
```

    ##           cpra    rsid        z clump_r2 clump_kb clump_size
    ## 1 1:619020:A:G rs10020 9.000000    0.001    10000          3
    ## 2  X:96827:C:T rs10213 6.799805    0.001    10000          2

Variants are matched to the PLINK Reference by rsID, because PLINK
References are usually on GRCh37: a top hit with no rsID, or one the
reference doesn’t hold, is left out, and a message says how many. With
your own, give its prefix, and the PLINK binary if opengwasr can’t find
one:
`og_local(gwas = "/data/opengwas/OGS-00011", plink = "/usr/local/bin/plink", bfile = "/data/ld/1kg/EUR")`.

A PLINK Reference has no recorded configuration, so stored Clumps aren’t
read through it, and clumping with one needs both `r2` and `kb` (class
`opengwasr_plink_settings_required`):

``` r

og_tophits(src, "contract:a")
```

    ## Error in `og_tophits()`:
    ## ! A PLINK Reference has no recorded `r2` and `kb`, so clumping with one needs both.
    ## ℹ For example `r2 = 0.001, kb = 10000`, as ieugwasr's defaults.

To clump Associations you already have, use
[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md).
It uses the Source’s LD resource too, and clumps each Analysis’s rows on
their own:

``` r

hits <- og_tophits(src, c("contract:a", "contract:b"), clump = FALSE)
clumped <- og_clump(src, hits, r2 = 0.001, kb = 10000)
```

    ## ℹ 6 of 9 variants matched the PLINK Reference by rsID; 3 not in it were
    ## left out.

``` r

clumped[, c("id", "cpra", "rsid", "z", "clump_size")]
```

    ##           id         cpra    rsid        z clump_size
    ## 1 contract:a 1:619020:A:G rs10020 9.000000          3
    ## 2 contract:a  X:96827:C:T rs10213 6.799805          2
    ## 3 contract:b 1:619020:A:G rs10020 8.000000          2

[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)
reads the LD matrix from the PLINK Reference. CPRAs are matched by their
rsIDs, looked up in your Store Releases: here `contract:a`’s top hits
`rs10020`, `rs10070` and `rs10213`, which the PLINK Reference holds:

``` r

m <- og_ld_matrix(src, c("1:619020:A:G", "1:664065:T:C", "X:96827:C:T"))
round(m, 3)
```

    ##             rs10020_G_A rs10070_C_T rs10213_T_C
    ## rs10020_G_A       1.000       0.318       0.075
    ## rs10070_C_T       0.318       1.000       0.040
    ## rs10213_T_C       0.075       0.040       1.000

The matrix is named `<rsid>_<allele>_<allele>`, with the PLINK
Reference’s alleles; the sign of r refers to the first one.

### Other LD for the same Store Releases

Other LD is another Source. `og_local(inherit = )` makes one like the
Source you have: it keeps its Store Releases, and the LD you give
replaces its LD resource as a whole. Here `local`, which has no LD
resource, gets the LD Store:

``` r

local_ld <- og_local(inherit = local, ld = file.path(ld, "ld_store"))
og_ld_matrix(local_ld, c("1:619020:A:G", "1:621022:G:A"))
```

    ##              1:619020:A:G 1:621022:G:A
    ## 1:619020:A:G     1.000000     0.553816
    ## 1:621022:G:A     0.553816     1.000000

`local` itself is unchanged. `plink` alone is the one exception: it
keeps the PLINK Reference’s fileset and changes the PLINK that reads it.

### LD from the API

To clump Associations from your Store Releases with the API’s LD
resources, do it in two steps, here on a downloaded `OGS-00011`, whose
Analyses the API knows, naming the API Source yourself: read the top
hits unclumped from your Store Releases, then clump them with
[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md)
on the API Source. This needs your OpenGWAS token (see
[Credentials](https://opengwas.github.io/opengwasr/articles/opengwasr.html#credentials)).
Nothing goes to the API unless you write
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md).

``` r

mine <- og_local("/data/opengwas/OGS-00011")
hits <- og_tophits(mine, c("OGS-00011:GCST003116", "OGS-00011:GCST90029007"), clump = FALSE, limit = 10000)
top <- og_clump(og_api(), hits)               # each Analysis in its Assigned Ancestry's default LD resource
top <- og_clump(og_api(ld = "EUR"), hits)     # or each in EUR's
```

## Rho and Indexed Variant Subsets

[`og_rho()`](https://opengwas.github.io/opengwasr/reference/og_rho.md)
and
[`og_variant_subset()`](https://opengwas.github.io/opengwasr/reference/og_variant_subset.md)
work on a Local Source as on the API Source, from the same Store
Release. They return the same columns and, apart from
[`og_variant_subset()`](https://opengwas.github.io/opengwasr/reference/og_variant_subset.md)’s
`beta` and `pval`, the same answers: those two are `NA` in the API’s
lean subset answer. Call
[`og_statistics()`](https://opengwas.github.io/opengwasr/reference/og_statistics.md)
on that answer to fill them with ogquery’s own derivation. The example
Dense Store Release carries a Rho Matrix and an Indexed Variant Subset
named `contract`:

``` r

og_rho(local, store = "contract")
```

    ##            contract:a contract:b contract:c
    ## contract:a  1.0000000  0.7036133  0.6020508
    ## contract:b  0.7036133  1.0000000  0.2305908
    ## contract:c  0.6020508  0.2305908  1.0000000
    ## attr(,"og_provenance")
    ## ── opengwasr provenance ─────────────────
    ## • Query: og_rho(store = "contract")
    ## • Store Releases: contract/dense_completed
    ## • Jobs: none
    ## • Rows: 3 returned
    ## • Retrieved: 2026-12-30 22:12:17 UTC

[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
of the matrix gives the Store Release it came from,
`contract/dense_completed`, and `n_null`, how many null variants
supported each pair.

``` r

sub <- og_variant_subset(local, "contract:a", subset = "contract")
nrow(sub)
```

    ## [1] 98

``` r

og_variant_subset(local, "contract:a", subset = "hm3")
```

    ## Error in `og_variant_subset()`:
    ## ! contract/dense_completed has no Indexed Variant Subset "hm3".
    ## ℹ It indexes: "contract".

A subset the Store Release doesn’t index is refused (class
`opengwasr_indexed_subset_unavailable`, a kind of `opengwasr_refusal`),
naming the ones it does in `e$indexed_subsets`. See [Standard variant
subsets](https://opengwas.github.io/opengwasr/articles/large-queries-and-jobs.html#variant-subsets).

### The same answers from either Source

When the Store Release you downloaded is the one the API serves, the two
Sources answer the same query with the same numbers. First check that
they read the same Store Release: provenance names it, as
`<store_id>/<release_id>`. Here, the Rho Matrix of a downloaded
`OGS-00009` from each Source:

``` r

mine <- og_local("/data/opengwas/OGS-00009")
rho_api <- og_rho(og_api(), store = "OGS-00009")
rho_local <- og_rho(mine, store = "OGS-00009")
og_provenance(rho_api)$store_releases
og_provenance(rho_local)$store_releases
identical(rho_api[, ], rho_local[, ])
```

``` text
# illustrative
[1] "OGS-00009/OGS-00009-completed"
[1] "OGS-00009/OGS-00009-completed"
[1] TRUE
```

`rho_api[, ]` keeps only the matrix’s values and its row and column
names, so [`identical()`](https://rdrr.io/r/base/identical.html)
compares those, and not the provenance, which differs: the API Source’s
names its Jobs, and the Local Source’s the directory it read. The same
for the HapMap3 Associations of one of its Analyses, whose `release_id`
column names the Store Release on every row:

``` r

mine <- og_local("/data/opengwas/OGS-00009")
hm3_api <- og_variant_subset(og_api(), "OGS-00009:ukb-b-19953", subset = "hm3")
hm3_local <- og_variant_subset(mine, "OGS-00009:ukb-b-19953", subset = "hm3")
unique(hm3_local$release_id)
hm3_api <- og_statistics(hm3_api)
same <- setdiff(names(hm3_local), "pval")
identical(lapply(hm3_api[same], identity), lapply(hm3_local[same], identity))
all(abs(hm3_api$pval - hm3_local$pval) <= pmax(1e-12 * hm3_local$pval, 1e-320))
```

``` text
# illustrative
[1] "OGS-00009-completed"
[1] TRUE
[1] TRUE
```

`lapply(x, identity)` gives a data frame’s columns, by name, as a plain
list, without its attributes, so
[`identical()`](https://rdrr.io/r/base/identical.html) compares every
column, `release_id` included, and not the provenance. A data frame’s
own `[` and [`as.list()`](https://rdrr.io/r/base/list.html) keep the
provenance, so they would compare it too, and give `FALSE`. Before the
comparison,
[`og_statistics()`](https://opengwas.github.io/opengwasr/reference/og_statistics.md)
fills the `beta` and `pval` the API’s lean subset answer leaves `NA`;
values already present are always left untouched. Every column but
`pval` is then identical, `beta` included; `pval` agrees to ogquery’s
formula within a relative 1e-12, which the last line checks.

## TwoSampleMR on a Local Source

TwoSampleMR 0.8.0’s data functions take an opengwasr Source as `src`, so
a pipeline runs on your Store Releases once you give them a Local
Source. Its `SNP` is the CPRA. With its defaults,
`extract_instruments()` reads the stored Clumps, so it needs no LD
resource:

This is TwoSampleMR’s code, not opengwasr’s, so it is shown as plain
code: opengwasr’s checks don’t install TwoSampleMR, and can’t run it.

``` r

library(TwoSampleMR)
src <- og_local(gwas = c("/data/opengwas/OGS-00009", "/data/opengwas/OGS-00011"))

exposure <- extract_instruments("OGS-00009:ukb-b-19953", src = src)
outcome <- extract_outcome_data(exposure$SNP, "OGS-00011:GCST003116", src = src)
dat <- harmonise_data(exposure, outcome)
mr(dat)
```

TwoSampleMR documents the rest, including `align_data()` for your own
data.
