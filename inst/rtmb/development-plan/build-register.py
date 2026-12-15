"""Build the planning register from the unchanged workbook using typed R readers.
Run from any directory: python3 build-register.py /path/to/requirements.xlsx
This writes planning documents/JSON only; it never changes the workbook or code.
"""
import argparse
import collections
import hashlib
import json
from pathlib import Path
import re
import subprocess

OUT = Path(__file__).resolve().parent
ROOT = OUT.parents[2]
WORK = []

def wp(number, title, phase, owner, dependencies, scope, acceptance, extensions, evidence, size):
    WORK.append(dict(id=f"WP{number:02d}", title=title, core_phase=phase,
        proposed_owner_role=owner, dependencies=[f"WP{n:02d}" for n in dependencies],
        core_deliverable=scope, acceptance=acceptance, extension_scope=extensions,
        current_evidence=evidence, relative_size=size))

wp(0,"Baseline, decisions, and requirement ownership","P0","Product lead + assessment leads",[],
   "Reconcile the three catalogs and C++ worklist; define atomic acceptance cases, v1 scope, fiscal labels, source owners, and waiver/duplicate rules.",
   "Every source record has an accountable owner role, scope decision and acceptance reference; all 53 release flags are retained until an explicit scope amendment.",
   "Maintain a versioned import/diff and decision log whenever the workbook changes.",
   "Workbook is the source baseline; status/quarter labels are not runtime evidence.","M")
wp(1,"Three-layer model contracts, dimensions, units, and lifecycle","P1","API maintainer + assessment scientist + inference engineer",[0],
   "Separate the user-facing declarative model specification, backend-neutral mathematical representation and computational/inference plan; freeze their versioned boundaries, named dimensions, units, event order and lifecycle.",
   "One model round-trips from user specification to canonical scientific representation and independently checked computation without changing densities or timing; named-axis/unit/event checks and parameter/report source maps pass; no cross-model state leaks or unbounded retained memory.",
   "Stage/size models, optional alternative backends and spatial contexts extend contracts without changing existing equations.",
   "inst/rtmb/modules.R; inst/rtmb/engine.R; R/fims_rtmb.R; current engine is annual and supports one effective fishing fleet.","L")
wp(2,"Parameter registry, transforms, sharing, and temporal effects","P1","Inference engineer + backend lead",[1],
   "Lower scientific parameter/latent-variable declarations to a computational registry for natural/working scales, bounds, fixed/free/random/shared maps, priors, Jacobians, blocks and covariates; inference settings remain separate from model equations. Generic SD/CV functions share this registry.",
   "Fixed/shared-map round trips and repeated fits agree with a C++ reference; analytic transformed-density/Jacobian checks pass; MLE and posterior targets apply Jacobians according to an explicit convention; unequal block lengths and forecast extension are tested.",
   "AR/RW processes, cross-process covariance, hierarchical priors, environmental/regime links and spatial coefficients.",
   "Manual transformations and named parameter lists exist; generic map tests exist in technical-gaps. A complete FIMS parameter adapter remains a gap.","XL")
wp(3,"Population state, fleet structure, initialization, and removals","P2","Population dynamics engineer + assessment scientist",[1,2],
   "Multiple effective fleets with shared total Z, sex/group allocation, free initial N and initial F/equilibrium deviations; fleet types and catch/F/effort conditioning share population state.",
   "Per-group abundance and catch accounting close with two fishing fleets and a nonlethal survey; supplied and estimated initial states reproduce independent references; catch/F mixtures and infeasible catches report diagnostics; legacy fleet identities survive import/forecast.",
   "Retention, discard survival and separate discard fleets; seasonal timing and richer life-stage partitions.",
   "Shared annual engine and single-fleet roots/hybrid fixtures exist; multiple fishing fleets, free initial N/F and full intra-annual dynamics are not covered by the RTMB implementation.","XL")
wp(4,"Growth, size distributions, and weight/condition","P2","Biology scientist + growth developer",[1,2],
   "Independent growth/distribution/weight modules: empirical time-varying WAA, traditional VB, SS reference-age VB/Schnute including below-Amin behavior, uncertainty and age-length keys.",
   "Reference-age parameterizations, age-zero/plus-group limits, CV/SD schedules and E[W(L)] match analytical and pinned SS cases; gradients/derived SEs and time-varying empirical weights are checked; observation and population grids stay distinct.",
   "Richards/Schnute, Gompertz, growth cessation, age-specific K, molt/transition growth, temperature and bioenergetic growth, tagging constraints.",
   "inst/rtmb/biology.R covers VB, constant CV, length-weight and normal integration; wider C++ growth capabilities require explicit porting.","L")
wp(5,"Maturity, fecundity, and reproductive state","P2","Biology scientist",[1,2],
   "Separate maturity and fecundity from the growth bundle; empirical and logistic age/length maturity, constant maturity, explicit spawning-output units and first-mature-age rules.",
   "Mature biomass versus egg-output identities and units are explicit; length maturity/fecundity integrate jointly; empirical schedules and nonreproductive groups match independent calculations and pinned references.",
   "Age/size/power fecundity, maternal effects, multiple broods, senescence, skip spawning and sex transition with abundance conservation.",
   "Length-logistic and empirical age maturity plus weight-proportional fecundity exist in bundled providers; logistic-age can be supplied as a schedule but is not an independent estimable module.","M")
