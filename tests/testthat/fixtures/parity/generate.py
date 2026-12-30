"""The parity fixtures' expected answers: what the real Data API would return for each golden Job.

Run from the package root with a Python that has ogquery 0.25 or later 0.25, with its `genotype`
extra:

    python -I tests/testthat/fixtures/parity/generate.py

It reads the golden set (queries.json, beside this file), the example Store Releases bundled in
inst/stores (opengwasdb's Store Reader contract releases at format 0.4.0) and the example LD Store
and Genotype Store bundled in inst/ld (the contract world's, inst/ld/SOURCE), and writes answers.json
beside this file. test-parity.R serves those answers from the fake Data API
(`fake_world(parity = ...)` in fake-server.R) and compares them with what a Local Source returns
for the same calls.

This is a second implementation of the Data API's semantics. Its shape is ogdb-api's at
OGDB_API_COMMIT (ogdb-api main: ogdb_api/query_operations.py, planner.py,
ordering.py, top_hits.py, releases.py, resolve.py, schemas.py, jobs.py, main.py), with each step
citing the code it follows; its meaning is ogquery's: each Store Release is read through ogquery's
public API, whose `top_hits()` and `phewas()` make the threshold cuts and the ranking, and whose
`ogquery.clumped` (ogquery#84) answers clumped top hits as ogdb-api does: ogdb-api and a Local Source
call it, and its parity table holds it to ogdb-api's answers. It never calls opengwasr, so
agreement between the two means something.

The requests it answers (each golden query's `requests` in queries.json) were recorded once from
the requests opengwasr's API Source makes for the query, then reviewed by hand; this answers them
independently. When opengwasr's requests change, the fake answers the new ones with a 500 naming
them, and the recording is redone.

Where the bundled releases, ogdb-api's code and ogquery part, this follows ogquery, and the API's
code where ogquery has no say:
  * All six releases are of one GWAS Store, `contract`. The golden set reads three at a time, so,
    as helper-local.R does, each is read from a copy whose manifest names its own GWAS Store
    (STORE_IDS); nothing else in the copy changes.
  * A top-hits threshold looser than every stored tier: ogdb-api refuses it for every release
    (`_top_hit_tiers`); ogquery refuses it for a Dense or Hybrid release (UnstoredThresholdError)
    and scans a Ragged one. This follows ogquery.
  * Rows are ogquery's `resolve(..., include_variant_info=True)` rows, every field of them, with
    their Store Release (resolve.py `resolve_rows`, query_operations.py `_provenance`).
  * A number that isn't finite (a missing Association's z, an infinite SE) is written as null, as
    ogdb-api's ndjson.py `finite` writes it (opengwas/ogdb-api#193).

The LD Jobs (`/api/ld/*`) are answered as ogdb-api now answers them on ogquery 0.23, whose
`ogquery.ld.operations` (ogquery#80) holds the LD request rules the API and a Local Source share
(`ld_answer` below). The API's own steps around it follow ogdb-api at OGDB_API_COMMIT:
  * The one LD resource is the bundled LD Store, served as configured by OGDB_LD_STORES
    (ld_registry.py `_info`): `ld_id` null, `default` true, named by its directory (`store_name`).
    It is read from a link named after its reference panel, `store-reader-contract-EUR`, the name
    a Local Source gives it, as the releases are read from relabelled copies.
  * A request names it by `store` (`chosen` is `user`); the API's load limits (variant counts,
    main.py `submit_ld`) are left out: no golden request reaches them.
  * No golden LD Job fails in the worker: the reader's refusal of a key names the store's path,
    which differs between any two machines (test-parity.R, "Known differences").
  * The Genotype Store's golden queries (the source sets in queries.json's `genotype`) are answered
    as the LD Store's are, with the bundled Genotype Store as the API's one LD resource instead
    (#60): ogdb-api routes a Genotype Store as it routes an LD Store (ld_registry.py, its kind
    `"filesets" in provenance`), through the same `ogquery.ld.operations`, which computes its LD
    from the genotypes it pins and gives each chromosome its own `t_far`. It is read from a link
    named after its panel too, the name a Local Source gives it, beside a link to the genotypes it
    pins (`../genotypes/`). Their answers are written apart (answers.json's `genotype.answers`), as
    they answer requests the LD Store's sets make too, by the same name: the fake serves them over
    the others for those sets alone.
"""

from __future__ import annotations

import atexit
import csv
import dataclasses
import hashlib
import json
import math
import shutil
import sys
import tempfile
from pathlib import Path

import numpy as np

from ogquery.cpra import format_cpra
from ogquery.cpra_query import is_rsid, parse_cpra
from ogquery.identity import VariantNormalisationError, chromosome_sort_key, normalise_chromosome
from ogquery.release import open_release
from ogquery.stats import z_critical
from ogquery import clumped
from ogquery.top_hits import UnstoredThresholdError
from ogquery.version import __version__ as OGQUERY_VERSION
import ogquery.ld
import ogquery.ld.operations as ld_operations
from ogquery.ld.format.semantics import InputError as LDInputError, Refusal as LDRefusal, RefusalReason

# ogdb-api main. The diagnostics (`misses`, `aliases`), the rsID lookup's rows and `float32_values` follow
# query_operations.py at b1cd167 line by line; the golden answers made under the earlier stamp (a3553ac) did not change
# when regenerated under this one, so the other cited code agrees with b1cd167 on every golden query.
OGDB_API_COMMIT = "b1cd167"
# opengwasdb-stores, whose analysis_catalog builds the rows /api/gwasinfo serves.
CATALOG_COMMIT = "6dcf0841"

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
STORES = ROOT / "inst" / "stores"

# The Store Release behind each name queries.json uses, and the GWAS Store it is read as
# (helper-local.R's `example_layout` and `example_store_ids`).
LAYOUT = {"dense": "dense_c", "dense-obs": "dense_o", "ragged": "ragged_c", "ragged-obs": "ragged_o",
          "hyb": "hyb_o", "hyb-c": "hyb_c"}
STORE_IDS = {"dense": "contract", "dense-obs": "contract", "ragged": "contract-ragged",
             "ragged-obs": "contract-ragged", "hyb": "contract-hybrid", "hyb-c": "contract-hybrid"}

# schemas.py: CHROMOSOMES, the chromosomes a range may name (check_chromosome).
CHROMOSOMES = {str(n) for n in range(1, 23)} | {"X", "Y", "MT"}
# schemas.py (PheWAS and top hits).
MAX_LIMIT = 10_000
# query_operations.py: the widest range.
MAX_SPAN = 10_000_000


class Refusal(Exception):
    """An answer the API gives as an error: `status`, and the body main.py builds."""

    def __init__(self, status: int, code: str, message: str, **extra):
        super().__init__(message)
        self.status = status
        self.body = {"error": code, "message": message, **extra}


