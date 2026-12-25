# Package index

## Getting started

Find Analyses, then read their Associations.

- [`og_analyses()`](https://opengwas.github.io/opengwasr/reference/og_analyses.md)
  : Find Analyses
- [`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
  : Top hits of Analyses
- [`og_associations()`](https://opengwas.github.io/opengwasr/reference/og_associations.md)
  : Associations of variants in Analyses
- [`og_phewas()`](https://opengwas.github.io/opengwasr/reference/og_phewas.md)
  : PheWAS: variants across Analyses
- [`og_range()`](https://opengwas.github.io/opengwasr/reference/og_range.md)
  : Associations in a genomic range
- [`og_variant_subset()`](https://opengwas.github.io/opengwasr/reference/og_variant_subset.md)
  : An Analysis's Associations at an Indexed Variant Subset, such as
  HapMap3
- [`og_variants_rsid()`](https://opengwas.github.io/opengwasr/reference/og_variants_rsid.md)
  [`og_variants_chrpos()`](https://opengwas.github.io/opengwasr/reference/og_variants_rsid.md)
  : Look up variants by rsID or position
- [`og_rho()`](https://opengwas.github.io/opengwasr/reference/og_rho.md)
  : A GWAS Store's Rho Matrix
- [`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md)
  : Provenance of a query's result
- [`og_misses()`](https://opengwas.github.io/opengwasr/reference/og_misses.md)
  : Variant Misses of a query's result

## Large queries and Jobs

Run many queries at once, or collect them yourself.

- [`og_submit()`](https://opengwas.github.io/opengwasr/reference/og_submit.md)
  [`og_job_status()`](https://opengwas.github.io/opengwasr/reference/og_submit.md)
  [`og_job_result()`](https://opengwas.github.io/opengwasr/reference/og_submit.md)
  [`og_job_cancel()`](https://opengwas.github.io/opengwasr/reference/og_submit.md)
  : Run queries as Jobs without waiting

## LD

LD Stores, LD matrices, proxies and reflookup, and clumping.

- [`og_ld_stores()`](https://opengwas.github.io/opengwasr/reference/og_ld_stores.md)
  : List the LD Resource Registry
- [`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md)
  : LD matrices
- [`og_ld_proxies()`](https://opengwas.github.io/opengwasr/reference/og_ld_proxies.md)
  : LD proxies
- [`og_ld_reflookup()`](https://opengwas.github.io/opengwasr/reference/og_ld_reflookup.md)
  : Is a variant in the LD resource?
- [`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md)
  : Clump Associations you already have

## Your own data

Bring your own summary statistics to CPRA.

- [`og_cpra()`](https://opengwas.github.io/opengwasr/reference/og_cpra.md)
  : Find each row's CPRA

- [`og_byte_genome()`](https://opengwas.github.io/opengwasr/reference/og_byte_genome.md)
  : Build a Byte Genome from your own GRCh38 FASTA

- [`og_flip()`](https://opengwas.github.io/opengwasr/reference/og_flip.md)
  : Re-sign rows for the other allele

- [`og_statistics()`](https://opengwas.github.io/opengwasr/reference/og_statistics.md)
  :

  Fill `beta` and `pval` from `z` and `se`

## Sources and access

Where queries are answered, and who you are signed in as.

- [`og_api()`](https://opengwas.github.io/opengwasr/reference/og_api.md)
  : Create the API Source
- [`og_local()`](https://opengwas.github.io/opengwasr/reference/og_local.md)
  : Create a Local Source
- [`og_local_check()`](https://opengwas.github.io/opengwasr/reference/og_local_check.md)
  : Check the setup of a Local Source
- [`og_ld_resource()`](https://opengwas.github.io/opengwasr/reference/og_ld_resource.md)
  : The LD resource a Source carries
- [`og_status()`](https://opengwas.github.io/opengwasr/reference/og_status.md)
  [`og_user()`](https://opengwas.github.io/opengwasr/reference/og_status.md)
  : Check the API and your access

## Testing

For packages that call opengwasr.

- [`og_fake_api()`](https://opengwas.github.io/opengwasr/reference/og_fake_api.md)
  : Start the fake OpenGWAS Data API, for tests
