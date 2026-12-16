# Work packages

These are dependency-based engineering work packages. Owner roles are proposals; original workbook leads remain in the source register.
Relative sizes are discovery aids, not staffed estimates or calendar promises. Every package needs a scientist/reviewer as well as an implementer.
The core phase applies to release work and its prerequisites; extension scope is not silently added to v1.0. See README.md for phase gates.

Every package must provide user-specification, scientific-mathematics and computational/inference evidence under LAYER_CONTRACTS.md. For a usability/infrastructure item, mathematical evidence means demonstrating that the scientific/statistical target is preserved, rather than inventing an equation.

## WP00 — Baseline, decisions, and requirement ownership

Phase: **P0**. Proposed owner: Product lead + assessment leads. Relative size: M.
Dependencies: None.
Traceability: 0 source records; 0 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Reconcile the three catalogs and C++ worklist; define atomic acceptance cases, v1 scope, fiscal labels, source owners, and waiver/duplicate rules.

**Acceptance.** Every source record has an accountable owner role, scope decision and acceptance reference; all 53 release flags are retained until an explicit scope amendment.

**Broader scope.** Maintain a versioned import/diff and decision log whenever the workbook changes.

**Baseline evidence and limits.** Workbook is the source baseline; status/quarter labels are not runtime evidence.

## WP01 — Three-layer model contracts, dimensions, units, and lifecycle

Phase: **P1**. Proposed owner: API maintainer + assessment scientist + inference engineer. Relative size: L.
Dependencies: WP00.
Traceability: 3 source records; 0 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Separate the user-facing declarative model specification, backend-neutral mathematical representation and computational/inference plan; freeze their versioned boundaries, named dimensions, units, event order and lifecycle.

**Acceptance.** One model round-trips from user specification to canonical scientific representation and independently checked computation without changing densities or timing; named-axis/unit/event checks and parameter/report source maps pass; no cross-model state leaks or unbounded retained memory.

**Broader scope.** Stage/size models, optional alternative backends and spatial contexts extend contracts without changing existing equations.

**Baseline evidence and limits.** inst/rtmb/modules.R; inst/rtmb/engine.R; R/fims_rtmb.R; current engine is annual and supports one effective fishing fleet.

## WP02 — Parameter registry, transforms, sharing, and temporal effects

Phase: **P1**. Proposed owner: Inference engineer + backend lead. Relative size: XL.
Dependencies: WP01.
Traceability: 56 source records; 5 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Lower scientific parameter/latent-variable declarations to a computational registry for natural/working scales, bounds, fixed/free/random/shared maps, priors, Jacobians, blocks and covariates; inference settings remain separate from model equations. Generic SD/CV functions share this registry.

**Acceptance.** Fixed/shared-map round trips and repeated fits agree with a C++ reference; analytic transformed-density/Jacobian checks pass; MLE and posterior targets apply Jacobians according to an explicit convention; unequal block lengths and forecast extension are tested.

**Broader scope.** AR/RW processes, cross-process covariance, hierarchical priors, environmental/regime links and spatial coefficients.

**Baseline evidence and limits.** Manual transformations and named parameter lists exist; generic map tests exist in technical-gaps. A complete FIMS parameter adapter remains a gap.

## WP03 — Population state, fleet structure, initialization, and removals

Phase: **P2**. Proposed owner: Population dynamics engineer + assessment scientist. Relative size: XL.
Dependencies: WP01, WP02.
Traceability: 52 source records; 3 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Multiple effective fleets with shared total Z, sex/group allocation, free initial N and initial F/equilibrium deviations; fleet types and catch/F/effort conditioning share population state.

**Acceptance.** Per-group abundance and catch accounting close with two fishing fleets and a nonlethal survey; supplied and estimated initial states reproduce independent references; catch/F mixtures and infeasible catches report diagnostics; legacy fleet identities survive import/forecast.

**Broader scope.** Retention, discard survival and separate discard fleets; seasonal timing and richer life-stage partitions.

**Baseline evidence and limits.** Shared annual engine and single-fleet roots/hybrid fixtures exist; multiple fishing fleets, free initial N/F and full intra-annual dynamics are not covered by the RTMB implementation.

## WP04 — Growth, size distributions, and weight/condition