wp(6,"Natural mortality and stock-recruit functions","P2","Biology scientist + population engineer",[1,2],
   "Preserve supplied/estimated constant and age-specific M and Beverton-Holt; make recruitment baseline, bias convention and timing independent modules.",
   "Survival/equilibrium, B0/R0 linkage and stock-recruit identities pass on both biological and working scales; zero/tiny-rate boundaries and expected versus realized recruitment are tested without silently changing conventions.",
   "Mean-with-deviations, Ricker, generalized/low-fecundity and nonparametric recruitment; Lorenzen and density/environment-linked M; bias-ramp scope follows an explicit decision.",
   "Constant/age-vector M and BH kernels are validated; general M functions and other stock-recruit families remain extensions.","M")
wp(7,"Data contracts, CAAL, binning, and measurement operators","P3","Observation developer + assessment data lead",[3,4],
   "One observation schema for catch/index/age/length/CAAL with units, sampling time, group/sex and fleet identity, missingness, sampling relationships and age-error operators.",
   "CAAL uses a conditional joint prediction and its own sample-size convention; rectangular true-age to observed-age matrices conserve probabilities; marginal and conditional samples are not double counted; age/length plus groups and unit conversions have golden cases.",
   "Survey compositions, size-frequency, sex-specific samples, tag/genetic/close-kin data, alternative sampling designs and spatial measurements.",
   "Optional integer-count catch age/length observations exist for an age-selective adapter; CAAL and rectangular ageing-error behavior are not in this RTMB observation layer.","L")
wp(8,"Likelihoods, weighting, and observation error","P3","Statistical scientist + inference engineer",[2,7],
   "Multinomial (including approved gamma/noninteger convention), linear Dirichlet-multinomial, catch/index error families, datum-level contributions and weighting/variance semantics.",
   "NLL/constants/gradients match independent implementations; zero observations/counts/probabilities and all-missing rows behave deliberately; DM approaches its multinomial limit; effective sample sizes, weights and residual definitions are documented.",
   "Robust multinomial/DM, contaminated errors, estimated variance components and principled automatic weighting.",
   "Assessment currently uses lognormal catch/index and integer multinomial counts; it rejects noninteger counts. DM and generalized weighting remain gaps.","L")
wp(9,"Selectivity, catchability, and independent surveys","P2","Fleet/observation developer",[2,3,4],
   "Estimable age/length logistic, supplied and dome-shaped selection; time-varying/block selection; independent surveys with constant/log-q and shared/mirrored options.",
   "Two fleet/survey selection curves and q values are independently recoverable; selected weights/compositions integrate selection jointly; supplied age effects and time-varying parameters survive maps, fitting and reports.",
   "Power q, extra q SD, splines/GAM, stock-complex/vessel effects, maturity distortion, penalties and distinct retention selection.",
   "One independent biomass survey, age/length logistic and supplied age selection exist; generalized time-varying/domed selection and multiple surveys remain gaps.","L")
wp(10,"FIMS estimation adapter and fitted random effects","P4","Inference engineer + assessment statistician",[2,6,8],
   "Connect model/parameters/data to fitting, maps and reports; MLE, priors, IID recruitment random effects, fixed/free/mapped years, marginal/joint targets and uncertainty.",
   "A real matched recruitment-random-effects assessment agrees with C++ on joint/marginal NLL, inner mode, gradients, fits, covariance and derived SEs at common points; fixed/mapped years are respected; singular/failed Hessians remain visible.",
   "AR/RW states, REML where scientifically defined, richer covariance models and additional optimizers.",
   "R/fimsfit.R still constructs DLL=FIMS; RTMB has a small assessment objective. Generic Laplace/maps/sparse probes pass but do not certify FIMS estimation.","XL")
wp(11,"Bayesian inference and posterior workflows","P4","Bayesian statistician + API maintainer",[10],
   "Define joint versus marginal posterior targets, transformed priors/Jacobians, multi-chain sampling, reproducible draws and convergence diagnostics.",
   "Analytic transformed-density checks and a small known-posterior case pass; real assessment chains meet pre-agreed convergence/Monte Carlo precision criteria; output includes chain/draw metadata, diagnostics and parameter transforms.",
   "Prior/posterior comparisons, richer hierarchical posteriors and ensemble workflows.",
   "Workbook reports legacy MCMC as Done; the current RTMB prototype has no validated FIMS posterior sampling workflow.","L")
wp(12,"Diagnostics, sensitivity, and analyst checks","P5","Diagnostics developer + assessment analyst",[10,11],
   "Convergence/bounds/confounding, datum/component likelihoods, residual/fit plots, likelihood profiles, retrospective analyses and diagnostics that match the likelihood.",
   "Known ill-conditioned/nonconverged models are flagged; profiles and retros are validated on a small stock; observed/predicted/weight/component labels reconcile with reports; graphics are accessible and reproducible.",
   "Jitter, jackknife/LOO/hindcast, bootstrap sensitivity, prior/posterior plots, decision-tree diagnostics and ensemble diagnostics after scope clarification.",
   "Legacy diagnostic utilities and basic RTMB fit/gradient checks exist; complete ported diagnostic workflows need application-level evidence.","L")
wp(13,"Forecasting and management inputs","P5","Forecasting scientist + population engineer",[3,10,14,15],
   "Forecast from saved fitted states without refitting, using the same model equations; preserve fleets, catch/F combinations, units, uncertainty and requested horizons.",
   "First forecast state reconciles to the final assessment state; fleet identity/units persist; mixed catch/F management paths reproduce an independent example; deterministic and stochastic exceedance probabilities are validated with recorded assumptions.",
   "HCR policies, rebuilding/retro adjustments, forecast regime/env scenarios and new fleet/spatial configurations link to extension work.",
   "Legacy projection tests exist; RTMB next_numbers is a state handoff, not a complete forecast module, and same-year recruitment can still be pending.","XL")
