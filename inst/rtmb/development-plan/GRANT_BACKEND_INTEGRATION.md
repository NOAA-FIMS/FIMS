# Integrating the RTMB backend and model architecture

Initial review: 16 December 2026. The historical branch comparison below uses
that pinned baseline. Integration was completed on 17 December on
`dev-rtmb-architecture-integration` through backend revision `e83663a4`;
[merged validation](../integration/MERGED_VALIDATION.md) records current results.

[First executable slice](GRANT_SCHEDULE_FIRST_SLICE.md): the empirical reference
now runs through pinned Grant year-step kernels with state, likelihood,
derivative, Laplace and fit parity evidence. The subsequent
[native integration slice](../integration/README.md) now validates initialization,
FIMSFit, sdreport and serialized-fit rebuilding against a reviewable backend
extension patch. A branch merge and full-suite acceptance remain pending.

## Decision

Use Grant's branch as the production execution foundation. Preserve our versioned
user specification, backend-neutral scientific graph, inference-target contract,
and independent reference evaluators. Build an adapter between the scientific
contracts and Grant's module, schedule, parameter and density infrastructure.
The current `R/backend_rtmb.R` remains a reference implementation during migration;
it should not become a second permanent production fitting engine.

```mermaid
flowchart TD
  A[User specification: structure, data, assumptions] --> B[Scientific graph: equations, states, events, probability factors]
  B --> C[Inference target: free parameters, integration, priors, measures]
  C --> D[Lowering adapter: capabilities, source map, backend inputs]
  D --> E[Grant backend: modules, schedule, RTMB, optimization, FIMSFit]
  B --> F[Independent reference evaluators]
```

The scientific event graph expresses model meaning; the execution schedule is its
backend realization. Neither the user specification nor the scientific graph
should depend on RTMB objects, optimizer choices, registry offsets or dotted
backend parameter names. Numerical policies that change predictions or support
must be visible in the model/compilation manifest.

## Pinned evidence and merge feasibility

- Architecture HEAD: `d0b118adf66bf2b8b1bd68b85dcf04f9ff237df9`.
- Grant HEAD: `dea5216f25ff8c4650df4bd2e5b38e3e5d797e61`.
- Fetched main: `43713d91dd40d2c51b2e0efc66ae3af94747d16b`.
- Common ancestor: `b1beb49b2c4e911f2a3f0c83dfb8a11a27a5d2fb`.
- The architecture and backend branches have 15 and 247 exclusive commits,
  respectively. Grant contains fetched main, plus 229 commits.
- `git merge-tree --write-tree --name-only HEAD origin/dev-rtmb-backend`
  completed without conflicts; simulated tree:
  `402c753a5a3585b1c47351860abb11f5f43337a6`.

This is text-merge evidence for committed HEAD only. Pending maturity work was
not included; checkpoint it and repeat the simulation before integration. No
working-tree checkout, index change or integration ref was made by the probe.

The simulated DESCRIPTION silently loses `jsonlite`, which our reader uses, and
lists RTMB in both Imports (>=1.9) and Suggests (>=1.7). Restore jsonlite to Imports,
retain one supported mandatory RTMB dependency, and review packaging as well as
text conflicts. Grant removes the production C++ engine; retain our independent
C++ fixtures as test oracles, not production compilation infrastructure.

## Responsibilities and interfaces

| Concern | Owner and implementation direction |
| --- | --- |
| User input | Our versioned schema, validation, defaults and field-path errors; retain Grant's native frontend |
| Scientific meaning | Canonical states, biology products, event timing, observation operators, likelihood measures and declared variants |
| Inference meaning | Native parameter identities, free/fixed/shared roles, random-effect integration, priors and coordinate conventions |
| Lowering | New adapter producing Grant initialization inputs, explicit capability checks and traceable mappings |
| Execution | Grant's `initialize_fims()`, module/forms registry, Schedule core, `fims_model()`, `fit_fims()` and FIMSFit reporting |
| Validation | Both existing suites plus independent R/double, Python and C++ reference evidence |

A proposed (not yet implemented) entry point is
`lower_scientific_model(graph, target, backend = "grant_schedule")`. Return the
backend inputs plus a manifest mapping user field → scientific node/factor →
native coordinate → backend parameter/map/report. Preserve stable scientific IDs.
Reject unsupported constructs with source paths rather than silently substituting
nearby forms. Record backend revision, core, numerical policy and transformations.

Select the core explicitly. Grant currently selects it via `options(fims.core)`;
a temporary wrapper must set and restore this locally, and record the selection.
Prefer an explicit core argument as the durable API. Reuse one fit/report workflow
with specification and graph provenance attached.

Grant's native frontend covers more models than our current schema. Do not force
all its variants through today's narrow schema. Expand canonical contracts and
normalize both frontends as their scientific coverage becomes explicit.

## Scientific reconciliation required

