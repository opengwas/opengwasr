# Clumping: one variant per independent signal, in an LD Store or a PLINK Reference: the Source's
# LD resource (ld_resource(), R/ld-stores.R).
#
# Two ways in, as ADR 0004's clarification note says. `og_tophits()` clumps on the server
# (`/api/tophits` with `clump`), one Job per Analysis, through one more contribution to the
# Association-query engine (`clump_contribution()`). `og_clump()` clumps data the user already has
# through `/api/ld/clump` on the LD query engine: each Analysis's rows on their own (one set per
# Analysis, one Job each), or all as one set. Both choose an LD resource per Analysis with
# `choose_ld_store_each()` (or one for the one set, `choose_ld_store()`), and name it. `og_tophits()`
# with no LD resource is the exception: it sends no selector, so the API (or ogquery, on a Local
# Source: R/local-clump.R) can read stored Clumps per Analysis and choose LD only for the rest. `r2`
# and `kb` are sent only when given, and the clumping columns and provenance report what the API
# says it used.

#' Clump Associations you already have
#'
#' `og_clump()` clumps a data frame of Associations, such as top hits fetched unclumped from another
#' Source, and returns the rows of the index variants (see `vignette("ld")`). By default it clumps
#' each Analysis's rows on their own, as [og_tophits()] does, so `og_clump(src, og_tophits(src, ids,
#' clump = FALSE, limit = 10000))` gives each Analysis the same index variants as `og_tophits(src,
#' ids)`. `by_analysis = FALSE` clumps all the rows as one set, such as the instruments of several
#' exposures together, so that their index variants compete.
#'
#' `data` needs `rsid` or `cpra` (or both), and `z` or `pval` (or both), as ieugwasr's `ld_clump()`
#' took `rsid` and `pval`. Variants are ranked by |z|, or, without `z`, by -log10(`pval`), the Data
#' API's documented alternative score; `z` wins when both are given. A `pval` outside (0, 1], or
#' missing, is refused, with class `opengwasr_argument`, naming the rows (`rows`); so is `data` with no
#' variant column or no score column, naming the columns that would do. A variant listed several
#' times in a set is ranked by its largest score, and every Association of an index variant in that
#' set is returned. Rows with an `rsid` and no `cpra` are one row to a variant instead: a repeated
#' `rsid` keeps its strongest row (of each Analysis, with `by_analysis`), with a message of class
#' `opengwasr_clump_duplicates` (`count`, `total`).
#'
#' On an LD Store, the rsIDs of rows with no `cpra` are resolved to CPRAs as [og_ld_matrix()]
#' resolves them, in the Source's Store Releases, so the Source needs some (an LD-only Local Source
#' refuses, with class `opengwasr_gwas_store_required`); an rsID no Store Release holds is left out,
#' with the absent. The rows of an rsID that names more than one CPRA (a multi-allelic site) are left
#' out, with one warning of class `opengwasr_clump_rsid_ambiguous` (`rsids`, `count`): give each row
#' its `cpra` to keep them, converted from your own data with [og_cpra()]. The
#' rows come back as given, with no `cpra` column added. On a PLINK Reference, rows with only an
#' `rsid` go to PLINK by rsID, with no Store Release needed; with only `pval`, PLINK is given the
#' p-values themselves, and breaks ties as it does for any file.
#'
#' Starting from the strongest,
#' each index variant absorbs every weaker variant within `kb` kilobases whose r² with it is above
#' `r2` (the rule `plink --clump` uses). Variants the LD Store doesn't hold can't be clumped: they
#' are left out, with a warning of class `opengwasr_ld_absent_variants` (one for each LD Store).
#'
#' Left out, `r2` and `kb` are the LD resource's own: each chromosome's Far Threshold (`t_far`), and
#' 8,000 kb or the resource's far reach (`far_bp`), whichever is less, which it can always answer
#' exactly; `clump_r2` and `clump_kb` say what was used. Given, they are sent as given, and a request
#' the LD resource can't answer exactly is refused by the API (`opengwasr_ld_refusal`, with `reason`
#' and the resource's limits: see `vignette("ld")`, "Limits are refused").
#'
#' The LD is the Source's LD resource. On the API Source that is its `ld` (`og_api(ld = )`), else,
#' for each Analysis, the default LD resource of its Assigned Ancestry, one Job per Analysis. An
#' Unassigned Analysis is refused, with class `opengwasr_ld_unmatched`, before any Job runs; so is
#' `data` with no `id` (one set, with no ancestry to match), and, with `by_analysis = FALSE`,
#' Analyses whose Assigned Ancestries differ. For other LD, pass another Source, such as
#' `og_api(inherit = src, ld = "EUR")`.
#'
#' On a Local Source, PLINK clumps on your machine with its PLINK Reference (`og_local(bfile = )`),
#' one run per Analysis. Its LD isn't adjusted for principal components, so the first call in a
#' session to read each PLINK Reference warns, with class `opengwasr_plink_unadjusted` (see
#' [og_local()]). `r2` and `kb` are required (there are no defaults to take, so without them it
#' stops, with class `opengwasr_plink_settings_required`). Each row is matched by rsID: its own, from
#' `data`'s `rsid` column if it has one, else its CPRA's, from the Source's Store Releases' variant
#' table; rows with no rsID match are left out, with a message (class `opengwasr_plink_unmatched`,
#' `count`, `total`: the distinct CPRA and rsID pairs). A CPRA row matched by rsID must also have the
#' marker's alleles (its REF and ALT are the marker's A1 and A2, in either order), or it is left out the same
#' way; a row with only an rsID matches by rsID alone. An rsID on more than one marker of the reference is
#' left out of the clumping, with a warning (class `opengwasr_plink_duplicate_rsid`, with the rsIDs in `rsids` and
#' their `count`): PLINK extracts by rsID, so keep the rsID on the intended marker, and rename or remove the competing markers (for example PLINK 2's `--rm-dup`, or an `--exclude` list). An
#' LD-only Local Source (`og_local(bfile = )` with no `gwas`) has nothing to look a CPRA up in, so
#' `data` without an `rsid` column is refused (class `opengwasr_gwas_store_required`, with the CPRAs
#' in `cpras`, and the ways round in `forms`: see [og_local()]). A Local Source with no LD resource
#' is refused (`opengwasr_ld_resource_required`). Provenance's `clump` names the reference's path as
#' `ld`, and `clump_ld` is the same path.
#'
#' @param src A Source, from [og_api()] or [og_local()], which carries the LD resource.
#' @param data A data frame of Associations, with `rsid` or `cpra`, and `z` or `pval`, and `id`: the
#'   Analysis of each row, by which the rows are clumped and the LD Store is matched to the Analysis's Assigned Ancestry.
#' @param r2 The r² above which a variant joins an index variant's clump; `NULL` for the LD
#'   resource's own, each chromosome's `t_far`. Required with a PLINK Reference.
#' @param kb The window, in kilobases; `NULL` for the LD resource's own, 8,000 kb or its far reach,
#'   whichever is less. Required with a PLINK Reference.
#' @param by_analysis `TRUE` (the default) clumps the rows of each Analysis (`id`) on their own;
#'   `FALSE` clumps all the rows as one set. Rows with no `id` column are one set either way.
#' @return The rows of `data` whose variant is an index variant of their set, in their order in
#'   `data`, with columns `clump_ld` (the LD resource's label), `clump_ld_choice`, `clump_r2` (the r²
#'   applied to the row's chromosome), `clump_kb` and `clump_size` (the variants the index variant
#'   stands for, itself included), and [og_provenance()] attached: `ld` and `ld_choice` (each LD
#'   resource used, and how they were chosen), `absent` and `clump`, one row per Analysis clumped
#'   (one, with `id` `NA`, for one set), whose `r2` is `NA` where it varies by chromosome and whose
#'   `clumps` is `"computed"`. `r2_by_chromosome` gives the varying values, `ld_id` identifies the
#'   resource, and `r2_source` and `kb_source` are `"user"` or `"default"`.
#' @examples
#' \dontrun{
#' src <- og_api()
#' ids <- c("OGS-00011:GCST90029007", "OGS-00011:GCST90002412")
#' top <- og_tophits(src, ids, clump = FALSE, limit = 10000)
#' each <- og_clump(src, top)                        # each Analysis on its own
#' joint <- og_clump(src, top, by_analysis = FALSE)  # all as one set
#' table(joint$id)
#' }
#' @export
og_clump <- function(src, data, r2 = NULL, kb = NULL, by_analysis = TRUE) UseMethod("og_clump")