wp(14,"Equilibrium SPR/MSY and reference points","P5","Reference-point scientist",[3,4,5,6,9],
   "Define equilibrium assumptions, spawning/yield units, fleet allocation and stock-recruit options; implement equilibrium SPR and MSY with uncertainty/reporting.",
   "SPR(0) and unfished identities hold; numerical roots/optima agree with independent grids/analytic cases and pinned assessment examples; search boundaries/multiple optima/failure are explicit; reference-point uncertainty is validated.",
   "Stochastic/nonstationary reference points and management-specific targets require separate definitions.",
   "Unfished spawning output per recruit exists; this is not a validated MSY or management SPR reference-point implementation.","L")
wp(15,"Production and alternative population models","P4","Production-model scientist + model-family developer",[1,2,8],
   "Port Pella-Tomlinson/biomass dynamics with model-family interface, fixed/estimated shape and documented limit cases; preserve SCAA as the age-structured family.",
   "Schaefer/Fox limit conventions are documented and tested numerically; known trajectories, likelihoods and fits agree with an independent production implementation and a representative legacy/JABBA comparison.",
   "ASPM, delay-difference, other data-limited, size/stage/cohort and crustacean/molt families after scientific scope decisions; VPA has a Never disposition to resolve.",
   "The RTMB engine is age-structured. No current RTMB production model was identified; workbook Current/Unknown entries need a dedicated implementation.","L")
wp(16,"Stable reports, uncertainty, and management products","P5","Reporting/API developer + assessment analyst",[1,10,14],
   "A versioned machine/human-readable result schema, timestamp/provenance, parameters and full covariance, dimensional derived quantities, per-datum likelihood and forecast handoff.",
   "Report fields reconcile to model dimensions/likelihood totals and delta-method calculations; saved/reloaded results regenerate tables/plots without refitting; an accessibility review covers public outputs and documentation.",
   "SIS fields, stock-status summaries, decision tables, executive summaries, assessment reports, model-selection/bridging and ensemble products.",
   "Named RTMB prediction arrays exist and package loader is exported; full FIMS uncertainty/report/management compatibility is not established.","L")
wp(17,"Independent model parity and assessment bridging","P6","Validation lead + regional assessment scientists",[3,4,5,6,8,10,13,14,15,16],
   "Choose representative tactical assessments and bridge old/new equations, parameters, fits and management quantities. Preserve pinned FIMS/SS fixtures and identify feature combinations actually used.",
   "Every v1 feature has a signed acceptance case; cross-framework comparisons use aligned units/timing/objectives and unchanged justified tolerances; unexplained discrepancies block replacement rather than being relabeled framework limits.",
   "ASAP/BAM/AMAK/WHAM, broader tactical SS, JABBA and length/crustacean/GMACs families use explicit compatibility profiles rather than a blanket all-SS claim.",
   "Restricted FIMS/SS fixed-parameter biology/trajectory/hybrid fixtures pass; full fitted tactical assessments and forecast/reference-point equivalence remain work.","XL")
wp(18,"Numerical quality, paired dependencies, performance, and release checks","P6","QA/performance engineer + maintainer",[10,11,13,17],
   "Cross-platform correctness, dependency-pair policy, reproducibility, real-model memory and separate tape/evaluate/report/simulate/optimizer benchmarks.",
   "Windows/macOS/Linux and required architectures meet pre-agreed error/performance budgets on representative models; fresh installs and repeated runs pass; peak native memory and failure cases are recorded with source/configuration hashes.",
   "Parallel/cloud/HPC implementations and alternative backends only after measured bottlenecks and compatibility tests.",
   "Current 12 standalone suites and entry-point checks pass locally; technical-gaps records paired backend experiments, not full production-scale memory/performance certification.","L")
wp(19,"Simulation, bootstrap, and predictive validation","P5","Simulation/statistical scientist",[3,8,10,11],
   "Reproducible process-plus-observation simulation, prior/posterior prediction and parametric/bootstrap data generation using explicit sampling semantics.",
   "Fixed-seed and distributional checks pass; simulate-fit studies recover known parameters with uncertainty/coverage assessed against predeclared Monte Carlo tolerances; missingness and group/fleet sampling match the data contract.",
   "Closed-loop MSE and generic operating/estimation-model exchange link to WP23 after forecast integration.",
   "Synthetic examples and generic RTMB simulation probes exist; a production FIMS process/observation simulation interface is still missing.","L")
wp(20,"Spatial state, movement, and tagging","P7","Spatial/tagging scientist + dynamics engineer",[2,3,7],
   "Area-specific biology and stochastic movement/settlement operators with explicit event order, observed tag groups and spatial units.",
   "Identity/closed-area movement conserves abundance; known multiarea/tag-recovery cases identify intended rates; group/area dimensions, tag attrition and sampling likelihoods reconcile independently.",
   "Connectivity, migrations, density/habitat/preference effects, correlated movement, natal fidelity, metapopulations and stage-specific spatial scales.",
   "Named groups are not movement/area dynamics. No current RTMB spatial/tagging model is established.","XL; research scope")
