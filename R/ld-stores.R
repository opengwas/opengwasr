# The LD Resource Registry the API serves, and the one owner of choosing the LD a call uses.
#
# Each of the API's LD resources (an LD Store or a Genotype Store) holds the LD of one reference
# panel of one ancestry. Every LD operation (the matrix, proxies and reflookup, clumping in R/clump.R)
# names exactly one LD resource, and gets it from `choose_ld_store()`, which takes it from
# `ld_resource()`: the Source's LD resource, the only place LD is chosen (ADR 0006 and its
# clarifications of 25 November and 9 December 2026). Never write a second chooser.

#' List the LD Resource Registry
#'
#' `og_ld_stores()` lists the API's LD resources, the LD Resource Registry, one row each: see
#' `vignette("ld")`.
#'
#' @param src A Source, from [og_api()].
#' @return A data frame: `ld_id` (the LD resource's `OGL-` id), `label` (its name in the registry,
#'   the API's `store`), `kind` (`"ld_store"` or `"genotype_store"`), `ancestry`, `t_far` (the Far
#'   Threshold of the autosomes), `t_far_by_chromosome` (a list column: each chromosome's Far
#'   Threshold, a numeric vector named by chromosome), `t_partner` (the smallest r² it holds at all),
#'   `near_bp`, `far_bp`, `format_version` and `default` (`TRUE` for each ancestry's default LD
#'   resource).
#' @examples
#' \dontrun{
#' og_ld_stores(og_api())
#' }
#' @export
og_ld_stores <- function(src) UseMethod("og_ld_stores")

#' @export
og_ld_stores.og_api_source <- function(src) {
  stores <- ld_stores(src)
  stores <- stores[ld_store_columns]
  rownames(stores) <- NULL
  stores
}

ld_store_columns <- c("ld_id", "label", "kind", "ancestry", "t_far", "t_far_by_chromosome", "t_partner", "near_bp",
                      "far_bp", "format_version", "default")

# GET /api/ld/stores as a data frame: og_ld_stores()'s columns, `label` being the API's `store`, and
# `ready` and `error` (a resource the API lists but couldn't open), which only the chooser reads.
ld_stores <- function(src, call = rlang::caller_env()) {
  rows <- api_perform(src, "api/ld/stores", call = call)$stores
  value <- function(name, type, row) {
    x <- row[[name]]
    if (is.null(x) || length(x) != 1) vector(type, 1)[NA] else as.vector(x, type)
  }
  column <- function(name, type) vapply(rows, function(row) value(name, type, row), vector(type, 1))
  stores <- data.frame(ld_id = column("ld_id", "character"), label = column("store", "character"),
                       kind = column("kind", "character"), ancestry = column("ancestry", "character"),
                       t_far = column("t_far", "numeric"), t_partner = column("t_partner", "numeric"),
                       near_bp = column("near_bp", "numeric"), far_bp = column("far_bp", "numeric"),
                       format_version = column("format_version", "character"), default = column("default", "logical"),
                       ready = column("ready", "logical") %in% TRUE, error = column("error", "character"),
                       stringsAsFactors = FALSE)
  stores$t_far_by_chromosome <- lapply(rows, function(row) {
    by <- row$t_far_by_chromosome
    if (length(by) == 0) stats::setNames(numeric(), character()) else vapply(by, as.numeric, 0)
  })
  stores
}

