# Start the fake OpenGWAS Data API, for tests

A testing helper, for a package that calls opengwasr (TwoSampleMR, say).
It starts a fake of the OpenGWAS Data API that opengwasr installs
(`system.file("fake-api", package = "opengwasr")`), so API code can be
tested offline against one definition of the API. The fake serves real
Analysis rows recorded from the dev API and answers errors with the
API's real bodies; it checks each request against the API's OpenAPI
document. It is a fake: it answers what was recorded, not whatever the
real API would. See
[`vignette("testing-against-the-fake-api")`](https://opengwas.github.io/opengwasr/articles/testing-against-the-fake-api.md).

## Usage

``` r
og_fake_api(..., parity_dir = NULL, env = parent.frame())
```

## Arguments

- ...:

  Passed to the fake's world: `n_synthetic`, how many synthetic Analyses
  to add to the recorded ones (default 1001; `n_synthetic = 1` is
  quick).

- parity_dir:

  A directory holding the parity answers (`answers.json`), or `NULL`.
  Only opengwasr's own tests use it.

- env:

  The environment whose end stops the fake. The default is the calling
  frame, as in withr's `local_*()` functions. In a test file, pass
  [`testthat::teardown_env()`](https://testthat.r-lib.org/reference/teardown_env.html)
  to start it once for the file.

## Value

A list: [`url()`](https://rdrr.io/r/base/connections.html), the URL to
give
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
as `url`; `key`, a placeholder developer key the fake accepts
(`OPENGWAS_DEV_KEY`); and `process`, the webfakes process.

## Details

While it runs, `127.0.0.1` and `localhost` are added to `NO_PROXY` and
`no_proxy` (existing entries are kept and restored when `env` finishes),
so a proxy set in the environment is not used for the fake. Its R
process starts with one BLAS and OpenMP thread.

The fake is served by webfakes from a second R process, over a socket on
127.0.0.1, and stops when `env` finishes. It needs the suggested
packages webfakes, callr and withr; nothing else in opengwasr loads
them, and a missing one is refused with an
`opengwasr_fake_api_missing_package` error that names it.

## Examples

``` r
local({
  fake <- og_fake_api(n_synthetic = 1)
  src <- withr::with_envvar(
    c(OPENGWAS_DEV_KEY = fake$key, OPENGWAS_DEV_USER = NA, OPENGWAS_JWT = NA),
    og_api(url = fake$url())
  )
  head(og_analyses(src), 3)
})
#>             requested_id                     id  store_id  analysis_id
#> 1 OGS-00011:GCST90029007 OGS-00011:GCST90029007 OGS-00011 GCST90029007
#> 2   OGS-00011:GCST003116   OGS-00011:GCST003116 OGS-00011   GCST003116
#> 3  OGS-00009:ukb-b-19953  OGS-00009:ukb-b-19953 OGS-00009  ukb-b-19953
#>      status listed          analysis_label            source_label
#> 1 validated      1         Body mass index         Body mass index
#> 2 validated      1 Coronary artery disease Coronary artery disease
#> 3 validated      1   Body mass index (BMI)   Body mass index (BMI)
#>   source_analysis_id                    trait_ontology_id
#> 1       GCST90029007 http://www.ebi.ac.uk/efo/EFO_0004340
#> 2         GCST003116                        MONDO:0005010
#> 3        ukb-b-19953                                 <NA>
#>       trait_ontology_label trait_ontology_mapping_method tissue context
#> 1          body mass index               source_provided   <NA>    <NA>
#> 2 coronary artery disorder               source_provided   <NA>    <NA>
#> 3                     <NA>                      unmapped   <NA>    <NA>
#>   trait_chr trait_bp assigned_ancestry ancestry_assignment_method
#> 1      <NA>       NA               EUR                af_assigned
#> 2      <NA>       NA               EUR                af_assigned
#> 3      <NA>       NA               EUR            source_fallback
#>   source_ancestry_label sample_size_kind sample_size_scope sample_size n_cases
#> 1              European            total    analysis_level      532396      NA
#> 2              European     case_control    analysis_level      187599   61289
#> 3              European            total    analysis_level      461460      NA
#>   n_controls stored_effect_scale original_effect_scale original_sd
#> 1         NA                  sd                    sd      0.9931
#> 2     126310              log_or                log_or          NA
#> 3         NA                  sd                    sd          NA
#>          original_sd_method maf_threshold info_score_threshold
#> 1 estimated_from_source_maf         0.005                   NA
#> 2              binary_trait         0.005                   NA
#> 3     declared_standardised            NA                   NA
#>                         license publication_doi publication_pmid consortium
#> 1 EBI GWAS Catalog terms of use            <NA>         29892013       <NA>
#> 2 EBI GWAS Catalog terms of use            <NA>         26343387       <NA>
#> 3    UK Biobank terms of access            <NA>             <NA>    MRC-IEU
#>   first_author completion_observed_maf_floor completion_n_below_floor_total
#> 1       Loh PR                            NA                             NA
#> 2     Nikpay M                            NA                             NA
#> 3 Ben Elsworth                  0.0009920839                        7006298
#>   observed_maf_floor n_loci_5e8 n_unclumped_5e8 effect_unit effect_type
#> 1                 NA         NA              NA        <NA>        <NA>
#> 2                 NA         NA              NA        <NA>        <NA>
#> 3                 NA        715             243        <NA>        <NA>
#>   effect_exposure effect_exposure_unit effect_derivation outcome_type
#> 1            <NA>                 <NA>              <NA>   continuous
#> 2            <NA>                 <NA>              <NA>       binary
#> 3            <NA>                 <NA>              <NA>   continuous
#>   trait_class ancestry_category label_from_source          release_id
#> 1   phenotype               EUR                 0 OGS-00011-completed
#> 2   phenotype               EUR                 0 OGS-00011-completed
#> 3   phenotype               EUR                 0 OGS-00009-completed
```