wp(21,"Multispecies, ecosystem, and bioenergetic interactions","P8","Ecosystem scientist + model-family developer",[4,6,20],
   "Define predator/prey, competition and environmental mechanisms, data needed, residual versus predation mortality and coupling across model families.",
   "Independent ecological balances/limiting cases and identifiable small coupled models pass before assessment-scale deployment; diet/selectivity and covariance assumptions are documented and reviewed.",
   "Functional/numerical responses, passive/switching prey preference, trophodynamics, thermal ration/metabolism, ecosystem forecasts.",
   "No current RTMB implementation evidence identified; this requires a scientific program, not just additional function names.","Unbounded until research scoped")
wp(22,"User/developer workflow, documentation, and accessibility","P6","UX/docs maintainer + release engineer",[16,18],
   "Stable entry points and lifecycle policy, readable saved inputs/results, helpful errors, install/update without admin, contribution/test workflows and novice-to-expert examples.",
   "A new analyst completes install/configure/fit/diagnose/forecast/export from documented inputs; a new developer adds a module following the contract; public web/output materials pass the agreed accessibility checklist.",
   "GUI/Shiny exploration, customizable reports and additional training/support channels follow actual analyst tasks.",
   "Experimental FIMS::fims_rtmb(), guides and tests exist; this does not make the RTMB path a drop-in stable fit_fims replacement.","M")
wp(23,"Forecast research, ensembles, and closed-loop management","P7","Forecast/MSE research lead",[13,16,19],
   "Define decisions and evaluation criteria for ensemble forecasts, climate/regime scenarios, rebuilding/HCR/retro adjustments, ML/empirical forecasting and closed-loop MSE.",
   "Scenario provenance, leakage-free hindcasts and independent OM/EM exchange are demonstrated; forecast uncertainty/calibration and policy outcomes are judged against a predeclared benchmark.",
   "Spatial/multispecies forecast extensions depend additionally on WP20/WP21; decision-support interfaces integrate with WP22.",
   "Workbook has broad/Unknown/Sometime entries and one Current ML item; no current RTMB production evidence identified.","Research scope")

# Per-v1 acceptance is intentionally more specific than the epic contract.
V1 = {
2:(2,"Compare analytic log/logit transformed posterior densities including Jacobians; document which target needs them and verify MLE convention separately."),
3:(11,"Sample a known posterior and a matched stock assessment with reproducible multi-chain draws, recorded target density and Monte Carlo/convergence criteria."),
4:(7,"Fit CAAL sample counts by conditioning on each sampled length bin using a joint age-length prediction; validate growth/CV recovery and avoid double-counting marginal samples."),
7:(12,"Expose gradient, active bounds, Hessian and parameter-confounding diagnostics on converged and intentionally failed/confounded fits."),
11:(12,"Profile fixed and derived parameters with refitting/reoptimization; compare the profile curve with an independent small-case calculation."),
12:(12,"Run terminal-year retrospectives without manual data editing; reconcile retained data, refits and reported retrospective statistics."),
13:(8,"Implement linear Dirichlet-multinomial with named dispersion/ESS convention; validate constants, zeros, gradients and the multinomial limit."),
14:(8,"Preserve the gamma-function multinomial convention, including approved noninteger/effective-count use; current integer-only RTMB counts do not close this item."),
19:(10,"Fit an unconstrained and a box/transform-constrained quasi-Newton case, including maps and failure diagnostics, and compare common-point targets with C++/independent results."),
24:(10,"Fit IID recruitment deviations with an estimated SD and Laplace integration; compare mode, joint/marginal NLL, gradients, covariance and derived SEs to C++."),
25:(7,"Support missing catch/index and whole-missing composition samples without contribution or index shifts; reject partially specified samples under a documented policy."),
26:(2,"Register bounded/unbounded transforms centrally, preserve natural-scale reports and bounds, and check gradients/maps under parameter transformations."),
29:(10,"Return identifiable fixed-effect covariance from the appropriate marginal Hessian; flag non-positive-definite or singular cases rather than inventing SEs."),
32:(16,"Report derived-quantity delta-method uncertainty, including covariance terms, against an analytic and finite-difference reference."),
35:(12,"Produce accessible observed/predicted/residual outputs for every supported likelihood; verify labels, dimensions, likelihood-consistent residuals and posterior-fit summaries."),
36:(16,"Retain datum-level log-likelihood values with observation identifiers, and reconcile their sum with component and total targets including separate penalties/priors."),
37:(11,"Provide multi-chain convergence/Monte Carlo diagnostics with chain/draw provenance and documented acceptance thresholds set for the target assessment."),
39:(16,"Export versioned human/machine-readable states, parameters, covariance and derived quantities with dimensional labels and accessibility review; reload and regenerate outputs."),
40:(16,"Record run/source/configuration/dependency versions, seed and timestamps; distinguish multiple fits and preserve provenance on reload."),
44:(14,"Calculate equilibrium MSY with fleet-allocation and SR assumptions; compare numerical optima/boundaries with independent grids/analytic cases and report uncertainty/failure."),
45:(14,"Calculate target equilibrium SPR and associated F with spawning timing, sex and fleet allocation explicit; verify F=0 and independently checked root cases."),
49:(13,"Project from the fitted terminal state using supplied F paths without refitting and reproduce one-step dynamics exactly."),
51:(13,"Preserve more than one effective fishing fleet in forecasts and reconcile shared total mortality and fleet-specific predicted removals."),
52:(13,"Retain historical fleet identities/selection and optionally activate a saved legacy management regime with a reproducible state transition."),
54:(13,"Support a documented sequence and approved within-year combinations of supplied catch and F; validate shared-Z solving, year order and infeasible catch handling."),
56:(13,"Project with specified landings in declared management units; convert/validate units at the boundary and report any nonattainment."),
70:(13,"Propagate fitted/process uncertainty into stochastic projections and validate probability of exceeding reference points against seeded small-case calculations."),
72:(13,"Define required forecast horizons/time-step semantics with users, then test short/long horizons and any in-season step against the same population equations."),
74:(3,"Fit a complete statistical catch-at-age assessment with required observations, initialization, uncertainty and reproducible comparison to a legacy case."),
78:(15,"Implement and fit the biomass-dynamics model family with its own state/report contract and independent production-model reference."),
79:(9,"Fit CPUE with documented timing, units, selection, q and observation error; verify independent survey and fleet-linked cases as distinct configurations."),
81:(3,"Fit at least two effective fishing fleets with separate selection/q/observations and shared Z; confirm removal accounting and identifiable fixture recovery."),
90:(8,"Implement the agreed positive/zero-catch measurement-error convention, validate contributions and gradients, and retain catch uncertainty in inference/projection where required."),
96:(10,"Apply named priors on a declared scale with correct transforms/Jacobians and separate prior versus data contributions; compare with an analytic target."),
97:(2,"Support fixed/free/shared parameter maps across named fleets/groups with one estimated coefficient per shared parameter and natural-scale reporting/uncertainty."),
113:(9,"Estimate constant/log-q for each supported fleet/survey without conflating survey and fishing effects; compare predicted units and fitted values in a known-q case."),
135:(2,"Estimate a year-indexed F mean/deviation or direct-F parameterization with explicit fixed-year maps and separate natural-scale F reporting."),
143:(4,"Preserve scalar and year-by-age empirical weight inputs, units and group/fleet overrides through fitting and reporting without inventing length information."),
154:(4,"Port the agreed SS reference-age VB/Schnute parameterization including linear interpolation where applicable, variability and plus-group settings; compare with pinned SS cases."),
155:(4,"Provide traditional VB parameters and derived length/weight uncertainty via a checked delta method, including their full covariance."),
158:(3,"Allow supplied and freely estimated initial numbers-at-age with mapped/fixed entries; compare identical initial states and first-step dynamics to the legacy model."),
162:(5,"Provide an independent estimable logistic-age maturity module with correct slope/units and gradient checks; an externally supplied age schedule alone is not full closure."),
179:(6,"Supply/estimate age-specific positive M with validated age alignment, plus-group survival and analytical equilibrium/gradient checks."),
180:(6,"Supply/estimate one constant M and verify annual survival, catch interaction and unfished plus-group equilibrium analytically."),
182:(6,"Expose the one-parameter M module through parameter schema/fitting/reports; link this requirement to constant M instead of implementing a second formula."),
206:(15,"Implement the agreed Pella-Tomlinson shape convention, verify Schaefer/Fox identities or limits, and fit a reference biomass-dynamics case with uncertainty."),
208:(10,"Fix selected recruitment years while estimating others via an explicit map, preserving year labels and uncertainty conventions."),
209:(10,"Estimate a recruitment-deviation vector in an actual assessment with a declared fixed/random-effect treatment, process density and bias convention."),
210:(10,"Disable recruitment deviations without leaving nuisance parameters/penalties; recover deterministic recruitment exactly."),
216:(6,"Preserve BH R(B0)=R0, R(0.2B0)=hR0 and R(0)=0 under the base convention; keep SS's offset an explicit compatibility option and test fitted use."),
226:(9,"Estimate age/length logistic selection with documented parameterization and selected-weight/composition integration; verify slopes and independent fixture recovery."),
228:(9,"Provide estimable supplied/fixed effects by age with normalization/identifiability and maps explicit; preserve the legacy age-specific selection case."),
231:(2,"Apply year/time-block selection changes through the registry, with correct fleet/group/year indexing, mapped blocks and forecast continuation rules.")}


