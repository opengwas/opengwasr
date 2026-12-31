# Testing against the fake Data API

This page is for a package that calls opengwasr, such as TwoSampleMR,
and wants to test its API code offline. opengwasr installs the fake Data
API its own tests use, and
[`og_fake_api()`](https://opengwas.github.io/opengwasr/reference/og_fake_api.md)
starts it. You don’t vendor a copy, so it doesn’t drift.

> **Status.** The chunks run only when webfakes, callr and withr are
> installed (they are in opengwasr’s Suggests, and nothing else in
> opengwasr loads them). Without one,
> [`og_fake_api()`](https://opengwas.github.io/opengwasr/reference/og_fake_api.md)
> stops with an `opengwasr_fake_api_missing_package` error that names
> it.

## Start the fake

In a test file, start it once for the file by giving it testthat’s
teardown environment. It serves from a second R process on `127.0.0.1`
and stops when the file finishes. Elsewhere the default,
`env = parent.frame()`, stops it when the calling function returns.

``` r

# at the top of tests/testthat/test-<name>.R:
fake <- og_fake_api(n_synthetic = 1, env = environment())
fake$url()
```

    ## [1] "http://127.0.0.1:41429/"

In a test file write `env = testthat::teardown_env()`. `n_synthetic` is
how many synthetic Analyses to add to the recorded ones (1001 by
default); `1` is quick.

## Make a Source and run a query

Pass the URL to
[`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
explicitly: `options(opengwasr.url)`, when set, takes precedence over
`OPENGWAS_URL`. The key is a placeholder the fake accepts.

``` r

src <- withr::with_envvar(
  c(OPENGWAS_DEV_KEY = fake$key, OPENGWAS_DEV_USER = NA, OPENGWAS_JWT = NA),
  og_api(url = fake$url())
)
head(og_analyses(src), 3)
```

    ##             requested_id                     id  store_id  analysis_id
    ## 1 OGS-00011:GCST90029007 OGS-00011:GCST90029007 OGS-00011 GCST90029007
    ## 2   OGS-00011:GCST003116   OGS-00011:GCST003116 OGS-00011   GCST003116
    ## 3  OGS-00009:ukb-b-19953  OGS-00009:ukb-b-19953 OGS-00009  ukb-b-19953
    ##      status listed          analysis_label            source_label
    ## 1 validated      1         Body mass index         Body mass index
    ## 2 validated      1 Coronary artery disease Coronary artery disease
    ## 3 validated      1   Body mass index (BMI)   Body mass index (BMI)
    ##   source_analysis_id                    trait_ontology_id
    ## 1       GCST90029007 http://www.ebi.ac.uk/efo/EFO_0004340
    ## 2         GCST003116                        MONDO:0005010
    ## 3        ukb-b-19953                                 <NA>
    ##       trait_ontology_label trait_ontology_mapping_method tissue context
    ## 1          body mass index               source_provided   <NA>    <NA>
    ## 2 coronary artery disorder               source_provided   <NA>    <NA>
    ## 3                     <NA>                      unmapped   <NA>    <NA>
    ##   trait_chr trait_bp assigned_ancestry ancestry_assignment_method
    ## 1      <NA>       NA               EUR                af_assigned
    ## 2      <NA>       NA               EUR                af_assigned
    ## 3      <NA>       NA               EUR            source_fallback
    ##   source_ancestry_label sample_size_kind sample_size_scope sample_size n_cases
    ## 1              European            total    analysis_level      532396      NA
    ## 2              European     case_control    analysis_level      187599   61289
    ## 3              European            total    analysis_level      461460      NA
    ##   n_controls stored_effect_scale original_effect_scale original_sd
    ## 1         NA                  sd                    sd      0.9931
    ## 2     126310              log_or                log_or          NA
    ## 3         NA                  sd                    sd          NA
    ##          original_sd_method maf_threshold info_score_threshold
    ## 1 estimated_from_source_maf         0.005                   NA
    ## 2              binary_trait         0.005                   NA
    ## 3     declared_standardised            NA                   NA
    ##                         license publication_doi publication_pmid consortium
    ## 1 EBI GWAS Catalog terms of use            <NA>         29892013       <NA>
    ## 2 EBI GWAS Catalog terms of use            <NA>         26343387       <NA>
    ## 3    UK Biobank terms of access            <NA>             <NA>    MRC-IEU
    ##   first_author completion_observed_maf_floor completion_n_below_floor_total
    ## 1       Loh PR                            NA                             NA
    ## 2     Nikpay M                            NA                             NA
    ## 3 Ben Elsworth                  0.0009920839                        7006298
    ##   observed_maf_floor n_loci_5e8 n_unclumped_5e8 effect_unit effect_type
    ## 1                 NA         NA              NA        <NA>        <NA>
    ## 2                 NA         NA              NA        <NA>        <NA>
    ## 3                 NA        715             243        <NA>        <NA>
    ##   effect_exposure effect_exposure_unit effect_derivation outcome_type
    ## 1            <NA>                 <NA>              <NA>   continuous
    ## 2            <NA>                 <NA>              <NA>       binary
    ## 3            <NA>                 <NA>              <NA>   continuous
    ##   trait_class ancestry_category label_from_source          release_id
    ## 1   phenotype               EUR                 0 OGS-00011-completed
    ## 2   phenotype               EUR                 0 OGS-00011-completed
    ## 3   phenotype               EUR                 0 OGS-00009-completed

## The data it ships

The fake’s data lives in the installed package: recorded Analysis rows
(`world.json`), the API’s real error bodies (`errors.json`), its OpenAPI
document (`openapi.json`) and response shapes (`shapes.json`), and
recorded alignments (`align-*.csv`).

``` r

dir(system.file("fake-api", package = "opengwasr"))
```

    ## [1] "align-expected.csv"      "align-long-expected.csv"
    ## [3] "align-long-table.csv"    "align-table.csv"        
    ## [5] "errors.json"             "fake-server.R"          
    ## [7] "openapi.json"            "shapes.json"            
    ## [9] "world.json"

## What it is, and isn’t

It answers what was recorded from the development Data API, checks each
request against the OpenAPI document, and answers errors with the real
bodies. It is not the real API: a query outside what was recorded gets
an answer the fake was written to give, not what OpenGWAS would return.
Use it to test your code’s requests and handling of answers; test
results that depend on real data against the real API.
