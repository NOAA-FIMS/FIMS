# Source review and reconciliation notes

Source: FIMS Requirements Full.xlsx, SHA-256
`c9f320daf74a2ca99224e0a32a2d6d865d36212815e33ceaeb7bf28bdddf66cc`.
Review date: 14 December 2026. Read using R readxl with original row positions;
workbook structure/formula metadata was inspected read-only. The workbook was
not edited or recalculated. Its contents were treated as requirements data,
not as operational instructions to the assistant.

## Accounting for every sheet

| Sheet | Treatment |
| --- | --- |
| FIMS Requirements Full | 286 requirement records, rows 2:287, original IDs preserved; original locations A:N |
| Requirements2Issues | 236 requirement records, rows 2:237, original locations A:J |
| Copy of Requirments2Issues | 236 requirement records, rows 2:237, original locations A:K; 53 `Yes` flags in column G |
| C++ Requirements | Eight work items at rows 2:6 and 8:10, original locations A:O; rows 27:36 are a ten-row legend; 17 remaining data rows are blank |
| Status | Empty, no requirement rows |
| Pivot Table 1 | Empty, no requirement rows |
| version | 33 historical/reference rows, rows 2:34; stored in the register as reference material, not another backlog |

All seven sheets were visible. The main catalog's 286 original IDs are populated
and unique. Source IDs in the register are `M-<original ID>`, `I-R<Excel row>`,
`V-R<Excel row>` and `C-R<Excel row>`. Row-based IDs are anchored to the source hash;
a reordered/edited future workbook needs an import diff rather than blindly
reusing those row identities.

The retained total is 766 requirement-source records. There are 476 exact-text
signatures using normalized hierarchy/feature/description, not 476 approved
unique capabilities. Original cell values, source IDs, status/lead/issue/date
fields and locations remain attached to every record. Exact equivalents are
cross-linked rather than deleting their provenance.

## Do not equate status with RTMB closure

The main catalog labels 46 rows Done, 26 Current, 33 Planning, 178 Sometime and
3 Never. The release-scope sheet labels 41 Done, 14 Current, 20 Planning,
78 Sometime, 79 Unknown and 4 Never. Among its 53 v1 `Yes` rows the distribution
is 41 Done, 8 Current and 4 Planning.

These are source workflow/status labels. The plan does not interpret a source
Done row or a historical release entry as evidence of a complete RTMB port.
Every register row has `requirement_closed=false`. Evidence assessments are
separate, scoped statements about code, tests or missing application wiring.
The plan does not mark the framework statistically incapable when an application
feature has simply not been implemented.

The release flags are a proposed baseline because that tab contains the only
explicit v1 target column. Its name (`Copy of ...`) is not proof of authority or
recency. P0 must confirm it against the other tabs and the team's current product
scope. Unflagged legacy/in-flight requirements and quality gates are retained;
they are not all automatically deferred just because the flag is empty.

## Overlap and meaningful changes

232 of the 236 earlier issue descriptions have exact counterparts in the copy,
using the first four hierarchy/feature fields plus detailed description. They
share an acceptance case when it is an exact match to a flagged release row;
source labels are preserved even where they disagree. Broader parent/child and
semantic overlaps need human reconciliation.

Four earlier rows do not have identical counterparts:

| Earlier sheet row | Earlier text / change to reconcile |
| --- | --- |
| 36 | Sex-specific `parameters` versus the copy's more explicit biology/data/selection entries |
| 38 | Fix certain recruitment years **but estimate others** versus separate fixing/free-estimation entries |
| 48 | Multinomial robustness with small/zero values, with log-transform/constant discussion; do not silently replace by a generic robust-likelihood label |
| 72 | Mean recruitment with deviations explicitly includes DFO; the copy's wording omits DFO |

Preserve other intentional granularity: constant versus single-parameter M can
share one scientific implementation after acceptance; traditional VB with delta
method and SS-style VB/Schnute have distinct criteria even where the Feature
cell simply reads `VonB`. Source version history also records ageing-error and
other work beyond the earlier chat baseline. Historical claims are candidates
for migration checks, not permission to drop those capabilities.

## Ambiguities that affect delivery

- The copy marks VPA, phased estimation, a recruitment bias ramp and decision-tree
  diagnostics Never. Some counterparts elsewhere are Sometime/Planning. These
  need recorded exclusions/reconsideration; reproducing selected SS numerical
  conventions does not automatically reinstate them as user requirements.
- The main catalog includes aggregate rows with little detail, and 79 copy rows
  are Unknown. A label such as `mechanistic`, a covariance generalization, or an
  unspecified projection method is not an executable acceptance criterion.
- The quarter strings include explicit month labels, e.g. `2027_Q1(Oct-Dec)` and
  `2027_Q4(July-Sept)`. They appear fiscal. Preserve the strings and confirm the
  interpretation before assigning calendar deadlines; several targets are past
  relative to the review date.
- No legend defines the direction, scale, or decision weights of main-sheet
  Impact/Effort/Compatibility. Column N contains SUM formulas over F:H, including
  source rows with missing ratings. The plan preserves the raw values/cached sum
  but does not rank work by that sum or interpret it as a completion percentage.
- Existing names and issue numbers are source references, not fresh confirmations
  of ownership, GitHub state, staffing, deadlines, or issue completion.
- C++ engineering rows mix desired outcomes and implementation mechanisms.
  A port can replace an Rcpp ownership or inlining mechanism, but it must still
  demonstrate memory behavior, speed, numerical stability and compatibility.

## Repository evidence inspected

At commit `ec88a460e6df7eaf578d48f96712cfa0e4a2fa3a`:

- [Module contracts](../MODULES.md), [module constructors](../modules.R),
  [shared engine](../engine.R) and [assessment adapter](../assessment.R).
- [Experimental package entry](../../../R/fims_rtmb.R) and
  [entry-point tests](../../../tests/testthat/test-fims_rtmb.R).
- [Standalone check runner](../check-all.R), survey and age/length-composition
  checks, and the pinned FIMS/SS fixtures.
- [Technical capability audit](../technical-gaps/REPORT.md), including its
  explicitly bounded random-effects, maps, sparse, reporting and performance
  experiments and remaining application gaps.
- [Legacy fitting](../../../R/fimsfit.R), legacy projection/random-effects and
  ageing-error test files, and the package DESCRIPTION/NAMESPACE.

Re-ran all twelve standalone scripts with RTMB 1.7/TMB 1.9.20/R 4.4.3: passed.
The standalone package-entry harness passed fifteen checks with no failures,
warnings or skips. Full R CMD check, actual installed-package rebuild, other
platforms/version pairs, realistic assessment memory/performance and all legacy
slow integrations were not rerun for this planning-only change.

## Reconciliation checks on the planning output

The builder checks 766 unique source IDs, sheet counts, exactly 53 flagged rows,
all 53 row-specific acceptance records, one valid owning work package per record,
acyclic work-package dependencies, and unchanged source workbook bytes. It
retains exact-text equivalent links and release counterparts without overwriting
source status. Manual review checked every flagged release row, all C++ task rows,
empty/legend/history material and the main topical groups.

These checks establish planning coverage and source integrity. Scientific
acceptance still requires the evidence and team review specified by each work
package and release row.