def clean(value):
    return "" if value is None or str(value).strip() in ("", "NA") else str(value).strip()


def decide(record):
    """Assign one accountable epic; scientific alternatives are not collapsed."""
    t, d, sub, feature = [clean(record.get(k)).lower() for k in ("topic","domain","subtopic","feature")]
    text = " ".join((t,d,sub,feature,clean(record.get("description")).lower()))
    if record["source_sheet"] == "C++ Requirements":
        return {2:1,3:6,4:1,5:2,6:19,8:4,9:4,10:2}[record["excel_row"]]
    if record.get("v1_target") == "Yes": return V1[record["excel_row"]][0]
    if "user/dev" in t:
        if any(w in text for w in ("performance","different os","dependencies")): return 18
        if "swappable ad" in text: return 1
        return 22
    if t == "outputs":
        if "compatibility" in d: return 17
        if any(w in d for w in ("diagnostic","convergence","sensitivity")): return 12
        return 16
    if t == "forecasting":
        if any(w in text for w in ("machine learning","empirical dynamic","ensemble","hcr","rebuilding","socioeconomic","retro","climate","environment","non-standard","ecosystem","multispecies")): return 23
        if "shiny" in text or "gui" in text: return 22
        return 13
    if t == "model structure":
        if any(w in text for w in ("hermaph","hermarph","sex-changing")): return 5
        if "parameters" in d:
            if "ageing error" in text: return 7
            if "measurement error in catch" in text or "unreported catch" in text: return 8
            if "prior" in text: return 10
            return 2
        if "multi-species" in text or "multispecies" in text: return 21
        if "area" in d or "spatial" in text or "tag-release" in d: return 20
        if any(w in d for w in ("size","stage","cohort","growth-pattern","data limited")): return 15
        if "age structured production" in text or "vpa" in text: return 15
        return 3
    if t == "parameterization":
        if "variability/shared" in d: return 2
        if "basis of structure" in d:
            if "tag-release" in text or "area-based" in text: return 20
            if any(w in text for w in ("stage-based","length-based","cohort-based","growth-pattern")): return 15
            return 3
        if "population structure" in d: return 20
        if "external influences" in d:
            if "ecosystem" in sub or "multispecies" in text: return 21
            if "socioeconomic" in sub: return 9
            return 2
        if "fecundity" in d or "maturity" in d: return 5
        if "growth" in d: return 4
        if "movement" in d: return 20
        if "natural mortality" in d:
            if "multispecies" in sub or any(w in text for w in ("predator","prey","trophodynamic")): return 21
            return 6
        if "production function" in d: return 15
        if "recruitment" in d:
            if "deviations" in sub: return 10
            return 6
        if "fishing mortality" in d:
            if "random" in text: return 10
            return 3
        if "initializing" in d: return 3
        if "selectivity" in d or "catchability" in d: return 9
        if "discard" in d: return 3
        if d == "" and "growth" in text: return 4
        return 2
    if "fitting" in t:
        text = " ".join((d, sub, feature, clean(record.get("description")).lower()))
        if "reference point" in d or "reference point" in text: return 14
        if "closed-loop" in text or "mse;" in text: return 23
        if any(w in text for w in ("simulation","simulate dynamics","bootstrap","posterior predictive")): return 19
        if "empirical analyses" in text: return 17
        if d == "outputs":
            if "diagnostic" in sub: return 12
            return 16
        if any(w in text for w in ("jacobian","bounded parameter","parameterization","mirroring","shared parameter")): return 2
        if any(w in text for w in ("multinomial","distribution","weighting","robust likelihood")): return 8
        if "conditional age" in text or "missing observation" in text: return 7
        if any(w in text for w in ("diagnostic","jitter","retrospect","profile likelihood","jack-knife","leave-one","hindcast")): return 12
        if any(w in text for w in ("bayesian","posterior","mcmc")): return 11
        if "bootstrap" in text: return 19
        if "ensemble" in text: return 23
        return 10
    return 0


