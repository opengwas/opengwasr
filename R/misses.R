# Variant Misses and merged-rsID aliases: what the Store Reader says about identifiers that named
# no row (ADR 0007, GLOSSARY "Variant Miss"). opengwasr reports them; it never retries, and never
# makes a miss a row. The reasons are ogquery's own (`MISS_REASONS`); R adds none.
#
# One owner, two inputs. A Local Source reads them from ogquery's `Associations.misses` and `.aliases`
# (local_diagnostics(), attached to each local request's answer); the API Source from the Job's
# `metadata` (api_diagnostics(), ogdb-api#251: `misses` and `aliases`, each at most 1,000, with
# `misses_total` and `aliases_total`). Both give collect_diagnostics() and report_diagnostics() the same
# frames. The misses of a call ride beside its provenance, in the attribute `og_misses`, with the
# fingerprint of the rows they describe (attach_misses()).

#' Variant Misses of a query's result
#'
#' `og_misses(x)` lists the identifiers a query asked for that named no variant, and why. A Variant
#' Miss is never a row: a missing variant isn't a Missing Association. The Store Reader gives each
#' miss one reason:
#'
#' * `swapped_alleles`: a CPRA with REF and ALT the wrong way round. It is never answered by its
#'   swap, whose effects would be for the other allele.
#' * `position_absent`: a CPRA, not swapped, at a position where the Store Release holds no variant.
#' * `cpra_absent`: a CPRA, not swapped, at a position where it holds a variant with other alleles.
#' * `indel_absent`: an indel the Store Release doesn't hold.
#' * `rsid_absent`: an rsID the Store Release doesn't hold.
#'
#' A call that had misses also warns once, with class `opengwasr_variant_misses` and the counts by
#' reason in `w$counts`. Like [og_provenance()], `og_misses()` describes the rows a query function
#' returned, so read it before you combine or subset the data frame.
#'
#' Both Sources report them: a Local Source from the Store Reader, the API Source from the Data API's Job.
#' The Data API sends at most 1,000 misses a Job. When it had more, the warning says so (`w$omitted`: at
#' least how many it didn't send), as does the attribute `omitted` of `og_misses()`; the counts by reason are
#' of the misses sent only. When a Job mixed your CPRAs with ones opengwasr expanded from an rsID, the cut can't be
#' split between them: `w$truncated` and the attribute `truncated` say there may be more, with no number.
#'
#' @param x A data frame returned by a query function such as [og_associations()].
#' @return A data frame with `identifier` (as the Store Reader spells it: an rsID in lower case), `reason`, and the `store_id` and
#'   `release_id` of the Store Release that missed it, in the order you asked; no rows when there
#'   were none; its attribute `omitted`, when the Data API had misses it didn't send, is at least how many, and `truncated` is `TRUE` when there may be more (see above).
#'   As [og_provenance()] does, it stops (class `opengwasr_no_provenance`) for a data
#'   frame that carries none, and warns (class `opengwasr_provenance_stale`) and returns `NULL` for
#'   one whose rows have changed.
#' @examples
#' \dontrun{
#' found <- og_associations(src, c("rs1421085", "16:53767042:T:C"), "OGS-00011:GCST003116")
#' og_misses(found)
#' }
#' @export
og_misses <- function(x) {
  # Refuses a frame with no provenance, and warns and gives NULL for one whose rows have changed.
  if (is.null(og_provenance(x))) return(NULL)
  kept <- attr(x, "og_misses", exact = TRUE)
  if (!is.null(kept) && !identical(kept$fingerprint, provenance_fingerprint(x))) {
    warn_provenance_stale()
    return(NULL)
  }
  kept$misses %||% empty_misses()
}

empty_misses <- function() {
  data.frame(identifier = character(), reason = character(), store_id = character(),
             release_id = character(), stringsAsFactors = FALSE)
}

empty_aliases <- function() data.frame(identifier = character(), rsid = character(), stringsAsFactors = FALSE)

# What the Data API says of the identifiers a Job was asked for (its `metadata`, ogdb-api#251): `misses`
# and `aliases` as the frames a Local Source gives, and how many of `misses_total` and `aliases_total` it
# didn't send (it keeps 1,000 of each): `omitted`, `aliases_omitted`. NULL for a Job whose endpoint reports
# none (range, top hits, ...). A miss's `cpra` (the spelling it names, for a swap) isn't kept: the reasons
# and identifiers are the API's own.
api_diagnostics <- function(metadata) {
  if (is.null(metadata$misses) && is.null(metadata$aliases)) return(NULL)
  text <- function(rows, field) vapply(rows, function(r) as.character(r[[field]] %||% NA_character_), "")
  misses <- metadata$misses
  aliases <- metadata$aliases
  list(misses = data.frame(identifier = text(misses, "identifier"), reason = text(misses, "reason"),
                           store_id = text(misses, "store_id"), release_id = text(misses, "release_id"),
                           stringsAsFactors = FALSE),
       aliases = data.frame(identifier = text(aliases, "identifier"), rsid = text(aliases, "rsid"),
                            stringsAsFactors = FALSE),
       omitted = max(0L, as.integer(metadata$misses_total %||% 0L) - length(misses)),
       aliases_omitted = max(0L, as.integer(metadata$aliases_total %||% 0L) - length(aliases)))
}

