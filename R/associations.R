#' Associations of variants in Analyses
#'
#' Returns the Associations of `variants` in `analyses`: for example, the outcome data for your
#' instruments. Variants are rsIDs or CPRAs (see `vignette("opengwasr")`), mixed. The query runs as
#' Jobs on the API, and `og_associations()` waits for them (see `vignette("large-queries-and-jobs")`).
#'
#' An rsID is resolved to every CPRA it names in the Analyses' GWAS Stores (a multiallelic site names
#' several), and you get every match; opengwasr never picks one. An rsID no GWAS Store holds has no
#' Associations. A Local Source ([og_local()]) reports it as a Variant Miss (reason `rsid_absent`):
#' one warning of class `opengwasr_variant_misses`, counted by reason in `counts`, and [og_misses()]
#' lists it; an rsID dbSNP has merged is answered by its current one, with a message of class
#' `opengwasr_rsid_alias`. The API Source gives, until the Data API reports Variant Misses
#' (ogdb-api#251), a warning of class `opengwasr_unresolved_variants`, with the number as `count`
#' and the rsIDs as `ids`, and an empty [og_misses()]. A variant an Analysis doesn't hold has no row. There is no
#' LD-proxy option (ADR 0004): Reference-Completed Store Releases already hold an Imputed Association
#' for most variants a source didn't report.
#'
#' The columns are those of [og_tophits()]. Every row has a `cpra`; its `rsid` is `NA` for a variant
#' that has no rsID (the API sends `"."`).
#'
#' One Job takes at most 1,000 distinct variants (CPRAs, after rsIDs are resolved), 100 Analyses and
#' Analyses from 10 GWAS Stores. A larger request is split into several Jobs, run a few at a time
#' (`og_api(max_in_flight = )`), and put back together: you get the rows an unsplit request would
#' give, with every Job in [og_provenance()]. The rows come in the API's order, however many Jobs
#' answered and whatever order you gave the Analyses and variants in: by GWAS Store, Store Release
#' and Analysis, then genome order (chromosome 1-22, X, Y, MT and other contigs by name; then
#' position; then REF and ALT, as the Store Reader orders CPRAs). A request the API refuses as too costly (`opengwasr_request_too_large`) is never split
#' to get round that: see `vignette("large-queries-and-jobs")`.
#'
#' @param src A Source, from [og_api()] or [og_local()].
#' @param variants rsIDs and CPRAs (GRCh38 `chromosome:position:REF:ALT`), such as
#'   `c("rs1421085", "16:53767042:T:C")`.
#' @param analyses Analysis identifiers (see [og_analyses()]).
#' @param observed_only Leave out Imputed Associations (`association_status == "imputed"`).
#' @param original_units Give `beta` and `se` in the trait's original units, as in [og_tophits()].
#' @param releases Store Releases to use, as in [og_analyses()].
#' @return A data frame with [og_provenance()] attached.
#' @examples
#' \dontrun{
#' src <- og_api()
#' og_associations(src, c("rs1421085", "16:53767042:T:C"), "OGS-00011:GCST003116")
#' }
#' @export
og_associations <- function(src, variants, analyses, observed_only = FALSE, original_units = FALSE,
                            releases = NULL) {
  UseMethod("og_associations")
}

#' @export
og_associations.og_api_source <- function(src, variants, analyses, observed_only = FALSE,
                                          original_units = FALSE, releases = NULL) {
  association_query(src, "api/associations", analyses, observed_only, original_units, releases,
                    variants = variants)
}

#' @export
og_associations.og_local_source <- og_associations.og_api_source
