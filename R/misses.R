# Variant Misses and merged-rsID aliases: what the Store Reader says about identifiers that named
# no row (ADR 0007, GLOSSARY "Variant Miss"). opengwasr reports them; it never retries, and never
# makes a miss a row. The reasons are ogquery's own (`MISS_REASONS`); R adds none.
#
# A Local Source reads them from ogquery's `Associations.misses` and `.aliases` (local_diagnostics(),
# attached to each local request's answer). The API Source reports none until ogdb-api#251, so its
# og_misses() is an empty frame. The misses of a call ride beside its provenance, in the attribute
# `og_misses`, with the fingerprint of the rows they describe (attach_misses()).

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
#' A Local Source ([og_local()]) reports Variant Misses. The API Source reports none yet, so its
#' `og_misses()` is an empty data frame.
#'
#' @param x A data frame returned by a query function such as [og_associations()].
#' @return A data frame with `identifier` (as you gave it), `reason`, and the `store_id` and
#'   `release_id` of the Store Release that missed it, in the order you asked; no rows when there
#'   were none. Errors as [og_provenance()] does for a data frame that carries none, or whose rows
#'   have changed.
#' @examples
#' \dontrun{
#' found <- og_associations(src, c("rs1421085", "16:53767042:C:T"), "OGS-00011:GCST003116")
#' og_misses(found)
#' }
#' @export
og_misses <- function(x) {
  og_provenance(x)  # refuses a frame with none, and one whose rows are not the query's
  attr(x, "og_misses", exact = TRUE)$misses %||% empty_misses()
}

empty_misses <- function() {
  data.frame(identifier = character(), reason = character(), store_id = character(),
             release_id = character(), stringsAsFactors = FALSE)
}

empty_aliases <- function() data.frame(identifier = character(), rsid = character(), stringsAsFactors = FALSE)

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
# order the Store Releases were read.
collect_diagnostics <- function(results, given) {
  gather <- function(field, empty) {
    found <- Filter(Negate(is.null), lapply(results, function(r) r$diagnostics[[field]]))
    if (length(found) == 0) return(empty)
    all <- unique(bind_frames(found))
    all <- all[order(match(all$identifier, given)), , drop = FALSE]
    rownames(all) <- NULL
    all
  }
  list(misses = gather("misses", empty_misses()), aliases = gather("aliases", empty_aliases()))
}

# Report a call's diagnostics, as the user's call (`call`): one counted warning of the misses, and one
# message of the aliases. Returns the misses, to attach.
report_diagnostics <- function(found, call) {
  misses <- found$misses
  if (nrow(misses) > 0) warn_variant_misses(misses, call)
  if (nrow(found$aliases) > 0) inform_rsid_aliases(found$aliases, call)
  misses
}

warn_variant_misses <- function(misses, call) {
  reasons <- c("swapped_alleles", "indel_absent", "position_absent", "cpra_absent", "rsid_absent")
  # Counted once an identifier and reason, whatever the Store Releases: one that missed in two the same way counts once.
  once <- misses[!duplicated(misses[c("identifier", "reason")]), , drop = FALSE]
  counts <- table(factor(once$reason, levels = union(reasons, unique(once$reason))))
  counts <- counts[counts > 0]
  counts <- stats::setNames(as.integer(counts), names(counts))
  n <- sum(counts)
  og_warn(c(paste0(big_number(n), if (n == 1) " identifier named" else " identifiers named", " no variant: ",
                   paste0(counts, " `", names(counts), "`", collapse = ", "), "."),
            i = "`og_misses()` lists them."),
          class = "opengwasr_variant_misses", counts = counts, call = call)
}

inform_rsid_aliases <- function(aliases, call) {
  text <- paste0(aliases$identifier, " was merged into ", aliases$rsid, ", and is answered by it.")
  rlang::inform(text, class = "opengwasr_rsid_alias", aliases = aliases[c("identifier", "rsid")])
}

# Attach a call's misses beside its provenance: with the fingerprint of the rows, so og_misses() can
# tell they are still the query's own.
attach_misses <- function(x, misses) {
  if (nrow(misses) > 0) attr(x, "og_misses") <- list(misses = misses, fingerprint = provenance_fingerprint(x))
  x
}

# Collects local_diagnostics() of each Store Release a request reads, for the request's answer.
local_diagnostics_keeper <- function() {
  kept <- list()
  list(keep = function(record, store_id) kept[[length(kept) + 1]] <<- local_diagnostics(record, store_id),
       all = function() list(misses = bind_nonempty(lapply(kept, `[[`, "misses")),
                             aliases = bind_nonempty(lapply(kept, `[[`, "aliases"))))
}

bind_nonempty <- function(frames) {
  frames <- Filter(Negate(is.null), frames)
  if (length(frames) > 0) bind_frames(frames)
}