# What ogquery's read of one Store Release says about the identifiers: `misses` and `aliases` as
# data frames, stamped with the Store Release's `store_id` (ogquery's own are per `release_id`).
local_diagnostics <- function(record, store_id) {
  misses <- lapply(record$misses, function(m) c(m$identifier, m$reason, m$release_id))
  aliases <- lapply(record$aliases, function(a) c(a$identifier, a$rsid))
  frame <- function(x, names) {
    if (length(x) == 0) return(NULL)
    stats::setNames(as.data.frame(do.call(rbind, x), stringsAsFactors = FALSE), names)
  }
  misses <- frame(misses, c("identifier", "reason", "release_id"))
  if (!is.null(misses)) misses$store_id <- rep(store_id, nrow(misses))
  list(misses = misses[c("identifier", "reason", "store_id", "release_id")],
       aliases = frame(aliases, c("identifier", "rsid")))
}

# Every miss and alias the requests of a call reported, each once, in the order the variants were
# given (a query split into several requests asks the same variants of each Analysis part), then the
# order of the Store Releases the requests named (`releases`; the Data API sorts its own by Store, a Local
# Source reads them as named). Every one counts but the misses of CPRAs opengwasr expanded from an rsID
# (`expanded`) that the user didn't also give: those are opengwasr's own lookups, not the user's miss. Nothing
# is matched by spelling: the Data API names an identifier as it canonicalises it (`chr1:799999:c:t` is
# `1:799999:C:T`), and that is what is reported.
# `requests` are the requests `results` answer, in the same order. What a Job's cap left out (`omitted`) is
# the user's only when every identifier the Job asked is the user's: a Job asking only expanded CPRAs says
# nothing of them, and a Job that mixes the two can't say how many of the unsent misses were the user's, so
# the call is `truncated` instead of given a number that might be too big.
collect_diagnostics <- function(results, kinds, releases = NULL, requests = NULL, expanded = character()) {
  read <- if (length(releases) > 0) release_names(releases) else character()
  internal <- setdiff(expanded, kinds$given)
  gather <- function(field, empty) {
    all <- unique(bind_frames(lapply(results, function(r) r$diagnostics[[field]])))
    if (is.null(all)) return(empty)
    all <- all[!all$identifier %in% internal, , drop = FALSE]
    if (nrow(all) == 0) return(empty)
    where <- if (!is.null(all$store_id)) match(paste0(all$store_id, "/", all$release_id), read) else rep(0L, nrow(all))
    all <- all[order(match(all$identifier, kinds$given), where), , drop = FALSE]
    rownames(all) <- NULL
    all
  }
  # Whose each Job's identifiers are: "user" (all given), "internal" (none given) or "mixed".
  whose <- vapply(seq_along(results), function(i) {
    if (is.null(requests)) return("user")
    asked <- unlist(requests[[i]]$body[c("variants", "variant", "rsids", "positions")])
    if (all(asked %in% kinds$given)) "user" else if (any(asked %in% kinds$given)) "mixed" else "internal"
  }, "")
  # How many the Data API didn't send: at least the most any one Job of the user's left out (the Jobs of a
  # call may ask the same identifiers, so their counts aren't added).
  left_out <- function(field) max(0L, unlist(lapply(results[whose == "user"], function(r) r$diagnostics[[field]])))
  cut_mixed <- function(field) any(unlist(lapply(results[whose == "mixed"], function(r) r$diagnostics[[field]])) > 0)
  list(misses = gather("misses", empty_misses()), aliases = gather("aliases", empty_aliases()),
       omitted = left_out("omitted"), aliases_omitted = left_out("aliases_omitted"),
       truncated = cut_mixed("omitted"), aliases_truncated = cut_mixed("aliases_omitted"))
}