#' The LD resource a Source carries
#'
#' `og_ld_resource()` returns the LD resource a Source carries (ADR 0006; see `vignette("ld")`,
#' "The Source's LD resource"): the one every verb that needs LD uses. Packages built on opengwasr,
#' such as TwoSampleMR, read it to honour the Source's LD resource.
#'
#' For an API Source with an LD resource, it reads the LD Resource Registry ([og_ld_stores()]), and
#' an `ld` that names nothing in it is refused, as the LD verbs refuse it (class
#' `opengwasr_ld_unmatched`, with the registry in `ld_stores`).
#'
#' @param src A Source, from [og_api()] or [og_local()].
#' @return For an API Source, a list: `ld` (as given to `og_api(ld = )`), then the LD resource's
#'   registry entry, as [og_ld_stores()] gives it: `ld_id`, `label`, `kind`, `ancestry`, `t_far`,
#'   `t_far_by_chromosome` (named by chromosome), `t_partner`, `near_bp` and `far_bp`. For an ancestry
#'   code, the entry is that ancestry's default. For a Local Source, its PLINK Reference, from
#'   `og_local(bfile = , plink = )`: an `og_plink_reference`, a list of `path` (absolute, with forward
#'   slashes on every platform), `plink_bin` (the binary's absolute path) and `plink_version` (as
#'   PLINK reports it, such as `"1.90b6.21"` or `"2.0.0-b.1.4"`). `NULL` when the Source carries none:
#'   the API Source then matches each Analysis's Assigned Ancestry, and a Local Source refuses
#'   anything that needs LD. Anything that isn't a Source is refused as every query function refuses
#'   it (class `opengwasr_source_required` for `NULL`, else `opengwasr_argument`).
#' @examples
#' \dontrun{
#' og_ld_resource(og_api())                    # NULL
#' og_ld_resource(og_api(ld = "EUR"))$ld_id    # EUR's default LD resource
#' }
#' @export
og_ld_resource <- function(src) {
  if (!is_source(src)) check_source(src)
  if (inherits(src, "og_local_source") || is.null(src$ld)) return(src$ld)
  call <- rlang::current_env()
  store <- choose_from(src, src$ld, NULL, call)$store
  c(list(ld = src$ld), as.list(store[setdiff(ld_resource_fields, "t_far_by_chromosome")]),
    list(t_far_by_chromosome = store$t_far_by_chromosome[[1]]))[c("ld", ld_resource_fields)]
}

ld_resource_fields <- c("ld_id", "label", "kind", "ancestry", "t_far", "t_far_by_chromosome", "t_partner", "near_bp", "far_bp")

is_source <- function(x) inherits(x, c("og_api_source", "og_local_source"))

#' Which LD resource answers this call (ADR 0006), and where it came from: the Source's own
#' (`og_api(ld = )`, `og_local(bfile = )`; `from = "source"`), else none (`"ancestry"`), which on the
#' API Source means each Analysis's Assigned Ancestry chooses its LD resource (choose_ld_store()).
#' A Local Source with none is refused: it never reads the API's LD. The LD engine, clumping and
#' choose_ld_store() call it. `clumping`: the refusal also offers `clump = FALSE`.
#' @return `list(ld, from)`.
#' @noRd
ld_resource <- function(src, call = rlang::caller_env(), clumping = FALSE) {
  own <- src$ld
  from <- if (!is.null(own)) "source" else "ancestry"
  if (from == "ancestry" && inherits(src, "og_local_source")) {
    og_abort(c(if (clumping) {
                 paste0("A Local Source with no LD resource can't clump: Store Releases have no stored Clumps yet, ",
                        "so they would be computed, which needs LD.")
               } else {
                 "This needs LD, and this Local Source has no LD resource."
               },
               local_ld_forms,
               if (clumping) c(i = "Or pass `clump = FALSE` for every top hit, unclumped.")),
             class = "opengwasr_ld_resource_required", refusal = TRUE,
             forms = c("ld", "bfile", "api_two_step"), clump_false = clumping, call = call)
  }
  list(ld = own, from = from)
}

# The LD a Local Source can use, as a refusal names them (`forms`: "ld", "bfile", "api_two_step";
# vignette("local-source"), "Clumping and LD").
local_ld_forms <- c(
  i = "Give the Source a downloaded LD Store: `og_local(inherit = src, ld = \"<path>\")` keeps its Store Releases.",
  i = "Or a PLINK Reference: `og_local(inherit = src, bfile = \"<prefix>\")`, and `plink =` names the PLINK binary if it isn't found.",
  i = "Or, for the API's LD Stores, clump in two steps on the API Source: `og_clump(og_api(), og_tophits(src, ids, clump = FALSE))`."
)

# An LD resource whose kind opengwasr can't use yet (ADR 0006): refused, saying so, rather than left
# out of the interface. A Local Source's are also `opengwasr_local_unsupported`. `resource`: the kind
# ("ld_store", "geno_store"); `forms`: what the advice names, if it names them.
ld_resource_unavailable <- function(message, advice, resource, local = FALSE, forms = NULL, call = rlang::caller_env()) {
  og_abort(c(message, advice),
           class = c("opengwasr_ld_resource_unavailable", if (local) "opengwasr_local_unsupported"),
           refusal = TRUE, resource = resource, forms = forms, call = call)
}