def invalid_query(message: str) -> Refusal:
    # main.py: a ValueError from validate_operation is 400 invalid_query.
    return Refusal(400, "invalid_query", message)


def malformed() -> Refusal:
    """A body its endpoint's model refuses: each operation's own path (main.py) takes the
    body as that model, so FastAPI validates it before submit_query, and its RequestValidationError
    is 400 invalid_request "Malformed request" (errors.py). The models' field limits and
    validators (schemas.py) are checked there, never in validate_operation."""
    return Refusal(400, "invalid_request", "Malformed request")


# Opened releases -------------------------------------------------------------------------------

class Release:
    """One Store Release as the API's registry holds it: identity, query facade, Analyses."""

    def __init__(self, path: Path):
        self.path = path
        self.handle = open_release(self.path)
        self.store_id = str(self.handle.manifest.store_id)
        self.release_id = str(self.handle.manifest.release_id)
        self.query = self.handle.query()
        self.analyses = self.query.analyses_table()

    def analysis_ids(self) -> list[str]:
        return [str(row["analysis_id"]) for _, row in sorted(self.analyses.items())]

    def analysis_index(self) -> dict[str, int]:
        return {str(row["analysis_id"]): int(index) for index, row in self.analyses.items()}


def relabelled(name: str, copies: Path) -> Path:
    """The release behind `name`, from a copy whose manifest names STORE_IDS[name] (helper-local.R
    `set_manifest_field`: one string field of manifest.json, edited in its text)."""
    source = STORES / LAYOUT[name]
    if STORE_IDS[name] == "contract":
        return source
    target = copies / name / LAYOUT[name]
    if not target.exists():
        shutil.copytree(source, target)
        manifest = target / "manifest.json"
        text = manifest.read_text(encoding="utf-8")
        line = '"store_id": "contract"'
        assert text.count(line) == 1, manifest
        manifest.write_text(text.replace(line, f'"store_id": "{STORE_IDS[name]}"'), encoding="utf-8")
    return target


RELEASES: dict[tuple[str, str], Release] = {}


def open_all() -> dict[str, Release]:
    copies = Path(tempfile.mkdtemp(prefix="opengwasr-parity-"))
    atexit.register(shutil.rmtree, copies, ignore_errors=True)
    named = {name: Release(relabelled(name, copies)) for name in LAYOUT}
    for release in named.values():
        RELEASES[(release.store_id, release.release_id)] = release
    global LD, LD_STORE_RESOURCE, GENOTYPE_RESOURCE
    LD_STORE_RESOURCE = LD = LDResource(copies, LD_STORE)
    GENOTYPE_RESOURCE = LDResource(copies / "genotype", GENOTYPE_STORE)
    return named


def select(body) -> list[Release]:
    """The releases a Job reads, in the order asked: registry.py (`select`), which
    planner.py calls for explicit `releases`, as opengwasr always sends them."""
    selected = []
    for item in body["releases"]:
        identity = (item["store_id"], item["release_id"])
        if identity not in RELEASES:
            raise Refusal(404, "release_not_found", f"unknown release: {identity[0]}/{identity[1]}")
        selected.append(RELEASES[identity])
    return selected


def local_analysis_ids(release: Release, requested) -> list[str]:
    """releases.py: the release's own analysis ids among `requested`, in request order. A
    `<store_id>:<analysis_id>` counts only for its own Store; a bare id for any that holds it."""
    known = set(release.analysis_ids())
    prefix = f"{release.store_id}:"
    local: list[str] = []
    for value in requested or ():
        value = str(value)
        if value.startswith(prefix) and value[len(prefix):] in known:
            value = value[len(prefix):]
        elif value not in known:
            continue
        if value not in local:
            local.append(value)
    return local


def validate_analysis_membership(selection, analyses) -> None:
    """query_operations.py: every Analysis named is in a selected release."""
    for analysis in analyses or ():
        if not any(local_analysis_ids(release, [analysis]) for release in selection):
            raise Refusal(404, "analysis_not_found", f"unknown analysis ID: {analysis}")


# Order (ordering.py) -----------------------------------------------------------------------------

def chromosome_rank(chromosome) -> tuple[int, str]:
    """ordering.py `chromosome_rank`: ogquery's chromosome_sort_key; a missing or unreadable name
    last."""
    if chromosome is None or str(chromosome) == "":
        return (10**9, "")
    try:
        return chromosome_sort_key(str(chromosome))
    except ValueError:
        return (10**9, "")


def genome_key(row) -> tuple:
    """ordering.py `genome_key`: (chromosome rank, position, CPRA)."""
    return (chromosome_rank(row.get("chromosome")), int(row["position"]), str(row.get("cpra", "")))


def source_key(row) -> tuple:
    """ordering.py `source_key`."""
    return (str(row.get("store_id", "")), str(row.get("release_id", "")), str(row.get("analysis_id", "")))


def row_key(row) -> tuple:
    """ordering.py `row_key`."""
    return (*source_key(row), *genome_key(row))


def strength_of_row(row) -> float:
    """top_hits.py `strength`: |z| of a resolved row; a missing z sorts last."""
    value = abs(float(row["z"]))
    return -1.0 if math.isnan(value) else value


# Rows ------------------------------------------------------------------------------------------

def column(record, name):
    return [record[name][i] for i in range(len(record["z"]))]


def take(record, keep):
    return record.take(list(keep))


def resolve(release: Release, record) -> list[dict]:
    """resolve.py `resolve_rows`: ogquery's own rows, every field, a missing rsID or EAF "."."""
    # `n_basis` (ogquery 0.19's column after `n`) is left out: the Data API doesn't send it (ogdb-api#316),
    # and opengwasr's row schema doesn't carry it (the owner's ruling of 21 December on #81).
    return [{k: v for k, v in dict(row).items() if k != "n_basis"}
            for row in release.query.resolve(record, include_variant_info=True)]


def provenance(release: Release, rows) -> list[dict]:
    """query_operations.py `_provenance`: each row stamped with its Store Release."""
    return [{**row, "store_id": release.store_id, "release_id": release.release_id} for row in rows]


MAX_DIAGNOSTICS = 1000  # query_operations.py: misses, and aliases, kept in a Job's metadata


def diagnostics_of(release: Release, read) -> list[dict]:
    """query_operations.py `diagnostics_of` (ogdb-api main b1cd167, #251): a read's ogquery `misses` and
    `aliases` as plain rows naming the release."""
    where = {"store_id": release.store_id, "release_id": release.release_id}
    rows = [{"kind": "miss", "identifier": m.identifier, "reason": m.reason, "cpra": m.cpra, **where}
            for m in getattr(read, "misses", ())]
    rows += [{"kind": "alias", "identifier": a.identifier, "rsid": a.rsid, **where}
             for a in getattr(read, "aliases", ())]
    return rows