Phase: **P2**. Proposed owner: Biology scientist + growth developer. Relative size: L.
Dependencies: WP01, WP02.
Traceability: 52 source records; 3 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Independent growth/distribution/weight modules: empirical time-varying WAA, traditional VB, SS reference-age VB/Schnute including below-Amin behavior, uncertainty and age-length keys.

**Acceptance.** Reference-age parameterizations, age-zero/plus-group limits, CV/SD schedules and E[W(L)] match analytical and pinned SS cases; gradients/derived SEs and time-varying empirical weights are checked; observation and population grids stay distinct.

**Broader scope.** Richards/Schnute, Gompertz, growth cessation, age-specific K, molt/transition growth, temperature and bioenergetic growth, tagging constraints.

**Baseline evidence and limits.** inst/rtmb/biology.R covers VB, constant CV, length-weight and normal integration; wider C++ growth capabilities require explicit porting.

## WP05 — Maturity, fecundity, and reproductive state

Phase: **P2**. Proposed owner: Biology scientist. Relative size: M.
Dependencies: WP01, WP02.
Traceability: 44 source records; 1 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Separate maturity and fecundity from the growth bundle; empirical and logistic age/length maturity, constant maturity, explicit spawning-output units and first-mature-age rules.

**Acceptance.** Mature biomass versus egg-output identities and units are explicit; length maturity/fecundity integrate jointly; empirical schedules and nonreproductive groups match independent calculations and pinned references.

**Broader scope.** Age/size/power fecundity, maternal effects, multiple broods, senescence, skip spawning and sex transition with abundance conservation.

**Baseline evidence and limits.** Length-logistic and empirical age maturity plus weight-proportional fecundity exist in bundled providers; logistic-age can be supplied as a schedule but is not an independent estimable module.

## WP06 — Natural mortality and stock-recruit functions

Phase: **P2**. Proposed owner: Biology scientist + population engineer. Relative size: M.
Dependencies: WP01, WP02.
Traceability: 61 source records; 4 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Preserve supplied/estimated constant and age-specific M and Beverton-Holt; make recruitment baseline, bias convention and timing independent modules.

**Acceptance.** Survival/equilibrium, B0/R0 linkage and stock-recruit identities pass on both biological and working scales; zero/tiny-rate boundaries and expected versus realized recruitment are tested without silently changing conventions.

**Broader scope.** Mean-with-deviations, Ricker, generalized/low-fecundity and nonparametric recruitment; Lorenzen and density/environment-linked M; bias-ramp scope follows an explicit decision.

**Baseline evidence and limits.** Constant/age-vector M and BH kernels are validated; general M functions and other stock-recruit families remain extensions.

## WP07 — Data contracts, CAAL, binning, and measurement operators

Phase: **P3**. Proposed owner: Observation developer + assessment data lead. Relative size: L.
Dependencies: WP03, WP04.
Traceability: 7 source records; 2 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** One observation schema for catch/index/age/length/CAAL with units, sampling time, group/sex and fleet identity, missingness, sampling relationships and age-error operators.

**Acceptance.** CAAL uses a conditional joint prediction and its own sample-size convention; rectangular true-age to observed-age matrices conserve probabilities; marginal and conditional samples are not double counted; age/length plus groups and unit conversions have golden cases.

**Broader scope.** Survey compositions, size-frequency, sex-specific samples, tag/genetic/close-kin data, alternative sampling designs and spatial measurements.

**Baseline evidence and limits.** Optional integer-count catch age/length observations exist for an age-selective adapter; CAAL and rectangular ageing-error behavior are not in this RTMB observation layer.

## WP08 — Likelihoods, weighting, and observation error

Phase: **P3**. Proposed owner: Statistical scientist + inference engineer. Relative size: L.
Dependencies: WP02, WP07.
Traceability: 19 source records; 3 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Multinomial (including approved gamma/noninteger convention), linear Dirichlet-multinomial, catch/index error families, datum-level contributions and weighting/variance semantics.

**Acceptance.** NLL/constants/gradients match independent implementations; zero observations/counts/probabilities and all-missing rows behave deliberately; DM approaches its multinomial limit; effective sample sizes, weights and residual definitions are documented.

**Broader scope.** Robust multinomial/DM, contaminated errors, estimated variance components and principled automatic weighting.

**Baseline evidence and limits.** Assessment currently uses lognormal catch/index and integer multinomial counts; it rejects noninteger counts. DM and generalized weighting remain gaps.

## WP09 — Selectivity, catchability, and independent surveys

