# opengwasr

An R package that is **thin**: the R face of the OpenGWAS Data API and
of ogquery, the Store Reader. Its value is a consistent, intuitive
interface, not logic of its own.

**Performance is the product:** correct but slow is a defect. Vectorise,
batch API calls, and never send a request per row in a loop; read each
result once. Fixtures prove logic, not speed: measure a budget at real
scale. See [opengwasdb’s
rule](https://github.com/opengwas/opengwasdb/blob/main/CONTRIBUTING.md#performance-is-the-product).

Read before changing anything: -
[CONTRIBUTING.md](https://opengwas.github.io/opengwasr/CONTRIBUTING.md),
“opengwasr is thin”: what opengwasr owns, and the **upstream gap** rule.
When a change needs behaviour that neither the API nor ogquery provides,
stop and report the gap on the issue. Never build it in R. -
[CONTRIBUTING.md](https://opengwas.github.io/opengwasr/CONTRIBUTING.md),
“Interface conventions”: names, argument order, columns, conditions,
accessors. Check every new export, argument, column and condition class
against them, and against the reviewed vignettes, which list the
interface. -
[CONTRIBUTING.md](https://opengwas.github.io/opengwasr/CONTRIBUTING.md),
“How work proceeds”: vignettes first, and each ticket turns its named
chunks on. -
[GLOSSARY.md](https://opengwas.github.io/opengwasr/GLOSSARY.md): use its
terms in code, documentation and issues, and none of its *Avoid*
terms. - [docs/adr/](https://opengwas.github.io/opengwasr/docs/adr/):
ADRs 0002 (one verb on either Source), 0003 (the Store Reader), 0006 (LD
on the Source) and 0007 (CPRA, 0.4.0 only).

When adding a query, or changing the association or LD engine, read
CONTRIBUTING’s “Adding a query”. When touching tests, read “Testing
against the fake Data API” and “Parity with the real Data API”.

Scope belongs to the issue you are working on. Work its acceptance
criteria and its assigned vignette chunks. Report anything else you
notice on the issue as a follow-up, and leave it unbuilt.
