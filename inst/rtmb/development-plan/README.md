# Requirements-driven FIMS → RTMB development plan

[Grant backend integration plan](GRANT_BACKEND_INTEGRATION.md) records the pinned
branch comparison, semantic probes, ownership boundaries and staged integration
gates reviewed on 16 December 2026.
The [first executable Schedule slice](GRANT_SCHEDULE_FIRST_SLICE.md) records the
initial adapter implementation and its numerical acceptance evidence.
The [native integration slice](../integration/README.md) extends that evidence
through native initialization, FIMSFit, sdreport and serialized-fit rebuilding.
[The merged branch validation](../integration/MERGED_VALIDATION.md) records the
17 December integration and full default-suite results.

Requirements baseline reviewed **14 December 2026**; architecture priorities
updated **15 December 2026**. Repository baseline commit
`ec88a460e6df7eaf578d48f96712cfa0e4a2fa3a`. Status: proposed delivery plan for team
review. No staffing level, release deadline, owner reassignment, or feature waiver
has been assumed. This task changes planning documents only.

**Recommendation:** treat the RTMB work as a requirements-preserving product
migration. Start with one complete reference assessment that connects the user
specification, scientific mathematics and inference implementation, including
fitted recruitment random effects; then extend to multiple effective fleets and
the required biology/data modules. A release also needs forecasts, reference points,
uncertainty, reporting and analyst workflows; equation-level SS comparisons alone
do not close those requirements.

## Primary design focus: three distinct contracts

The development plan is organized around the three priorities you specified:

1. **The user-facing model specification:** a readable, versioned, validated way
   to declare model structure, data, biological/statistical assumptions and run
   intent, without exposing AD objects or backend registry plumbing.
2. **The mathematical representation of the scientific model:** explicit states,
   equations, probability factors, supports, timing and observation operators in a
   canonical representation that can be reviewed independently of RTMB code.
3. **The computational and statistical inference implementation:** a traceable
   parameter/target compiler and execution plan for maps, transforms, priors and
   Jacobians, random-effect integration, optimization/sampling, uncertainty and
   reports, with numerical policies recorded explicitly.

[DIRECTORY_STRUCTURE.md](DIRECTORY_STRUCTURE.md) defines the package-compatible
layout and dependency rules. [LAYER_CONTRACTS.md](LAYER_CONTRACTS.md) defines the boundaries, an illustrative
model-spec fragment, the scientific/state/probability representation, inference
targets and the first reference-slice deliverables. Every work package and source
record requires evidence across these contracts. This is a proposed architecture;
the new schema/compiler are not claimed as already implemented.

The first architectural milestone is **one model expressed, understood, fitted
and reported consistently through all three layers**. Expanding the function
catalog follows that vertical slice. The requirements and v1.0 scope remain
intact; this emphasis changes how the work is designed and accepted.

## What this plan covers

The input is **FIMS Requirements Full.xlsx**, reviewed without modification.
Its SHA-256 is
`c9f320daf74a2ca99224e0a32a2d6d865d36212815e33ceaeb7bf28bdddf66cc`.
[Source review](SOURCE_REVIEW.md) describes the exact tabs, overlaps, ambiguities,
and historical versus RTMB status conventions.

| Source | Retained planning records | Role |
| --- | ---: | --- |
| FIMS Requirements Full | 286 | Broad capability catalog; preserve original numeric IDs |
| Requirements2Issues | 236 | Earlier issue decomposition; retain changes and historical labels |
| Copy of Requirments2Issues | 236 | Proposed release-scope view; 53 rows explicitly marked v1.0 `Yes` |
| C++ Requirements | 8 | Engineering outcomes to preserve or explicitly replace during migration |
| Total | 766 | Source records, with overlap; **not 766 distinct features** |

The `version` tab contributes 33 historical/reference rows. Two tabs are empty.
Ten C++ rows are a column legend, and 17 are blank; none are silently treated as
implementation requirements.