Phase: **P2**. Proposed owner: Fleet/observation developer. Relative size: L.
Dependencies: WP02, WP03, WP04.
Traceability: 55 source records; 4 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Estimable age/length logistic, supplied and dome-shaped selection; time-varying/block selection; independent surveys with constant/log-q and shared/mirrored options.

**Acceptance.** Two fleet/survey selection curves and q values are independently recoverable; selected weights/compositions integrate selection jointly; supplied age effects and time-varying parameters survive maps, fitting and reports.

**Broader scope.** Power q, extra q SD, splines/GAM, stock-complex/vessel effects, maturity distortion, penalties and distinct retention selection.

**Baseline evidence and limits.** One independent biomass survey, age/length logistic and supplied age selection exist; generalized time-varying/domed selection and multiple surveys remain gaps.

## WP10 — FIMS estimation adapter and fitted random effects

Phase: **P4**. Proposed owner: Inference engineer + assessment statistician. Relative size: XL.
Dependencies: WP02, WP06, WP08.
Traceability: 58 source records; 7 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Connect model/parameters/data to fitting, maps and reports; MLE, priors, IID recruitment random effects, fixed/free/mapped years, marginal/joint targets and uncertainty.

**Acceptance.** A real matched recruitment-random-effects assessment agrees with C++ on joint/marginal NLL, inner mode, gradients, fits, covariance and derived SEs at common points; fixed/mapped years are respected; singular/failed Hessians remain visible.

**Broader scope.** AR/RW states, REML where scientifically defined, richer covariance models and additional optimizers.

**Baseline evidence and limits.** R/fimsfit.R still constructs DLL=FIMS; RTMB has a small assessment objective. Generic Laplace/maps/sparse probes pass but do not certify FIMS estimation.

## WP11 — Bayesian inference and posterior workflows

Phase: **P4**. Proposed owner: Bayesian statistician + API maintainer. Relative size: L.
Dependencies: WP10.
Traceability: 6 source records; 2 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Define joint versus marginal posterior targets, transformed priors/Jacobians, multi-chain sampling, reproducible draws and convergence diagnostics.

**Acceptance.** Analytic transformed-density checks and a small known-posterior case pass; real assessment chains meet pre-agreed convergence/Monte Carlo precision criteria; output includes chain/draw metadata, diagnostics and parameter transforms.

**Broader scope.** Prior/posterior comparisons, richer hierarchical posteriors and ensemble workflows.

**Baseline evidence and limits.** Workbook reports legacy MCMC as Done; the current RTMB prototype has no validated FIMS posterior sampling workflow.

## WP12 — Diagnostics, sensitivity, and analyst checks

Phase: **P5**. Proposed owner: Diagnostics developer + assessment analyst. Relative size: L.
Dependencies: WP10, WP11.
Traceability: 37 source records; 4 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Convergence/bounds/confounding, datum/component likelihoods, residual/fit plots, likelihood profiles, retrospective analyses and diagnostics that match the likelihood.

**Acceptance.** Known ill-conditioned/nonconverged models are flagged; profiles and retros are validated on a small stock; observed/predicted/weight/component labels reconcile with reports; graphics are accessible and reproducible.

**Broader scope.** Jitter, jackknife/LOO/hindcast, bootstrap sensitivity, prior/posterior plots, decision-tree diagnostics and ensemble diagnostics after scope clarification.

**Baseline evidence and limits.** Legacy diagnostic utilities and basic RTMB fit/gradient checks exist; complete ported diagnostic workflows need application-level evidence.

## WP13 — Forecasting and management inputs

Phase: **P5**. Proposed owner: Forecasting scientist + population engineer. Relative size: XL.
Dependencies: WP03, WP10, WP14, WP15.
Traceability: 54 source records; 7 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Forecast from saved fitted states without refitting, using the same model equations; preserve fleets, catch/F combinations, units, uncertainty and requested horizons.

**Acceptance.** First forecast state reconciles to the final assessment state; fleet identity/units persist; mixed catch/F management paths reproduce an independent example; deterministic and stochastic exceedance probabilities are validated with recorded assumptions.

**Broader scope.** HCR policies, rebuilding/retro adjustments, forecast regime/env scenarios and new fleet/spatial configurations link to extension work.

**Baseline evidence and limits.** Legacy projection tests exist; RTMB next_numbers is a state handoff, not a complete forecast module, and same-year recruitment can still be pending.

## WP14 — Equilibrium SPR/MSY and reference points

