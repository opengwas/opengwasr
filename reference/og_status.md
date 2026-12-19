# Check the API and your access

`og_status()` reports whether the API is up and the limits it applies.
`og_user()` reports who you are signed in as, and your allowance.

## Usage

``` r
og_status(src)

og_user(src)
```

## Arguments

- src:

  A Source, from
  [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md).

## Value

A list (class `og_status` or `og_user`, with a print method). Read its
fields in scripts: `status$ready`, `status$execution$limits`;
`user$user`, `user$tier`, `user$allowance`, `user$concurrency_budget`.
Through the OpenGWAS Gateway, `user$allowance_limit` and
`user$allowance_remaining` are the requests your allowance holds and has
left, and `user$allowance_reset` when it resets; an error for a used-up
allowance (class `opengwasr_rate_limited`) carries the same three
fields. Signed in with `OPENGWAS_JWT`, `user$token_expires` is when your
token expires, read from the token (`NA` if it doesn't say).

## Details

A Local Source has no API to ask: both refuse it
(`opengwasr_local_unsupported`); check its setup with
[`og_local_check()`](https://opengwas.github.io/opengwasr/reference/og_local_check.md).

## Examples

``` r
if (FALSE) { # \dontrun{
src <- og_api()
og_status(src)
og_user(src)
} # }
```