The release-scope view contains **53 `Yes` rows: 41 source `Done`, 8 `Current`,
and 4 `Planning`**. `Done` is a legacy/workbook claim, not an RTMB acceptance
result. All 53 have concrete acceptance criteria in [V1_ACCEPTANCE.md](V1_ACCEPTANCE.md).
All 766 source records have an owning work package, original location, source
labels, evidence assessment, scope disposition and acceptance route in
[requirements-register.json](requirements-register.json).

Use three nested scopes:

1. **Regression-safe RTMB assessment:** preserve approved existing behavior through
   a real model/fitting/reporting bridge and defined numerical/performance limits.
2. **Workbook v1.0 candidate:** close every explicitly flagged row, plus the
   infrastructure and quality prerequisites needed to make them work. A smaller
   release requires a recorded scope amendment; an empty flag is not evidence that
   a capability is unnecessary.
3. **Broader requirements program:** retain the remaining biology, spatial,
   ecosystem, model-family and workflow requests with discovery and implementation
   work. `Unknown` requires definition; `Never` requires an explicit disposition.
   Neither is quietly counted as delivered or dropped.

These are delivery gates, not new promised package version numbers. Current
experimental functionality remains distinct from a production backend replacement.

## Current baseline and actual gaps

The current checkout goes beyond our earlier biology prototype: it includes
optional catch-age and catch-length multinomial observations, an independent
nonlethal biomass survey, and an exported experimental `FIMS::fims_rtmb()` loader.
The plan uses that current baseline rather than the older chat description.

| Area | Current evidence | Delivery implication |
| --- | --- | --- |
| Biological/state kernels | Named groups; VB/empirical biology; M vectors; BH; explicit limited recruitment timing; plus group | Extend and decouple providers; do not rebuild working equations gratuitously |
| Fishing/survey | One effective fishing fleet, bounded and SS-hybrid catch solvers, one independent biomass survey | Multiple fishing fleets, richer selection/retention/discards and survey breadth need application work |
| Observations | Lognormal catch/index; optional integer catch-age/length counts through an age-selective adapter | CAAL, fractional/effective-count convention, DM, ageing-error operators and length-selective observations remain gaps |
| Inference | Small RTMB assessment objective and basic fits | Generic fixed/shared/random schema, priors/Jacobians, fitted recruitment random effects and full FIMS fitting/report adapters remain gaps |
| Packaging | Experimental loader, isolation/entry-point checks, sourceable tools | A loader is not a drop-in RTMB implementation of `fit_fims()` |
| Validation | Restricted FIMS/SS biology and trajectory comparisons | Preserve them while adding fitted multi-feature tactical assessments, forecasts and reference points |
| Framework | Archived paired RTMB/C++ tests for maps, sparse models, Laplace and uncertainty | These are positive framework evidence, not proof that the FIMS application already exposes those workflows |
| Production features | No complete RTMB production family, forecast or MSY/management-SPR workflow identified | These are explicit v1.0 work packages, not optional polish |

On 14 December, all **12 standalone check scripts** passed on RTMB 1.7 / TMB
1.9.20 / R 4.4.3, and the standalone package-entry test harness passed **15
checks** with no failures/warnings/skips. The entry harness substitutes the
checkout source path; it is not a fresh installed-package or full R CMD check.
The archived [technical audit](../technical-gaps/REPORT.md) also records experiments
with RTMB 2.0 / TMB 1.9.25. Full assessment-scale peak memory, installation and
performance remain release work.

## Delivery phases and exit gates

[WORK_PACKAGES.md](WORK_PACKAGES.md) defines 24 epics, proposed owner roles,
dependencies, core deliverables, acceptance and extension scope. Relative sizes
are planning aids. Convert them to estimates only after the team agrees fixtures,
acceptance criteria and available capacity.

