# The LD resource a Source carries

`og_ld_resource()` returns the LD resource a Source carries (ADR 0006;
see
[`vignette("ld")`](https://opengwas.github.io/opengwasr/articles/ld.md),
"The Source's LD resource"): the one every verb that needs LD uses.
Packages built on opengwasr, such as TwoSampleMR, read it to honour the
Source's LD resource.

## Usage

``` r
og_ld_resource(src)
```

## Arguments

- src:

  A Source, from
  [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
  or
  [`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md).

## Value

For an API Source, a list: `ld` (as given to `og_api(ld = )`), then the
LD resource's registry entry, as
[`og_ld_stores()`](https://opengwas.github.io/opengwasr/reference/og_ld_stores.md)
gives it: `ld_id`, `label`, `kind`, `ancestry`, `t_far`,
`t_far_by_chromosome` (named by chromosome), `t_partner`, `near_bp` and
`far_bp`. For an ancestry code, the entry is that ancestry's default.
For a Local Source, its PLINK Reference, from
`og_local(bfile = , plink = )`: an `og_plink_reference`, a list of
`path` (absolute, with forward slashes on every platform), `plink_bin`
(the binary's absolute path) and `plink_version` (as PLINK reports it,
such as `"1.90b6.21"` or `"2.0.0-b.1.4"`); or its downloaded LD Store or
Genotype Store, from `og_local(ld = )`: an `og_local_ld_store`, a list
of `path`, `ld_id` (`NA`), `label` (its reference panel's name), `kind`
(`"ld_store"` or `"genotype_store"`), `ancestry`, `t_far`,
`t_far_by_chromosome` (a Genotype Store's each chromosome's own),
`t_partner`, `near_bp` and `far_bp`. `NULL` when the Source carries
none: the API Source then matches each Analysis's Assigned Ancestry, and
a Local Source refuses anything that needs LD. Anything that isn't a
Source is refused as every query function refuses it (class
`opengwasr_source_required` for `NULL`, else `opengwasr_argument`).

## Details

For an API Source with an LD resource, it reads the LD Resource Registry
([`og_ld_stores()`](https://opengwas.github.io/opengwasr/reference/og_ld_stores.md)),
and an `ld` that names nothing in it is refused, as the LD verbs refuse
it (class `opengwasr_ld_unmatched`, with the registry in `ld_stores`).

## Examples

``` r
if (FALSE) { # \dontrun{
og_ld_resource(og_api())                    # NULL
og_ld_resource(og_api(ld = "EUR"))$ld_id    # EUR's default LD resource
} # }
```