#' @export
og_clump.og_api_source <- function(src, data, r2 = NULL, kb = NULL, by_analysis = TRUE) {
  check_clump_settings(r2, kb)
  check_plink_settings(ld_resource(src)$ld, r2, kb)
  # Kept: an R argument's type (the scores sent are |z|, or -log10 p).
  if (!rlang::is_bool(by_analysis)) {
    og_abort("`by_analysis` must be `TRUE` or `FALSE`.", class = "opengwasr_argument")
  }
  # `data` stays as given: the LD resource is chosen from, and provenance recorded for, every row.
  # Repeated rsIDs are cut down only in what is scored and returned (`active`).
  input <- clump_input(data, by_analysis)
  score <- input$score
  active <- input$active
  pval <- input$pval  # the p-values PLINK ranks by, where there is no `z`; else NULL
  ld_query(src, "api/ld/clump", data, list(
    # Each Analysis's rows a set, or all of them one; each set one Job.
    sets = if (by_analysis && !is.null(data[["id"]])) data[["id"]],
    # A data frame with an `rsid` and no `cpra` stands for its rsIDs' CPRAs.
    rsid_rows = TRUE,
    pieces = function(n, limits) list(seq_len(n)),
    # `cpra` is each row's CPRA, as ld_prepare() found it once: its own, else (rsID only) its rsID's.
    body = function(cpras, store, rows, cpra) {
      score <- unname(tapply(score[rows], cpra[rows], max)[cpras])
      # A missing score is null (None on a Local Source), never "NA" or NaN: refused before any
      # read on either Source, as invalid_query (ogdb-api#318).
      scores <- as.list(score)
      scores[is.na(score)] <- list(NULL)
      c(list(scores = scores), given_settings(r2, kb))
    },
    local = function(ctx) local_clump(data, score, pval, active, ctx, r2, kb),
    assemble = function(results, ctx) {
      # Each set's index variants: its rows of them, kept in `data`'s order, with the r² and window
      # its Job says it used (one Job per set).
      cpra <- ctx$row_cpra
      keep <- rep(FALSE, nrow(data))
      size <- rep(NA_integer_, nrow(data))
      set_of <- rep(NA_integer_, nrow(data))
      row_r2 <- rep(NA_real_, nrow(data))
      row_kb <- rep(NA_real_, nrow(data))
      for (k in seq_along(ctx$sets)) {
        set <- ctx$sets[[k]]
        answered <- result_rows(set$results)
        leads <- table(answered$lead)
        mine <- set$rows[cpra[set$rows] %in% names(leads) & active[set$rows]]
        used <- clump_used(set_metadata(set))
        keep[mine] <- TRUE
        size[mine] <- as.integer(leads[cpra[mine]])
        set_of[mine] <- k
        # The chromosome as the answer names it, as `r2_by_chromosome` does (`chrM` is `MT`).
        row_r2[mine] <- used_r2(used, answered$chromosome[match(cpra[mine], answered$cpra)])
        row_kb[mine] <- used$kb
      }
      sets <- ctx$sets[set_of[keep]]
      clump_rows(data, keep, vapply(sets, function(s) s$store$label, ""), vapply(sets, `[[`, "", "choice"),
                 row_r2[keep], row_kb[keep], size[keep])
    },
    provenance = function(results, ctx) {
      list(clump = bind_frames(lapply(ctx$sets, function(set) {
        used <- clump_used(set_metadata(set))
        leads <- length(unique(result_rows(set$results)$lead))
        summary <- clump_summary(set$id, set$store$label, set$choice, used$r2, used$kb,
                                 length(set$cpras), length(set$absent), leads)
        summary$ld_id <- set$store$ld_id %||% NA_character_
        summary$r2_by_chromosome <- list(used$r2_by_chromosome)
        summary$r2_source <- used$r2_source
        summary$kb_source <- used$kb_source
        summary
      })))
    }))
}

