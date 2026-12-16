# First executable scientific-graph → Grant Schedule slice

Implemented 16 December 2026. Experimental kernel integration; not yet the native
`initialize_fims()` / `fit_fims()` pathway. No branch merge is required to run it.

Follow-on evidence: the [native integration slice](../integration/README.md)
now exercises those interfaces, FIMSFit, sdreport and tape rebuilding using an
explicit backend patch. The limits below describe this earlier kernel experiment.

## What runs

The existing specification validator, scientific compiler and inference-target
compiler are unchanged. `R/backend_grant_schedule.R` adds two internal interfaces:

- `.fims_lower_grant_schedule(plan, schema)` produces a data-only schedule,
  factor mappings and provenance manifest. It accepts empirical at-age biology,
  fixed M, steepness, process SD and prescribed fishing mortality, with estimated
  R0/catchability and native recruitment deviations.
- `.fims_grant_schedule_function(lowered, kernels)` supplies the lowered inputs to
  Grant's existing year-step functions and exposes a joint objective to RTMB.
  It does not implement another annual population loop.

The validation harness reads selected function definitions directly from pinned
Git objects at `dea5216f25ff8c4650df4bd2e5b38e3e5d797e61`. It uses Grant's actual
`run_history`, `step_year`, decline, mortality, survey, catch, ageing and recruitment
events, BH curve, numbers-per-recruit and lognormal density. Function definitions
are evaluated in a private environment; package top-level registration code is
not sourced. Neither the backend namespace nor global `fims.core` is changed.
Git source loading belongs only to this validation harness, not the adapter.

Two explicit scientific variants are supplied through private runtime bindings:

1. All-mature spawning biomass uses the declared reproductive product directly;
   it does not encode the measure by changing a biological female proportion.
2. Recruitment uses `log(BH) + u - sigma^2/2`, preserving native zero-mean normal
   deviations and an arithmetic-mean BH curve. Grant's native median process is
   unchanged.

Observation lowering supplies `log(mu)-sd_log^2/2` and **log(sd_log)** to Grant's
lognormal primitive. All density constants and observed-data measures are retained.
The backend terminal year is excluded from scientific reports. The first model
year has equilibrium recruitment and no latent deviation.

## Reproduce

From a checkout containing the pinned backend Git object and RTMB:

```sh
Rscript inst/rtmb/development-plan/check-grant-schedule.R inst/rtmb/development-plan/grant-schedule-parity.csv
```

The harness reads our reviewed empirical reference from committed architecture
revision `d0b118adf66bf2b8b1bd68b85dcf04f9ff237df9`. This avoids changing or consuming
the concurrent invalid edit in the local original example. No data values are
substituted within that committed reference.

The model covers 2000–2009, ages 0–10 with a plus group, spawning at 0.25, survey
at 0.5, nine native recruitment deviations, fixed biological inputs, prescribed F,
and lognormal catch/index observations. R0 and catchability are estimated by
marginal ML, integrating the deviations with Laplace.

## Evidence

[49 numerical checks](grant-schedule-parity.csv) pass:

| Comparison | Maximum absolute discrepancy |
| --- | ---: |
| Scientific states and predictions, including B0 | 9.1e-13 |
| Individual normalized factors | 1.2e-14 |
| Joint gradient versus existing RTMB reference | 8.2e-14 |
| Joint Hessian versus existing RTMB reference | 1.2e-13 |
| Marginal objective at starting values | 0 |
| Fitted working parameters | 8.9e-16 |
| Fitted marginal objective | 1.5e-14 |
| Fitted native latent modes | 1.4e-15 |
| Fixed-coordinate covariance from marginal Hessian | 3.6e-16 |

The fitted outer gradient is below 4.8e-7. Numerical values are floating-point
observations, not promises of bitwise equality across runtimes. The covariance
comparison uses inverse marginal Hessians from `optimHess`; it does not establish
parity of FIMSFit's full derived-uncertainty reporting.

Checks include three parameter/deviation settings, zero F with no catch observation
in that year, sparse survey observations, coincident events and start-year events.
States/factors are compared to the independent scientific evaluator; derivatives,
Laplace integration and fits are compared to the existing RTMB reference path.

Seventeen additional testthat assertions check deterministic lowering, identities,
measures, source mappings, a 60-year empirical specification, event order and
rejection of estimated process SD / length-based biology in this first slice.
The harness additionally rejects spawning fraction 1 with a source-path error and
checks that original kernel environments/registries have not been rebound.

## Limits and next implementation

This experiment ran selected kernels with local RTMB 1.7 and TMB 1.9.20. Grant's
full package requires RTMB >=1.9 and rlang >=1.2.0, so it is not a supported-runtime
package acceptance test. The experiment neither changes that dependency policy
nor establishes compatibility of the complete package.

The bridge uses the internal year-step input interface, not Grant's native
parameter tibble and density initialization. Private function rebinding is a
controlled experiment, not the intended long-term extension API. No public API,
second fit class, optimizer stack or package dependency has been added.

Next, assemble the integration worktree and supported isolated runtime described
in [the integration plan](GRANT_BACKEND_INTEGRATION.md). Expose explicit native
extension points for reproductive measure and mean-corrected recruitment; lower
to native forms, parameter rows and density specifications; resolve a trace map
to initialized RTMB coordinates; and run the same fixture through `initialize_fims`
and `fit_fims`. Preserve this kernel-level evidence as a diagnostic gate. Native
reporting, derived uncertainty, the full backend suite, multi-category models,
estimated biological parameters, cache invalidation and wider requirement
acceptance remain open.
