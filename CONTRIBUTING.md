# Contributing to opengwasr

## Before you start

- **Sign the Contributor License Agreement.** Every contribution from
  outside the University of Bristol needs one; see
  [CLA.md](https://opengwas.github.io/opengwasr/CLA.md). The CLA bot
  asks you to sign on your first pull request.
- **Find or open an issue.** For anything larger than a small fix,
  discuss it in an issue first.
- **Read**
  [GLOSSARY.md](https://opengwas.github.io/opengwasr/GLOSSARY.md) and
  [docs/adr/](https://opengwas.github.io/opengwasr/docs/adr/). Use the
  glossary’s terms in code, documentation and issues. One principle
  matters above all: opengwasr never silently returns a different
  scientific answer from the one asked for. An option is either honoured
  or refused with a clear error.

## opengwasr is thin

opengwasr is the R face of machinery that lives elsewhere: the OpenGWAS
Data API, and ogquery, the Store Reader (ADR 0003). Each piece of
behaviour has one owner, and opengwasr owns very little of it.

| opengwasr owns | upstream owns |
|----|----|
| Building Sources, and dispatching each verb on its Source (ADR 0002) | What a query means: thresholds, ranking, limits, row order |
| Calling the API or ogquery, and splitting work into Jobs | Statistics, completion, `r2_pred`, Effective N |
| Shaping rows into one schema, with upstream column names unchanged | Variant identity: normalising, aligning and validating CPRAs (ogquery) |
| Classed conditions that pass upstream refusals on, and name the user’s alternative | LD: clumping, matrices, proxies, limits (ogquery and the API) |
| Provenance | Checking what the API or ogquery already checks |
| Calling PLINK for a user’s PLINK Reference, the one LD path computed outside ogquery |  |

**One deliberate exception:
[`og_statistics()`](https://opengwas.github.io/opengwasr/reference/og_statistics.md).**
The API’s Indexed Variant Subset answer is lean: it sends `z` and `se`,
so
[`og_variant_subset()`](https://opengwas.github.io/opengwasr/reference/og_variant_subset.md)
on an API Source leaves `beta` and `pval` `NA`. `og_statistics(data)` is
a helper the user calls to fill them, with ogquery’s own derivation
(`association_statistics`, ogquery ADR 0104: `beta = z * se`,
`pval = erfc(|z| / sqrt(2))`). No verb calls it, it fills only `NA`
values, and parity holds it to ogquery’s formula, to a relative 1e-12
(`beta` exactly). It is the one place opengwasr computes a statistic,
because the subset payload is large. It is not a precedent: see ADR
0007’s clarification of 19 December 2026.

**An upstream gap is reported, not filled.** When a change needs
behaviour that neither the API nor ogquery provides, stop and say so on
the issue, naming the upstream function or endpoint that is missing. The
fix belongs upstream, and the opengwasr issue waits on it. This applies
even when a few lines of R would appear to do it: a second
implementation drifts from the first, and the API and local answers then
disagree.

The Local Source used to port some of the API’s query semantics into R,
such as top-hit ranking, PheWAS cuts and row order, so that it agreed
with the API. From ogquery 0.19 on those semantics are ogquery’s
(ogquery#59): the API and the Local Source both call them, and the R
port is deleted (#55). Until then it is frozen, and changes only to
follow an upstream change.

## Interface conventions

opengwasr is the first contact most users have with the OpenGWAS
architecture, so every verb should behave like its neighbours.

- **Names.** Every export is `og_<noun>()`, with the noun taken from
  [GLOSSARY.md](https://opengwas.github.io/opengwasr/GLOSSARY.md). An
  argument has one name and one meaning everywhere (`threshold`,
  `limit`, `r2`, `kb`, `observed_only`, `releases`, `analyses`,
  `variants`).
- **Argument order.** A verb takes the Source first (`src`), then what
  it asks about (Analyses, variants or data), then options with
  defaults. A utility that isn’t a Source verb takes `data` first.
- **Columns.** Both Sources return one row schema. Columns keep the
  names upstream gives them, and a column means one thing on every row:
  it is `NA` where it doesn’t apply, and never changes meaning between
  rows.
- **Conditions.** Every error, warning and message is classed
  `opengwasr_<subject>[_<problem>]`, and tests assert on the class. A
  refusal names what the user can do instead: a function, an argument or
  a value. A warning about many rows counts them by reason, once per
  call, rather than once per row.
- **Attachments.** Anything a result carries beyond its rows, such as
  provenance or Variant Misses, is an attribute read through an `og_*()`
  accessor
  ([`og_provenance()`](https://opengwas.github.io/opengwasr/reference/og_provenance.md),
  [`og_misses()`](https://opengwas.github.io/opengwasr/reference/og_misses.md)).
- **Defaults** are upstream’s own (an LD resource’s `t_far`, a Store
  Release’s recorded Clumping Configuration). opengwasr never invents a
  default upstream would refuse.
- **The vignettes list the interface.** An exported function, argument,
  column or condition class appears in a reviewed vignette before it
  appears in code. A review treats anything new in the interface that no
  vignette shows as a must-fix.

## How work proceeds: tutorial-driven development

opengwasr is built tutorial-first (ADR 0005). The vignettes say how the
package is used. The code is built to make them true, never the other
way round.

1.  **The tutorial comes first.** Each epic starts by writing its
    vignettes, one per user journey, with every chunk `eval = FALSE`.
    They fix the interface users will rely on: function names,
    arguments, columns, messages and refusals. They are reviewed before
    any implementation begins.
2.  **Each ticket names the chunks it makes true**, by chunk label. It
    builds what those chunks need, turns them on (`eval = FALSE` →
    evaluated), and adds testthat tests at the Source seam that make the
    same calls and assert on the answers. A chunk that runs proves the
    code runs as the tutorial says. A test proves the answer is right. A
    ticket is done when its chunks evaluate in CI and its tests pass.
3.  **When the code and the tutorial disagree, change the tutorial
    first.** If building a chunk shows that the interface it describes
    is wrong, change the vignette in its own commit, say why in the pull
    request, and have it reviewed. Then build to the new chunk. Never
    change the code’s interface and leave the vignette describing the
    old one.
4.  **Real output, not illustration.** A chunk that evaluates shows the
    output it produced. Remove any hand-written output for it.
    `eval = FALSE` stays only on a chunk that can’t run in CI, and the
    vignette’s Status block or the chunk’s text says why: shell setup, a
    resource CI lacks (a PLINK binary, a genotype fileset), or behaviour
    a named later ticket builds. Hand-written output under such a chunk
    is marked `# illustrative`, and is shaped exactly like what
    opengwasr returns.
5.  **Offline everywhere.** API vignettes replay httptest2 recordings of
    the real API. Local Source vignettes read the example Store Releases
    bundled in the package, and evaluate wherever Python and ogquery are
    available (in CI, with `RETICULATE_PYTHON`). On CRAN they show the
    code unevaluated. Unit tests run against the fake Data API in
    `tests/testthat`. None of these touches the network on CRAN or
    in CI. The one test that needs it, a Genotype Store read in
    reticulate’s automatic Python, runs only with
    `OPENGWASR_TEST_MANAGED_PYTHON=true` (it needs uv and the internet).
    Tests that need something of the machine skip, naming the variable,
    unless it is set: `OPENGWASR_PLAIN_PYTHON` (an executable Python
    with ogquery but not its `genotype` extra; CI’s Windows job sets it
    to its own), `OPENGWASR_TEST_PLINK2`, `OPENGWASR_PYTHON_OGQUERY20`
    and `OPENGWASR_TEST_PANUKB_STORE`. Never commit a path from your
    machine.
6.  Errors are classed conditions, and tests assert on the class, not on
    the message text. Comparing a condition’s message with the API’s own
    message (from `fixtures/errors.json` or the raw API) is allowed: it
    tests that the message was passed on, not how it is worded. An API
    error keeps the API’s message and takes its class from the API’s
    code; opengwasr checks only what the API can’t ([ADR 0002,
    clarification of 22 November
    2026](https://opengwas.github.io/opengwasr/docs/adr/0002-one-set-of-verbs-dispatching-on-an-explicit-source.md)).
7.  **The capability table stays current.** A ticket that adds or
    changes a capability updates `inst/capabilities.yml` in the same
    pull request (its status, its tests and its chunks);
    `tests/testthat/test-capabilities.R` checks that the file names real
    functions, chunks and test files, and `vignettes/capabilities.Rmd`
    derives its vignette column from the chunks’ `eval` options.

## Testing against the fake Data API

Unit tests talk to a fake Data API, `fake_api()` in
`inst/fake-api/fake-server.R`: its routes, scenarios, limits, recorded
request bodies and error bodies are defined there once, with its data
(`world.json`, `errors.json`, `openapi.json`, `shapes.json`,
`align-*.csv`) beside it. It is installed with the package, and the
exported
[`og_fake_api()`](https://opengwas.github.io/opengwasr/reference/og_fake_api.md)
starts it (over a socket, through webfakes’ exported
`local_app_process()`, so it uses only public interfaces), so downstream
packages (TwoSampleMR) test against this copy and never vendor one. The
parity answers stay in `tests/testthat/fixtures/parity/` and are handed
to the starter as `parity_dir`. Its server dependencies (webfakes,
callr, withr) are in Suggests:
[`og_fake_api()`](https://opengwas.github.io/opengwasr/reference/og_fake_api.md)
refuses with `opengwasr_fake_api_missing_package` when one is missing,
and nothing else in the package loads them. The in-process dispatcher is
opengwasr’s own suite’s speed-up, not part of what ships: it reads
httr2’s mock hook and webfakes’ internal `path_match()`, so it lives in
`tests/testthat/helper-fake-api.R`. opengwasr’s tests call
`local_fake_api()` there, which adds `parity_dir` and serves in-process
by default, or through
[`og_fake_api()`](https://opengwas.github.io/opengwasr/reference/og_fake_api.md)
with `socket = TRUE`. It has two modes, and the same app serves both.

- **In-process (the default).** `fake <- local_fake_api()` once at the
  top of a test file. Requests that opengwasr’s transport makes to
  `fake$url()` are answered by the fake’s own handlers in the test’s R
  process (`fake_dispatch()` in `helper-fake-api.R`, through
  [`httr2::local_mocked_responses()`](https://httr2.r-lib.org/reference/with_mocked_responses.html)):
  no socket, no second process, about 1 ms a request. Write tests as you
  would for any other: `test_api("...", { ... src ... })` binds `src` to
  a Source for the fake (and for the dev Data API too when `.Renviron`
  provides it); `fake_set(fake, "paging", "offset", "cursor")` switches
  a scenario on for one test;
  `raw_api(fake$url(), fake_key, "_fake/bodies")` reads what the fake
  recorded. To change what the fake does, add a route or a scenario in
  `inst/fake-api/fake-server.R`, and both modes get it. The in-process
  response object implements only the `res` methods the handlers use
  (`set_status()`, `set_header()`, `set_type()`, `send()`,
  `send_json()`, `send_status()`); a handler that needs another fails
  loudly, and you add it to `fake_dispatch()`. A downstream package
  starts it with
  `fake <- opengwasr::og_fake_api(env = testthat::teardown_env())` and
  builds a Source with `og_api(url = fake$url())` and
  `OPENGWAS_DEV_KEY = fake$key`; see
  [`vignette("testing-against-the-fake-api")`](https://opengwas.github.io/opengwasr/articles/testing-against-the-fake-api.md).
- **Socket (`local_fake_api(socket = TRUE)`).** The same app served by
  webfakes in a second R process, over a real socket. Use it only for a
  test that is about the transport: what curl does with a per-request
  timeout, a connection that can’t be made or breaks, an interrupt in
  the middle of a request. These live in `test-transport.R` (or beside
  their subject, with a comment saying why). A test that merely needs a
  slow or failing answer doesn’t: the fake’s `delay_ms` and error
  scenarios work in-process, and the deadline logic runs on the virtual
  clock (`local_virtual_clock()`).

Not covered by any test yet: a connection that drops mid-response, and
an interrupt in the middle of a request (the interrupt is tested only
with mocked Jobs).

Test files run in parallel (`Config/testthat/parallel: true`), so a file
must not depend on state another file leaves behind; each starts its own
fake. testthat uses 2 workers by default; set `TESTTHAT_CPUS` for more
locally. Live tests share the dev Data API, so they only read, or submit
and clean up their own Jobs.

If an assertion can’t pass in-process, it is a transport test: move it
to socket mode, don’t weaken it. Live tests and the vignettes’ httptest2
replays are unaffected.

### Parity with the real Data API

`test-parity.R` checks that the API Source and a Local Source return the
same data frame for each query of a golden set, and that each returns
what the real Data API would return. Three files in
`tests/testthat/fixtures/parity/` hold it:

- **`queries.json`, the golden set.** Each query is an opengwasr call
  (`verb`, `args`) over a source set of the example Store Releases in
  `inst/stores` (`source`). It also lists the Data API requests the API
  Source makes for that call (`requests`): their endpoints and bodies,
  recorded once from opengwasr’s own requests and checked by hand.
- **`generate.py`, the generator.** It answers every request as the real
  Data API would. It follows ogdb-api’s own code, citing its lines, and
  reads the releases through ogquery’s public API. It never calls
  opengwasr.
- **`answers.json`, its output.** The header names the ogquery version,
  the ogdb-api commit and the bundle the answers came from.

`local_fake_api(parity = "<source set>")` serves those answers. A
request without a generated answer gets a 500 that names it.

Regenerate the answers from the package root, with a Python that has
ogquery:

``` sh
python -I tests/testthat/fixtures/parity/generate.py
```

Regenerate them, and review the diff, whenever any of these change:

- the golden set;
- the example Store Releases;
- the ogquery version;
- the ogdb-api commit the generator follows. Update `OGDB_API_COMMIT`
  and the cited lines first.

When opengwasr’s requests for a golden query change, the parity tests
fail with the fake’s 500. Record the new request in `queries.json`,
check that its body is what the call means, and regenerate.

A parity failure is a defect in one of the two Sources, or a change in
the real API. It is never something to adjust in the fake. When
something is known to differ, `test-parity.R` lists it under “Known
differences”, with the issue that resolves it.

## Adding a query

A query that returns Associations is a thin spec over one engine,
`association_query()` in `R/association-query.R`. The engine owns the
pipeline: the call’s deadline, Store Releases and Analyses, the
original-units check, rsID resolution, splitting into Jobs and running
them (or only submitting them, under
[`og_submit()`](https://opengwas.github.io/opengwasr/reference/og_submit.md)),
combining the pieces, the Jobs’ row counts and truncation, shaping the
columns, ordering and provenance. A query method checks the arguments
only it has, then calls the engine with its endpoint and what is
specific to it. It never re-implements a step of that pipeline.
[`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
is the model:

``` r

og_tophits.og_api_source <- function(src, analyses, threshold = 5e-8, limit = 1000,
                                     observed_only = FALSE, clump = TRUE, r2 = NULL, kb = NULL,
                                     original_units = FALSE, releases = NULL) {
  check_tophits_arguments(src, threshold, limit, clump, r2, kb)
  association_query(src, "api/tophits", analyses, observed_only, original_units, releases,
                    body = list(threshold = threshold, limit = as.integer(limit)),
                    analyses_per_job = tophits_analyses_per_job(limit), order = "strength",
                    truncated = function(ids) truncated_message(analyses_who(ids), limit, "top hits", threshold),
                    spec = list(clump = if (clump) list(r2 = r2, kb = kb, limit = limit, threshold = threshold)))
}
```

What the method can say:

- `body`: the endpoint’s own fields, the same in every Job. The engine
  adds `analyses`, `observed_only` and `releases` (and `variants`)
  itself, always explicitly, so the API’s defaults never apply. A Job’s
  body is `variants`/`variant`, `analyses`, `body`’s fields, any other
  contributed field, then `observed_only` and `releases`; the order is
  part of what a vignette recording matches.
- `variants = variants`: the query takes rsIDs and CPRAs. The engine
  resolves the rsIDs first and splits the CPRAs across Jobs
  ([`og_associations()`](https://opengwas.github.io/opengwasr/reference/og_associations.md)).
- `analyses_per_job`: fewer Analyses per Job than the API’s limit, for
  example when each Analysis may return many rows.
- `order`: how the rows of several Jobs are merged into the API’s order,
  which one Job’s rows are already in (`merge_jobs()`): `"genome"` (the
  default: ogdb-api’s `row_key`, GWAS Store, Store Release and Analysis
  as text, then genome order, by `order_associations()` on the API
  Source and by ogquery’s `genome_key` on a Local Source) or
  `"strength"` (top hits: GWAS Store, Store Release and Analysis, each
  Analysis’s own order kept, strongest first). So the answer never
  depends on how a query was split.
- `truncated`: the endpoint cuts rows off at a `limit`. Each Job must
  then report `total` and `truncated`, and the engine checks both
  against the rows it read; without it, a Job’s `total` is its rows.
  When a Job was cut off, the engine warns (`opengwasr_truncated`) with
  the message `truncated(ids)` gives; build it with
  `truncated_message()`.
- `spec`: one list for what a few queries add, never more named
  arguments. `all_analyses = TRUE` lets `analyses` be `NULL` (every
  Analysis of the Store Releases; metadata is looked up once, for the
  Analyses in the result, in `finish`: the one thing a `finish` may look
  up, against the pinned Store Releases; an error there is the API’s).
  `one_variant = TRUE` sends one CPRA per Job as `variant`.
  `interval = list(chromosome, start, end, limit)` cuts a range into
  windows. `clump = list(r2, kb, limit, threshold)` clumps each
  Analysis’s top hits with the Source’s LD resource (no verb takes an LD
  argument: ADR 0006, clarification of 25 November 2026), on the server
  in its LD Store or, with a Local Source’s PLINK Reference, on this
  machine.
  [`og_phewas()`](https://opengwas.github.io/opengwasr/reference/og_phewas.md)
  (`all_analyses`, `one_variant`),
  [`og_range()`](https://opengwas.github.io/opengwasr/reference/og_range.md)
  (`interval`) and
  [`og_tophits()`](https://opengwas.github.io/opengwasr/reference/og_tophits.md)
  (`clump`) are each a few lines over it.

Inside the engine every part of a request is a **contribution**, a list
the engine reads the same way whatever made it, so the next spec field
adds a contribution, not a branch:

- `dim`, a split dimension (`split_dim()`, `split_interval()`), or
  `along = "<name>"` to follow another contribution’s (clumping follows
  the Analyses, `"scope"`);
- `body(chunk)`, the fields one piece adds to a Job’s body (a field of
  the endpoint’s own `body` is replaced in its place: PLINK clumping
  fetches the API’s most top hits whatever `limit` is);
- optionally `analyses_per_job` (fewer Analyses a Job: clumping on the
  server takes one), `truncated(ids)` (its own truncation message),
  `group(chunk)` (Jobs submitted grouped by its value: clumping, by LD
  Store; the answer keeps piece order) and
  `finish(rows, results, pieces, call)`, which returns
  `list(value, provenance, truncated)` from the shaped rows: further
  columns, provenance fields, and which Jobs it cut rows off (one flag
  per Job, in piece order).

`clump_contribution()` in `R/clump.R` and `plink_clump_contribution()`
in `R/plink.R` are the worked examples.

Provenance records the method’s own arguments as the user gave them,
read from its frame. So call the engine directly from the method, and
don’t reassign an argument before the call. An argument the method gains
is recorded automatically.

An LD operation
([`og_ld_matrix()`](https://opengwas.github.io/opengwasr/reference/og_ld_matrix.md),
[`og_ld_proxies()`](https://opengwas.github.io/opengwasr/reference/og_ld_proxies.md),
[`og_ld_reflookup()`](https://opengwas.github.io/opengwasr/reference/og_ld_reflookup.md),
[`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md))
is a thin spec over the LD engine, `ld_query(src, path, variants, spec)`
in `R/ld-query.R`. The LD is the Source’s (`ld_resource()`). Its `spec`:

- `pieces(n, limits)`: how `n` CPRAs split into Jobs, a list of index
  vectors, each one Job, under `limits`, the Source’s
  (`job_limits(src)`: the API’s Job caps, none on a Local Source, which
  answers in one request);
- `body`: its fields, the same in every Job, or
  `function(cpras, store, rows)` of a piece’s CPRAs, its LD Store’s row
  of
  [`og_ld_stores()`](https://opengwas.github.io/opengwasr/reference/og_ld_stores.md)
  and the rows of `variants` in its set (clumping’s scores and default
  `r2`);
- optionally `sets`, a vector over the rows of a data frame `variants`:
  the rows of each value are answered on their own, each set in the LD
  Store of its own Assigned Ancestry
  ([`og_clump()`](https://opengwas.github.io/opengwasr/reference/og_clump.md)’s
  `id`, unless `by_analysis = FALSE`). Without it, every variant is one
  set, in one LD Store;
- `assemble(results, ctx)`: its value from the Jobs’ `list(rows, job)`,
  in piece order (pieces in set order), whatever order they were
  submitted in: Jobs are submitted grouped by LD Store, through the
  association engine’s `submit_order()`;
- optionally `provenance(results, ctx)` (further provenance fields:
  clumping’s `clump`), `absence_is_answer = TRUE` (the answer is which
  variants the LD Store holds, so absent variants are rows, not a
  warning) and `local(ctx)`, how it reads a Local Source’s PLINK
  Reference, returning `list(value, provenance)`; a query without
  `local` has a Local Source method that refuses.

`ctx` has `cpras`, `absent`, `variants` (what the user passed),
`rsid_map` (`rsid` and `cpra` of each rsID resolved), `unresolved` and
`sets` (each `id`, `rows`, `cpras`, its LD Store’s row `store` and how
it was chosen, `choice`, and its Jobs’ `results`, in piece order, and
`absent`; a query without `sets` has one, whose `store` is the LD
Store); `local` gets `matched` (`cpra` and `rsid` of each variant the
reference holds), `row_rsid` (each row of a data frame’s rsID in the
reference, `NA` if none: every row is matched by its own `rsid`, else
its CPRA’s), `plink` and `call` (the method’s, for its conditions)
instead of the Jobs’ parts. The LD engine chooses the LD Store
(`choose_ld_store()`), resolves rsIDs and warns about absent variants.

Both engines, and the variant lookups (`lookup_query()`), sit on one
scaffold, `engine_query()` in `R/query-plan.R`: the method’s arguments,
the call’s deadline, the record of the call, a plan whose finish
attaches provenance, and `run_query()`, which keeps
[`og_submit()`](https://opengwas.github.io/opengwasr/reference/og_submit.md)
working. A query of a new kind builds on `engine_query()` the same way,
following the query-plan contract at the top of `R/query-plan.R`.

## Pull requests

- One purpose per pull request. Name the issue (`Closes #n`).
- Every check must pass: `R CMD check --as-cran` on Linux, macOS and
  Windows with no errors, warnings or notes, and the CLA.
- Update the documentation when behaviour changes.

## Licence

By contributing, you agree that your contribution is licensed as
described in the CLA you signed. opengwasr is released under
GPL-3.0-only
([LICENSE.md](https://opengwas.github.io/opengwasr/LICENSE.md)).