def md(value):
    return str(value or "—").replace("|", "\\|").replace("\n", " ")


def evidence(record, package):
    if record["source_sheet"] == "Copy of Requirments2Issues" and record["excel_row"] in V1:
        row = record["excel_row"]
        if row == 24: return "Framework probe only; matched FIMS recruitment-random-effects inference still required"
        if row in (2,97): return "Framework map/derivative probes; full FIMS transform/Jacobian/schema adapter still required"
        if row in (49,51,52,54,56,70,72): return "Legacy workbook/projection evidence; no full RTMB forecast module"
        if row in (44,45): return "Unfished SPR kernel only; management MSY/SPR not established"
        if row in (78,206): return "No current RTMB production implementation identified"
        if row in (3,37): return "Legacy workbook claim; FIMS RTMB posterior workflow not validated"
        if row in (4,13,158,231): return "Documented application gap in the current RTMB path"
        if row in (14,154,155,162,228): return "Restricted prototype evidence; requested generalization/fitting/uncertainty remains"
        if row in (7,11,12,35,36,39,40,96): return "Partial prototype and/or legacy utilities; full RTMB workflow must be accepted"
        return "Restricted prototype evidence; complete RTMB interface/fitting acceptance still required"
    if record["source_status"] == "Done": return "Legacy source claim; RTMB requirement-level closure not assessed"
    if package in (1,2,10): return "Partial application/framework evidence; inspect linked work-package evidence"
    if package in (3,4,5,6,7,8,9): return "Related prototype exists; this particular source record is not certified"
    return "No requirement-level RTMB closure established in this planning review"


