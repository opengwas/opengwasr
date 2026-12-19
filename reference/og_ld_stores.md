# List the LD Resource Registry

`og_ld_stores()` lists the API's LD resources, the LD Resource Registry,
one row each: see
[`vignette("ld")`](https://opengwas.github.io/opengwasr/articles/ld.md).

## Usage

``` r
og_ld_stores(src)
```

## Arguments

- src:

  A Source, from
  [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md).

## Value

A data frame: `ld_id` (the LD resource's `OGL-` id), `label` (its name
in the registry, the API's `store`), `kind` (`"ld_store"` or
`"genotype_store"`), `ancestry`, `t_far` (the Far Threshold of the
autosomes), `t_far_by_chromosome` (a list column: each chromosome's Far
Threshold, a numeric vector named by chromosome), `t_partner` (the
smallest r² it holds at all), `near_bp`, `far_bp`, `format_version` and
`default` (`TRUE` for each ancestry's default LD resource).

## Examples

``` r
if (FALSE) { # \dontrun{
og_ld_stores(og_api())
} # }
```