Phase: **P5**. Proposed owner: Reference-point scientist. Relative size: L.
Dependencies: WP03, WP04, WP05, WP06, WP09.
Traceability: 5 source records; 2 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Define equilibrium assumptions, spawning/yield units, fleet allocation and stock-recruit options; implement equilibrium SPR and MSY with uncertainty/reporting.

**Acceptance.** SPR(0) and unfished identities hold; numerical roots/optima agree with independent grids/analytic cases and pinned assessment examples; search boundaries/multiple optima/failure are explicit; reference-point uncertainty is validated.

**Broader scope.** Stochastic/nonstationary reference points and management-specific targets require separate definitions.

**Baseline evidence and limits.** Unfished spawning output per recruit exists; this is not a validated MSY or management SPR reference-point implementation.

## WP15 — Production and alternative population models

Phase: **P4**. Proposed owner: Production-model scientist + model-family developer. Relative size: L.
Dependencies: WP01, WP02, WP08.
Traceability: 39 source records; 2 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Port Pella-Tomlinson/biomass dynamics with model-family interface, fixed/estimated shape and documented limit cases; preserve SCAA as the age-structured family.

**Acceptance.** Schaefer/Fox limit conventions are documented and tested numerically; known trajectories, likelihoods and fits agree with an independent production implementation and a representative legacy/JABBA comparison.

**Broader scope.** ASPM, delay-difference, other data-limited, size/stage/cohort and crustacean/molt families after scientific scope decisions; VPA has a Never disposition to resolve.

**Baseline evidence and limits.** The RTMB engine is age-structured. No current RTMB production model was identified; workbook Current/Unknown entries need a dedicated implementation.

## WP16 — Stable reports, uncertainty, and management products

Phase: **P5**. Proposed owner: Reporting/API developer + assessment analyst. Relative size: L.
Dependencies: WP01, WP10, WP14.
Traceability: 22 source records; 4 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** A versioned machine/human-readable result schema, timestamp/provenance, parameters and full covariance, dimensional derived quantities, per-datum likelihood and forecast handoff.

**Acceptance.** Report fields reconcile to model dimensions/likelihood totals and delta-method calculations; saved/reloaded results regenerate tables/plots without refitting; an accessibility review covers public outputs and documentation.

**Broader scope.** SIS fields, stock-status summaries, decision tables, executive summaries, assessment reports, model-selection/bridging and ensemble products.

**Baseline evidence and limits.** Named RTMB prediction arrays exist and package loader is exported; full FIMS uncertainty/report/management compatibility is not established.

## WP17 — Independent model parity and assessment bridging

Phase: **P6**. Proposed owner: Validation lead + regional assessment scientists. Relative size: XL.
Dependencies: WP03, WP04, WP05, WP06, WP08, WP10, WP13, WP14, WP15, WP16.
Traceability: 11 source records; 0 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Choose representative tactical assessments and bridge old/new equations, parameters, fits and management quantities. Preserve pinned FIMS/SS fixtures and identify feature combinations actually used.

**Acceptance.** Every v1 feature has a signed acceptance case; cross-framework comparisons use aligned units/timing/objectives and unchanged justified tolerances; unexplained discrepancies block replacement rather than being relabeled framework limits.

**Broader scope.** ASAP/BAM/AMAK/WHAM, broader tactical SS, JABBA and length/crustacean/GMACs families use explicit compatibility profiles rather than a blanket all-SS claim.

**Baseline evidence and limits.** Restricted FIMS/SS fixed-parameter biology/trajectory/hybrid fixtures pass; full fitted tactical assessments and forecast/reference-point equivalence remain work.

## WP18 — Numerical quality, paired dependencies, performance, and release checks

Phase: **P6**. Proposed owner: QA/performance engineer + maintainer. Relative size: L.
Dependencies: WP10, WP11, WP13, WP17.
Traceability: 3 source records; 0 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Cross-platform correctness, dependency-pair policy, reproducibility, real-model memory and separate tape/evaluate/report/simulate/optimizer benchmarks.

**Acceptance.** Windows/macOS/Linux and required architectures meet pre-agreed error/performance budgets on representative models; fresh installs and repeated runs pass; peak native memory and failure cases are recorded with source/configuration hashes.

**Broader scope.** Parallel/cloud/HPC implementations and alternative backends only after measured bottlenecks and compatibility tests.