# A call's diagnostics, together: those of its rsID lookup (`resolved`) and of its requests.
join_diagnostics <- function(kinds, ...) {
  parts <- list(...)
  pick <- function(field) {
    found <- unique(bind_frames(lapply(parts, function(d) if (nrow(d[[field]]) > 0) d[[field]])))
    if (is.null(found)) return(parts[[1]][[field]])
    found <- found[order(match(found$identifier, kinds$given)), , drop = FALSE]
    rownames(found) <- NULL
    found
  }
  most <- function(field) max(0L, unlist(lapply(parts, `[[`, field)))
  some <- function(field) any(unlist(lapply(parts, `[[`, field)))
  list(misses = pick("misses"), aliases = pick("aliases"), omitted = most("omitted"),
       aliases_omitted = most("aliases_omitted"), truncated = some("truncated"),
       aliases_truncated = some("aliases_truncated"))
}

# Report a call's diagnostics, as the user's call (`call`): one counted warning of the misses, and one
# message of the aliases. Returns the misses, to attach.
report_diagnostics <- function(found, call) {
  misses <- found$misses
  omitted <- found$omitted %||% 0L
  truncated <- isTRUE(found$truncated)
  if (nrow(misses) > 0 || omitted > 0 || truncated) warn_variant_misses(misses, call, omitted, truncated)
  aliases_omitted <- found$aliases_omitted %||% 0L
  if (nrow(found$aliases) > 0 || aliases_omitted > 0) inform_rsid_aliases(found$aliases, call, aliases_omitted)
  if (omitted > 0) attr(misses, "omitted") <- omitted
  if (truncated) attr(misses, "truncated") <- TRUE
  misses
}

warn_variant_misses <- function(misses, call, omitted = 0L, truncated = FALSE) {
  reasons <- c("swapped_alleles", "indel_absent", "position_absent", "cpra_absent", "rsid_absent")
  # Counted once an identifier and reason, whatever the Store Releases: one that missed in two the same way counts once.
  once <- misses[!duplicated(misses[c("identifier", "reason")]), , drop = FALSE]
  counts <- table(factor(once$reason, levels = union(reasons, unique(once$reason))))
  counts <- counts[counts > 0]
  counts <- stats::setNames(as.integer(counts), names(counts))
  n <- sum(counts)
  head <- if (n > 0) {
    paste0(big_number(n), if (n == 1) " Variant Miss: " else " Variant Misses: ",
           paste0(counts, " `", names(counts), "`", collapse = ", "), ".")
  } else {
    "Variant Misses: the Data API sent none of them."
  }
  # The Data API keeps at most 1,000 misses a Job; it says how many there were (`misses_total`). The
  # counts are of those it sent: nothing is extrapolated.
  cut <- if (omitted > 0) {
    c(x = paste0("The Data API had at least ", big_number(omitted), " more Variant Misses than the ",
                 big_number(nrow(misses)), " it sent: the counts, and `og_misses()`, are of those it sent only."))
  }
  # A Job that mixed the user's CPRAs with ones opengwasr expanded had more misses than it sent, and which
  # were the user's can't be told: no number, only the fact.
  maybe <- if (truncated) {
    c(x = "The Data API had more Variant Misses than it sent for a request that also held CPRAs opengwasr expanded from an rsID, so there may be more of yours than these.")
  }
  if (n == 0 && omitted == 0) head <- "Variant Misses: the Data API sent none of yours, and it may have more."
  og_warn(c(head, cut, maybe, i = "`og_misses()` lists them."),
          class = "opengwasr_variant_misses", counts = counts, omitted = as.integer(omitted),
          truncated = truncated, call = call)
}

inform_rsid_aliases <- function(aliases, call, omitted = 0L) {
  text <- paste0(aliases$identifier, " was merged into ", aliases$rsid, ", and is answered by it.")
  if (omitted > 0) {
    text <- c(text, paste0("The Data API had at least ", big_number(omitted), " more merged rsIDs than it sent."))
  }
  rlang::inform(text, class = "opengwasr_rsid_alias", aliases = aliases[c("identifier", "rsid")])
}

# Attach a call's misses beside its provenance: with the fingerprint of the rows, so og_misses() can
# tell they are still the query's own.
attach_misses <- function(x, misses) {
  if (nrow(misses) > 0 || !is.null(attr(misses, "omitted")) || !is.null(attr(misses, "truncated"))) attr(x, "og_misses") <- list(misses = misses, fingerprint = provenance_fingerprint(x))
  x
}

# Collects local_diagnostics() of each Store Release a request reads, for the request's answer.
local_diagnostics_keeper <- function() {
  kept <- list()
  list(keep = function(record, store_id) kept[[length(kept) + 1]] <<- local_diagnostics(record, store_id),
       all = function() list(misses = bind_frames(lapply(kept, `[[`, "misses")),
                             aliases = bind_frames(lapply(kept, `[[`, "aliases"))))
}
