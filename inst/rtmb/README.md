# RTMB biology development specification

For the framework-capability and performance investigation requested on
2026-12-09, see [RTMB versus C++ TMB technical gaps](technical-gaps/REPORT.md).
That audit distinguishes framework limits from gaps in this experimental model
and includes reproducible C++/R comparisons and version-specific findings.

Status: experimental reusable modules and validated compatibility adapters,
2026-12-08. This directory can be sourced
without loading the FIMS DLL. It does not change the current FIMS API or backend.
The prototype requires RTMB; the original nine standalone suites, including derivative
checks, passed with RTMB 1.7, 1.8, 1.9 and 2.0 in the configurations below.
An experimental package loader now requires optional RTMB >= 1.7. This is the
lowest validated release; earlier releases have not been tested.

## Shared module interface

Start with [MODULES.md](MODULES.md) and example-modules.R. modules.R defines
validated configurations; engine.R evaluates all annual population dynamics.
The assessment, FIMS, and SS trajectory entry points now translate to this shared
engine. Existing pinned references remain unchanged, including all tolerances.
The module API is experimental. `FIMS::fims_rtmb()` returns its functions in a
fresh environment; individual module functions are not namespace exports.

With the updated FIMS package installed and RTMB installed separately:

```r
rtmb <- FIMS::fims_rtmb()
rtmb$biology_example_parameters()
```

See `?FIMS::fims_rtmb` for a complete population example. Each call creates
independent bindings with no caller-environment lookup. Loading FIMS still loads
its usual DLL; sourcing load.R directly remains the route that does not load FIMS.
The `fims-rtmb-assessment` vignette walks through installed-package configuration,
deterministic parameter recovery, independent gradient checks, uncertainty, and
fitted catch/index predictions. It also shows how to generate noisy observations.
Use `vignette("fims-rtmb-assessment", package = "FIMS")` in an installation built
with vignettes, or see `vignettes/fims-rtmb-assessment.Rmd` in the source checkout.

## Requirements-driven development plan

The [development plan](development-plan/README.md) maps the supplied requirements
workbook to delivery phases, 24 work packages and a source-traceable acceptance
register, including all 53 explicitly targeted v1.0 rows. It distinguishes legacy
status labels from verified RTMB behavior and preserves the broader catalog.

## Run

From the repository root, with RTMB and testthat installed. Run all standalone
checks in isolated R processes with `Rscript inst/rtmb/check-all.R`, or run
individual examples/checks:

```sh
Rscript inst/rtmb/example-modules.R
Rscript inst/rtmb/check-modules.R
Rscript inst/rtmb/example-biology.R
Rscript inst/rtmb/check-biology.R
Rscript inst/rtmb/example-population.R
Rscript inst/rtmb/check-population.R
Rscript inst/rtmb/example-assessment.R
Rscript inst/rtmb/check-assessment.R
Rscript inst/rtmb/check-age-composition.R
Rscript inst/rtmb/check-length-composition.R
Rscript inst/rtmb/check-survey.R
Rscript inst/rtmb/check-fims-parity.R
Rscript inst/rtmb/check-ss-parity.R
Rscript inst/rtmb/check-ss-trajectory.R
Rscript inst/rtmb/check-catch-solver.R
Rscript inst/rtmb/check-ss-hybrid.R
```