def lookup_diagnostics(found: list[dict]) -> dict:
    """query_operations.py `lookup_diagnostics`: `misses` and `aliases` for a Job's metadata, each sorted by
    release and identifier, at most MAX_DIAGNOSTICS kept, with `misses_total` and `aliases_total`."""
    def strip(row):
        return {key: value for key, value in row.items() if key != "kind"}

    def order(row):
        return (str(row["store_id"]), str(row["release_id"]), str(row["identifier"]))

    misses = sorted((strip(r) for r in found if r["kind"] == "miss"), key=order)
    aliases = sorted((strip(r) for r in found if r["kind"] == "alias"), key=order)
    return {"misses": misses[:MAX_DIAGNOSTICS], "misses_total": len(misses),
            "aliases": aliases[:MAX_DIAGNOSTICS], "aliases_total": len(aliases)}


def federated(selection, operation) -> list[dict]:
    """planner.py `run`: each release's rows, sorted by row_key, then each Association once; two
    rows with the same key that differ are refused (409 conflicting_rows)."""
    rows = []
    for release in selection:
        rows.extend(provenance(release, operation(release)))
    rows.sort(key=row_key)
    distinct: dict[tuple, dict] = {}
    for row in rows:
        key = (row.get("store_id"), row.get("release_id"), row.get("analysis_id"), row.get("cpra"))
        previous = distinct.get(key)
        if previous is not None and previous != row:
            raise Refusal(409, "conflicting_rows", f"conflicting association rows for {key}")
        distinct[key] = row
    return list(distinct.values())


# Endpoints (query_operations.py) ---------------------------------------------------------------

def canonical_variant(value: str) -> str:
    """schemas.py `check_variant`: a CPRA in its canonical spelling (`chr1:799999:c:t` is `1:799999:C:T`); an
    rsID as given. The API reads, and names its misses by, the canonical spelling."""
    if is_rsid(value):
        return value
    parsed = parse_cpra(value)
    return format_cpra(parsed.chromosome, parsed.position, parsed.ref, parsed.alt)


def associations(body):
    """validate_operation (query_operations.py), then execute_operation through the
    planner."""
    analyses = body.get("analyses") or body.get("ids")
    if not analyses:
        raise invalid_query("analyses must be non-empty")
    if not body.get("variants"):
        raise invalid_query("variants must be non-empty")
    selection = select(body)
    validate_analysis_membership(selection, analyses)
    found: list[dict] = []

    def read(release):
        local = local_analysis_ids(release, analyses)
        if not local:
            return []
        raw = release.query.lookup(list(dict.fromkeys(canonical_variant(v) for v in body["variants"])), local,
                                   observed_only=body["observed_only"])
        found.extend(diagnostics_of(release, raw))
        return resolve(release, raw)

    return federated(selection, read), lookup_diagnostics(found)


def associations_range(body):
    """The body model (schemas.py: start and end at least 1, and check_chromosome,
    refused as malformed()), validate_operation (query_operations.py), then
    execute_operation and keep_analyses through the planner."""
    chromosome = str(body["chromosome"])
    text = chromosome.strip()
    try:
        canonical = normalise_chromosome(text) if text else ""
    except VariantNormalisationError:
        canonical = ""
    if canonical not in CHROMOSOMES or body["start"] < 1 or body["end"] < 1:
        raise malformed()
    analyses = body.get("analyses") or body.get("ids")
    if analyses == ["all"]:
        analyses = None
    if not analyses and not body.get("releases"):
        raise invalid_query("Range queries across all analyses require releases")
    if body["end"] < body["start"]:
        raise invalid_query("end must not precede start")
    if body["end"] - body["start"] + 1 > MAX_SPAN:
        raise Refusal(413, "request_too_large", "range exceeds maximum span")
    selection = select(body)
    validate_analysis_membership(selection, analyses)

    def read(release):
        local = local_analysis_ids(release, analyses) if analyses else None
        if analyses and not local:
            return []
        raw = release.query.range_phewas(chromosome, int(body["start"]), int(body["end"]),
                                         observed_only=body["observed_only"])
        if local is None:
            return resolve(release, raw)
        index = release.analysis_index()
        wanted = {index[a] for a in local}
        keep = [i for i, a in enumerate(column(raw, "analysis_index")) if int(a) in wanted]
        return resolve(release, take(raw, keep))

    return federated(selection, read), {}


# Clumped top hits (main.py `clump_plan`, query_operations.py `_clumped_top_hits`, ld_clump.py
# `clump_releases` and `merge_stored`) -------------------------------------------------------------