# What og_clump() takes in (ieugwasr's `ld_clump()` took `rsid` and `pval`): a data frame with
# `rsid` or `cpra` (or both) and `z` or `pval` (or both), and optionally `id`. Returns `data` as it
# will be clumped and `score`, one a row: |z| where `z` is given (it wins over `pval`: -log10 p
# loses precision below about 1e-308), else -log10(pval), the API's documented alternative score
# (ogdb-api ld_models.py "scores"). A frame with an `rsid` and no `cpra` has its repeated rsIDs cut
# to the strongest row of each (of each Analysis, when clumped by Analysis), with a message.
clump_input <- function(data, by_analysis, call = rlang::caller_env()) {
  if (!is.data.frame(data)) {
    og_abort("`data` must be a data frame of Associations, with `rsid` or `cpra`, and `z` or `pval`, columns.",
             class = "opengwasr_argument", call = call)
  }
  has_cpra <- is.character(data[["cpra"]])
  has_rsid <- is.character(data[["rsid"]])
  use_z <- is.numeric(data[["z"]])
  use_p <- !use_z && is.numeric(data[["pval"]])
  if (!has_cpra && !has_rsid) {
    og_abort(c("`data` has no variants to clump: it needs a `cpra` or an `rsid` column.",
               i = "`cpra` (`chromosome:position:REF:ALT`) works with every LD resource; `rsid` alone works with a PLINK Reference, or an LD Store whose Source has Store Releases."),
             class = "opengwasr_argument", call = call)
  }
  if (!use_z && !use_p) {
    og_abort(c("`data` has no scores to rank its variants by: it needs a `z` or a `pval` column.",
               i = "`z` ranks by |z|; `pval` by -log10(pval)."),
             class = "opengwasr_argument", call = call)
  }
  if (!has_cpra) {
    bad <- which(is.na(data[["rsid"]]) | !is_rsid(data[["rsid"]]))
    if (length(bad) > 0) {
      og_abort(c(paste0("`data$rsid` must hold rsIDs, such as `rs123`: rows ", some_ids(bad, 10), " do not."),
                 i = "Add a `cpra` column to clump variants that have no rsID."),
               class = "opengwasr_argument", rows = bad, call = call)
    }
  }
  if (use_p) {
    bad <- which(is.na(data[["pval"]]) | !(data[["pval"]] > 0 & data[["pval"]] <= 1))
    if (length(bad) > 0) {
      og_abort(c(paste0("`data$pval` must be in (0, 1]: rows ", some_ids(bad, 10), " are not."),
                 i = "Rows with a missing or zero p-value can't be scored; give `z`, or remove them."),
               class = "opengwasr_argument", rows = bad, call = call)
    }
  }
  score <- if (use_z) abs(data[["z"]]) else -log10(data[["pval"]])
  pval <- if (use_p) data[["pval"]]
  active <- rep(TRUE, nrow(data))
  if (!has_cpra) {
    group <- if (by_analysis && !is.null(data[["id"]])) as.character(data[["id"]]) else rep("", nrow(data))
    key <- paste(group, tolower(data[["rsid"]]), sep = "\r")
    # The strongest row of each rsID, the first among equals; a missing score is the weakest.
    # By the values given (the smallest `pval`, the largest |z|), not by the log score, which can tie.
    strength <- if (use_z) -abs(data[["z"]]) else data[["pval"]]
    ranked <- order(strength, seq_along(score), na.last = TRUE)
    keep <- sort(ranked[!duplicated(key[ranked])])
    active[-keep] <- FALSE
    if (length(keep) < nrow(data)) {
      dropped <- nrow(data) - length(keep)
      rlang::inform(c(i = paste0(big_number(dropped), if (dropped == 1) " row" else " rows", " of ",
                                 big_number(nrow(data)), " repeated an rsID, so only the strongest row of each was clumped.")),
                    class = "opengwasr_clump_duplicates", count = dropped, total = nrow(data))
    }
  }
  list(score = score, pval = pval, active = active)
}