# Kept: an R argument's type. One `OGL-` id, registry label or ancestry code, as `og_api(ld = )`
# takes it; which exist is the registry's to say.
is_ld_value <- function(x) is.character(x) && length(x) == 1 && !is.na(x) && nzchar(x)

#' Choose the one LD resource an LD operation uses, from the Source's LD resource (ld_resource()).
#'
#' @param src The Source. Its LD resource is a PLINK Reference (`choice = "user"`; `store` is then
#'   `list(label = <its path>)` and `plink` the reference), an `OGL-` id or registry label (`"user"`),
#'   an ancestry code (that ancestry's default: `"ancestry_default"`), or `NULL` (matched from
#'   `ancestries`, that ancestry's default: `"matched"`).
#' @param ancestries `NULL` when the operation has no Analyses behind its variants, else a character
#'   vector of the Assigned Ancestry of each Analysis (`NA` for Unassigned), named by Analysis id.
#'   Only read when the Source has no LD resource.
#' @return `list(store, choice, from, request)` (and `plink` for a PLINK Reference): `store` is the LD
#'   resource's row of the registry (ld_stores(), one-row data frame), `choice` is how it was chosen,
#'   `from` where the LD came from (ld_resource()), and `request` how a Job names it to the API: its
#'   `store`, the `ld` as given, or its `ancestry` (ld_models.py `LDStoreChoice`), so that which
#'   resource an ancestry's default is stays the API's to say.
#'
#' Refuses with `opengwasr_ld_unmatched` (a refusal, with the registry in `e$ld_stores`) when `ld`
#' names nothing in the registry, or the Source has no LD resource and no single ancestry follows
#' from `ancestries`: none given, an Unassigned Analysis, or several ancestries. Kept: the registry is
#' needed anyway to tell an id or label (`store`) from an ancestry code (`ancestry`), and the API
#' would refuse an unknown one only after the rsIDs were resolved.
#' @noRd
choose_ld_store <- function(src, ancestries = NULL, call = rlang::caller_env()) {
  resource <- ld_resource(src, call)
  chosen <- choose_from(src, resource$ld, ancestries, call)
  chosen$from <- resource$from  # where the LD came from: "source" or "ancestry"
  chosen
}

# An LD resource for each Analysis (`ancestry`: their Assigned Ancestries, NA for Unassigned, named
# by Analysis id), as clumping each on its own needs (og_tophits(clump = TRUE), og_clump()): the
# Source's LD resource for all, else the one matching each Analysis's Assigned Ancestry. Each is
# chosen once per ancestry, Unassigned first, so a refusal comes before anything else is chosen.
# Returns `groups` (the ancestry of each choice, or "source"), `chosen` (choose_ld_store() of
# each) and `of` (for each Analysis, which of `chosen` is its).
choose_ld_store_each <- function(src, ancestry, call = rlang::caller_env()) {
  resource <- ld_resource(src, call)
  group <- if (resource$from == "ancestry") unname(ancestry) else rep(resource$from, length(ancestry))
  groups <- unique(group)
  groups <- groups[order(!is.na(groups))]  # Unassigned first: refused before anything else is chosen
  chosen <- lapply(groups, function(g) choose_ld_store(src, ancestry[group %in% g], call))
  list(groups = groups, chosen = chosen, of = match(group, groups))
}