def clumped_tophits(body):
    """A clumped top-hits Job, as ogdb-api answers it, through `ogquery.clumped` (ogquery#84), which
    ogdb-api and a Local Source share and whose parity table holds it to ogdb-api b1cd167's answers.
    For each Store Release, `plan` decides which Analyses its stored Clumps answer and which are
    clumped on the fly in the resource the request names, judging that resource's limits; every
    release is planned before any is read, as `clump_plan` judges a request at submission. `read`
    reads them, and `metadata` reports each release. The API's own steps around it are here: an
    Analysis with nothing to clump it in is refused as main.py:994-1000 refuses it
    (`ld_ancestry_unserved`), a limit refusal as ld_models.py `_refused` (`ld_refusal`, with the
    resource's facts); the rows are resolved and stamped (`_provenance`) and sorted as `merge_stored`
    sorts them; `metadata.clump` keys `stored` and `kb_capped` by Store Release and each Analysis by
    its catalogue id, with its `ld_id` (null: the bundled LD Store has none).

    Modelled: the resource named by `store` (the bundled LD Store), or none. Not modelled, and so
    refused here: an Analysis clumped on the fly in its ancestry's default, which no golden query asks.
    """
    threshold, limit = body["threshold"], body["limit"]
    analyses = body.get("analyses")
    selection = select(body)
    validate_analysis_membership(selection, analyses)
    clump = body["clump"]
    named = ld_find(clump) if clump.get("store") is not None or clump.get("ancestry") is not None else None
    resource = None if named is None else clumped.describe(named.store, name=named.name)
    planned, unserved = [], {}
    for release in selection:
        ids = local_analysis_ids(release, analyses)
        if not ids:
            continue
        try:
            plan = clumped.plan(clumped.ancestries(release.query, ids), clumped.recorded(release.query),
                                threshold=threshold, limit=limit, observed_only=body["observed_only"],
                                r2=clump.get("r2"), kb=clump.get("kb"), ld=resource)
        except LDInputError as error:
            raise invalid_query(str(error)) from error
        except LDRefusal as refusal:
            if refusal.reason == RefusalReason.LD_RESOURCE_REQUIRED:
                unserved.update({f"{release.store_id}:{one}": ancestry for one, ancestry in refusal.analyses.items()})
                continue
            raise Refusal(422, "ld_refusal", str(refusal.detail), reason=refusal.reason.value,
                          **named.facts()) from refusal
        planned.append((release, plan))
    if unserved:
        shown = ", ".join(f"{one} ({ancestry or 'Unassigned'})" for one, ancestry in unserved.items())
        raise Refusal(422, "ld_ancestry_unserved",
                      f"{len(unserved)} analysis(es) need clumping on the fly but are Unassigned or of an ancestry "
                      f"with no served LD resource: {shown}. LD never falls back to another ancestry: name a "
                      "`store` or `ancestry` in `clump`, or leave `clump` out",
                      analyses=[{"analysis": one, "ancestry": ancestry or "Unassigned"}
                                for one, ancestry in unserved.items()])
    rows, parts = [], []
    for release, plan in planned:
        found = clumped.read(release.query, plan, ld_store=None if named is None else named.store)
        parts.append((release, found))
        leads = resolve(release, found.leads)
        for row, size, source in zip(leads, found.clump_size.tolist(), found.clump_source.tolist(), strict=True):
            row["clump_size"] = int(size)
            row["clump_source"] = str(source)
        rows.extend(provenance(release, leads))
    rows.sort(key=lambda row: (*source_key(row), -strength_of_row(row), *genome_key(row)))
    reports = {f"{release.store_id}:{key}": report for release, found in parts for key, report in found.reports.items()}
    plans = [found.plan for _, found in parts]
    recorded = next((plan.recorded for plan in plans if plan.recorded is not None), None)
    report = plain(clumped.metadata(dataclasses.replace(plans[0], recorded=recorded), reports))
    report["stored"], capped = {}, {}
    for release, found in parts:
        own = plain(found.metadata())
        key = f"{release.store_id}/{release.release_id}"
        if own["stored"]:
            report["stored"][key] = own["stored"]
        if own.get("kb_capped"):
            capped[key] = own["kb_capped"]
    if "kb_capped" in report:
        report["kb_capped"] = capped
    report["analyses"] = {key: {**one, "ld_id": None} for key, one in sorted(report["analyses"].items())}
    truncated = any(found.truncated for _, found in parts)
    return rows, {"threshold": threshold, "observed_only": body["observed_only"], "total": len(rows),
                  "truncated": truncated, "clump": report}


def tophits(body):
    """The body model (schemas.py: threshold in (0, 1), limit 1-10,000, refused as malformed()),
    then `_top_hits` with ogquery's meaning: each Analysis's `top_hits(threshold, limit,
    rank="strength")`, which reads the tightest stored tier at or above the threshold, cuts it at
    |z| >= z_critical(threshold), ranks by |z| (ties in Variant Index order) and keeps `limit`; a
    Ragged release scans when no tier is that loose, a Dense or Hybrid one refuses
    (UnstoredThresholdError, refused as `_top_hit_tiers` words it, naming the release's GWAS Store
    and its stored tiers). All of them sorted by Analysis, |z| descending and genome order."""
    threshold = body["threshold"]
    limit = body["limit"]
    if not 0 < threshold < 1 or not 1 <= limit <= MAX_LIMIT:
        raise malformed()
    if "clump" in body:
        return clumped_tophits(body)
    analyses = body.get("analyses")
    selection = select(body)
    validate_analysis_membership(selection, analyses)
    capped = False
    rows = []
    for release in selection:
        local = []
        for analysis_id in (local_analysis_ids(release, analyses) if analyses else [None]):
            try:
                raw = release.query.top_hits(analysis_id=analysis_id, threshold=threshold, limit=limit,
                                             rank="strength", observed_only=body["observed_only"])
            except UnstoredThresholdError as refused:
                stored = sorted(float(t) for t in refused.stored)
                raise Refusal(400, "unsupported_threshold",
                              f"threshold must be at most {max(stored, default=0):g}, the loosest p-value "
                              f"the Top-Hit Index of {release.store_id} holds",
                              indexed_thresholds=stored) from None
            capped = capped or bool(raw.truncated)
            local.extend(resolve(release, raw))
        rows.extend(provenance(release, local))
    rows.sort(key=lambda row: (*source_key(row), -strength_of_row(row), *genome_key(row)))
    return rows, {"threshold": threshold, "observed_only": body["observed_only"], "total": len(rows),
                  "truncated": capped}


def phewas(body):
    """The body model (schemas.py: threshold in (0, 1], limit 1-10,000, refused as malformed()),
    then `_phewas`: each release's Associations of the variant at p <= threshold (ogquery's
    `phewas(threshold=)`, which keeps everything at 1), to the Analyses named, its count added to
    `total` and its first `limit` kept; all of them sorted by row_key and cut to `limit`."""
    threshold = body["threshold"]
    limit = body["limit"]
    if not 0 < threshold <= 1 or not 1 <= limit <= MAX_LIMIT:
        raise malformed()
    selection = select(body)
    total = 0
    rows = []
    found: list[dict] = []
    for release in selection:
        raw = release.query.phewas(canonical_variant(body["variant"]), threshold=threshold,
                                   observed_only=body["observed_only"])
        found.extend(diagnostics_of(release, raw))
        local = resolve(release, raw)
        if body.get("analyses"):
            wanted = set(local_analysis_ids(release, body["analyses"]))
            local = [row for row in local if row.get("analysis_id") in wanted]
        total += len(local)
        rows.extend(provenance(release, local[:limit]))
    rows.sort(key=row_key)
    rows = rows[:limit]
    return rows, {"variant": body["variant"], "threshold": threshold, "observed_only": body["observed_only"],
                  "total": total, "returned": len(rows), "truncated": total > len(rows),
                  **lookup_diagnostics(found)}


CPRA_VARIANT_FIELDS = ("cpra", "chromosome", "position", "ref", "alt", "rsid")


def variant_rows(release: Release, found) -> list[dict]:
    """query_operations.py `_variant_rows`: the variants in index order, CPRA_VARIANT_FIELDS each;
    ogquery's `variants()` and `variants_in_range()` give the same records, keyed by index."""
    return [{field: found[index][field] for field in CPRA_VARIANT_FIELDS} for index in sorted(found)]


def variants_rsid(body):
    """`run_operation` and `variants_by_rsid`: every variant ogquery's `variants()` gives for the rsIDs
    (a merged rsID finds its current rsID's variants, whose rows name the current rsID), with the misses
    and aliases of the release's own resolution (`resolve_identifiers`, ogdb-api main b1cd167, #251)."""
    wanted = sorted({str(value) for value in body["rsids"]})
    rows = []
    found: list[dict] = []
    for release in select(body):
        rows.extend(provenance(release, variant_rows(release, release.query.variants(wanted))))
        axis = release.handle.variant_axis(aliases=True)
        try:
            found.extend(diagnostics_of(release, axis.resolve_identifiers(wanted)))
        finally:
            axis.close()
    return rows, lookup_diagnostics(found)