| Phase | Work packages | Concrete exit gate |
| --- | --- | --- |
| P0 — baseline and decisions | WP00; reviews across all workstreams | Approved source/version, atomic acceptance cases, target scope, role ownership, issue links, fiscal-calendar interpretation and disposition of ambiguous/`Never` items |
| P1 — three-layer model foundation | WP01–02 | User-spec schema, canonical scientific representation and computational/target manifest demonstrated for one complete model; names/units/timing, maps/transforms/Jacobians and lifecycle reconcile across all three layers |
| P2 — population and biological modules | WP03–06, WP09 | Two effective fishing fleets plus independent survey; required sex/group/timing/initialization behavior; independent growth/maturity/fecundity/M/recruitment/selection contracts with golden cases |
| P3 — observations and likelihoods | WP07–08 | CAAL, agreed multinomial count convention and linear DM fitted through the common observation layer; missingness, bins, sampling dependence, age error and zero limits validated |
| P4 — fitted assessments and production family | WP10–11, WP15 | Matched real IID-recruitment assessment with maps/priors and marginal uncertainty; known-posterior and real MCMC workflow; Pella-Tomlinson production model with tested limit conventions |
| P5 — management and analyst workflows | WP12–14, WP16, WP19 | Validated profiles/retros/residuals, saved-state multi-fleet forecast, SPR/MSY and uncertainty, reproducible simulation, stable accessible reports and forecast handoff |
| P6 — release qualification | WP17–18, WP22 | All 53 v1.0 rows accepted or explicitly amended; realistic tactical-model bridges, supported-platform install/numerical/performance results, documentation and analyst walkthrough |
| P7 — broader assessment extensions | WP20, WP23; extension scopes in earlier packages | Approved spatial/tagging and advanced forecast/MSE cases, plus prioritized additional biology/likelihood/model features; each closes its own independent evidence gate |
| P8 — ecosystem/research integration | WP21; dependent extensions | Scientifically defined coupled models with data/identifiability review, independent balance/limit checks and assessment-level evaluation |

Work is parallel only where dependencies permit. Data contracts and analyst
fixtures begin in P0/P1, diagnostics/report design begin before P5, and tests,
accessibility, documentation and measurement accompany every increment. The phase
labels indicate closure gates, not that those activities wait until the last phase.

```mermaid
flowchart LR
  P0[Baseline and acceptance] --> P1[Parameters and architecture]
  P1 --> P2[Population and biology]
  P2 --> P3[Data and likelihoods]
  P3 --> P4[Fitted assessment and production]
  P4 --> P5[Forecasts, reference points, reports]
  P5 --> P6[Qualified v1 candidate]
  P2 --> P7[Spatial and broader biology]
  P5 --> P7
  P7 --> P8[Ecosystem research]
```

The detailed dependency graph in the register is authoritative for work packages;
the diagram shows the main delivery sequence. In particular, WP13 forecasting
needs WP14 reference-point assumptions and WP15 model-family behavior. WP17 parity
cannot close before fitting, forecasts and reference outputs are available.

## First implementation backlog

These are proposed issue-sized starting slices, not created GitHub issues or
new assignments to the people listed in the workbook.