# choose_ld_store() once the LD resource is known (`ld`: a PLINK Reference, a Local Source's LD
# Store, an `OGL-` id, registry label or ancestry code, or NULL to match `ancestries`). A Local
# Source's is always a PLINK Reference or an LD Store (ld_resource() refused one with none), so
# everything after the first two branches is the API Source's.
choose_from <- function(src, ld, ancestries, call) {
  # A PLINK Reference is the user's own choice, read locally: no registry row, and no API call.
  # `store$label` is its path, which is what every result records as the LD used.
  if (is_plink_reference(ld)) {
    return(list(store = list(label = ld$path), choice = "user", plink = ld))
  }
  # So is a Local Source's LD Store (og_local(ld = )), which its requests don't name: the Source
  # carries one. `store` is it, as og_ld_resource() gives it (its `label` and `ld_id`, NA).
  if (is_local_ld_store(ld)) return(list(store = ld, choice = "user"))
  stores <- ld_stores(src, call)
  choices <- function() paste0("\"", sort(unique(stats::na.omit(stores$ancestry))), "\"", collapse = ", ")
  refuse <- function(what, ...) {
    og_abort(c(what, ..., i = paste0("Give the Source an LD resource, such as `og_api(inherit = src, ld = \"EUR\")`, from: ",
                                     choices(), " (see `og_ld_stores()`).")),
             class = "opengwasr_ld_unmatched", refusal = TRUE, ld_stores = stores[ld_store_columns], call = call)
  }
  not_ready <- function(row) {
    og_abort(c(paste0("LD resource ", row$label, " isn't ready, so it can't answer yet",
                      if (!is.na(row$error)) paste0(": ", row$error), "."),
               i = "Try again later, or choose another LD resource from `og_ld_stores()`."),
             class = "opengwasr_ld_not_ready", refusal = TRUE, ld_stores = stores[ld_store_columns], call = call)
  }
  # An ancestry's default: the API's `default`, which it gives a sole resource too.
  default_of <- function(code) {
    own <- stores[stores$ancestry %in% code, , drop = FALSE]
    if (nrow(own) > 0 && !any(own$ready)) not_ready(own[1, ])
    own[own$ready & own$default %in% TRUE, , drop = FALSE]
  }
  several <- function(code) {
    named <- stores$label[stores$ancestry %in% code & stores$ready]
    refuse(paste0("Several LD resources serve ancestry ", code, ", and none is its default."),
           i = paste0("Name one, by its `OGL-` id or label: ", paste0("\"", named, "\"", collapse = ", "), "."))
  }
  if (!is.null(ld)) {
    # An `OGL-` id or a label names one resource, sent as the API's `store` (which takes either).
    named <- stores[stores$ld_id %in% ld | stores$label %in% ld, , drop = FALSE]
    if (nrow(named) > 0) {
      if (!named$ready[[1]]) not_ready(named[1, ])
      return(list(store = named[1, ], choice = "user", request = list(store = ld)))
    }
    if (!ld %in% stores$ancestry) {
      refuse(paste0("The Source's `ld` = \"", ld, "\" is neither an LD resource's id or label nor an ancestry code."))
    }
    own <- default_of(ld)
    if (nrow(own) != 1) several(ld)
    return(list(store = own, choice = "ancestry_default", request = list(ancestry = ld)))
  }
  if (is.null(ancestries)) {
    refuse("Can't choose an LD resource: these variants come with no Analyses, so there is no Assigned Ancestry to match.")
  }
  unassigned <- is.na(ancestries)
  if (any(unassigned)) {
    who <- names(ancestries)[unassigned]
    refuse(paste0("Can't choose an LD resource for ", some_ids(who, 5), ": its ancestry is Unassigned."),
           i = "Its allele frequencies match no single ancestry confidently.")
  }
  if (length(unique(ancestries)) > 1) {
    by <- vapply(split(names(ancestries), ancestries), some_ids, "", n = 3)
    refuse("Can't choose one LD resource for these Analyses: their Assigned Ancestries differ.",
           stats::setNames(paste0(names(by), ": ", by), rep("*", length(by))))
  }
  code <- ancestries[[1]]
  own <- default_of(code)
  if (nrow(own) != 1) {
    if (sum(stores$ancestry %in% code & stores$ready) > 1) several(code)
    refuse(paste0("No LD resource serves ancestry ", code, "."))
  }
  list(store = own, choice = "matched", request = list(ancestry = unname(code)))
}

# The Assigned Ancestry of each Analysis in a data frame of Associations (its `id` column), named by
# Analysis id; `NA` for Unassigned. The Store Releases are the ones its rows came from, when it says.
associations_ancestries <- function(src, data, call = rlang::caller_env()) {
  ids <- unique(data$id)
  if (length(ids) == 0) return(NULL)
  releases <- if (all(c("store_id", "release_id") %in% names(data))) {
    unique(release_names(data$store_id, data$release_id))
  }
  info <- analyses_lookup(src, ids, resolve_releases(src, releases, call), call)
  stats::setNames(as.character(info$assigned_ancestry), info$id)
}
