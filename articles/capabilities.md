# What opengwasr can do

This page lists what opengwasr can do, what is planned, and where the
vignettes show it. It is generated from
[`inst/capabilities.yml`](https://github.com/opengwas/opengwasr/blob/main/inst/capabilities.yml):
a ticket that adds or changes a capability edits that file in the same
pull request, and a test keeps it honest.

**Built** says whether the capability exists on the main branch:

- `yes`: built, with tests at the Source seam.
- `partial`: some of it is built; the note says what is missing.
- `untested`: the code is there, but no test exercises it.
- `no`: not built yet; the note says what it waits on.

**Vignette** is read from the chunks the capability names, not typed:

- `runs`: the chunk is evaluated when the vignette is built, so its
  output is real.
- `shown, not run`: the chunk is `eval = FALSE`: the code is the
  tutorial’s, the output (if any) is illustrative.
- `prose only` and `not shown`: no chunk shows it.

† needs Python with ogquery (`local_ready`) or a PLINK binary
(`plink_ready`); on a machine without them the chunk is shown, not run.

**163 capabilities.** Built: 155 yes, 2 partial, 1 untested, 5 no.
Vignettes: 106 run, 10 partly run, 14 shown but not run, 22 in prose
only, 11 not shown.

## Sources and credentials

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| og_api() signs in to the OpenGWAS Gateway with OPENGWAS_JWT (Bearer, no user header) | API | \#18 (existing; out of \#53’s scope) | yes | runs |
| Expired token refused before any request; expiry shown when printing (opengwasr_auth) | API | \#18 (existing) | yes | prose only |
| Developer access: OPENGWAS_DEV_KEY / OPENGWAS_URL / OPENGWAS_DEV_USER direct to the Data API | API | \#18 (existing) | yes | prose only |
| Gateway refusals: refused token, used-up allowance | API | \#18 (existing) | yes | prose only |
| og_api(timeout =, max_in_flight =) and options opengwasr.timeout / opengwasr.max_in_flight | API | epic \#1 (existing) | yes | runs |
| og_api(caller =) names a calling package in the user agent | API | \#29 (existing, epic \#1) | yes | not shown |
| og_api(ld = \<OGL- id\>) | API | \#58 | yes | runs |
| og_api(ld = \<registry label\>) | API | \#58 | yes | runs |
| og_api(ld = \<ancestry code\>): that ancestry’s default LD resource; several with no default refused | API | \#58 | yes | runs |
| og_api() with no `ld`: each Analysis’s Assigned Ancestry chooses its default LD resource | API | \#58 | yes | runs |
| An `ld` the registry doesn’t know is refused on first LD use (opengwasr_ld_unmatched) | API | \#58 | yes | runs |
| An LD resource the registry lists as not ready is refused (opengwasr_ld_not_ready) | API | \#12 (existing, epic \#1) | yes | not shown |
| og_api(inherit = src, ld = ): same URL/key/timeout/caller, other LD resource | API | \#58 | yes | runs |
| og_local(gwas): open Store Releases, or a GWAS Store directory resolved to its one Store Release | Local | epic \#2 (existing); \#55 (0.4.0) | yes | runs † |
| og_local() refuses two Store Releases of one GWAS Store, and a directory holding several | Local | epic \#2 (existing) | yes | runs † |
| A pre-0.4.0 Store Release is refused, naming its format version | Local | \#55 | yes | shown, not run |
| Python found on first use: automatic py_require(), or the user’s RETICULATE_PYTHON / conda / virtualenv | Local | epic \#2 (existing) | yes | shown, not run |
| ogquery outside \>=0.25,\<0.26 refused before any read | Local | \#55 | yes | prose only |
| og_local_check(): Python, versions and each Store Release found, raising nothing | Local | epic \#2 (existing) | yes: opens the query facade too (#81), so a release ogquery 0.20 refuses (a blank sample_size_scope) is not readable here, and og_local() refuses it as opengwasr_not_store_release with ogquery’s reason. A damaged release (ogquery 0.20: UnreadableRelease, e.g. a truncated .npy sidecar) is not readable the same way, with the file named, at open and, as opengwasr_not_store_release with `e\$file`, from a query or a reopened saved Source; a manifest.json that is not JSON or UTF-8 is the same, naming manifest.json (test-local-source.R:178, :193, :207; \#84); og_rho() and og_analyses() too (local_reading()) | runs † |
| og_local(gwas, bfile =, plink =): a PLINK Reference as the Local Source’s LD resource | Local | epic \#2 (existing); \#53 story 31 | yes | runs † |
| og_local(bfile =) with no gwas: an LD-only Local Source, no Python, no credentials | Local | existing (epic \#2) | yes | runs † |
| og_local(ld = \<LD Store path\>), kind read from the manifest | Local | \#59 | yes: opened with ogquery’s LD reader, its limits ogquery.ld.operations.describe()’s (ogquery 0.22, ogquery#80); a store describe() refuses (not keyed by CPRA, no Partner Rows) is refused as opengwasr_argument, arg ld | runs † |
| og_local(ld = \<Genotype Store path\>); ogquery `genotype` extra requested on first use, or a classed error with the install command | Local | \#60 | yes: kind from the store (ogquery open_kind, LDStore.kind); opened with ogquery.ld.open, needs ogquery \>=0.23.2 (ogquery#63), so in range. The genotype extra: never asked for on load, for Store Releases or for an LD Store (no pgenlib import); in reticulate’s automatic Python, the extra’s packages from ogquery’s metadata (pgenlib, threadpoolctl) the ones the running Python does not already satisfy declared with py_require() as new requirements, recorded once a Genotype Store opens (tested in a real managed Python, first, after a Store Release and after py_require(‘threadpoolctl’), with OPENGWASR_TEST_MANAGED_PYTHON=true); in a Python the user chose, ogquery’s GenotypeExtraMissing is opengwasr_local_unavailable, need genotype_extra, with e\$install. The refusal text is shown, not run, in the vignette (local-genotype-extra-shell is a shell chunk) | partly run |
| Two LD kinds at once (`ld` with `bfile` or `plink`) refused (opengwasr_ld_resource_mixed); an `ld` that is no LD resource refused (opengwasr_argument) | Local | \#59 (replaced the interim `ld_store =` / `geno_store =` refusals with `ld =`) | yes | not shown |
| og_local(inherit = src, …): keep Store Releases and swap the PLINK Reference, or drop gwas for LD-only | Local | epic \#2 (existing); \#53 story 34 | yes | runs † |
| og_local(inherit = src, ld = \<path\>) | Local | \#59 | yes | runs † |
| og_ld_resource(): the API Source’s registry entry (ld_id, label, kind, ancestry, t_far, t_far_by_chromosome, t_partner, near/far reach) | API | \#58 | yes | runs |
| og_ld_resource() on a Local Source: its PLINK Reference (path, plink_bin, plink_version) or NULL | Local | existing (epic \#2) | yes | runs † |
| og_ld_resource() on a Local LD Store / Genotype Store (kind, path, t_far, t_far_by_chromosome) | Local | \#59, \#60 | yes: path, label, kind (ld_store or genotype_store), ancestry, t_far, t_far_by_chromosome (a Genotype Store’s each chromosome’s own: MT’s differs in the fixture), t_partner, near_bp, far_bp, ld_id NA | runs † |

## Catalogue and metadata

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| og_analyses(src, ids): Analyses by canonical id, in order, repeats kept | API | epic \#1 (existing) | yes | runs |
| og_analyses(src, ids) | Local | epic \#2 (existing) | yes | prose only |
| og_analyses(src): the whole catalogue, page by page | API | epic \#1 (existing) | yes | runs |
| og_analyses(src): every Analysis of the Store Releases held | Local | epic \#2 (existing) | yes | runs † |
| Legacy OpenGWAS ids translated (requested_id; successor warning; unknown, ambiguous, retired errors) | API | epic \#1 (existing) | yes | partly run |
| Legacy ids refused, pointing to og_analyses(og_api(), ids) | Local | epic \#2 (existing) | yes | runs † |
| Pinning Store Releases (`releases =`); several Releases of one GWAS Store never guessed | API | epic \#1 (existing) | yes | runs |
| Pinning (`releases =` a GWAS Store id or a pin it holds); a Release not held refused | Local | epic \#2 (existing) | yes | runs † |
| New catalogue columns typed, in the Local Source’s names and order (completion/observed MAF floors, completion_n_below_floor_total, n_loci_5e8, n_unclumped_5e8); NA where unknown | API | \#57 | yes: The API sends no n_hits_5e8, n_hits_5e6 or n_hits_5e4: a Local Source’s alone (known difference). | runs |
| New analyses.tsv columns typed | Local | \#57 | yes | runs † |
| Catalogue’s own columns (status, listed, trait_class, …) NA on a Local Source | Local | \#32 ruling (existing) | yes | not shown |

## Associations and identity

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| Association rows in CPRA (cpra, chromosome, position, ref, alt, rsid), beta/z/eaf for ALT | API | \#55 | yes | partly run |
| Association rows in CPRA, effects for ALT | Local | \#55 | yes | runs † |
| og_associations() by CPRA; a REF/ALT-swapped CPRA never answered by its swap | API | \#55 | yes | runs |
| og_associations() by CPRA | Local | \#55 | yes | runs † |
| By rsID: every CPRA it names; unresolvable rsIDs are Variant Misses | API | \#55, \#56 | yes | runs |
| By rsID | Local | \#55, \#56 | yes | runs † |
| CPRAs and rsIDs mixed in one call | API | \#55 | yes | runs |
| CPRAs and rsIDs mixed in one call | Local | \#55 | yes | runs † |
| Merged rsID answered through its current one, with a classed message | API | \#56 | yes | runs |
| Merged rsID alias message | Local | \#56 | yes | runs † |
| Variant Misses (5 reasons) kept out of rows; one counted warning (opengwasr_variant_misses); og_misses() -\> identifier, reason, store_id, release_id | API | \#56 | yes | partly run |
| Variant Misses and og_misses() | Local | \#56 | yes | runs † |
| og_misses() on a changed data frame warns stale and returns NULL | API + Local | \#56 | yes | runs |
| Identity errors as classed errors (opengwasr_identity_malformed, opengwasr_cpra_not_normal, opengwasr_sample_size_missing) | API | \#56 | partial: refused as the API’s generic invalid_query; distinct codes and missing sample size wait ogdb-api#311 | shown, not run |
| Identity errors as classed errors | Local | \#56 | yes: the conditions carry what ogquery 0.20 names: `e\$identifier` on identity errors, `e\$ids` (as \<store_id\>:\<analysis_id\>) on opengwasr_sample_size_missing | shown, not run |
| observed_only = TRUE drops Imputed Associations | API | epic \#1 (existing) | yes | partly run |
| observed_only = TRUE | Local | epic \#2 (existing) | yes | not shown |
| r2_pred and effective_n on every row, before association_status, NA unless Imputed | API | \#57 | yes: the real API, on ogquery 0.16, states effective_n from the Analysis’s sample_size; ogquery 0.19 uses the completion’s completion_reference_n (a Local Source gives that; the API follows at ogdb-api#316). On the dev Data API (ogdb-api a2eedc11, ogquery 0.16.0, 25 Dec) the API Source multiplies r2_pred by the Analysis’s sample size and a Local Source by the completion’s reference N; they agree where the two are equal, as for the recorded CAD rows (opengwasr#imputed-associations). Also differing until then: at a threshold at the float32 edge 0.16 keeps an Association 0.19 drops (contract:b 1:619020:A:G, 1.2441921024124357e-15), and 0.16 refuses bundle 9’s Hybrid releases that 0.19 reads | runs |
| r2_pred and effective_n | Local | \#57 | yes: effective_n is r2_pred x the completion’s completion_reference_n, not sample_size (ogquery 0.19, ogquery#66; \#81). Known limitation: ogquery 0.19’s phewas() and range_phewas() take no Analysis selection, so an unrequested Analysis with no reference N refuses a query for another (test-local-misses.R; ogquery#76) | runs † |
| effect_unit, effect_type and effect_exposure on every Association row, and one message (opengwasr_effects_differ) when an answer mixes scales, units or effect types; no row is left out | API + Local | after ogquery#92 (<https://github.com/opengwas/ogquery/pull/92>) | yes: the labels come from the Analysis’s metadata: the Data API’s catalogue, or a Store Release’s analyses.tsv. NA until the catalogue served and the Store Releases carry them. The vignette’s chunks stay off until a recording has them | shown, not run |
| original_units = TRUE rescales per-SD continuous Analyses; refused otherwise (opengwasr_original_units_unavailable) | API | epic \#1 (existing) | yes | partly run |
| original_units = TRUE | Local | epic \#2 (existing) | yes | not shown |
| n, sample_size_kind, ncase, ncontrol on every row | API | epic \#1 (existing) | yes | runs |
| n, sample_size_kind, ncase, ncontrol | Local | epic \#2 (existing) | yes: n is the stored per-variant N where the release keeps one (ogquery 0.19). Decided by the owner, 21 December (#81): ogquery’s n_basis is not an Association column on either Source for now | runs † |
| Row order: the API’s row_key (GWAS Store, Release, Analysis, genome order by ogquery genome_key), whatever the Job split | API | \#55 | yes | prose only |
| Row order by ogquery genome_key | Local | \#55 | yes | prose only |
| Same rows from both Sources: the parity golden set (58 queries: catalogue, lookups, associations, top hits, stored and on-the-fly Clumps, PheWAS, range, misses, rho, subsets, and the LD verbs on an LD Store) | API + Local | epic \#2 (existing); \#55; LD \#59; stored Clumps \#61 | yes: the LD verbs’ 14 golden queries (#59) answer through ogquery.ld.operations, as ogdb-api would; the clumped top hits (#61) through ogquery.clumped (ogquery 0.23, ogquery#84), stored or with the LD Store, which ogdb-api calls and whose parity table holds it to ogdb-api b1cd167. tophits-stored-clumps-strict-kb follows ogquery.clumped (stored leads at a stricter threshold with the recorded kb), where ogdb-api b1cd167 defers to LD until ogdb-api#320. No golden query for a release recorded at 10,000 kb: every bundled release records 8,000 kb (test-local-stored-clumps.R covers it on an edited copy) | shown, not run |
| og_alid() and the canonical-ALID check removed | API + Local | \#55 | yes: asserted by an exports test: og_alid is not exported | prose only |

## Top hits and clumping

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| og_tophits(clump = FALSE): unclumped top hits, strongest first | API | epic \#1 (existing); \#55 | yes | runs |
| og_tophits(clump = FALSE) | Local | epic \#2 (existing); \#55 | yes | runs † |
| threshold tiers (5e-8/5e-6/5e-4, looser refused), limit per Analysis with opengwasr_truncated warning | API | epic \#1 (existing) | yes | runs |
| threshold and limit | Local | epic \#2 (existing); \#55 | yes | runs † |
| Clumped on the fly on the server where stored Clumps don’t answer (Source’s ld or each Assigned Ancestry’s default; r2/kb sent only when given) | API | \#58 | yes | runs |
| Unassigned or unserved ancestry refused (opengwasr_ld_unmatched; API 422 ld_ancestry_unserved with e\$analyses and Source ld advice) | API | \#58; \#72 (ld_ancestry_unserved) | yes | runs |
| Clumped top hits are refused when pinned Store Releases overlap on an Analysis (opengwasr_clump_pins_overlap; waits on ogdb-api#315) | API | \#61 | yes | shown, not run |
| Stored Clumps by default (`clump: {}`), mixed per-Analysis jobs, recorded-window matching; provenance says stored/computed | API | \#61 | yes: the vignette chunks stay off until ogdb-api#320: on the served OGS-00011 (25 Dec) the API’s per-Analysis clump metadata names the stored Clumps’ LD resource by its registry label (clump_ld panukb-EUR-X-k15-cpra), where ogquery.clumped gives the name the Store Release records (Pan-UKB-EUR); opengwasr reports what each gives. Leads, counts and r2 agree | shown, not run |
| Stored Clumps with no LD resource (ogquery.clumped’s plan: r2/kb unset or recorded, 10,000 kb as recorded before opengwasdb#566; a stricter threshold reads the 5e-8 tier, with or without the recorded kb) | Local | \#61 | yes | runs † |
| Clumped via PLINK Reference (top hits fetched unclumped, matched by rsID, PLINK clumps; r2/kb required) | Local | epic \#2 (existing) | yes: an rsID match also needs the CPRA row’s REF/ALT to be the marker’s A1/A2, either order, else the row is left out as absent (rsID-only variants match by rsID alone; test-plink.R:411, :443; \#87); the rows of an rsID on more than one .bim marker are left out, with a warning, before PLINK runs (opengwasr_plink_duplicate_rsid, rsids, count; test-plink.R:455; ld#plink-reference; \#87) | runs † |
| og_clump() of rsid + pval (or z) with no cpra column, on an LD Store: rsIDs resolved to CPRAs like og_ld_matrix()’s, scored &#124;z&#124; (z wins) else -log10(pval); the rows of an rsID naming several CPRAs left out with a warning (opengwasr_clump_rsid_ambiguous, rsids, count; a cpra column keeps them); a repeated rsid keeps its strongest row (opengwasr_clump_duplicates) | API, Local | \#96 | yes: Owner’s decision (24 Dec): ambiguous rows are dropped with a warning, not chosen by MAF (the Data API has no frequency lookup); \#96. An LD-only Local Source with an LD Store refuses rsID-only data (opengwasr_gwas_store_required). The API path is tested on the fake with rsIDs added to its variant table; not yet recorded against the dev Data API | runs † |
| og_clump() of rsid + pval (or z) with no cpra column, on a PLINK Reference: rows go to PLINK by rsID, with no Store Release needed (an LD-only Local Source will do); with only `pval`, PLINK is given the p-values themselves (the smallest per marker) and breaks ties as `plink2 --clump` does | Local | \#96 | yes | runs † |
| PLINK clumping without r2 and kb refused (opengwasr_plink_settings_required) | Local | existing (epic \#2) | yes | runs † |
| Clumped on the fly via a local LD Store (non-default r2/kb, another LD resource than the recorded, or an Analysis not clumped); its limits refused (opengwasr_ld_refusal) | Local | \#59, \#61 | yes | runs † |
| Clumped on the fly via a local Genotype Store | Local | \#60, \#61 | yes: ogquery.clumped plans and reads it, as for an LD Store (#61); the golden query geno-tophits-on-the-fly agrees with the API Source | prose only |
| Refusal of the Analyses stored Clumps don’t answer when the Source has no LD resource (the API’s opengwasr_ld_ancestry_unserved and opengwasr_ld_resource_required, e\$analyses naming every Analysis of the request, before any read, offers clump = FALSE); a threshold no stored tier answers is opengwasr_unsupported_threshold, with or without an LD Store, judged from tier metadata (a Ragged release scans); one outside (0, 1) is opengwasr_invalid_request | Local | epic \#2 (existing); \#61 narrows it to unclumped Analyses | yes | runs † |
| Absent and ambiguous top hits dropped, with per-Analysis warning counts (opengwasr_clump_absent; imputed/not_clumped separate) | API + Local | \#58; \#61 (per-Analysis counts) | yes | prose only |
| Clumping provenance per Analysis (counts, resource, r2/kb and sources, stored/computed) plus clump_metadata, one entry per Analysis on both Sources | API + Local | \#58; stored vs computed \#61 | yes | shown, not run |
| PLINK clumping provenance (reference path, r2, kb, hits, absent, leads) | Local | existing (epic \#2) | yes | runs † |

## PheWAS, range and variant lookups

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| og_phewas(): CPRA/rsID PheWAS, threshold, analyses = NULL for all, limit warning | API | epic \#1 (existing); \#55 | yes | runs |
| og_phewas() | Local | epic \#2 (existing); \#55 | yes | runs † |
| og_range(): an Analysis’s Associations in a window; \>10 Mb x \>10 Analyses split | API | epic \#1 (existing); \#55 | yes | runs |
| og_range() | Local | epic \#2 (existing); \#55 | yes | runs † |
| og_variants_rsid(): every CPRA an rsID names; misses and aliases reported | API | epic \#1 (existing); \#55, \#56 | yes | partly run |
| og_variants_rsid() | Local | epic \#2 (existing); \#55, \#56 | yes | runs † |
| og_variants_chrpos(): every CPRA at a position | API | epic \#1 (existing); \#55 | yes | runs † |
| og_variants_chrpos(); chromosome spelt as ogquery normalises it | Local | epic \#2 (existing); \#55 | yes | runs † |

## Rho and Indexed Variant Subsets

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| og_rho(src, store): the Rho Matrix named by Analysis id, n_null in provenance; no Rho refused (opengwasr_rho_unavailable) | API | \#62 | yes | partly run |
| og_rho() through ogquery (Dense, Hybrid’s Dense Component; Ragged refused) | Local | \#62 | yes | runs † |
| og_variant_subset(src, analyses, subset): Associations at an Indexed Variant Subset | Local | \#63 | yes | runs † |
| Subset the release doesn’t index refused, naming the ones it does (opengwasr_indexed_subset_unavailable) | Local | \#63 | yes | runs † |
| og_variant_subset() on the API Source: rows as the API sends them (beta, pval NA; refusal as opengwasr_indexed_subset_unavailable) | API | \#63 | yes | shown, not run |
| og_statistics(data): fills missing beta and pval from z and se (ogquery association_statistics; pval to a relative 1e-12) | Any data frame | \#63 (owner decision 19 Dec) | yes | shown, not run |

## LD

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| og_ld_stores(): the LD Resource Registry (ld_id, label, kind, ancestry, t_far, t_far_by_chromosome, t_partner, near_bp, far_bp, format_version, default) | API | \#58 | yes | runs |
| og_ld_stores() refused (opengwasr_local_unsupported) | Local | not planned (refusal) | yes | not shown |
| og_ld_matrix(): CPRA-named, r for ALT, input order kept, NA for pairs not held, absent variants warned, \>500 split | API | \#58 (supersedes \#40) | yes | runs |
| og_ld_matrix(fill =): the API’s fill for every pair not held | API | \#58 | yes | runs |
| og_ld_matrix() via PLINK Reference (named rsid_A1_A2, r for A1; fill has nothing to fill) | Local | existing (epic \#2) | yes: an rsID match also needs the CPRA row’s REF/ALT to be the marker’s A1/A2, either order, else the row is left out as absent (rsID-only variants match by rsID alone; test-plink.R:411, :443; \#87); the rows of an rsID on more than one .bim marker are left out, with a warning, before PLINK runs (opengwasr_plink_duplicate_rsid, rsids, count; test-plink.R:455; ld#plink-reference; \#87) | runs † |
| og_ld_matrix() via a local LD Store | Local | \#59 | yes: answered by ogquery.ld.operations (ogquery 0.22, ogquery#80), the Data API’s own rules; with and without Store Releases; the matrix is sized on the variants held, so absent ones cost nothing | runs † |
| og_ld_matrix() via a local Genotype Store | Local | \#60 | yes: answered by ogquery.ld.operations, as for an LD Store, LD computed from the genotypes; with and without Store Releases; MT included | runs |
| og_ld_proxies(): query, proxy, r, r2, distance, strongest first | API | \#58 | yes | runs |
| og_ld_proxies() refused on a PLINK Reference / a Local Source with no LD Store | Local | not planned for PLINK | yes | prose only |
| og_ld_proxies() via a local LD Store | Local | \#59 | yes: answered by ogquery.ld.operations (ogquery 0.22, ogquery#80), the Data API’s own rules; with and without Store Releases; r2 left out is the proxies default, 0.8, as on the API Source, not t_far | runs † |
| og_ld_proxies() via a local Genotype Store | Local | \#60 | yes: answered by ogquery.ld.operations, as for an LD Store, LD computed from the genotypes; with and without Store Releases; MT included | runs |
| og_ld_reflookup(): one row per variant asked, present or not | API | \#58 | yes | runs |
| og_ld_reflookup() refused on a PLINK Reference / a Local Source with no LD Store | Local | not planned for PLINK | yes | prose only |
| og_ld_reflookup() via a local LD Store | Local | \#59 | yes: answered by ogquery.ld.operations (ogquery 0.22, ogquery#80), the Data API’s own rules; with and without Store Releases | runs † |
| og_ld_reflookup() via a local Genotype Store | Local | \#60 | yes: answered by ogquery.ld.operations, as for an LD Store, LD computed from the genotypes; with and without Store Releases; MT included | runs |
| og_clump(): clump data you have, by_analysis, per-ancestry LD, defaults left to the resource, r2_source/kb_source provenance | API | \#58; \#72 (setting sources) | yes | runs |
| og_clump(og_api(), \<rows from a Local Source\>): local Associations clumped with the API’s LD | API | epic \#2 story 8 (existing) | untested: og_clump() takes any data frame, but no test feeds it Local Source rows | shown, not run |
| og_clump() via PLINK Reference (r2/kb required, ranked by &#124;z&#124;, one PLINK run per Analysis) | Local | existing (epic \#2) | yes: an rsID match also needs the CPRA row’s REF/ALT to be the marker’s A1/A2, either order, else the row is left out as absent (rsID-only variants match by rsID alone; test-plink.R:411, :443; \#87); the rows of an rsID on more than one .bim marker are left out, with a warning, before PLINK runs (opengwasr_plink_duplicate_rsid, rsids, count; test-plink.R:455; ld#plink-reference; \#87) | runs † |
| og_clump(og_local(bfile =), og_tophits(og_api(), …)): API top hits clumped with PLINK | API + Local | existing (epic \#2) | yes: an rsID match also needs the CPRA row’s REF/ALT to be the marker’s A1/A2, either order, else the row is left out as absent (rsID-only variants match by rsID alone; test-plink.R:411, :443; \#87); the rows of an rsID on more than one .bim marker are left out, with a warning, before PLINK runs (opengwasr_plink_duplicate_rsid, rsids, count; test-plink.R:455; ld#plink-reference; \#87) | runs † |
| og_clump() via a local LD Store | Local | \#59 | yes: answered by ogquery.ld.operations (ogquery 0.22, ogquery#80), the Data API’s own rules; with and without Store Releases. Each LD verb on a Local Source is one request (no API Job caps), and its answer is matched to the variants given through the CPRA ogquery reads each as. Known difference: a missing score is null on the API and None locally, refused as invalid_request by the API’s body model and as invalid_query by ogquery (ogdb-api#318) | runs † |
| og_clump() via a local Genotype Store (per-chromosome t_far) | Local | \#60 | yes: one request, r2 left out (None): ogquery gives each chromosome its own t_far (ogquery#60); nothing split by chromosome in R. clump_r2 is each lead’s chromosome’s, provenance r2_by_chromosome | runs |
| PLINK LD-only Source: CPRAs without an rsid column refused (opengwasr_gwas_store_required, e\$forms) | Local | existing (epic \#2) | yes | runs † |
| PLINK LD not PC-adjusted: one warning per reference per session (opengwasr_plink_unadjusted) | Local | existing (epic \#2) | yes | prose only |
| PLINK binary discovery and version check (genetics.binaRies, plink, plink2; 1.9 / 2) | Local | existing (#41) | yes | prose only |
| No LD resource on a Local Source: og_ld_matrix()/og_clump() refused (opengwasr_ld_resource_required) | Local | existing (epic \#2) | yes | prose only |

## LD limits

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| Refusals as opengwasr_ld_refusal with reason and limits: threshold_below_t_far, threshold_below_t_partner, window_over_far, region_over_far, chromosome_not_held; also raised inside a Job | API | \#58 | yes | runs |
| Default r2 = each chromosome’s t_far; kb = min(8,000 kb, far_bp); r2_by_chromosome and setting sources reported | API | \#58; \#72 (setting sources) | yes | prose only |
| Limit refusals on a local LD Store, same classes as the API | Local | \#59 | yes: every ogquery RefusalReason is opengwasr_ld_refusal with reason and the store’s facts (chromosome_not_held and par_variant_on_y included, as the API sends them); validate’s InputError is opengwasr_invalid_query; a refusal while answering is also opengwasr_job_failed. Mapped once, local_ld_refuse() | runs † |
| A damaged local LD Store (a lost or truncated chunk) refused with a classed condition, naming the store and advising a fresh download | Local | ogquery#83 (<https://github.com/opengwas/ogquery/issues/83>) | no: known limitation, upstream: such a store opens, and its first read of the damaged chunk raises ogquery’s own Python error (ValueError, or a checksum RuntimeError), passed on unclassed. test-local-ld-store.R pins today’s behaviour; opengwasr maps the error once ogquery classes it | not shown |
| Limit refusals and per-chromosome default r2 on a local Genotype Store | Local | \#60 | yes: an r2 below one chromosome’s t_far is ogquery’s refusal, opengwasr_ld_refusal with that chromosome and its own t_far (local_ld_refuse()); golden query geno-clump-below-mt-t-far agrees with the API Source | runs |

## Your own data

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| og_cpra(data, chr, pos, a1, a2, ref) through the Data API’s /api/align: batched under stated limits, order kept, a failed batch fails the call, digest attached, refused when response digests are missing or inconsistent | API | \#65 | yes | shown, not run |
| og_cpra(…, genome = \<Byte Genome\>) offline through ogquery align | Offline (Python) | \#64 | yes | runs † |
| og_cpra(): same answers through the API and offline on one shared table | API + Offline | \#64, \#65 | yes | not shown |
| og_cpra(): unaligned rows kept with a status and one counted warning (opengwasr_cpra_unaligned); sequence digest in og_provenance() | API + Offline | \#64, \#65 | yes | partly run † |
| og_cpra() refuses data that already has cpra/ref/alt/effect_is_alt/status (opengwasr_cpra_column_clash) | API + Offline | \#64 | yes | runs † |
| og_cpra() with a missing position | API + Offline | \#64 | partial: offline (ogquery 0.20; \#84) the row is kept with status position_missing and no CPRA, as missing chr/a1/a2 are (test-cpra.R:208). Through the API a missing position is refused before any request, opengwasr_argument (test-cpra.R:143, :150), because the API runs ogquery 0.16, which has no position_missing (ogdb-api#316); a missing chr/a1/a2 still fails the whole API call, opengwasr_invalid_request (test-cpra.R:129; ogdb-api#312) | prose only |
| og_flip(data, flip, beta, z, eaf, a1, a2): re-sign where flip is TRUE; NA untouched; NULL column skipped | Any data frame | \#64 | yes | partly run † |
| Aligned table joined to a Store Release’s Associations by cpra | Local | \#64 | yes | runs † |
| og_byte_genome(fasta, path): a Byte Genome from a GRCh38 FASTA | Offline (Python) | \#70 | yes: ogquery’s write_byte_genome_from_fasta (0.24, ogquery#62); no FASTA parsing in R. check_assembly = TRUE as ogquery’s; FALSE for a part of GRCh38 or a test sequence. Returns path invisibly with og_provenance()\$sequence_digest. RefusedFasta is opengwasr_byte_genome_refused (opengwasr_refusal), e\$reason ogquery’s (not_grch38, missing_contigs, repeated_contig, not_fasta); an existing path is opengwasr_argument | runs † |

## Jobs and large queries

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| Automatic splitting (100 Analyses / 10 GWAS Stores / 100,000 rows / variants per Job), at most max_in_flight at once, rows as unsplit | API | epic \#1 (existing) | yes | runs |
| Waiting: polling with back-off, progress display, one deadline per call (opengwasr_timeout) | API | epic \#1 (existing) | yes | runs |
| og_submit(), og_job_status(), og_job_result(): run Jobs yourself | API | epic \#1 (existing) | yes | runs |
| og_job_cancel() | API | epic \#1 (existing) | yes | runs |
| Interrupt leaves the Job running; rerunning reattaches (provenance `existing`) | API | epic \#1 (existing) | yes | runs |
| Busy API: 429/503 retried after Retry-After until the deadline (opengwasr_busy) | API | epic \#1 (existing) | yes | prose only |
| Expired result (410, opengwasr_result_expired) | API | epic \#1 (existing) | yes | prose only |
| Too-large request (413, opengwasr_request_too_large) never split; Jobs already submitted cancelled | API | epic \#1 (existing) | yes | shown, not run |
| Failed or untrustworthy Job (opengwasr_job_failed, opengwasr_job_invalid) | API | epic \#1 (existing) | yes | runs |
| og_submit() and og_job\_\*() refused on a Local Source (opengwasr_local_unsupported) | Local | epic \#2 (existing) | yes | not shown |

## Provenance

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| og_provenance(): call, Store Releases, Jobs, total/truncated, retrieved; prints “returned (truncated)”, and “of M matching” only when upstream counted more than it returned | API | epic \#1 (existing) | yes | runs |
| og_provenance(): a cut-off top-hits answer prints “returned (truncated)”, as on the API | Local | epic \#2 (existing) | yes | runs † |
| og_provenance() of a changed data frame warns (opengwasr_provenance_stale); none attached stops (opengwasr_no_provenance) | API + Local | epic \#1 (existing) | yes | runs |

## Status and account

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| og_status(): API ready, limits | API | epic \#1 (existing) | yes | runs |
| og_user(): account, allowance, token expiry through the Gateway | API | epic \#1 (existing); \#18 | yes | runs |
| og_status() / og_user() refused on a Local Source | Local | epic \#2 (existing) | yes | runs † |

## Errors and conditions

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| API errors classed from the API’s code, with the API’s message and fields; key redacted | API | epic \#1 (existing) | yes | runs |
| Every verb refuses a missing or foreign Source (opengwasr_source_required, opengwasr_argument) | API + Local | epic \#1 (existing) | yes | runs |

## Verification and downstream

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| Live verification: API vignette chunks recorded against a CPRA Data API; parity regenerated from deployed ogdb-api | API | \#66 | no: waits ogdb-api#221 (and \#217, \#252) | prose only |
| TwoSampleMR 0.8.0: CPRA SNP, ALT effects, LD-resource clumping defaults, r2_pred/effective_n carried | TwoSampleMR | \#67 | no: blocked by \#57 (API half), \#61; other repo | prose only |
| TwoSampleMR align_data() and harmonise_data() rsID-vs-CPRA refusal | TwoSampleMR | \#68 | no: blocked by \#67; other repo | prose only |
| TwoSampleMR repinned to \#53’s merge commit | TwoSampleMR | \#69 | no: blocked by \#66, \#68 | not shown |

## Testing

| Capability | Source | Planned | Built | Vignette |
|:---|:---|:---|:---|:---|
| og_fake_api() starts the installed fake Data API over a socket for downstream tests | API | \#89 | yes | runs |