The dedicated `.github/workflows/check-rtmb.yml` workflow runs all twelve checks
on Ubuntu for RTMB changes in pull requests, pushes to main or the investigation
branch, and manual dispatch. Its regression baseline is R 4.4.3, RTMB 1.7 and
TMB 1.9.20, matching the locally validated versions. These pins do not establish
minimum supported versions. CI installs only standalone dependencies and uses
the checked-in fixtures without loading FIMS, running SS, or refreshing references.
The baseline passed all nine suites on Ubuntu in
[the initial hosted run](https://github.com/NOAA-FIMS/FIMS/actions/runs/48094037257),
in addition to local macOS validation. All four configurations passed all nine
suites in [the compatibility run](https://github.com/NOAA-FIMS/FIMS/actions/runs/48094735450)
at commit `ac2dca5a` on 2026-12-08, without changing code, fixtures or tolerances:

| R | Platform | RTMB | TMB | Result |
| --- | --- | --- | --- | --- |
| 4.4.3 | Ubuntu | 1.7 | 1.9.20 | All nine suites passed |
| 4.4.3 | Ubuntu | 1.8 | 1.9.20 | All nine suites passed |
| 4.4.3 | Ubuntu | 1.9 | 1.9.20 | All nine suites passed |
| 4.4.3 | Ubuntu | 2.0 | 1.9.25 | All nine suites passed |

RTMB 2.0 did not compile against
TMB 1.9.20 locally because the older headers lack the `combinom_calc_logZ` and
`combinom_calc_logitp` functions. These are explicit tested pairs, not a claim
that every intervening TMB version works. The prototype remains outside the
package testthat suite, except for the new package-entry-point tests. CI also
runs those tests via `Rscript inst/rtmb/check-package-api.R`, replacing only the
installed source-directory lookup with the checkout path. An installed-package
test uses the real `system.file()` lookup.

## Design contract

Keep three layers: validated numeric configuration; differentiable biology and
population kernels; an RTMB objective assembling processes and observations.
Do not validate estimated values with ordinary R conditionals while taping.
Use transformations or constrained estimation to maintain parameter domains.

The shared engine names year, age, and group axes explicitly. Groups can represent
sexes or growth groups; reproductive contribution is configured independently of
the group name. Configuration resolves scalar/age/year expansions before values
are used. Shape/name checks also run during AD evaluation to prevent parameter
recycling. Parameter transformations and estimated-value domains remain caller
responsibilities. Multiple areas, seasonal axes, movement, shared parameter
registries, and general time-varying biology are future work.

Biological products are prepared separately for each group at spawning and fleet
biology times. Length probabilities remain age-by-length matrices inside each
group's products. Recruitment fractions allocate total R0 to named groups;
reproduction uses only groups explicitly configured to contribute. See MODULES.md
for supported dimensions, units, timing, and runtime parameter conventions.

Ages are ages at the beginning of the year. Biology is evaluated at age plus
spawning_fraction. Supplied numbers are start-of-year abundance and mortality is
annual instantaneous total Z. Spawning abundance is N * exp(-Z * fraction).
The biology kernels alone do not advance cohorts. The annual population kernels
now age cohorts and treat the final age as a plus group, as described below.

Example units: years, cm, kg, fish, and eggs. Weight alpha converts cm^beta to kg;
fecundity_per_weight is eggs/kg of mature fish. Spawning output is eggs, not
spawning biomass. Setting fecundity_per_weight to one gives mature biomass in kg.

## Implemented biological products

- Von Bertalanffy mean length: Linf * (1 - exp(-k * (age - t0))).
- Normal length-at-age with SD = CV * mean length; CV is positive.
- Length-bin probabilities from normal CDF differences. First and final bins
  absorb the entire lower and upper tails. No probability flooring is applied.
- Weight at bin center: alpha * length^beta.
- Maturity at bin center: inverse-logit(slope * (length - L50)).
- Fecundity per mature fish: fecundity_per_weight * weight.
- Expected weight, maturity, and reproductive output integrated over length bins.
  Reproductive output integrates maturity * fecundity jointly, rather than
  multiplying their marginal expectations.

The finite outer edges define representative bin centers, not truncation points.
As a result, a normal distribution's negative-length tail is assigned to the first
bin's positive center. Terminal-tail mass can bias results if the grid is too
narrow. Grid adequacy diagnostics and alternative distributions remain work.
This discretization is an explicit approximation. The restricted SS fixture
below validates shared normal-length integration at SS report precision; it
does not establish general SS parity.
The current positive-slope maturity model excludes declining maturity schedules.

Call biology_validate_parameters() on numeric starting parameters before creating
an objective. Kernels assume matching abundance/product lengths, positive scales,
and evaluation ages greater than t0. The new module constructor validates numeric
starting values, dimensions, timing, and declared units. Parameter transformations
must preserve these domains throughout estimation.

## SS capability roadmap

Reference baseline: Stock Synthesis 3.30.26 user manual, dated 2026-10-29:
https://nmfs-ost.github.io/ss3-doc/SS330_User_Manual_release.html
Sections below identify capability families, not an exhaustive enumeration of SS
options. Pin an executable version and source commit with each future fixture.
The installed RTMB version is older than the current online 2.0 documentation:
https://cran.r-project.org/web/packages/RTMB/RTMB.pdf

| Family / SS manual section | Existing FIMS starting point | RTMB first target | Later work / acceptance evidence |
| --- | --- | --- | --- |
| Growth / 8.5.2 | EWAA and von Bertalanffy/Schnute kernels; growth products | VB + normal length distribution implemented here | Inventory SS growth options, Richards, age-specific growth, cohort effects; fixed-parameter SS length/SD fixtures |
| Weight / 8.4.1, 8.5.10 | Empirical weight and growth-derived size products | Length-weight integration implemented here | Empirical overrides, sex/season/year effects; compare weight-at-age |
| Natural mortality / 8.5.1 | Rcpp natural-mortality interface | Constant and supplied age-specific M | Inventory SS parametric options and temporal effects; survival fixtures |
| Maturity/fecundity / 8.5.3 | Logistic maturity | Length maturity and weight-proportional fecundity implemented here | Age maturity, supplied schedules, alternative fecundity; compare reproductive output |
| Recruitment / 8.6 | Beverton-Holt and recruitment deviation kernels | R0/steepness BH with explicit B0 and bias convention | Ricker, other SS options, deviations and allocation; equilibrium/recruitment fixtures |
| Sex / 8.5.4, 8.5.8 | Growth products have sex dimension; growth-derived size provider currently requires one sex | Two sexes with explicit recruitment fractions | Sex transition and parameter sharing; abundance conservation |
| Settlement / 8.4.2 | Recruitment/population wiring | Single settlement event and age convention | Multiple settlement timings, areas, growth groups; timing fixtures |
| Movement / 8.4.3 | Subpopulation structures require further audit | Identity transition | Stochastic age/season/area transitions; conservation fixtures |
| Temporal biology / 8.5.11–12 | Requires further audit | Shared parameter expansion contract | Blocks, environmental effects, deviations, seasonal effects; compare parameter trajectories |
| Fleet interactions / 8.9 | Logistic, double-logistic, age-specific selectivity | Connect common biological products | Length/age selectivity, retention, discard mortality; catch/composition fixtures |

Existing FIMS entries describe inspected source components, not a certification of
end-to-end support. Restricted FIMS and SS overlaps below are validated; the
remaining SS options and their combinations are not covered.
Expand this table into individual SS option records before claiming coverage.
Each record needs equations, parameter conventions, timing, dimensions, fixture,
expected tolerance, implementation status, and documented differences.

## Milestones and validation gates

1. Current slice: biology contract and runnable chain. Known-value equations,
   probability normalization, joint size integration, spawning survival, input
   validation, and RTMB versus central finite-difference gradients are checked.
2. Annual population engine: recruitment, constant/age-specific M, cohort aging,
   plus group, spawning timing, and unfished equilibrium. Require analytical
   survival and equilibrium checks and population accounting.
3. Simple integrated assessment: one fleet, catch and index expectations,
   likelihoods, fitting, reports, and simulation/recovery. Compare intermediate
   outputs to current FIMS and an SS fixed-parameter example before fitted values.
4. Broader biology: sex structure, seasons, shared time effects, alternative
   biological functions, then area/group structure and movement. Add independent
   parity fixtures per feature before combining features.

Implemented annual population slice: unfished numbers-per-recruit with a plus
group, spawning output per recruit, B0/R0 linkage, deterministic Beverton-Holt,
and annual survival/aging. The original biology example remains illustrative;
example-population.R uses the actual equilibrium solution. The assessment slice
now adds one fleet, fishing mortality, catch/index expectations, and likelihoods.
The fixed-parameter FIMS overlap now has stored intermediate-output fixtures
(described below). A pinned SS biology/equilibrium comparison now also passes.
The prescribed-F SS trajectory now also passes with explicit same-year recruitment
and bias conventions. Catch-driven trajectories now also reproduce the restricted
SS hybrid solver. These timing, selectivity and catch-solving pieces now share
one reusable module engine. The optional package loader and installed-package
assessment vignette are available. Catch-at-age multinomial observations are now
implemented, along with catch-length multinomials for the age-selective assessment
adapter. Broader biology options and fleet structure remain next steps.

## Annual equilibrium and recruitment conventions

Source biology.R then population.R. Call population_validate() with numeric
inputs before taping. Ages must be spaced one year apart. The first age is the
recruitment age; R0 counts recruits of the single modeled reproductive sex at
that age, not total recruits across sexes. Recruitment-age offsets do not add
pre-recruit mortality. M may be scalar or age-specific, nonnegative, with strictly
positive terminal M. Validation permits a single age, which is itself a plus group.

For ages indexed 1 through A, l[1] = 1 and l[i] = l[i-1] exp(-M[i-1]).
The plus group replaces l[A] by l[A] / (1 - exp(-M[A])). This is a geometric
accumulation with terminal M and terminal-age biology applying to every fish in
the plus group. It does not average growth across the true ages of older fish.
Use sufficiently old terminal ages and test sensitivity before real applications.
The denominator uses RTMB::pexp(M, rate = 1) for small-M numerical stability and
correct differentiation on the tested RTMB version. An isolated check found
incorrect expm1() derivatives in the locally installed RTMB 1.7.

SPR0 = sum(l * exp(-M * spawning_fraction) * reproductive_output).
N0 = R0 * l and B0 = R0 * SPR0. B0 is in the reproductive-output units declared
by fecundity (eggs in this example), despite its conventional biomass-like name.
Positive SPR0 is required for stock-recruitment calculations.

With x = spawning_output / B0 and 0.2 < h < 1, recruitment is
4 h R0 x / ((1 - h) + (5 h - 1) x). Thus R(B0) = R0,
R(0.2 B0) = h R0, and R(0) = 0. This is a deterministic stock-recruit
expectation; no deviations, bias correction, or steepness endpoint limits are
implemented. The caller must supply nonnegative spawning output and preserve
positive M, R0, SPR0 and the open steepness bounds during estimation.

population_advance() receives numbers at the start of a year and recruits at the
start of the next year. It survives and ages nonterminal fish and retains surviving
terminal fish in the plus group. The recovery example uses spawning in year t
for recruitment at the start of year t+1, with age-zero recruits. This explicit
one-year lag is not an SS settlement-timing parity claim. Different recruitment
ages require a separately specified biological lag; it is not inferred here.

Population checks cover a geometric constant-M solution, age-specific M,
annual equilibrium invariance, deaths balancing recruitment, convergence from
zero abundance, single-age and small-M cases, BH identities, invalid inputs,
and joint gradients through biology, equilibrium, recruitment, and aging.

## Single-fleet assessment conventions

Use load.R and rtmb_load() to load the kernels, shared modules, engine, and
assessment adapter. The validated
assessment_config() constructor fixes biology, M, steepness, age selectivity,
annual nonnegative effort, and survey timing. This slice requires age-zero
recruitment and strictly positive M at every age, ensuring Z > 0 in the Baranov
formula even when fishing is zero. It starts at unfished equilibrium immediately
before fishing begins; historical depletion and initial fishing are not estimated.

F[y,a] = f_scale * effort[y] * selectivity[a]. Selectivity is logistic in
start-of-year age. In the legacy index it is shared by fleet and survey. All fishing mortality is
retained; catch is N * F / Z * (1 - exp(-Z)), with Z = M + F. The catch prediction
is biomass in kg using the biology products' mean weight at age. Natural deaths
use the same equation with M replacing F. Catch deaths, natural deaths, and
survivors sum to starting abundance at each age.

Without an explicit survey, the index is q * sum(N * exp(-Z * survey_fraction) * selectivity * weight).
Spawning survival also uses total Z; deterministic recruitment enters next year.
The catch and legacy index use weight evaluated at spawning time throughout
the year. This is a fixed-weight annual approximation, not within-year growth or
SS timing parity. Annual F, effort, q, and selectivity must be nonnegative; the
fitting example uses exponential transforms for positive f_scale and q.

### Independent biomass survey

Pass `survey = rtmb_survey(rtmb_selectivity("age_logistic", location = 5,
slope = .7), q = .01, fraction = .8)` to `assessment_config()` or
`rtmb_population_model()`. The explicit survey has its own selectivity and q;
both its biological weights and survival use the survey's fixed fraction.
The original `survey_fraction` argument controls only the legacy index when no
survey is supplied. Survey selectivity may also be supplied age probabilities or
length-logistic. Length-based selection integrates selection and weight jointly,
using the survey-time length distribution. All groups contribute to the survey
regardless of reproductive status.

The survey observes `N_begin * exp(-Z * fraction)` and adds no mortality, so
catches, cohort survival, and recruitment are unchanged. The population module
uses `parameters$survey$q` and `parameters$survey$selectivity`. In assessment
helpers, the q argument (and fitted `log_q`) sets the explicit survey's q,
overriding its constructor starting value. Existing calls without a survey retain
their original numerical conventions and pinned FIMS/SS fixture comparisons.
One biomass survey is supported; survey compositions, multiple surveys, estimated
observation times, and survey-specific measurement-error models are outside scope.
The existing lognormal index likelihood remains in use.

`check-survey.R` independently checks group-specific survival and survey-time
normal length integration, endpoint timing, nonlethal behavior under prescribed
and catch-conditioned fishing, same-year recruits, numeric/runtime validation,
zero vulnerability, gradients through q/selection/growth/fishing, and synthetic
parameter recovery. The assessment vignette now uses distinct fishing and survey
selection and observation times.

assessment_data() accepts positive observations or NA for missing years and
positive fixed log-scale SDs. Zero effort implies zero catch, so catch observations
in those years must be NA for the lognormal likelihood. Zero observations require
a different observation model. Missingness is resolved before taping. At least
one observation is required; that alone does not ensure identifiability.

Catch and index observations are independently lognormal. Predictions denote
arithmetic means: meanlog = log(prediction) - log_sd^2 / 2. The objective includes
full lognormal normalizing constants. Fixed SDs are on the log scale, not CVs.
There are no recruitment deviations, priors, observation correlations, or random
effects. The objective estimates log_R0, log_f_scale, and log_q with other biology
fixed. Effort is treated as known, without measurement error.

example-assessment.R simulates a reproducible noisy dataset, fits with nlminb,
prints estimates and maximum gradient, and uses RTMB::sdreport for local
log-parameter uncertainty. This is one demonstration, not simulation-based
calibration or evidence of real-data identifiability. check-assessment.R recovers
parameters from observations set exactly at lognormal medians, checks a positive
definite Hessian, compares the likelihood with stats::dlnorm, verifies missing
observations, tests annual abundance accounting and zero-fishing equilibrium,
and compares all fitted-parameter gradients with finite differences.

### Optional catch-at-age observations

Pass `catch_age_counts` to `assessment_data()` to add a multinomial observation
model. Supply a numeric matrix with one row per model year and columns in exactly
`config$context$ages` order. Labels are metadata; they do not reorder values.
Observed rows must contain finite nonnegative integer counts with positive totals.
Use an entire row of `NA_real_` for an unsampled year; partial missing rows and
zero-total samples are rejected. Sampled years require positive effort and fleet
vulnerability. The final age is the same plus group used by the population model.

`assessment_predict()` returns `catch_numbers_at_age` with year/age axes. For
sampled year y, predicted proportions are these catch numbers divided by their
annual sum, not catch weight proportions. The objective includes the full
multinomial coefficient, with sample size equal to the observed row total. Fixed
positive-count masks avoid `0 * log(0)` without probability floors: an observed
positive count in a structurally impossible age bin gives infinite NLL. Only
sampled years are normalized, so zero-catch unsampled years need no invented
composition. Callers must maintain positive predicted catch in sampled years.

Catch, index, and composition samples are modeled as conditionally independent.
This is an idealized count-sampling model, without ageing error, overdispersion,
effective-sample-size weighting, or sex-specific samples.
Composition-only data are accepted, but do not by themselves identify all three
parameters (q never enters this composition likelihood). Check identifiability
before fitting. `check-age-composition.R` checks independent `stats::dmultinom`
values, malformed inputs, missing years, structural zeros, singleton dimensions,
same-tape gradients at different parameter values, and synthetic joint fitting.

### Optional catch-length observations

`assessment_predict()` also returns a year-by-length `catch_numbers_at_length`
matrix, plus `length_centers` and `length_cuts`. For the assessment adapter's
age-based selectivity, this is catch numbers at age multiplied by the fleet-time
length-at-age probabilities. The length distribution within an age is therefore
the existing biological distribution, without additional length selection. Annual
totals equal catch numbers summed over ages. This calculation does not claim to
handle length-selective fleets, within-year growth integration, or retention.

Supply `catch_length_counts` to `assessment_data()` as a numeric year-by-length
count matrix, with columns in `config$context$length_centers` order. Labels are
metadata and do not reorder values. The count, missingness, positive-effort,
sample-size, and zero-probability rules match catch-age observations. The first
and final bins absorb the lower and upper tails: the cut points define the
observation bins, while the finite outside grid edges define representative
centers, not truncation points. Arbitrary observation grids and automatic
rebinning are unsupported.

Age and length samples contribute separate multinomial terms when both are
provided. This assumes conditionally independent samples; measurements of age
and length on the same fish need a joint observation model instead. There is no
measurement-error, overdispersion, or sample-size adjustment. Composition-only
data still do not identify q. `check-length-composition.R` compares predictions
with independent normal-CDF and Baranov calculations, checks conservation and tail
bins, compares full likelihoods with `stats::dmultinom`, tests structural zeros
and missingness, and verifies fishing/growth derivatives and joint fitting.

## Fixed-parameter FIMS regression fixtures

Run check-fims-parity.R to compare the kernels to saved outputs from the installed
FIMS C++/TMB backend. FIMS is not required for this offline check; RTMB and
testthat are required. Three 30-year cases cover effectively unfished constant M,
fished constant M, and fished age-specific M. Each compares 12 quantities:
numbers-at-age (including the extra terminal year), unfished numbers-at-age,
spawning biomass, unfished spawning biomass, age maturity, empirical weights,
catch numbers-at-age, catch weight-at-age, annual catch weight, biomass index,
total mortality, and recruitment extracted from first-age abundance.

All 36 quantity/case comparisons pass with absolute tolerance 1e-9 plus relative
tolerance 1e-10 * abs(reference). Largest observed absolute difference is about
5.7e-13. The tests also deliberately perturb mortality, female fraction, and year
order to verify that the comparisons detect differences.

fims-parity.R is an explicit input/output adapter using the shared module engine
with empirical biology and named female/male groups. It does not change assessment_predict() defaults. Differences
from the biological/assessment example are intentional:

- FIMS uses ages 1 through 12 in its data_big template, treating the first modeled
  age as recruitment age. There is no added pre-recruit mortality. Recruitment
  follows the previous year's spawning biomass in both implementations here.
- FIMS spawning biomass and survey index are start-of-year values. The adapter
  sets both spawning and survey fractions to zero, rather than the example's .5.
- Both-sex R0 and abundance are retained. A female fraction of .5 multiplies
  reproductive output only. This avoids silently rescaling catch or index.
- Reproductive output is mature biomass, with age-logistic maturity and supplied
  empirical weights (0.01 * age^2), rather than length-integrated fecundity.
- Both FIMS fleets share selectivity and q. The survey's exp(-200) F is below
  floating-point resolution when added to positive M in these cases. The engine
  represents one effective fleet; this adapter rejects nonnegligible survey F.
  Primary-fleet catch/index are compared; secondary-fleet catch is not validated. The effectively unfished case retains that
  same tiny-F convention.
- Initial numbers are explicitly set to the same unfished age distribution.
  Recruitment deviations are zero and no optimization is performed in FIMS.

This establishes parity for the shared annual population/fleet equations with
empirical weights and age maturity. It does not validate the new length-growth
chain, length-based maturity, within-year timing, likelihood equivalence,
multiple effective fishing fleets, or sex structure. The main assessment wrapper
has its own tests; this adapter deliberately bypasses its age-zero configuration
and its length-derived product builder to isolate the legacy overlap.

fixtures/fims-reference.rds stores the exact input table, parameter table, case
specification, full-precision selected backend outputs, and provenance.
fixtures/fims-comparison.csv is a readable error summary.
fixtures/fims-provenance.R records the installed package version/build and MD5
fingerprints of its DLL, R database, and DESCRIPTION. The baseline used installed
FIMS 0.11.0.9000, built 2026-12-02. This version string alone does not prove that
the installed backend was built from this checkout; no such claim is made.

To refresh deliberately in a fresh R process:

```sh
Rscript inst/rtmb/generate-fims-fixture.R
# Or select an independently built FIMS installation:
R_LIBS=/path/to/library Rscript inst/rtmb/generate-fims-fixture.R
Rscript inst/rtmb/check-fims-parity.R
```

The generator evaluates FIMS without optimization and reads get_report() at full
precision, never rounded estimates. It separately evaluates C++ EWAA objects for
the direct weight reference because the EWAA report omits growth-derived weights.
It writes the reference only if all comparisons pass. Review provenance, exact
inputs, and output changes when refreshing; a refreshed baseline is not a
substitute for investigating a discrepancy. FIMS::clear() runs between cases and
on exit, so generation must run in its own R process, not a working model session.

## Pinned SS biology and equilibrium comparison

Run check-ss-parity.R for an offline comparison requiring RTMB and testthat only.
The baseline was produced by actually executing the official SS 3.30.26 safe
macOS ARM build with `-stopph 0 -nohess` (no estimation). SS rejects `-noest`.
The official release is https://github.com/nmfs-ost/ss3-source-code/releases/tag/v3.30.26.
The downloaded executable SHA-256 is
`83a050471a31dbab94be8bf407a7417e58bfddc583dfce0746759cfdc1e81bd2`.
The executable is not committed to the repository.

The input source is the official Simple test model at commit
`236171c9bc084a4e380731ca446fc9220f5c8a46`:
https://github.com/nmfs-ost/ss3-test-models/tree/236171c9bc084a4e380731ca446fc9220f5c8a46/models/Simple.
The four input files are saved in fixtures/ss3-simple. The only edit is the
control-file plus-group growth option: Exp_Decay changes from -999 to -998.
This selects terminal-age growth without SS's default within-plus-group growth
averaging, matching the current prototype's terminal-age biology. It is an
explicitly restricted comparison, not validation of the original -999 option.

The 26 comparisons include, separately for female and male growth, beginning-
and mid-year length, SD, expected weight, length-at-age probabilities, and virgin
numbers-at-age. Additional comparisons cover female length-integrated maturity,
female reproductive output, bin-level weight/maturity/fecundity, B0, SPR per total
recruit, and expected Beverton-Holt recruitment. All include terminal age 40.
The SS fixture uses numeric SS abundance and output units consistently; it does
not convert its abundance or biomass to the units of the earlier FIMS example.

The adapter translates SS's reference-age lengths to Linf and t0 using the
control-file inputs, including SS's fixed-zero male L1 copying convention.
Both sexes have constant length CV and constant M. Negative SS maturity slope
maps to a positive increasing-logistic slope in the kernels. SS First_Mature_Age
suppresses age-zero reproductive output even when displayed integrated maturity
is positive. SS bin lower edges map to representative centers 11, 13, ..., 95;
r4ss's descending-length ALK rows are explicitly reordered before comparison.
R0 is total recruitment: virgin numbers use each sex's fraction, while female
reproductive output determines B0. SPR is reported per total recruit. These
separate calculations do not constitute a joint two-sex population engine.

SS's Spawn_Recr() adds 0.100 to spawning output before evaluating the curve:
https://github.com/nmfs-ost/ss3-source-code/blob/25bab02/SS_recruit.tpl.
The adapter adds this offset before calling the generic BH kernel; the generic
kernel and its R(0)=0 identity are unchanged. The fixture compares `exp_recr`
using SS-reported spawning inputs, not `pred_recr` or bias-adjusted recruitment.
This is a conditional SR-function comparison, not reconstruction of SS's fished
trajectory or its same-year age-zero recruitment timing. In particular, the
prototype's previous-year recruitment lag is not claimed to match that timing.

The tolerance is absolute 1e-6 plus relative 5e-6 * abs(reference), reflecting
SS Report.sso's roughly six significant digits and the probability calculations.
This is deliberately different from the full-precision FIMS tolerance. All 26
comparisons pass; the maximum fraction of allowed tolerance is about 0.935.
Do not interpret these as machine-precision matches. Tests deliberately remove
the recruitment offset, alter sex fractions, reverse the maturity slope sign,
and scramble ALK ordering to ensure these mistakes are detected.

fixtures/ss-reference.rds stores the specification derived from control inputs,
selected SS output values, exact input text, warnings, execution log, and
provenance. ss-comparison.csv is the readable error summary; ss-provenance.R
records executable/input/report SHA-256 hashes, model commit, version banner,
source URLs, invocation, and r4ss version. SS emits three warnings about depletion,
catch-likelihood contribution, and recruitment-bias tuning for the inherited
fixed starting values. They are retained; this input is a validation fixture,
not an endorsed fitted assessment. No likelihood or goodness-of-fit comparison
is made here. The separate prescribed-F trajectory fixture below extends the
covered population calculations.

To refresh on macOS ARM, install r4ss and explicitly supply the pinned official
safe executable (the generator verifies its hash and makes no downloads):

```sh
Rscript inst/rtmb/generate-ss-fixture.R /path/to/ss3_osx_arm64
Rscript inst/rtmb/check-ss-parity.R
```

The generator copies the saved inputs into a temporary directory, runs SS there,
extracts outputs through r4ss, and replaces the saved reference only when every
comparison passes. It never runs SS in the input directory. Other platforms and
binaries require a separately reviewed provenance/hash update. Review input and
reference changes on refresh. SS catch/index predictions, fishing trajectories,
recruitment deviations and bias correction, dynamic sex ratios, default
plus-group growth, additional growth models, and other SS options remain outside
this fixture's coverage.

## SS prescribed-F trajectory with recruitment bias and deviations

Run check-ss-trajectory.R for an offline check of a 31-year forward trajectory.
It requires RTMB and testthat; SS and r4ss are only needed to refresh the reference.
The model uses the same pinned executable and source model as the biology fixture,
but the four inputs in fixtures/ss3-trajectory have these additional control edits:
F method 2 with 31 explicit fixed annual F values, and four nonzero zero-sum
recruitment deviations (1975: +0.2, 1980: -0.2, 1985: +0.1, 1990: -0.1).
F is zero in 1971 and cycles through 0.2, 0.3, 0.1 in 1972–2001. The generator
verifies that SS actually used these prescribed values. The original observed
catch data are retained but are not used to infer F in this fixed evaluation;
this is not an estimated model or a goodness-of-fit example.

ss-trajectory.R translates numeric control inputs into shared modules and
translates named engine outputs into the legacy comparison fields. The shared
engine reconstructs the historical trajectory independently from those inputs. It does not consume SS-reported spawning, recruitment, initial
numbers, selected weights, selectivity-at-age, or mortality as trajectory inputs.
The reference is extracted separately from SS reports. The adapter:

1. Initializes each sex's age distribution at unfished equilibrium using the
   independently calculated growth products and natural mortality.
2. Calculates current-year female spawning output at January spawning, using
   start-of-year numbers and beginning-year biology. Age-zero reproductive output
   is zero because First_Mature_Age is 1, so recruitment can be calculated without
   a circular spawning/recruitment equation.
3. Calculates same-year arithmetic-mean recruitment with SS's +0.100 spawning
   offset, multiplies by exp(-0.5 * sigma_R^2 * bias_adjustment), then multiplies by
   exp(recdev). Sigma_R is 0.6 and the historical bias fraction is 1 throughout this
   fixture. These fractions and deviations come from the control inputs, not the
   recruitment report. Current-year recruits enter age zero before fishing.
4. Integrates SS's length-logistic selection, parameterized by L50 and the distance
   from 50% to 95% selection, over each sex's midyear length distribution. Catch
   weight uses E[selection * weight] / E[selection], rather than population-average
   weight. Selectivity is constant over years but differs by sex through growth.
5. Applies the shared Baranov fleet kernel with prescribed annual F, then the shared
   survival/aging kernel, including the terminal-age plus group. Next-year age-zero
   numbers remain placeholders until that year's recruitment is calculated.

The comparison covers 20 quantities: for each sex, beginning/midyear numbers,
catch numbers-at-age, fishing mortality-at-age, selectivity-at-age, selected weight,
and final older-age survivors; plus spawning, expected recruitment, bias-adjusted
recruitment, realized recruitment, and total catch in weight and numbers. Terminal
age 40 is included throughout. Only the older ages of 2002 are compared because
forecast recruitment is outside this historical adapter.

Fishing mortality is compared to SS's direct F_AT_AGE report. Its annual Z table
is a separate derived diagnostic, omits terminal-age Z, and differs near the
plus-group transition; it is not used as the instantaneous M+F reference. All
survival and catch calculations still use instantaneous M+F and are checked
through numbers, catches, and midyear abundance.

All 20 comparisons pass the same absolute 1e-6 plus relative 5e-6 tolerance used
for the SS biology report. Maximum tolerance fraction is about 0.9901, consistent
with rounding of the approximately six-significant-digit SS outputs. Tests also
check current-year recruitment placement, exactly one bias correction, nonzero
deviation effects, selected-weight integration, zero-F catch, and detection of
wrong F/deviations/bias. Gradients through the whole trajectory for R0, steepness,
sigma_R, and an F multiplier agree with central finite differences.

The generic annual assessment's previous-year recruitment convention is unchanged.
The shared engine supports both timing conventions and named groups; this SS
adapter explicitly configures same-year timing and female/male reproductive roles. Validated restrictions are one area, one season,
January age-zero settlement/spawning with nonreproductive recruits, sex-shared
length-logistic selection, fixed biology/M, full retention, no sex transition,
zero SR regime/autocorrelation, a full bias plateau, and prescribed F. Bias ramps,
forecast recruitment, time-varying biology, multiple fleets, survey timing, and
hybrid catch-to-F solving remain outside this prescribed-F fixture. The separate
catch-driven fixture below extends coverage to the restricted hybrid case.

The independent SS reference and exact inputs are in
fixtures/ss-trajectory-reference.rds; executable/input/report hashes, version,
invocation and warnings are in ss-trajectory-provenance.R. The controlled model
emits one recruitment-bias tuning warning and two informational notes, retained
in that provenance. ss-trajectory-comparison.csv summarizes errors, and
ss-trajectory-years.csv compares annual spawning, recruitment and catch directly.
To refresh explicitly:

```sh
Rscript inst/rtmb/generate-ss-trajectory-fixture.R /path/to/ss3_osx_arm64
Rscript inst/rtmb/check-ss-trajectory.R
```

The generator shares the pinned executable runner with the earlier SS fixture,
runs in a disposable directory, and writes the saved trajectory only after all
comparisons pass. It leaves the earlier biology reference and model inputs intact.

## Catch-to-F solving and SS hybrid compatibility

Run check-catch-solver.R and check-ss-hybrid.R. Both are offline checks using RTMB
and testthat. catch-solver.R provides two explicitly different calculations for
one annual retained fleet operating across biological groups:

- fleet_solve_catch() solves the biomass Baranov equation with bounded Newton
  updates on [0, max_f], falling back to bisection when a proposed step leaves
  the bracket. The default is 40 fixed steps with an analytic d(catch)/dF.
  Attainable catches match the target to numerical precision. If the target is
  above catch(max_f), it returns max_f and the achievable catch, with a positive
  shortfall. It handles zero catch and zero vulnerability. Its returned shortfall
  is the signed target-minus-prediction difference, including numerical residuals.
- fleet_solve_ss_hybrid() translates the pinned SS 3.30.26 single-fleet hybrid
  update from SS_popdyn.tpl. This retains the Pope-style starting approximation,
  0.1 and 0.0001 denominator offsets, logistic joins, and F_Tune-1 updates. The
  fixture uses F_Tune=4. This finite update is not an exact catch-equation root,
  and its smooth join is not the same operation as a hard F cap. It can slightly
  overshoot requested catch before the high-F limit becomes active.

The common numeric validator must run before taping for direct use: it requires
finite nonnegative target catch and abundance, strictly positive M and weights,
selectivity in [0,1], matching age-vector lengths, and positive max_f. The hybrid
initialization additionally assumes positive vulnerable biomass. This is not a
multifleet solver or a release/discard model.

On installed RTMB 1.7 there is no exported AD root-finder. The bounded algorithm
uses TapeConfig(comparison="tape") and arithmetic conditional selection so its
branches are recorded, restoring the previous tape configuration on exit. Using
ordinary R ifelse() on these conditions did not work on this version. Fixed
Newton steps retain useful root derivatives; bisection alone would not. Gradient
checks include implicit differentiation, finite differences, re-evaluation of a
single tape across capped and uncapped parameter regimes, and the full coupled
31-year trajectory. Derivatives at the exact cap transition are not smooth and
are not claimed to be unique. Check residuals/shortfalls before treating a
returned value as an attained catch.

The SS fixture uses the existing four files in fixtures/ss3-simple, preserving
original F method 3 and its four-step tuning configuration. No SS-reported F,
spawning series, numbers, or catches predicted by SS are fed into the forward
calculation. Target catches come from the data input; constant biology, M,
selectivity parameters, sigma_R, and recruitment conventions come from control
inputs. Reference outputs are extracted separately from the actual SS run.
Historical recruitment deviations are zero in this case; the earlier prescribed-F
fixture exercises nonzero deviations.

At high exploitation, the small difference between RTMB's normal CDF and ADMB's
cumd_norm approximation accumulates enough to exceed report tolerance. For this
SS numerical-compatibility mode only, the adapter configures the shared model
context to select the ADMB
13.2 polynomial CDF. Its source is
https://github.com/admb-project/admb/blob/admb-13.2/src/linad99/vcumdist.cpp;
SS's key calculation is
https://github.com/nmfs-ost/ss3-source-code/blob/25bab02/SS_ALK.tpl.
The ordinary biology kernels still default to RTMB::pnorm; biology_context can
carry an optional normal_cdf function for this explicit numerical convention.
Tests confirm both the closeness of the approximation to the normal CDF and
that omitting it breaks this strict hybrid comparison. This is an SS-specific
numerical option, not a change to the default statistical distribution.

All 21 hybrid trajectory comparisons pass the existing absolute 1e-6 plus
relative 5e-6 tolerance, including solved annual F and all earlier trajectory
quantities. The largest tolerance fraction is about 0.974. Both 2000 and 2001
reach the high-F limit, leaving catch shortfalls above 1000 in the model's biomass
units. These are retained as diagnostics, not overwritten by requested catches.
The independent bounded-root calculation attains the first 29 annual targets
but also reports shortfalls in the final two years. Its F and trajectory differ
from SS's finite hybrid update; that distinction is tested and reported.

The actual SS reference, exact inputs and provenance are in
fixtures/ss-hybrid-reference.rds and ss-hybrid-provenance.R. The latter also records
the pinned SS_popdyn.tpl and ADMB source links. ss-hybrid-comparison.csv contains
all 21 error summaries. ss-hybrid-years.csv compares target catch, SS and RTMB
hybrid F/catch, bounded-root F/catch, and both shortfalls year by year. Values from
the bounded-root calculation are diagnostics, not independently observed SS
reference values. The original SS starting-value warnings are preserved.

To refresh explicitly with the already pinned SS 3.30.26 executable:

```sh
Rscript inst/rtmb/generate-ss-hybrid-fixture.R /path/to/ss3_osx_arm64
Rscript inst/rtmb/check-catch-solver.R
Rscript inst/rtmb/check-ss-hybrid.R
```

The generator uses the existing temporary SS runner, independently extracts the
reference, and writes only after all hybrid comparisons pass. Earlier references
remain intact. Current validated scope is one area, one annual retained biomass
fleet, catch multiplier 1, constant sex-specific biology/M, January spawning,
and the historical recruitment setup already described. Multiple simultaneous
fishing fleets, catch multipliers, discard mortality, seasonal hybrid solving,
forecast catch controls, SS survey parity, and a public catch-conditioned
assessment API remain future work.

## Deliberate limits

This is an experimental assessment prototype with an opt-in package loader,
not an SS importer or replacement for current fitting methods. Its numerical
checks remain standalone; the package testthat suite covers the loader,
isolated prediction, and derivatives. RTMB >= 1.7 is an optional Suggests
dependency, used only when the loader is called. There is no random-effects model.
RTMB compatibility here means this chain tapes and differentiates on the tested
version; it does not certify other versions or the full FIMS port.