| Area | Evidence and required action |
| --- | --- |
| Recruitment | Base steepness BH curves agree after coordinate mapping. Grant's process uses a median and `exp(u)`; ours declares arithmetic-mean BH and `exp(u-sigma^2/2)`. Add an explicit mean-corrected process variant, including sigma dependence; retain Grant's existing semantics. |
| Lognormal observations | Grant's density accepts meanlog. Supply `log(mu)-sd^2/2` for our arithmetic-mean prediction; preserve normalization constants and the observed-data measure. |
| Timing | Use Schedule for spawning at 0.25 and surveys at 0.5. The annual core assumes start-year quantities. Schedule currently excludes spawning fraction 1, which our schema allows: reject or implement an explicit endpoint event. |
| Reproductive measure | Grant defaults to female fraction 0.5; our reference reports all mature biomass. Define the reproductive operator explicitly and compare B0 and derived outputs. A cancelling BH ratio can conceal a reporting mismatch. |
| Length-based maturity | Grant's maturity module is age logistic. Our length logistic needs joint `E[W*m]`, alongside `E[W]` and `E[m]`; multiplying the latter two changes the model. Add a biological form/operator, without disguised effective-maturity values. |
| Growth | Grant uses reference lengths L1/L2/k and endpoint SD models; ours uses Linf/k/t0 with constant CV. Pointwise means can match, but estimated coordinate constraints and SD models differ. Add a compatible form or a true nonlinear derived-parameter map. |
| Weight | `a = Wref/Lref^beta` is a valid coordinate conversion. Propagate the full derivative/covariance map; renaming parameters is insufficient. No coordinate-density Jacobian belongs in an ordinary MLE objective; priors require declared scales. |
| Probability policy | Grant smooths positive guards and adds/renormalizes length-bin probabilities. Our reference permits exact zero bins. Declare separate numerical/model profiles; do not hide differences by widening test tolerances. |
| Biology observations | Add explicit prediction sources and density registrations for length-at-age, length-weight and maturity counts. Grant's current data registry lacks our binomial maturity family. Record sampling/conditioning assumptions. |
| State indexing | Map Grant's extra terminal-year states explicitly. Match initial equilibrium, cohort deviations and first recruitment-deviation year. |

Grant's parameter maps support sharing within parameter names; they do not by
themselves encode every nonlinear scientific constraint. Derivative comparisons
across nonlinear coordinates need the full chain rule, including second-transform
terms for Hessians away from an optimum.

## Reproducible numeric probes

Run from the repository root after fetching the pinned Git object:

```sh
Rscript inst/rtmb/development-plan/probe-grant-backend.R inst/rtmb/development-plan/grant-backend-semantic-probe.csv
```

The script evaluates only selected function definitions from pinned source, not
the full package. [Results](grant-backend-semantic-probe.csv) show matching BH,
plus-group and mapped mean-length primitives. At sigma=0.45 and u=0, realized
recruitment is 803.295180 versus 888.888889. The tested joint reproductive-product
error is 0.04695842 kg/fish; length-bin smoothing changes probabilities by up to
1.655791e-7. The corrected lognormal mapping agrees to numerical precision.

Full Grant package and AD execution were not tested. This machine has RTMB 1.7
and rlang 1.1.7; Grant requires RTMB >=1.9 and rlang >=1.2.0. Run integration in a
supported isolated environment. Our older-runtime expm1 derivative finding must
be retested there before carrying any workaround into Grant's implementation.

## Integration sequence and acceptance gates

1. **Checkpoint and assemble.** Preserve unrelated local edits; checkpoint the
   maturity extension separately. Create an isolated integration worktree from
   the pinned backend, merge the checkpointed architecture branch, repeat conflict
   analysis, reconcile DESCRIPTION and run both existing suites. A clean merge
   does not establish scientific equivalence.
2. **Implement the adapter and smallest shared model.** Start with empirical
   at-age biology, one area, one sex category with an explicit reproductive
   measure, one catch fleet and one independent survey. Fix M, h, biology, F and
   process SD; retain recruitment deviations for 2001–2009, unfished initial
   equilibrium, spawning at 0.25 and survey at 0.5. Use marginal ML without
   priors. Add explicit empirical maturity and mean-recruitment operators where
   needed; reject missing capabilities rather than simplifying the case.
3. **Establish parity.** At common physical parameters and latent deviations,
   compare every state, observation, factor and normalizing constant, B0,
   reproductive outputs, gradients and Hessians with coordinate maps. Then compare
   latent modes, joint and marginal objectives, fits, covariance and derived
   uncertainty. Exercise first/terminal years, zeros, sparse data, sharing and
   tape rebuilds. Keep Grant's native-model regression tests unchanged in meaning.
4. **Extend and consolidate.** Bring the estimated growth, CV, weight and maturity
   cases through the same adapter. Route our public fitting API through Grant
   only after parity passes; retain independent references. Add sex/area,
   transitions and additional SS capabilities through explicit scientific
   contracts and the requirements acceptance matrix.

No workbook requirement is closed by this investigation. The first deliverable
is a shared empirical model with traceable semantics and passing parity evidence,
not a wholesale replacement of either frontend.