def load_source(path):
    code = r'''
args <- commandArgs(trailingOnly=TRUE)
f <- args[1]
x <- lapply(readxl::excel_sheets(f), function(s) {
  d <- readxl::read_excel(f,sheet=s,col_names=FALSE,.name_repair="minimal")
  list(sheet=s, rows=lapply(seq_len(nrow(d)), function(i)
    unname(lapply(d[i,], function(x) if(is.na(x)) NULL else x[[1]]))))
})
cat(jsonlite::toJSON(x,auto_unbox=TRUE,null="null",na="null",pretty=FALSE))
'''
    result = subprocess.run(["Rscript","-e",code,str(path)],text=True,capture_output=True,check=True)
    return json.loads(result.stdout)


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("workbook",type=Path)
    args=parser.parse_args()
    source=args.workbook.resolve(strict=True)
    before=source.read_bytes()
    if hashlib.sha256(before).hexdigest()!="c9f320daf74a2ca99224e0a32a2d6d865d36212815e33ceaeb7bf28bdddf66cc":
        raise SystemExit("Source workbook differs from the reviewed baseline; reconcile the changed rows before rebuilding this plan")
    sheets=load_source(source)
    by_name={s["sheet"]:s["rows"] for s in sheets}
    records=[]
    for sheet in sheets:
        name=sheet["sheet"]
        if name in ("version","Status","Pivot Table 1"): continue
        for row,cells in enumerate(sheet["rows"][1:],2):
            v=lambda j: cells[j] if j<len(cells) else None
            if name=="C++ Requirements" and row not in (2,3,4,5,6,8,9,10): continue
            if name=="FIMS Requirements Full":
                sid=f"M-{int(float(v(0))):03d}"
                item=dict(source_id=sid,original_id=v(0),topic=v(1),domain=v(2),subtopic=v(3),feature=v(4),
                          description=v(8),note=v(9),source_status=clean(v(10)),v1_target=None,
                          source_quarter=None,source_lead=None,source_issue=None,
                          impact=v(5),effort=v(6),compatibility=v(7),source_score_sum=v(13))
                last="N"
            elif name=="C++ Requirements":
                item=dict(source_id=f"C-R{row:03d}",original_id=v(0),topic="Engineering",domain=v(2),
                          subtopic=v(3),feature=v(1),description=v(10),note=v(11),source_status=clean(v(12)),
                          v1_target=None,source_quarter=None,source_lead=None,source_issue=None,
                          affected_layers=v(4),extensibility=v(5),efficiency=v(6),codebase_scope=v(7),
                          effort=v(8),compatibility=v(9))
                last="O"
            else:
                is_v1=name=="Copy of Requirments2Issues"
                item=dict(source_id=f"{'V' if is_v1 else 'I'}-R{row:03d}",original_id=None,
                          topic=v(0),domain=v(1),subtopic=v(2),feature=v(3),description=v(4),
                          source_status=clean(v(5)),v1_target=v(6) if is_v1 else None,
                          source_quarter=v(7 if is_v1 else 6),source_lead=v(8 if is_v1 else 7),
                          source_issue=v(9 if is_v1 else 8),note=v(10 if is_v1 else 9))
                last="K" if is_v1 else "J"
            item.update(source_sheet=name,excel_row=row,source_range=f"A{row}:{last}{row}",raw_cells=cells)
            package=decide(item)
            item["work_package"]=f"WP{package:02d}"
            item["proposed_owner_role"]=WORK[package]["proposed_owner_role"]
            item["source_feature_path"]=" > ".join(clean(item.get(k)) for k in ("topic","domain","subtopic","feature") if clean(item.get(k)))
            item["rtmb_evidence_assessment"]=evidence(item,package)
            item["requirement_closed"]=False
            item["layer_evidence_required"]=["user_specification", "scientific_mathematics", "computational_inference"]
            item["definition_required"]=item["source_status"]=="Unknown" or (not clean(item.get("feature")) and not clean(item.get("subtopic")))
            if item["source_status"]=="Never":
                item["plan_disposition"]="P0 explicit exclusion/reconsideration decision; no implementation authorized by this status"
                item["planned_phase"]="P0 decision; implementation unscheduled"
            elif item.get("v1_target")=="Yes":
                item["plan_disposition"]="Required for v1.0 baseline; legacy Done must be reaccepted in RTMB"
                item["planned_phase"]=WORK[package]["core_phase"]
            elif item["source_status"]=="Done":
                item["plan_disposition"]="Migration non-regression candidate: reconcile with v1 flags in P0; legacy claim needs RTMB acceptance"
                item["planned_phase"]=WORK[package]["core_phase"]+" (scope confirmation required)"
            elif name=="C++ Requirements" or item["source_status"] in ("Current","Planning") or package in (1,18,22):
                item["plan_disposition"]="In-flight/supporting capability: reconcile release scope in P0; C++ mechanisms may be replaced only with equivalent proven outcomes"
                item["planned_phase"]=WORK[package]["core_phase"]+" (scope confirmation required)"
            else:
                item["plan_disposition"]="Broader catalog: baseline/definition in P0; implement after scope and acceptance approval"
                item["planned_phase"]="P8" if package==21 else "P7+; prerequisites may land earlier"
            if name=="Copy of Requirments2Issues" and row in V1:
                item["acceptance_criterion"]=V1[row][1]
            else:
                title=clean(item.get("feature")) or clean(item.get("subtopic")) or clean(item.get("domain"))
                item["acceptance_criterion"]=(f"Define and demonstrate this source capability: {title}. "
                    f"Apply {item['work_package']} acceptance to a named independent fixture; a broad/Unknown item needs scientific criteria before implementation. "
                    +WORK[package]["acceptance"])
            records.append(item)
    # Exact source-text equivalence is only a cross-reference, never status precedence.
    keys=collections.defaultdict(list)
    for item in records:
        signature="\x1f".join(clean(item.get(k)).casefold() for k in ("topic","domain","subtopic","feature","description"))
        item["exact_text_key"]=hashlib.sha256(signature.encode()).hexdigest()[:20]
        keys[item["exact_text_key"]].append(item["source_id"])
    for item in records:
        item["exact_text_equivalents"]=[s for s in keys[item["exact_text_key"]] if s!=item["source_id"]]
    by_id={r["source_id"]:r for r in records}
    for item in records:
        equivalent=[by_id[s] for s in keys[item["exact_text_key"]]]
        release=[r for r in equivalent if r.get("v1_target")=="Yes"]
        item["release_requirement_links"]=[r["source_id"] for r in release]
        if release:
            assert len({r["work_package"] for r in release})==1
            selected=release[0]
            item["work_package"]=selected["work_package"]
            item["proposed_owner_role"]=WORK[int(selected["work_package"][2:])]["proposed_owner_role"]
            item["acceptance_criterion"]=selected["acceptance_criterion"]
            if item.get("v1_target")!="Yes":
                item["plan_disposition"]="Exact-text counterpart of release requirement; share acceptance evidence after P0 reconciliation, preserve source status"
                item["planned_phase"]=selected["planned_phase"]
    counts=collections.Counter(r["source_sheet"] for r in records)
    v1=[r for r in records if r.get("v1_target")=="Yes"]
    assert len(records)==766 and len(v1)==53
    assert len({r['source_id'] for r in records})==len(records)
    assert set(V1)=={r['excel_row'] for r in v1}
    assert not any(r['work_package']=='WP00' for r in records), 'Unclassified requirement needs review'
    assert all(0<=int(r['work_package'][2:])<len(WORK) for r in records)
    done=set()
    while len(done)<len(WORK):
        ready={w['id'] for w in WORK if w['id'] not in done and set(w['dependencies'])<=done}
        assert ready,'Work-package dependency cycle'
        done|=ready
    assert source.read_bytes()==before,'Source workbook changed'
    for w in WORK:
        w["layer_evidence_required"]=["user_specification","scientific_mathematics","computational_inference"]
    manifest=dict(schema_version=1,planning_date="2026-12-14",architecture_priority_update="2026-12-15",source_workbook=source.name,
        source_sha256=hashlib.sha256(before).hexdigest(),source_unchanged=True,
        repository_commit=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
        interpretation="All rows are planning records, not accepted/closed RTMB requirements. Source labels, names and dates are preserved, not commitments.",
        requirement_records=len(records),records_by_sheet=dict(counts),v1_flagged_records=len(v1),
        v1_source_status_counts=dict(collections.Counter(r['source_status'] for r in v1)),
        exact_issue_text_overlap=232,exact_text_groups=len(keys),
        excluded_material=[dict(sheet="version",classification="33 historical release/reference rows; not new requirements",raw_rows=by_name['version']),
            dict(sheet="C++ Requirements",classification="10 legend rows (27:36), 17 blank rows; eight task rows retained"),
            dict(sheet="Status",classification="Empty"),dict(sheet="Pivot Table 1",classification="Empty")],
        architecture_focus=["User-facing model specification", "Mathematical representation of the scientific model", "Computational and statistical inference implementation"],
        layer_contract="LAYER_CONTRACTS.md",
        baseline_checks=dict(standalone_scripts=12,result="passed",package_entry_checks=15,package_entry_result="passed",RTMB="1.7",TMB="1.9.20",R="4.4.3",full_R_CMD_check="Not rerun for this documentation-only plan"),
        work_packages=WORK,requirements=records)
    (OUT/'requirements-register.json').write_text(json.dumps(manifest,indent=2,ensure_ascii=False)+'\n')
    # Human review view focused on the explicit release commitment.
    lines=['# v1.0 requirement acceptance register','',
       'All 53 `Yes` records from `Copy of Requirments2Issues!A2:K237` are retained. ',
       'Workbook statuses and names below are source labels, not RTMB acceptance or assigned delivery commitments. ',
       'Each item remains open until its named acceptance evidence is reviewed. Phase/dependency details are in WORK_PACKAGES.md.','',
       '| Source ID / Excel row | Requirement | Source status | Source quarter / lead / issue | Work / phase | RTMB baseline | Acceptance evidence required |',
       '| --- | --- | --- | --- | --- | --- | --- |']
    for r in v1:
        title=clean(r['feature']) or clean(r['subtopic'])
        source_meta=' / '.join(clean(r[k]) for k in ('source_quarter','source_lead','source_issue') if clean(r[k]))
        lines.append('| '+' | '.join(md(x) for x in (f"{r['source_id']} / {r['excel_row']}",title,r['source_status'],source_meta,
          r['work_package']+' / '+r['planned_phase'],r['rtmb_evidence_assessment'],r['acceptance_criterion']))+' |')
    (OUT/'V1_ACCEPTANCE.md').write_text('\n'.join(line.rstrip() for line in lines).rstrip()+'\n')
    lines=['# Work packages','',
      'These are dependency-based engineering work packages. Owner roles are proposals; original workbook leads remain in the source register. ',
      'Relative sizes are discovery aids, not staffed estimates or calendar promises. Every package needs a scientist/reviewer as well as an implementer. ',
      'The core phase applies to release work and its prerequisites; extension scope is not silently added to v1.0. See README.md for phase gates.', '', 'Every package must provide user-specification, scientific-mathematics and computational/inference evidence under LAYER_CONTRACTS.md. For a usability/infrastructure item, mathematical evidence means demonstrating that the scientific/statistical target is preserved, rather than inventing an equation.', '']
    for w in WORK:
        w['layer_evidence_required']=['user_specification','scientific_mathematics','computational_inference']
        records_w=[r for r in records if r['work_package']==w['id']]
        lines += [f"## {w['id']} — {w['title']}",'',
          f"Phase: **{w['core_phase']}**. Proposed owner: {w['proposed_owner_role']}. Relative size: {w['relative_size']}.",
          'Dependencies: '+(', '.join(w['dependencies']) or 'None')+'.',
          f"Traceability: {len(records_w)} source records; {sum(r.get('v1_target')=='Yes' for r in records_w)} explicitly flagged v1.0 rows. WP00 also owns cross-cutting source decisions.",'',
          '**Core deliverable.** '+w['core_deliverable'],'',
          '**Acceptance.** '+w['acceptance'],'',
          '**Broader scope.** '+w['extension_scope'],'',
          '**Baseline evidence and limits.** '+w['current_evidence'],'']
    (OUT/'WORK_PACKAGES.md').write_text('\n'.join(line.rstrip() for line in lines).rstrip()+'\n')
    summary=collections.Counter(r['work_package'] for r in records)
    print(json.dumps(dict(source_sha256=manifest['source_sha256'],records=len(records),by_sheet=dict(counts),
                          v1=len(v1),v1_status=manifest['v1_source_status_counts'],by_work_package=dict(sorted(summary.items())),
                          source_unchanged=True),indent=2))

if __name__=='__main__': main()