def variants_chrpos(body):
    """`run_operation` and `variants_by_position`: a lowercase `chr` dropped (by `run_operation`,
    not by `variants_by_position` or ogquery: `CHR1` and `chr23` name nothing), values not
    `chromosome:position` skipped, and a variant kept only where its own `chromosome:position` is
    one asked for."""
    wanted = {str(value).removeprefix("chr") for value in body["positions"]}
    rows = []
    for release in select(body):
        found = {}
        for value in sorted(wanted):
            chromosome, _, position = value.rpartition(":")
            if chromosome and position.isdigit():
                found.update(release.query.variants_in_range(chromosome, int(position), int(position)))
        kept = [r for r in variant_rows(release, found) if f"{r['chromosome']}:{r['position']}" in wanted]
        rows.extend(provenance(release, kept))
    return rows, {}


# Indexed Variant Subsets (ogdb-api subsets.py and query_operations.py `_subset`, b1cd167) ---------

SUBSET_CHUNK = 5_000
SUBSET_IDENTITIES = ("cpra", "chromosome", "position", "ref", "alt", "rsid")


def subset_release(body):
    """The one release, checked as `_check_subset` does; the API's 422 when the name isn't held."""
    [release] = select(body)
    from ogquery.indexed import list_indexed_subsets

    name = body["indexed_subset"]
    try:
        held = tuple(str(value) for value in list_indexed_subsets(str(release.path)))
    except Exception:  # subsets.py `list_subsets`: a Ragged Layout, or one whose subset can't open
        held = ()
    if name not in held:
        raise Refusal(422, "indexed_subset_unavailable",
                      f"{release.store_id} holds no Indexed Variant Subset {name!r}; it holds "
                      + (", ".join(repr(value) for value in held) if held
                         else "none (a Ragged Store Release holds none)"))
    return release


def subset_facts(release: Release, name: str):
    """subsets.py `facts`: shared-axis indices, index space, component and release-scoped digest."""
    from ogquery.indexed import open_indexed_subset

    subset = open_indexed_subset(str(release.path), name)
    layout = str(getattr(release.handle.manifest.primary_layout, "value",
                         release.handle.manifest.primary_layout)).lower()
    shared = np.asarray(subset.variant_index, dtype=np.int64)
    space = subset.spaces.variant
    if layout == "hybrid":
        axis = release.handle.dense_component().variant_axis(aliases=False)
        try:
            shared = np.asarray(axis.dense_to_shared, dtype=np.int64)[shared]
        finally:
            axis.close()
        axis = release.handle.variant_axis(aliases=False)
        try:
            space = axis.index_space
        finally:
            axis.close()
    digest = hashlib.sha256(f"{subset.source_store_id}\0{subset.source_release_id}\0{name}\0".encode())
    digest.update(np.ascontiguousarray(shared, dtype="<i8").tobytes())
    return {"indexed_subset": name, "n_variants": int(subset.n_subset_variants),
            "subset_digest": "sha256:" + digest.hexdigest(),
            "input_sha256": "sha256:" + str(subset.input_sha256),
            "component": "dense_component" if layout == "hybrid" else "store",
            "shared": shared, "space": space}


def subset_metadata(found):
    return {key: found[key] for key in ("indexed_subset", "n_variants", "subset_digest", "input_sha256", "component")}


def subset_chunks(columns, n):
    for start in range(0, n, SUBSET_CHUNK):
        yield {"offset": start, **{name: values[start:start + SUBSET_CHUNK] for name, values in columns.items()}}


def subset_statistics(body):
    """subsets.py `statistics`: null-padded columns in subset order, plus ogquery's resolved rows
    in `resolved` solely as the parity oracle (the fake serves only the real API's chunks)."""
    from ogquery.guard import require_space

    release = subset_release(body)
    name = body["indexed_subset"]
    [analysis] = local_analysis_ids(release, body["analyses"])
    raw = release.query.analysis(analysis, observed_only=body["observed_only"], indexed_subset=name)
    found = subset_facts(release, name)
    require_space(found["space"], raw.variant_space, f"Indexed Variant Subset {name!r}'s statistics")
    shared, n = found["shared"], len(found["shared"])
    order = np.argsort(shared, kind="stable")
    rows = np.asarray(raw["variant_index"], dtype=np.int64)
    at = np.searchsorted(shared[order], rows)
    if len(rows) and (np.any(at >= n) or np.any(shared[order][np.minimum(at, n - 1)] != rows)):
        raise ValueError(f"the reader returned a variant outside Indexed Variant Subset {name!r}")
    position = order[at]
    columns = {}
    for name in ("z", "se", "eaf"):
        values = np.full(n, np.nan, dtype=np.float32)
        if name in raw:
            values[position] = np.asarray(raw[name], dtype=np.float32)
        columns[name] = float32_values(values)
    imputed = [None] * n
    status = np.asarray(raw["association_status"]).astype(str)
    for where, value in zip(position.tolist(), (status == "imputed").tolist(), strict=True):
        imputed[where] = value
    columns["imputed"] = imputed
    for name in ("r2_pred", "effective_n"):
        quality = [None] * n
        if name in raw:
            for where, value in zip(position.tolist(), np.asarray(raw[name], dtype=np.float64).tolist(), strict=True):
                quality[where] = None if np.isnan(value) else value
        columns[name] = quality
    if "n" in raw:
        counts = [None] * n
        for where, value in zip(position.tolist(), np.asarray(raw["n"]).tolist(), strict=True):
            counts[where] = None if value is None or (isinstance(value, float) and np.isnan(value)) else value
        columns["n"] = counts
    row = next((r for r in release.analyses.values() if r.get("analysis_id") == analysis), {})
    metadata = {"format": "columns", "store_id": release.store_id, "release_id": release.release_id,
                **subset_metadata(found), "columns": list(columns), "analysis_id": analysis,
                "observed_only": body["observed_only"],
                **{key: row.get(key) or None for key in ("sample_size", "n_cases", "n_controls")}}
    resolved = provenance(release, resolve(release, raw))
    return list(subset_chunks(columns, n)), metadata, resolved