# A Local Source clumps with its PLINK Reference, its rsIDs looked up in its own Store Releases (an
# LD-only one has none to look in). The same method: the engine reads the call from the frame
# UseMethod() dispatched to.
#' @export
og_clump.og_local_source <- og_clump.og_api_source

# `og_clump()` over a PLINK Reference: each set's variants (each Analysis's, or all as one) matched by
# rsID, scored by their largest |z| in the set, and clumped by PLINK, one run per set; the rows of
# `data` of each set's index variants, as for an LD Store, with the same columns.
local_clump <- function(data, score, pval, active, ctx, r2, kb) {
  rsid <- ctx$row_rsid  # each row's, as ld_prepare_plink() matched it; NA: not in the reference
  keep <- rep(FALSE, nrow(data))
  size <- rep(NA_integer_, nrow(data))
  set_of <- rep(NA_integer_, nrow(data))
  summary <- vector("list", length(ctx$sets))
  for (k in seq_along(ctx$sets)) {
    set <- ctx$sets[[k]]
    at <- set$rows[!is.na(rsid[set$rows])]
    clumped <- plink_clump(ctx$plink, rsid[at], score[at], r2, kb, ctx$call, p = pval[at])
    lead <- rsid[at] %in% clumped$leads
    keep[at[lead]] <- TRUE
    size[at[lead]] <- clumped$size[lead]
    set_of[at[lead]] <- k
    # The variants asked of the set: by CPRA, else (rsID only) by rsID.
    key <- data[["cpra"]] %||% tolower(data[["rsid"]])
    asked <- unique(key[set$rows])
    summary[[k]] <- clump_summary(set$id, set$store$label, set$choice, r2, kb, length(asked),
                                  sum(!asked %in% key[at]), length(clumped$leads))
  }
  keep <- keep & active  # a repeated rsID's weaker rows are not returned
  list(value = clump_rows(data, keep, vapply(ctx$sets[set_of[keep]], function(s) s$store$label, ""),
                          vapply(ctx$sets[set_of[keep]], `[[`, "", "choice"), r2, kb, size[keep]),
       provenance = list(clump = bind_frames(summary)))
}

# The rows of `data` kept (`keep`), in its order, with the clumping columns of each kept row: its LD
# resource, how it was chosen, the r² and window applied to it, and its clump's `size`.
clump_rows <- function(data, keep, ld, choice, r2, kb, size) {
  out <- data[keep, , drop = FALSE]
  attr(out, "og_provenance") <- NULL
  rownames(out) <- NULL
  clump_columns(out, ld, choice, r2, kb, size)
}