| Order | Slice | Deliverable / acceptance | Primary trace |
| --- | --- | --- | --- |
| T01 | Freeze the baseline and acceptance catalog | Resolve source precedence, 53 release flags, quarter labels and owner roles; select one real age-structured assessment plus one production case; publish decision log | WP00; all source rows |
| T02 | Three-layer reference-model contract | One analyst-readable spec normalizes into a canonical state/density graph, independently computed reference and auditable computational target; include named units/events/parameters and save/load behavior | WP01–02; all first-slice requirements; LAYER_CONTRACTS.md |
| T03 | Parameter/inference implementation and real IID bridge | R0/steepness/q/sigma_R, fixed/shared maps and transformed prior/Jacobian cases; then an identifiable FIMS case with mapped years and estimated deviations/SD, comparing joint/marginal NLL, mode, gradients, fit, covariance and derived SEs | WP10; V-R024, V-R096, V-R208–210; technical-audit P1 gap |
| T04 | Generalize state/removal accounting to two fishing fleets | Different annual F and selection, shared Z, per-fleet observations, independent nonlethal survey; preserve analytical totals and original single-fleet fixtures | WP03/WP09; V-R081, V-R079, V-R135, V-R228, V-R231 |
| T05 | Complete v1 biology/initialization paths | Time-varying empirical WAA; agreed traditional and SS-style VB parameterizations; estimable age maturity; supplied/estimated initial N; central uncertainty reporting | WP03–06; V-R143, V-R154–155, V-R158, V-R162, V-R179–182 |
| T06 | CAAL and linear DM observation slices | Explicit sampling contract, rectangular age-error boundary, noninteger/gamma policy, likelihood/derivative/zero-limit checks and growth/CV recovery | WP07–08; V-R004, V-R013–014, V-R025 |
| T07 | Production, reference-point and forecast vertical slices | Pella-Tomlinson fit and limit cases; independent SPR/MSY checks; saved fitted-state forecast with multi-fleet catch/F paths and explicit uncertainty | WP13–15; V-R044–045, V-R049–056, V-R070, V-R072, V-R078, V-R206 |
| T08 | Complete analyst/Bayesian/report qualification | MCMC target/diagnostics, profiles/retros/residuals, datum-level likelihood and covariance export, reproducible management tables and supported-platform performance/install checks | WP11–12/WP16–18/WP22; remaining v1 rows and cross-cutting quality requirements |

T03 starts as soon as the minimal T02 schema is usable; do not wait for every
possible temporal/covariance extension. T04/T05 and observation-contract design
can then proceed independently where staffing permits. Do not expand the life-
history function catalog faster than the parameter/data/report contracts can
estimate, validate and expose those functions.

## How a requirement is accepted

A closed requirement needs a reviewable evidence bundle across the user-spec,
scientific-mathematics and computational/inference contracts in
[LAYER_CONTRACTS.md](LAYER_CONTRACTS.md):

1. Source ID(s), approved interpretation, units/dimensions/timing and declared
   relationship to duplicate/parent requirements.
2. Implemented user path and parameter/report schema, including fixed/free/shared/
   random roles and any likelihood/Jacobian constants.
3. Independent known-value or pinned-reference case; gradients where estimation
   depends on the feature, plus meaningful boundary and failure cases.
4. A combined case that exercises interactions: for example CAAL with growth CV,
   or mapped random effects with derived uncertainty, or multi-fleet forecast units.
5. Reproducible provenance, documentation, reviewed tolerance/Monte Carlo criteria,
   and the responsible scientific/engineering review.

For a purely usability/process item, the equivalent evidence is an analyst or
contributor walkthrough, accessibility/install check or measured benchmark rather
than a derivative test. Exact text counterparts may share an accepted evidence
bundle after reconciliation; broad semantic overlaps must be reviewed before
merging. An approved exclusion/waiver or superseded C++ mechanism is a recorded
scope decision, not a claim that its behavior was implemented.

Keep the existing FIMS/SS fixture tolerances unchanged. Establish separate
predeclared tolerances for new full-precision models, derivatives, uncertainty,
platform comparisons and stochastic recovery; SS text precision is not a generic
error budget for all calculations. Record optimizer/inner-solver stopping rules
and compare common-point objectives/covariances before interpreting fit differences.

For Bayesian work, explicitly decide joint versus marginal target, scale of
priors and treatment of transforms. For recruitment, separately define expected,
bias-adjusted and realized recruitment. For forecasts, pending next-year
recruitment must be filled by the forecast policy, not mistaken for zero births.
For reference points, choose equilibrium, fleet-allocation and nonstationarity
assumptions before calculating management quantities.

## Release definition and decisions to settle

The RTMB backend is a replacement candidate only when:

- Every one of the 53 flagged release rows has accepted RTMB evidence or a
  formally recorded scope amendment. No `Done` label is carried over as proof.
- Reconciled legacy non-regression requirements and supporting architecture,
  installation, performance, reporting and accessibility gates also pass.
- At least one combined fitted age-structured tactical case, a production case,
  forecasts and management reference quantities are independently bridged.
- Random-effect integration, posterior targets and uncertainty are exercised
  through the actual FIMS interface, not just generic RTMB framework probes.
- Supported dependency pairs/platforms and measured resource budgets are published;
  clean installation and a complete analyst workflow succeed.
- Every broader/ambiguous/excluded source item still has an owner and disposition;
  the program has not silently lost the non-v1 catalog.

P0 decisions:

| Decision | Proposal / reason |
| --- | --- |
| D01 — baseline, deadline, capacity and calendar | Confirm the release-scope tab's authority. Preserve original quarter strings; their month labels look fiscal, e.g. `2027_Q1(Oct-Dec)`, not calendar Q1. Several historical targets need rebaselining. No calendar schedule is promised here. |
| D02 — explicit exclusions | Reconcile `Never` for VPA, phased estimation, bias ramp and decision-tree diagnostics against other tabs and the earlier broad SS ambition. Keep any SS numerical-compatibility mode distinct from a required user feature. |
| D03 — definition and duplicates | Refine Unknown/broad research items, weighting, validation methods, timing and forecast horizons; link the 232 exact earlier/current issue-text counterparts and separately review changed/semantic overlaps. |
| D04 — public interface and compatibility | Choose the RTMB `fit_fims()` migration path, result/schema compatibility, deprecation policy and experimental/stable gates. The existing loader does not make this choice. |
| D05 — dependency/performance policy | Select supported RTMB/TMB pairs using the recorded audit; do not infer arbitrary version compatibility. Measure real workloads across tape, evaluation, reporting, simulation, optimization and peak native memory, then agree budgets. |
| D06 — scientific conventions | Approve multinomial effective/noninteger counts, linear DM, CAAL sampling dependence, rectangular age-error orientation, recruitment bias/transform targets and production/reference-point parameterizations. |
| D07 — C++ work outcomes | Preserve numerical stability, memory ownership, generic variability, simulation and transform outcomes. Inlining/Rcpp-specific mechanisms may be superseded only with documented correctness/performance evidence and owner review. |
| D08 — model compatibility profiles | Select actual tactical SS/ASAP/BAM/AMAK/WHAM and production cases needed by users. The master SS row asks for tactical assessment capabilities, not every SS switch. Broader SS coverage remains a prioritized extension program. |

## Using and maintaining the plan

- Start with this phase plan and [LAYER_CONTRACTS.md](LAYER_CONTRACTS.md), then [WORK_PACKAGES.md](WORK_PACKAGES.md) for delivery
  details and [V1_ACCEPTANCE.md](V1_ACCEPTANCE.md) for release sign-off.
- Use [requirements-register.json](requirements-register.json) for issue import,
  filtering, source lookups and traceability. It preserves all source labels and
  cells; no requirement is marked closed by this planning exercise.
- [SOURCE_REVIEW.md](SOURCE_REVIEW.md) records scope/reconciliation findings.
- `build-register.py` rebuilds generated registers using R's readxl/jsonlite typed
  readers. It verifies the source hash, counts, unique IDs, release coverage and
  acyclic work-package dependencies, and confirms the workbook remains unchanged.
  It rejects a different source hash until the baseline and row-specific criteria
  are reconciled. It does not rewrite this manually reviewed phase plan.

```sh
python3 inst/rtmb/development-plan/build-register.py "/path/to/FIMS Requirements Full.xlsx"
```

Original workbook lead names, issue references and dates are retained as source
metadata. Proposed owner roles and phases are planning recommendations; they are
not changes to assignments, GitHub issues, schedules, or release commitments.