def subset_identities(body):
    """subsets.py `identities` and `_subset`: CPRA identities once, in the same subset order."""
    release = subset_release(body)
    name = body["indexed_subset"]
    found = subset_facts(release, name)
    shared = found["shared"]
    axis = release.handle.variant_axis(aliases=False)
    try:
        identity = axis.identity_by_indices(shared, expect_space=found["space"])
        rsids = axis.rsids_by_indices(shared, expect_space=found["space"])
    finally:
        axis.close()
    columns = {"cpra": [str(v) for v in identity["cpra"]],
               "chromosome": [str(v) for v in identity["chromosome"]],
               "position": [int(v) for v in identity["position"]],
               "ref": [str(v) for v in identity["ref"]], "alt": [str(v) for v in identity["alt"]],
               "rsid": [None if v is None else str(v) for v in rsids]}
    metadata = {"format": "columns", "store_id": release.store_id, "release_id": release.release_id,
                **subset_metadata(found), "columns": list(columns)}
    return list(subset_chunks(columns, len(shared))), metadata


# ogdb_api/rho.py SETTINGS_KEYS: the estimation settings a Rho result reports.
RHO_SETTINGS_KEYS = ("method", "z_thresh", "min_nulls", "grid_n", "window_bp", "n_variants_used", "observed_only",
                     "n_analyses")


def rho_group(release: Release):
    """rho.py `_rho_group`: the Rho Matrix group of a Dense release, or of a Hybrid's Dense Component; None without."""
    handle = release.handle
    layout = str(getattr(handle.manifest.primary_layout, "value", handle.manifest.primary_layout)).lower()
    if layout == "hybrid":
        handle = handle.dense_component()
    root = handle.arrays()
    return root["rho"] if "rho" in root else None


def float32_values(values) -> list[float]:
    """query_operations.py `float32_values` (ogdb-api main b1cd167, #255): float32 values as their exact
    doubles, as ogquery's `rho_matrix()` returns them: 0.70361328125, not 0.7036133."""
    return np.asarray(values, dtype=np.float32).astype(np.float64).tolist()


def rho(body):
    """`_check_rho` and `_rho`: the one release's Rho Matrix as one row per Analysis (`analysis_id`, `rho` and
    `n_null` over every column, the columns being `metadata.analyses`), the whole matrix when no Analyses
    are named. A release with none is refused, 422 `rho_unavailable`, with the API's message."""
    [release] = select(body)
    try:
        group = rho_group(release)
    except Exception:  # a layout without a Dense grid (rho.py `has_rho`)
        group = None
    if group is None:
        layout = str(getattr(release.handle.manifest.primary_layout, "value",
                             release.handle.manifest.primary_layout)).lower()
        raise Refusal(422, "rho_unavailable",
                      f"{release.store_id} holds no Rho Matrix. One is estimated from a Dense grid (a Dense Store, "
                      f"or a Hybrid's Dense Component), and this {layout} Store Release carries none")
    validate_analysis_membership([release], body.get("analyses"))
    local = local_analysis_ids(release, body["analyses"]) if body.get("analyses") else None
    answer = release.query.rho_matrix(local)
    ids = [str(value) for value in answer["analysis_id"]]
    rho_values, n_null = answer["rho"], answer["n_null"]
    rows = [{"analysis_id": ids[i], "rho": float32_values(rho_values[i]), "n_null": n_null[i].tolist()}
            for i in range(len(ids))]
    settings = {key: group.attrs[key] for key in RHO_SETTINGS_KEYS if key in group.attrs}
    return provenance(release, rows), {"analyses": ids, "n_analyses": len(ids), "settings": settings}


# LD (/api/ld/*) -----------------------------------------------------------------------------------

LD_STORE = ROOT / "inst" / "ld" / "ld_store"
# The bundled Genotype Store, and the genotypes it pins, beside it (`../genotypes/`).
GENOTYPE_STORE = ROOT / "inst" / "ld" / "genotype_store"
# The bundled LD Store's reference panel, the name both Sources give it.
LD_NAME = "store-reader-contract-EUR"


class LDResource:
    """The one LD resource, as ogdb-api's registry holds it (ld_registry.py `_info`, `LDStoreInfo`)
    and ld_jobs.py opens it, with its Limits (`ogquery.ld.operations.describe`)."""

    def __init__(self, copies: Path, target: Path):
        copies.mkdir(exist_ok=True)
        link = copies / LD_NAME
        link.symlink_to(target, target_is_directory=True)
        pinned = target.parent / "genotypes"
        if target == GENOTYPE_STORE:  # the genotypes its filesets name, relative to its root
            (copies / "genotypes").symlink_to(pinned, target_is_directory=True)
        self.store = ogquery.ld.open(str(link))
        provenance = self.store.provenance
        self.name = link.name.removesuffix(".store")  # ld_registry.py `store_name`
        self.limits = ld_operations.describe(self.store, name=self.name)
        self.provenance = provenance
        self.kind = "genotype_store" if "filesets" in provenance else "ld_store"

    def facts(self) -> dict:
        """ld_registry.py `LDStoreInfo.facts`."""
        p = self.provenance
        return {"store": self.name, "ld_id": None, "kind": self.kind, "ancestry": str(p["panel"]["ancestry"]),
                "t_far": float(p["t_far"]), "t_partner": float(p["t_partner"]) if p.get("t_partner") is not None else None,
                "near_bp": int(p["near_bp"]), "far_bp": int(p["far_bp"])}

    def listing(self) -> dict:
        """ld_registry.py `LDStoreInfo.as_dict`: its row of GET /api/ld/stores."""
        p, store = self.provenance, self.store
        return {"store": self.name, "ld_id": None, "kind": self.kind, "status": None, "default": True, "licence": None,
                "ancestry": str(p["panel"]["ancestry"]), "ready": True, "panel": str(p["panel"]["id"]),
                "n": int(p["panel"]["n"]), "k": int(p["adjustment"]["k"]), "t_far": float(p["t_far"]),
                "t_far_by_chromosome": {str(c): float(store.t_far_of(c)) for c in store.chromosomes},
                "chromosomes": [str(c) for c in store.chromosomes],
                "restricted_chromosomes": [str(c) for c in self.limits.restricted],
                "x_pars_grch38": [[int(a), int(b)] for a, b in
                                  (p.get("variant_filters", {}).get("ploidy", {}).get("x_pars_grch38") or ())],
                "t_partner": self.facts()["t_partner"], "near_bp": int(p["near_bp"]), "far_bp": int(p["far_bp"]),
                "n_variants": int(p["n_variants"]), "format_version": str(p["format_version"]),
                "encoding": dict(p["encoding"]), "reader_version": OGQUERY_VERSION, "ogld_version": OGQUERY_VERSION}


LD: LDResource | None = None  # the one served for the request being answered
LD_STORE_RESOURCE: LDResource | None = None
GENOTYPE_RESOURCE: LDResource | None = None