# Kept: R argument types. Which `r2` and `kb` an LD Store can answer is the API's to say.
check_clump_settings <- function(r2, kb, call = rlang::caller_env()) {
  one_number <- function(x) is.null(x) || (is.numeric(x) && length(x) == 1 && !is.na(x))
  if (!one_number(r2)) og_abort("`r2` must be one number, or `NULL`.", class = "opengwasr_argument", call = call)
  if (!one_number(kb)) og_abort("`kb` must be one number, or `NULL`.", class = "opengwasr_argument", call = call)
}

# The Job's metadata of a set of og_clump() (one Job a set), or NULL when it had no variants to ask.
set_metadata <- function(set) if (length(set$results) > 0) set$results[[1]]$job$metadata

# The r² and window a request sends: only those the user gave, so the API applies its own defaults
# to the rest (ADR 0006, clarification of 9 December 2026).
given_settings <- function(r2, kb) Filter(Negate(is.null), list(r2 = r2, kb = kb))

# The r² and window an API clumping says it used (ld_operations.py `ld_clump`, stored_clumps.py
# `analysis_report`): `r2`, one value or `NA` where it varies by chromosome; `r2_by_chromosome`, the
# chromosomes' own where the API lists them; and `kb`. `metadata` is a Job's, or its report of one
# Analysis; NULL (no Job ran) gives NA.
clump_used <- function(metadata) {
  number <- function(x) if (is.numeric(x) && length(x) == 1) as.numeric(x) else NA_real_
  by <- metadata$r2_by_chromosome
  list(r2 = number(metadata$r2), kb = number(metadata$kb),
       r2_by_chromosome = if (length(by) > 0) vapply(by, number, 0) else stats::setNames(numeric(), character()),
       r2_source = metadata$r2_source %||% NA_character_, kb_source = metadata$kb_source %||% NA_character_)
}

# The r² applied to rows on `chromosome`s: the chromosome's own, where the API lists it, else its one.
used_r2 <- function(used, chromosome) {
  by <- used$r2_by_chromosome[as.character(chromosome)]
  ifelse(is.na(by), used$r2, by)
}

# The clumping provenance columns, after the Association columns (vignette: Clumping provenance).
clump_columns <- function(rows, ld, choice, r2, kb, size) {
  n <- nrow(rows)
  rows$clump_size <- NULL
  rows$clump_source <- NULL  # read into clump_ld_choice and provenance, not a public result column
  rows$clump_ld <- rep_len(as.character(ld), n)
  rows$clump_ld_choice <- rep_len(as.character(choice), n)
  rows$clump_r2 <- rep_len(as.numeric(r2), n)
  rows$clump_kb <- rep_len(as.numeric(kb), n)
  rows$clump_size <- as.integer(size)
  rows
}

# `og_provenance(x)$clump`: one row per Analysis clumped (one, with `id` NA, for one set). `clumps`
# says how the Clumps were made (ADR 0006): "computed" on the fly, as og_clump() and PLINK always
# clump; stored Clumps, "stored", come from the API's per-Analysis reports (api_clump_summary()).
clump_summary <- function(id, ld, choice, r2, kb, hits, absent, leads, clumps = "computed") {
  data.frame(id = id, ld = ld, ld_choice = choice, r2 = r2, kb = kb, hits = as.numeric(hits),
             absent = as.numeric(absent), leads = as.numeric(leads), clumps = clumps, stringsAsFactors = FALSE)
}

# The API merges the per-Analysis clumping reports of pinned Store Releases that hold one Analysis,
# keeping the first's settings (ogdb-api#315), so a clump of such an Analysis can't say which release's
# Clumps it is. Refused before any Job runs; unclumped top hits are unaffected.
refuse_overlapping_pins <- function(src, info, releases, call) {
  if (is.null(info) || length(releases) < 2) return(invisible())
  stores <- vapply(releases, `[[`, "", "store_id")
  ids <- unique(info$id)
  overlapping <- character()
  for (store in unique(stores[duplicated(stores)])) {
    wanted <- ids[startsWith(ids, paste0(store, ":"))]
    held <- lapply(releases[stores == store], function(release) {
      resp <- api_perform(src, "api/gwasinfo", body = list(id = as.list(wanted), releases = list(release)),
                          simplify = TRUE, call = call)
      canonical_ids(analyses_frame(resp$analyses))
    })
    # An Analysis held by any two of the pins overlaps, not only by all of them.
    counts <- table(unlist(held))
    overlapping <- c(overlapping, names(counts)[counts > 1])
  }
  overlapping <- unique(overlapping)
  if (length(overlapping) == 0) return(invisible())
  names_of <- vapply(releases, function(r) paste0(r$store_id, "/", r$release_id), "")
  og_abort(
    c(paste0(some_ids(overlapping, length(overlapping), quote = "`"), if (length(overlapping) == 1) " is" else " are",
             " held by more than one of the Store Releases you pinned, and the API can't clump it for each release."),
      i = "Query each release separately, one `releases` at a time. This waits on ogdb-api#315."),
    class = c("opengwasr_clump_pins_overlap", "opengwasr_refusal"), analyses = overlapping,
    releases = names_of[stores %in% stores[duplicated(stores)]], call = call
  )
}