**Baseline evidence and limits.** Current 12 standalone suites and entry-point checks pass locally; technical-gaps records paired backend experiments, not full production-scale memory/performance certification.

## WP19 — Simulation, bootstrap, and predictive validation

Phase: **P5**. Proposed owner: Simulation/statistical scientist. Relative size: L.
Dependencies: WP03, WP08, WP10, WP11.
Traceability: 14 source records; 0 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Reproducible process-plus-observation simulation, prior/posterior prediction and parametric/bootstrap data generation using explicit sampling semantics.

**Acceptance.** Fixed-seed and distributional checks pass; simulate-fit studies recover known parameters with uncertainty/coverage assessed against predeclared Monte Carlo tolerances; missingness and group/fleet sampling match the data contract.

**Broader scope.** Closed-loop MSE and generic operating/estimation-model exchange link to WP23 after forecast integration.

**Baseline evidence and limits.** Synthetic examples and generic RTMB simulation probes exist; a production FIMS process/observation simulation interface is still missing.

## WP20 — Spatial state, movement, and tagging

Phase: **P7**. Proposed owner: Spatial/tagging scientist + dynamics engineer. Relative size: XL; research scope.
Dependencies: WP02, WP03, WP07.
Traceability: 72 source records; 0 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Area-specific biology and stochastic movement/settlement operators with explicit event order, observed tag groups and spatial units.

**Acceptance.** Identity/closed-area movement conserves abundance; known multiarea/tag-recovery cases identify intended rates; group/area dimensions, tag attrition and sampling likelihoods reconcile independently.

**Broader scope.** Connectivity, migrations, density/habitat/preference effects, correlated movement, natal fidelity, metapopulations and stage-specific spatial scales.

**Baseline evidence and limits.** Named groups are not movement/area dynamics. No current RTMB spatial/tagging model is established.

## WP21 — Multispecies, ecosystem, and bioenergetic interactions

Phase: **P8**. Proposed owner: Ecosystem scientist + model-family developer. Relative size: Unbounded until research scoped.
Dependencies: WP04, WP06, WP20.
Traceability: 40 source records; 0 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Define predator/prey, competition and environmental mechanisms, data needed, residual versus predation mortality and coupling across model families.

**Acceptance.** Independent ecological balances/limiting cases and identifiable small coupled models pass before assessment-scale deployment; diet/selectivity and covariance assumptions are documented and reviewed.

**Broader scope.** Functional/numerical responses, passive/switching prey preference, trophodynamics, thermal ration/metabolism, ecosystem forecasts.

**Baseline evidence and limits.** No current RTMB implementation evidence identified; this requires a scientific program, not just additional function names.

## WP22 — User/developer workflow, documentation, and accessibility

Phase: **P6**. Proposed owner: UX/docs maintainer + release engineer. Relative size: M.
Dependencies: WP16, WP18.
Traceability: 23 source records; 0 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Stable entry points and lifecycle policy, readable saved inputs/results, helpful errors, install/update without admin, contribution/test workflows and novice-to-expert examples.

**Acceptance.** A new analyst completes install/configure/fit/diagnose/forecast/export from documented inputs; a new developer adds a module following the contract; public web/output materials pass the agreed accessibility checklist.

**Broader scope.** GUI/Shiny exploration, customizable reports and additional training/support channels follow actual analyst tasks.

**Baseline evidence and limits.** Experimental FIMS::fims_rtmb(), guides and tests exist; this does not make the RTMB path a drop-in stable fit_fims replacement.

## WP23 — Forecast research, ensembles, and closed-loop management

Phase: **P7**. Proposed owner: Forecast/MSE research lead. Relative size: Research scope.
Dependencies: WP13, WP16, WP19.
Traceability: 33 source records; 0 explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.

**Core deliverable.** Define decisions and evaluation criteria for ensemble forecasts, climate/regime scenarios, rebuilding/HCR/retro adjustments, ML/empirical forecasting and closed-loop MSE.

**Acceptance.** Scenario provenance, leakage-free hindcasts and independent OM/EM exchange are demonstrated; forecast uncertainty/calibration and policy outcomes are judged against a predeclared benchmark.

**Broader scope.** Spatial/multispecies forecast extensions depend additionally on WP20/WP21; decision-support interfaces integrate with WP22.

**Baseline evidence and limits.** Workbook has broad/Unknown/Sometime entries and one Current ML item; no current RTMB production evidence identified.