def ld_find(body) -> LDResource:
    """ld_registry.py `LDRegistry.find`: the one resource, by `store` (its name) or `ancestry`."""
    store, ancestry = body.get("store"), body.get("ancestry")
    if (store is None) == (ancestry is None):
        raise invalid_query("name exactly one LD Store, by store or by ancestry")
    if store is not None and store != LD.name:
        raise Refusal(404, "ld_store_not_found", f"no LD Store named {store} is served")
    if ancestry is not None and ancestry != LD.facts()["ancestry"]:
        raise Refusal(404, "ld_store_not_found", f"no LD Store is served for ancestry {ancestry}")
    return LD


# The row each operation's answer is written as (ld_operations.py `matrix_rows`, `ld_clump`,
# `ld_proxies`, `ld_reflookup`): its columns, in order, as Python values; NaN null when written.
LD_ROWS = {"matrix": ("cpra", "chromosome", "position", "ref", "alt", "r"),
           "clump": ("cpra", "chromosome", "position", "score", "lead", "r"),
           "proxies": ("query", "proxy", "r", "r2", "distance"),
           "reflookup": ("cpra", "present")}


def ld_answer(endpoint: str, body):
    """An LD Job, as ogdb-api answers it through ogquery.ld.operations: the request alone checked
    (`validate`; an InputError is main.py's 400 invalid_query), the resource found, the request
    judged against its Limits (`resolve`; a Refusal is the 422 ld_refusal of ld_models.py `_refused`,
    with the resource's facts), then answered in the worker (`answer`), its metadata ld_jobs.py's:
    the resource's facts, how it was chosen, and the answer's own."""
    operation = endpoint.rsplit("/", 1)[1]
    fields = {key: value for key, value in body.items() if key not in ("store", "ancestry")}
    try:
        request = ld_operations.validate(operation, fields)
    except LDInputError as error:
        raise invalid_query(str(error)) from error
    resource = ld_find(body)
    try:
        resolved = ld_operations.resolve(request, resource.limits)
    except LDRefusal as refusal:
        extra = {"reason": refusal.reason.value, **resource.facts()}
        if refusal.chromosome is not None:  # ld_models.py `chromosome_refusal`
            extra.update(chromosome=str(refusal.chromosome), t_far=float(resource.limits.t_far_by_chromosome[refusal.chromosome]))
        raise Refusal(422, "ld_refusal", str(refusal.detail), **extra) from refusal
    try:
        answered = ld_operations.answer(resource.store, resolved)
    except LDRefusal as refusal:
        raise SystemExit(f"a golden LD Job failed in the worker ({refusal}); none should: see the docstring")
    columns = answered.columns
    names = LD_ROWS[operation]
    rows = []
    for i in range(len(columns[names[0]])):
        row = {}
        for name in names:
            value = columns[name][i]
            row[name] = [float(v) for v in value] if name == "r" and operation == "matrix" else plain(value)
        rows.append(row)
    chosen = "user" if body.get("store") is not None else "ancestry_default"
    return rows, {**resource.facts(), "chosen": chosen, **plain(dict(answered.metadata))}


ENDPOINTS = {
    "/api/associations": associations,
    "/api/associations/range": associations_range,
    "/api/tophits": tophits,
    "/api/phewas": phewas,
    "/api/variants/rsid": variants_rsid,
    "/api/variants/chrpos": variants_chrpos,
    "/api/rho": rho,
    "/api/ld/matrix": ld_answer,
    "/api/ld/clump": ld_answer,
    "/api/ld/proxies": ld_answer,
    "/api/ld/reflookup": ld_answer,
}


# The catalogue (/api/gwasinfo) -----------------------------------------------------------------

# opengwasdb-stores src/analysis_catalog/columns.py (MANIFEST_COLUMNS): the types of the columns the
# catalogue reads from a release's analyses.tsv. The others are TEXT.
INTEGER = {"trait_bp", "sample_size", "n_cases", "n_controls", "completion_n_below_floor_total", "n_loci_5e8",
           "n_unclumped_5e8"}
REAL = {"original_sd", "maf_threshold", "info_score_threshold", "completion_observed_maf_floor", "observed_maf_floor"}
NAN_IS_ABSENT = {"maf_threshold", "info_score_threshold"}
MANIFEST = ["analysis_label", "source_label", "source_analysis_id", "trait_ontology_id", "trait_ontology_label",
            "trait_ontology_mapping_method", "tissue", "context", "trait_chr", "trait_bp", "assigned_ancestry",
            "ancestry_assignment_method", "source_ancestry_label", "sample_size_kind", "sample_size_scope",
            "sample_size", "n_cases", "n_controls", "stored_effect_scale", "original_effect_scale", "original_sd",
            "original_sd_method", "maf_threshold", "info_score_threshold", "license", "publication_doi",
            "publication_pmid", "consortium", "first_author", "completion_observed_maf_floor",
            "completion_n_below_floor_total", "observed_maf_floor", "n_loci_5e8", "n_unclumped_5e8",
            "effect_unit", "effect_type", "effect_exposure", "effect_exposure_unit", "effect_derivation"]


def typed(column_name: str, cell):
    """policy.py `_typed`: empty or absent is null, never 0 or ""."""
    if cell is None or not str(cell).strip():
        return None
    text = str(cell).strip()
    if column_name in INTEGER:
        return int(text)
    if column_name in REAL:
        if text == "NaN" and column_name in NAN_IS_ABSENT:
            return None
        return float(text)
    return text


def catalogue_rows(release: Release, keys: list[str]) -> list[dict]:
    """policy.py `_analysis_row` (and `outcome_type`, `ancestry_category`, `trait_class`): one row
    per analyses.tsv row, in the file's order, its keys in the order the API sends them (inst/fake-api/shapes.json
    `analysis_row`). The release is taken as a validated, listed Store's."""
    with open(release.path / "analyses.tsv", newline="", encoding="utf-8") as handle:
        table = list(csv.DictReader(handle, delimiter="\t", quoting=csv.QUOTE_NONE))
    rows = []
    for cells in table:
        analysis_id = cells["analysis_id"].strip()
        values = {name: typed(name, cells.get(name)) for name in MANIFEST}
        from_source = values["analysis_label"] is None and values["source_label"] is not None
        if from_source:
            values["analysis_label"] = values["source_label"]
        scale, kind = values["stored_effect_scale"], values["sample_size_kind"]
        if kind == "case_control" or scale == "log_or":
            outcome = "binary"
        elif scale == "sd" and kind in {"total", "effective", "variant_level"}:
            outcome = "continuous"
        else:
            outcome = None
        ancestry = values["assigned_ancestry"]
        if ancestry is None and values["source_ancestry_label"] == "META":
            ancestry = "META"
        values.update(
            id=f"{release.store_id}:{analysis_id}", store_id=release.store_id, analysis_id=analysis_id,
            status="validated", listed=1, label_from_source=int(from_source), outcome_type=outcome,
            ancestry_category=ancestry,
            trait_class="molecular" if any(values[c] is not None for c in ("context", "tissue", "trait_chr"))
            else "phenotype",
            release_id=release.release_id)
        rows.append({key: values[key] for key in keys})
    return rows


