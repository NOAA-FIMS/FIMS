# Shared RTMB biology and population modules

The module API is experimental. With the updated FIMS package installed, call
`rtmb <- FIMS::fims_rtmb()` and access functions as `rtmb$rtmb_population()` or
evaluate model construction with `with(rtmb, ...)`. The loader requires optional
RTMB >= 1.7 and returns a fresh environment on each call. Loading FIMS still
loads its compiled library; existing fitting functions keep their current backend.

To use the same kernels directly without loading the FIMS DLL, run from the
repository root with RTMB installed:

```r
source("inst/rtmb/load.R")
rtmb_load()
```

Use `rtmb_load(path, envir)` for another source directory or an isolated R
environment. The loader defines functions without running fixtures, resetting
registries, loading FIMS, or fitting a model.

## A model from explicit components

```r
context <- biology_context(0:20, seq(0, 120, 2))
groups <- list(stock = rtmb_group(
  rtmb_biology_vb(biology_example_parameters()), mortality = .2
))
model <- rtmb_population_model(
  context, years = 2000:2009, groups = groups,
  recruitment = rtmb_recruitment_bh(1000, .75, c(stock = 1)),
  fleet = rtmb_fleet(
    rtmb_selectivity("age_logistic", location = 3, slope = 1),
    values = .2, mode = "prescribed_f", q = .01
  ),
  timing = rtmb_timing("previous_year", spawning_fraction = .5,
    fleet_biology_fraction = .5, survey_fraction = .5)
)
parameters <- model$parameters
prediction <- rtmb_population(model, parameters)
dimnames(prediction$numbers_begin)
```

example-modules.R demonstrates female/male groups, current-year recruitment,
length-based selectivity, reconstruction from attainable catches, and RTMB
parameter differentiation. It uses ordinary RTMB normal probabilities; SS-specific
numerical conventions are opt-in settings used by the compatibility adapter.

## Module contracts

| Constructor | Inputs and behavior |
| --- | --- |
| `rtmb_biology_vb()` | Existing natural-scale VB growth, length CV, length-weight, logistic length maturity, and weight-proportional fecundity parameters; integrates biology over the length distribution |
| `rtmb_biology_empirical()` | Supplied weight/maturity at age and a fecundity-per-weight scalar; no length distribution is invented |
| `rtmb_group()` | A biology module and positive natural mortality, scalar or age vector |
| `rtmb_recruitment_bh()` | Total R0, steepness, named recruitment fractions, sigma_R, annual deviations/bias fractions, and an explicit spawning-output offset |
| `rtmb_selectivity()` | Increasing age or length logistic selection, or supplied age-specific probabilities |
| `rtmb_fleet()` | One fully retained fleet: prescribed annual F, bounded catch-root solving, or the restricted SS hybrid method; q for the legacy fleet-linked biomass index |
| `rtmb_survey()` | Optional nonlethal biomass survey with independent age/length selection, positive q, and a fixed observation fraction in [0,1] |
| `rtmb_timing()` | Previous-year or same-year recruitment, spawning fraction, fleet biology evaluation fraction, and legacy index-survival fraction |
| `rtmb_population_model()` | Assembles named groups, consecutive annual ages/years, modules and declared units; validates numeric inputs by default |

The VB constructor bundles existing biological kernels into a product provider;
it is not yet a registry supporting all independent SS growth/maturity/fecundity
options. Both biology providers accept `reproductive = FALSE` and optional
`first_mature_age`. Empirical weight/maturity may be scalar or age vectors.
Length-based fleet selection requires a length distribution in every group.
Within-age selected weight integrates selection times weight jointly. All groups
share one fleet's selection function and apical F but can have different growth,
weights, maturity, and natural mortality.

Group names must be unique. Recruitment fractions must name the groups in the
same order and sum to one. A group named `male` has no special behavior: set
`reproductive = FALSE` explicitly to exclude it from spawning output. Multiple
reproductive groups are allowed. R0 counts all recruits at the first modeled age;
it is partitioned among groups by the supplied fractions. Initial numbers are
unfished equilibrium for each group, and B0 sums all reproductive contributions.
The engine includes a plus group with terminal-age mortality and biology.

Supported expansions are explicit: mortality and empirical biology can be scalar
or age-specific; fleet values, recruitment deviations, and bias adjustment can be
scalar or annual. VB parameters, selectivity location/slope, q, R0, steepness,
sigma_R, and spawning offset are scalars. Arbitrary-length recycling, time-varying
biology, group movement/transition, and seasonal/multiple-area arrays are unsupported.

Declare `length`, `weight`, `abundance`, and `reproductive_output` unit labels when
constructing a model. Defaults are cm, kg, fish, and eggs. Labels do not convert
numbers or check dimensional algebra. Keep every group's weight and reproductive
output in the same units, including fecundity-per-weight conversion. Set
`reproductive_output = "kg mature"` when fecundity-per-weight is one and weights
are kg. The SS/FIMS adapters preserve their fixtures' numeric unit conventions.

## Runtime parameters and automatic differentiation

Structure and parameters are separate. `model$parameters` supplies validated
natural-scale starting values; passing another parameter list leaves the model
unchanged. Call `rtmb_validate_model(model, parameters)` after preparing new numeric
starting values, before constructing an RTMB objective:

```r
objective <- function(par) {
  parameters <- model$parameters
  parameters$recruitment$r0 <- exp(par$log_r0)
  output <- rtmb_population(model, parameters)
  log(sum(output$spawning))
}
obj <- RTMB::MakeADFun(objective, list(log_r0 = log(1000)), silent = TRUE)
obj$gr(obj$par)
```

Evaluation checks names, dimensions, and allowed expansion lengths even on the
tape. It does not branch on estimated values for numeric validation. Use parameter
transformations or fitting bounds to preserve positive scales, valid maturity/
selection probabilities, normalized recruitment fractions, and 0.2 < steepness < 1.
A validated starting value alone does not enforce the domain during optimization.
The internal adapters assemble trusted fixture structures without repeating
numeric validation during taping; `rtmb_ss_model()` and `rtmb_fims_model()` validate
by default when called explicitly.

Biological products are recomputed for each evaluation, so estimated growth and
weight parameters feed through population dynamics. No mutable biological cache,
Rcpp object registry, or hidden current-model state is used. Callers can load
functions into an isolated environment and evaluate several models independently.

## Timing and output axes

For `previous_year`, spawning in year y determines recruitment entering y+1.
Spawning survival uses that year's total mortality and spawning fraction.
For `same_year`, recruits enter year y before fishing; current-year spawning is
calculated from the older fish at the start of y. This mode requires age-zero
recruits, spawning fraction zero, and zero age-zero reproductive output in every
group to avoid an implicit spawning/recruitment equation. Arbitrary within-year
same-year settlement/spawning combinations remain unsupported.

Spawning and fleet biology are evaluated separately. Without an explicit survey,
the legacy index uses fleet selection/weights at `fleet_biology_fraction`, q from
`parameters$fleet`, and survival to `timing$survey_fraction`.

Pass `survey = rtmb_survey(selectivity, q, fraction)` to
`rtmb_population_model()` for one independent biomass survey. Its selection can
be supplied age probabilities, increasing age-logistic, or increasing
length-logistic (the latter requires VB length distributions in every group).
Biology and abundance survival both use `survey$fraction`. Its index is
`parameters$survey$q * sum(N_begin * exp(-Z * fraction) * vulnerable_weight)`
across ages and groups. `Z` includes natural and fishing mortality only. With
length selection, vulnerable weight integrates selectivity times weight jointly,
so zero selection gives zero index without division by zero. Surveys add no
mortality, catch, or recruitment effects. This is a point-in-year observation of
an annual model, not continuous growth or seasonal dynamics.

Survey q and selectivity live in `model$parameters$survey`, independently of fleet
parameters. Its fraction is fixed structure. See `products[[group]]$survey` for
survey-time biology, effective selectivity, and vulnerable weight per fish.
Fleet q and `timing$survey_fraction` are unused for the explicit survey index.
Only one biomass survey is supported; there are no survey compositions or
abundance-index options. `assessment_config(..., survey = ...)` accepts the same
module; `assessment_predict(config, r0, f_scale, q)` supplies the fitted survey q.

`numbers_begin`, `numbers_mid`, `catch_numbers_at_age`, `catch_weight_at_age`,
`natural_deaths_at_age`, `survivors_at_age`, `fishing_mortality_at_age`, and
`total_mortality_at_age` are arrays in **year × age × group** order, with named axes.
Singleton dimensions are retained. Annual totals, spawning, recruitment components,
F, and index are vectors. `products` holds group-specific spawning/fleet products,
selectivity and selected weights. `equilibrium` holds group age distributions and
total B0/SPR. `dimensions`, `timing`, and `units` accompany each evaluation.

`recruitment_entry_year` identifies which year each recruitment value enters:
current years for same-year timing and years+1 for previous-year timing.
`next_numbers` is an age-by-group matrix after the final annual advance.
For same-year timing, its first age is a zero placeholder awaiting next-year
recruitment, flagged by `next_recruitment_pending = TRUE`. Its older ages are
actual surviving/aged fish. Do not interpret the placeholder as a forecast of
zero recruits. Previous-year timing supplies next-year recruits and sets the flag
FALSE. Catch-driven modes return signed target-minus-prediction `catch_shortfall`.

## Validation and scope

The earlier assessment, FIMS, prescribed-F SS and hybrid-F SS entry points now
translate inputs/outputs around this engine. No independent annual loop remains
inside those adapters. Saved reference outputs and comparison tolerances have
not been regenerated to accommodate the refactor. Run:

```sh
Rscript inst/rtmb/check-modules.R
Rscript inst/rtmb/check-assessment.R
Rscript inst/rtmb/check-fims-parity.R
Rscript inst/rtmb/check-ss-trajectory.R
Rscript inst/rtmb/check-ss-hybrid.R
```

The module checks add independent named-group equilibrium, mortality accounting,
recruitment timing, attainable catch reconstruction, mixed empirical/VB gradients,
invalid configuration/runtime shapes, singleton dimensions, and loader isolation.
Run all twelve standalone scripts with `Rscript inst/rtmb/check-all.R`; this
uses fresh R processes and stops on failure. The individual checks remain listed
in README.md. Multiple fishing fleets,
retention/discard modules, more life-history options, general temporal parameter
expansion, length-selective composition observations, and direct module exports
remain follow-up work. The age-selective assessment adapter accepts optional
multinomial catch-age and catch-length counts; see README.md for data ordering,
missingness, independent-sampling, tail-bin, and zero-probability conventions.
Predictions expose catch numbers at age and length as year-by-bin matrices.