# The contribution (CONTRIBUTING.md) that clumps each Analysis's top hits on the server, one Job and
# one LD Store per Analysis: the Source's for all, or the one matching its Assigned Ancestry (an
# Unassigned one is refused first, before any Job runs). Its `finish` adds the clumping columns and provenance
# and warns about top hits the LD Store doesn't hold.
clump_contribution <- function(src, clump, info, call, releases = NULL) {
  if (inherits(src, "og_api_source")) refuse_overlapping_pins(src, info, releases, call)
  # The Source's LD resource; with none, each Analysis's Assigned Ancestry.
  resource <- ld_resource(src, call, clumping = TRUE)
  if (is_plink_reference(resource$ld)) {
    return(plink_clump_contribution(choose_ld_store(src, call = call), clump, info, call))
  }
  # With no LD resource, the API decides per Analysis whether its Store Release's stored Clumps
  # answer, and so does ogquery on a Local Source (R/local-clump.R). Naming an ancestry here would
  # suppress that path and would refuse an Unassigned Analysis whose stored Clumps could answer. The
  # API (ogquery) also owns the default settings.
  # A Local Source's LD Store: ogquery decides the same per Analysis, stored Clumps made with it or
  # clumping on the fly in it, the user's choice. A Local Source judges and plans the whole request
  # now, before any Job runs, as the API judges it at submission (local_clump_plan()).
  if (inherits(src, "og_local_source") && (resource$from == "ancestry" || is_local_ld_store(resource$ld))) {
    return(api_clump_contribution(clump, info, resource, choice = if (resource$from == "ancestry") "matched" else "user",
                                  planned = local_clump_plan(src, clump, info, call)))
  }
  if (resource$from == "ancestry") return(api_clump_contribution(clump, info, resource))
  ancestry <- stats::setNames(as.character(info$assigned_ancestry), info$id)
  # One LD Store per ancestry when matching, else one for all ("source").
  each <- tryCatch(choose_ld_store_each(src, ancestry, call),
                   opengwasr_ld_unmatched = function(e) {
                     advice <- c(i = "Or pass `clump = FALSE` for unclumped top hits.")
                     e$message <- paste0(e$message, "\n", rlang::format_error_bullets(advice))
                     rlang::cnd_signal(e)
                   })
  per <- data.frame(id = info$id, ld = NA_character_, ld_choice = NA_character_, stringsAsFactors = FALSE)
  request <- vector("list", nrow(per))  # how each Analysis's Job names its LD resource to the API
  for (k in seq_along(each$groups)) {
    members <- which(each$of == k)
    chosen <- each$chosen[[k]]
    per$ld[members] <- chosen$store$label
    per$ld_choice[members] <- chosen$choice
    request[members] <- list(chosen$request)
  }
  list(
    along = "scope",
    analyses_per_job = 1L,  # each Analysis in its own LD Store, so `limit` counts its index variants
    truncated = function(ids) truncated_message(analyses_who(ids), clump$limit, "index variants", clump$threshold),
    group = function(chunk) per$ld[[chunk[[1]]]],
    body = function(chunk) {
      if (length(chunk) != 1) {
        og_abort("Clumped top hits are one Analysis per Job. This is a bug in opengwasr.", class = "opengwasr_internal")
      }
      list(clump = c(request[[chunk]], given_settings(clump$r2, clump$kb)))
    },
    finish = function(rows, results, pieces, call) {
      at <- vapply(pieces, function(p) as.integer(p$scope[[1]]), 1L)
      # What each Job's one Analysis was clumped at, as the API reports it (`metadata.clump.analyses`).
      used <- lapply(seq_along(results), function(j) {
        reports <- results[[j]]$job$metadata$clump$analyses
        clump_used(reports[[per$id[at[[j]]]]] %||% (if (length(reports) == 1) reports[[1]]) %||% results[[j]]$job$metadata$clump)
      })
      records <- lapply(seq_along(results), function(j) {
        metadata <- results[[j]]$job$metadata$clump
        list(id = per$id[at[[j]]], report = metadata$analyses[[per$id[at[[j]]]]] %||%
               (if (length(metadata$analyses) == 1) metadata$analyses[[1]]) %||% metadata,
             metadata = metadata, store_id = info$store_id[[at[[j]]]], held_release = info$release_id[[at[[j]]]])
      })
      choices <- ifelse(vapply(records, function(record) record$report$source, "") == "stored",
                        "recorded", per$ld_choice[at])
      summary <- api_clump_summary(records, clump, choices = choices)
      summary <- summary[order(match(summary$id, per$id)), , drop = FALSE]
      rownames(summary) <- NULL
      warn_clump_absent(summary, call)
      by <- match(rows$id, per$id)
      job_of <- used[match(by, at)]
      r2 <- vapply(seq_len(nrow(rows)), function(i) used_r2(job_of[[i]], rows$chromosome[[i]]), 0)
      kb <- vapply(job_of, `[[`, 0, "kb")
      size <- rows$clump_size %||% integer()
      source <- rows$clump_source %||% rep("computed", nrow(rows))
      choice <- ifelse(source == "stored", "recorded", per$ld_choice[by])
      list(value = clump_columns(rows, per$ld[by], choice, r2, kb, size),
           provenance = list(clump = summary, clump_metadata = clump_job_metadata(results), ld_from = resource$from))
    }
  )
}

