# Clump Associations you already have

`og_clump()` clumps a data frame of Associations, such as top hits
fetched unclumped from another Source, and returns the rows of the index
variants (see
[`vignette("ld")`](https://opengwas.github.io/opengwasr/articles/ld.md)).
By default it clumps each Analysis's rows on their own, as
[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
does, so
`og_clump(src, og_tophits(src, ids, clump = FALSE, limit = 10000))`
gives each Analysis the same index variants as `og_tophits(src, ids)`.
`by_analysis = FALSE` clumps all the rows as one set, such as the
instruments of several exposures together, so that their index variants
compete.

## Usage

``` r
og_clump(src, data, r2 = NULL, kb = NULL, by_analysis = TRUE)
```

## Arguments

- src:

  A Source, from
  [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
  or
  [`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md),
  which carries the LD resource.

- data:

  A data frame of Associations, with `rsid` or `cpra`, and `z` or
  `pval`, and `id`: the Analysis of each row, by which the rows are
  clumped and the LD Store is matched to the Analysis's Assigned
  Ancestry.

- r2:

  The r² above which a variant joins an index variant's clump; `NULL`
  for the LD resource's own, each chromosome's `t_far`. Required with a
  PLINK Reference.

- kb:

  The window, in kilobases; `NULL` for the LD resource's own, 8,000 kb
  or its far reach, whichever is less. Required with a PLINK Reference.

- by_analysis:

  `TRUE` (the default) clumps the rows of each Analysis (`id`) on their
  own; `FALSE` clumps all the rows as one set. Rows with no `id` column
  are one set either way.

## Value

The rows of `data` whose variant is an index variant of their set, in
their order in `data`, with columns `clump_ld` (the LD resource's
label), `clump_ld_choice`, `clump_r2` (the r² applied to the row's
chromosome), `clump_kb` and `clump_size` (the variants the index variant
stands for, itself included), and
[`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
attached: `ld` and `ld_choice` (each LD resource used, and how they were
chosen), `absent` and `clump`, one row per Analysis clumped (one, with
`id` `NA`, for one set), whose `r2` is `NA` where it varies by
chromosome and whose `clumps` is `"computed"`. `r2_by_chromosome` gives
the varying values, `ld_id` identifies the resource, and `r2_source` and
`kb_source` are `"user"` or `"default"`.

## Details

`data` needs `rsid` or `cpra` (or both), and `z` or `pval` (or both), as
ieugwasr's `ld_clump()` took `rsid` and `pval`. Variants are ranked by
\|z\|, or, without `z`, by -log10(`pval`), the Data API's documented
alternative score; `z` wins when both are given. A `pval` outside (0,
1\], or missing, is refused, with class `opengwasr_argument`, naming the
rows (`rows`); so is `data` with no variant column or no score column,
naming the columns that would do. A variant listed several times in a
set is ranked by its largest score, and every Association of an index
variant in that set is returned. Rows with an `rsid` and no `cpra` are
one row to a variant instead: a repeated `rsid` keeps its strongest row
(of each Analysis, with `by_analysis`), with a message of class
`opengwasr_clump_duplicates` (`count`, `total`).

On an LD Store, the rsIDs of rows with no `cpra` are resolved to CPRAs
as
[`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)
resolves them, in the Source's Store Releases, so the Source needs some
(an LD-only Local Source refuses, with class
`opengwasr_gwas_store_required`); an rsID no Store Release holds is left
out, with the absent. The rows of an rsID that names more than one CPRA
(a multi-allelic site) are left out, with one warning of class
`opengwasr_clump_rsid_ambiguous` (`rsids`, `count`): give each row its
`cpra` to keep them, converted from your own data with
[`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md).
The rows come back as given, with no `cpra` column added. On a PLINK
Reference, rows with only an `rsid` go to PLINK by rsID, with no Store
Release needed; with only `pval`, PLINK is given the p-values
themselves, and breaks ties as it does for any file.

Starting from the strongest, each index variant absorbs every weaker
variant within `kb` kilobases whose r² with it is above `r2` (the rule
`plink --clump` uses). Variants the LD Store doesn't hold can't be
clumped: they are left out, with a warning of class
`opengwasr_ld_absent_variants` (one for each LD Store).

Left out, `r2` and `kb` are the LD resource's own: each chromosome's Far
Threshold (`t_far`), and 8,000 kb or the resource's far reach
(`far_bp`), whichever is less, which it can always answer exactly;
`clump_r2` and `clump_kb` say what was used. Given, they are sent as
given, and a request the LD resource can't answer exactly is refused by
the API (`opengwasr_ld_refusal`, with `reason` and the resource's
limits: see
[`vignette("ld")`](https://opengwas.github.io/opengwasr/articles/ld.md),
"Limits are refused").

The LD is the Source's LD resource. On the API Source that is its `ld`
(`og_api(ld = )`), else, for each Analysis, the default LD resource of
its Assigned Ancestry, one Job per Analysis. An Unassigned Analysis is
refused, with class `opengwasr_ld_unmatched`, before any Job runs; so is
`data` with no `id` (one set, with no ancestry to match), and, with
`by_analysis = FALSE`, Analyses whose Assigned Ancestries differ. For
other LD, pass another Source, such as
`og_api(inherit = src, ld = "EUR")`.

On a Local Source, PLINK clumps on your machine with its PLINK Reference
(`og_local(bfile = )`), one run per Analysis. Its LD isn't adjusted for
principal components, so the first call in a session to read each PLINK
Reference warns, with class `opengwasr_plink_unadjusted` (see
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)).
`r2` and `kb` are required (there are no defaults to take, so without
them it stops, with class `opengwasr_plink_settings_required`). Each row
is matched by rsID: its own, from `data`'s `rsid` column if it has one,
else its CPRA's, from the Source's Store Releases' variant table; rows
with no rsID match are left out, with a message (class
`opengwasr_plink_unmatched`, `count`, `total`: the distinct CPRA and
rsID pairs). A CPRA row matched by rsID must also have the marker's
alleles (its REF and ALT are the marker's A1 and A2, in either order),
or it is left out the same way; a row with only an rsID matches by rsID
alone. An rsID on more than one marker of the reference is left out of
the clumping, with a warning (class `opengwasr_plink_duplicate_rsid`,
with the rsIDs in `rsids` and their `count`): PLINK extracts by rsID, so
keep the rsID on the intended marker, and rename or remove the competing
markers (for example PLINK 2's `--rm-dup`, or an `--exclude` list). An
LD-only Local Source (`og_local(bfile = )` with no `gwas`) has nothing
to look a CPRA up in, so `data` without an `rsid` column is refused
(class `opengwasr_gwas_store_required`, with the CPRAs in `cpras`, and
the ways round in `forms`: see
[`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)).
A Local Source with no LD resource is refused
(`opengwasr_ld_resource_required`). Provenance's `clump` names the
reference's path as `ld`, and `clump_ld` is the same path.

## Examples

``` r
if (FALSE) { # \dontrun{
src <- og_api()
ids <- c("OGS-00011:GCST90029007", "OGS-00011:GCST90002412")
top <- og_tophits(src, ids, clump = FALSE, limit = 10000)
each <- og_clump(src, top)                        # each Analysis on its own
joint <- og_clump(src, top, by_analysis = FALSE)  # all as one set
table(joint$id)
} # }
```