# Writing -----------------------------------------------------------------------------------------

def finite(value):
    """A number as JSON can carry it: ndjson.py `finite`, every NaN and +-Infinity null."""
    if isinstance(value, float) and not math.isfinite(value):
        return None
    if isinstance(value, dict):
        return {key: finite(item) for key, item in value.items()}
    if isinstance(value, list):
        return [finite(item) for item in value]
    return value


def plain(value):
    """numpy scalars as Python ones."""
    if hasattr(value, "item") and not isinstance(value, (list, dict, str)):
        return value.item()
    if isinstance(value, dict):
        return {key: plain(item) for key, item in value.items()}
    if isinstance(value, list):
        return [plain(item) for item in value]
    return value


def answer(endpoint: str, body) -> dict:
    out = {"endpoint": endpoint, "body": body}
    resolved = None
    try:
        if endpoint == "/api/associations/analysis":
            rows, metadata, resolved = subset_statistics(body)
        elif endpoint == "/api/variants/subset":
            rows, metadata = subset_identities(body)
        else:
            rows, metadata = (ld_answer(endpoint, body) if endpoint.startswith("/api/ld/")
                              else ENDPOINTS[endpoint](body))
    except Refusal as refusal:
        out["error"] = {"status": refusal.status, "body": refusal.body}
        return finite(plain(out))
    # jobs.py: each NDJSON row is written with sorted keys.
    out["rows"] = [dict(sorted(plain(row).items())) for row in rows]
    out["metadata"] = metadata
    if resolved is not None:
        out["resolved"] = [dict(sorted(plain(row).items())) for row in resolved]
    return finite(plain(out))


def compact(value) -> str:
    return json.dumps(value, ensure_ascii=True, allow_nan=False)


def answer_blocks(answers) -> str:
    """Per answer its endpoint, body, metadata (or error) and one line per row."""
    blocks = []
    for item in answers:
        head = [f'  {{"endpoint": {compact(item["endpoint"])},', f'   "body": {compact(item["body"])},']
        if "error" in item:
            head.append(f'   "error": {compact(item["error"])}}}')
        else:
            head.append(f'   "metadata": {compact(item["metadata"])},')
            if item["rows"]:
                head.append('   "rows": [')
                head.append(",\n".join(f"    {compact(row)}" for row in item["rows"]))
                head.append("   ]," if "resolved" in item else "   ]}")
            else:
                head.append('   "rows": [],' if "resolved" in item else '   "rows": []}')
            if "resolved" in item:
                head.append('   "resolved": [')
                head.append(",\n".join(f"    {compact(row)}" for row in item["resolved"]))
                head.append("   ]}")
        blocks.append("\n".join(head))
    return ",\n".join(blocks)


def dump(out) -> str:
    """answers.json: the header and sources indented, then one line per catalogue row, and per answer
    its endpoint, body, metadata (or error) and one line per row, so a changed value is a one-line diff;
    the Genotype Store's sets, listing and answers (`genotype`) likewise."""
    genotype = out["genotype"]
    lines = ["{", f' "header": {json.dumps(out["header"], indent=1, ensure_ascii=True, allow_nan=False)},',
             f' "sources": {compact(out["sources"])},', f' "ld": {compact(out["ld"])},',
             f' "genotype": {{"sources": {compact(genotype["sources"])}, "stores": {compact(genotype["stores"])},',
             '  "answers": [', answer_blocks(genotype["answers"]), ' ]},', ' "catalogue": [']
    lines.append(",\n".join(f"  {compact(row)}" for row in out["catalogue"]))
    lines.append(" ],")
    lines.append(' "answers": [')
    lines.append(answer_blocks(out["answers"]))
    lines.append(" ]")
    lines.append("}")
    return "\n".join(lines) + "\n"


def main() -> int:
    golden = json.loads((HERE / "queries.json").read_text(encoding="utf-8"))
    shapes = json.loads((ROOT / "inst" / "fake-api" / "shapes.json").read_text(encoding="utf-8"))
    named = open_all()
    sources = {name: [{"store_id": named[r].store_id, "release_id": named[r].release_id} for r in held]
               for name, held in golden["sources"].items()}
    catalogue = [row for release in named.values() for row in catalogue_rows(release, shapes["analysis_row"])]
    answers, genotype_answers = [], []
    seen = set()
    genotype_sets = golden["genotype"]["sources"]
    global LD
    for query in golden["queries"]:
        # A Genotype Store set's requests are answered with the Genotype Store as the one LD resource.
        on_genotype = query["source"] in genotype_sets
        LD = GENOTYPE_RESOURCE if on_genotype else LD_STORE_RESOURCE
        for request in query.get("requests", []):
            key = (on_genotype, request["endpoint"], json.dumps(request["body"], sort_keys=True))
            if key in seen:
                continue
            seen.add(key)
            (genotype_answers if on_genotype else answers).append(answer(request["endpoint"], request["body"]))
    LD = LD_STORE_RESOURCE
    bundle = (STORES / "SOURCE").read_text(encoding="utf-8")
    header = {
        "generated_by": "tests/testthat/fixtures/parity/generate.py",
        "ogquery": OGQUERY_VERSION,
        "ogdb_api_commit": OGDB_API_COMMIT,
        "catalog_commit": CATALOG_COMMIT,
        "bundle": {line.split(" ", 1)[0]: line.split(" ", 1)[1] for line in bundle.splitlines()
                   if line and not line.startswith("#") and " " in line},
        "z_critical": {format(t, "g"): z_critical(t) for t in (5e-8, 1e-5, 5e-6, 1e-4, 5e-4, 1e-3)},
    }
    # The source sets whose Sources carry the LD Store, and the API's listing of it (GET /api/ld/stores).
    ld = {"sources": golden["ld"]["sources"], "stores": [LD.listing()]}
    # And those whose Sources carry the bundled Genotype Store, its listing, and their answers.
    genotype = {"sources": genotype_sets, "stores": [GENOTYPE_RESOURCE.listing()], "answers": genotype_answers}
    out = {"header": header, "sources": sources, "ld": finite(plain(ld)), "genotype": finite(plain(genotype)),
           "catalogue": catalogue, "answers": answers}
    (HERE / "answers.json").write_text(dump(out), encoding="utf-8")
    print(f"wrote {len(answers)} answers, {len(genotype_answers)} on the Genotype Store, and {len(catalogue)} "
          f"catalogue rows to {HERE / 'answers.json'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