# The API Source with no LD resource, and a Local Source with none or with its LD Store: `clump`
# carries only settings the user gave (an empty JSON object by default). The API (ogquery, on a
# Local Source) matches stored Clumps and LD resources and reports each in metadata.clump.analyses.
# `choice` is how an Analysis clumped on the fly had its LD resource chosen: matched to its
# ancestry, or the Source's own (`"user"`). `planned`, on a Local Source, gives each Job's part of
# the request's plans (local_clump_plan()); its Jobs report each Analysis's `metadata.clump` apart
# (`clump_each`), as the API's Jobs of one Analysis each do.
api_clump_contribution <- function(clump, info, resource, choice = "matched", planned = NULL) {
  list(
    along = "scope",
    # The API caps candidate hits, not returned leads. With no catalogue hit-count bound available,
    # only one Analysis per Job is always within that cap when the individual request is answerable.
    # A Local Source has no such cap: ogquery reads a request's stored Clumps together.
    analyses_per_job = if (is.null(planned)) 1L,
    truncated = function(ids) truncated_message(analyses_who(ids), clump$limit, "index variants", clump$threshold),
    body = function(chunk) {
      settings <- given_settings(clump$r2, clump$kb)
      if (length(settings) == 0) settings <- structure(list(), names = character())
      c(list(clump = settings), if (!is.null(planned)) list(local_clump = planned(info[chunk, , drop = FALSE])))
    },
    finish = function(rows, results, pieces, call) {
      # Each Analysis's `metadata.clump`: its Job's on the API, its own on a Local Source.
      each <- if (is.null(planned)) {
        unlist(lapply(results, function(r) {
          metadata <- r$job$metadata$clump
          stats::setNames(rep(list(metadata), length(metadata$analyses)), names(metadata$analyses))
        }), recursive = FALSE)
      } else {
        unlist(lapply(results, function(r) r$job$metadata$clump_each), recursive = FALSE)
      }
      records <- lapply(info$id, function(id) {
        at <- match(id, info$id)
        list(id = id, report = each[[id]]$analyses[[id]], metadata = each[[id]],
             store_id = info$store_id[[at]], held_release = info$release_id[[at]])
      })
      summary <- api_clump_summary(records, clump, choices = choice)
      warn_clump_absent(summary, call)
      by <- clump_record_index(records, rows$id)
      used <- lapply(records[by], function(record) clump_used(record$report))
      r2 <- vapply(seq_len(nrow(rows)), function(i) used_r2(used[[i]], rows$chromosome[[i]]), 0)
      kb <- vapply(used, `[[`, 0, "kb")
      source <- rows$clump_source %||% vapply(records[by], function(record) record$report$source, "")
      choice <- ifelse(source == "stored", "recorded", choice)
      ld <- vapply(records[by], function(record) record$report$label %||% NA_character_, "")
      size <- rows$clump_size %||% integer()
      details <- if (is.null(planned)) clump_job_metadata(results) else lapply(unname(each[info$id]), clump_details)
      list(value = clump_columns(rows, ld, choice, r2, kb, size),
           provenance = list(clump = summary, clump_metadata = details, ld_from = resource$from))
    }
  )
}

# Each row's record, by one keyed lookup of its Analysis's id (which names its GWAS Store; one Store
# Release of it is pinned, overlapping pins being refused, so Store and Analysis name one report).
clump_record_index <- function(records, row_ids) {
  match(row_ids, vapply(records, function(record) record$id %||% NA_character_, ""))
}

# One row per Analysis of an API clumped top-hits result. Counts and settings are the API's
# per-Analysis reports; job-wide fields stay in clump_metadata rather than being misattributed.
api_clump_summary <- function(records, clump, choices = NULL) {
  value <- function(name, default = NA_real_) vapply(records, function(record) {
    x <- record$report[[name]]
    if (is.numeric(x) && length(x) == 1) as.numeric(x) else default
  }, 0)
  text <- function(name) vapply(records, function(record) record$report[[name]] %||% NA_character_, "")
  source <- text("source")
  ld_choice <- ifelse(source == "stored", "recorded",
                      if (is.null(choices)) "matched" else choices)
  by_chromosome <- lapply(records, function(record) clump_used(record$report)$r2_by_chromosome)
  field <- function(name) vapply(records, function(record) as.character(record[[name]] %||% NA_character_), "")
  out <- data.frame(id = vapply(records, `[[`, "", "id"), store_id = field("store_id"),
                    release_id = field("held_release"), ld = text("label"),
                    ld_choice = ld_choice,
                    r2 = ifelse(lengths(by_chromosome) > 0, NA_real_, value("r2")),
                    kb = value("kb"), hits = value("hits"), absent = value("absent"),
                    ambiguous = value("ambiguous"), leads = value("leads"), clumps = source,
                    imputed = value("imputed"), not_clumped = value("not_clumped"), ld_id = text("ld_id"),
                    r2_source = ifelse(source == "stored", "recorded", if (is.null(clump$r2)) "default" else "user"),
                    kb_source = ifelse(source == "stored", "recorded", vapply(records, function(record) {
                      record$metadata$kb_source %||% NA_character_
                    }, "")), stringsAsFactors = FALSE)
  out$r2_by_chromosome <- by_chromosome
  out
}

# Job-wide clumping metadata, beside (not repeated into) the per-Analysis provenance table.
clump_job_metadata <- function(results) lapply(results, function(r) clump_details(r$job$metadata$clump))

# What `clump_metadata` keeps of a `metadata.clump`.
clump_details <- function(metadata) {
  metadata[intersect(c("source", "kb_source", "kb_capped", "configurations", "stored"), names(metadata))]
}

# The r² and window, as given or used; NA: the LD resource's own (each chromosome's `t_far`, its
# default window).
clump_setting_text <- function(r2, kb) {
  r2 <- ifelse(is.na(r2), "r\u00b2 each chromosome's t_far", paste0("r\u00b2 ", signif(r2, 3)))
  kb <- ifelse(is.na(kb), "the LD resource's default window", paste0(vapply(kb, function(x) if (is.na(x)) "" else big_number(x), ""), " kb"))
  paste0(r2, " within ", kb)
}

# Top hits the LD Store doesn't hold can't be clumped: the API leaves them out, and counts them.
warn_clump_absent <- function(summary, call) {
  ambiguous <- summary$ambiguous %||% rep(0, nrow(summary))
  dropped <- summary$absent + ambiguous
  absent <- summary[!is.na(dropped) & dropped > 0, , drop = FALSE]
  if (nrow(absent) == 0) return(invisible())
  counts <- data.frame(id = absent$id, absent = absent$absent,
                       ambiguous = ambiguous[!is.na(dropped) & dropped > 0])
  n <- sum(counts$absent + counts$ambiguous)
  hits <- sum(absent$hits)
  big <- big_number
  message <- if (nrow(absent) == 1) {
    paste0(big(n), " of the ", big(hits), " top hits of ", absent$id, " are absent or ambiguous in LD resource ", absent$ld,
           ", so they can't be clumped and were left out.")
  } else {
    c(paste0(big(n), " of the ", big(hits), " top hits of ", nrow(absent),
             " Analyses are absent or ambiguous in their LD resources, so they can't be clumped and were left out."),
      i = "`og_provenance(x)$clump` gives the count for each Analysis.")
  }
  og_warn(message, class = "opengwasr_clump_absent", count = n, ids = absent$id, counts = counts, call = call)
}

# The provenance lines of a clumped result.
format_clump <- function(clump) {
  big <- big_number
  shown <- utils::head(clump, 5)
  one_set <- is.na(shown$id)
  lines <- paste0("\u2022 Clumped: ", ifelse(one_set, "one set", shown$id), " in ", shown$ld,
                  " (", shown$ld_choice, "), ", clump_setting_text(shown$r2, shown$kb), "; ",
                  big(shown$hits), ifelse(one_set, " variants, ", " top hits, "),
                  big(shown$absent + (shown$ambiguous %||% 0)), " absent or ambiguous, ",
                  big(shown$leads), " index variants, ",
                  shown$clumps %||% "computed")
  c(lines, if (nrow(clump) > 5) paste0("  ... and ", nrow(clump) - 5, " more Analyses: see `og_provenance(x)$clump`"))
}
