# Native Grant backend integration slice

Implemented and validated 16 December 2026. This extends the
[kernel experiment](../development-plan/GRANT_SCHEDULE_FIRST_SLICE.md) through
Grant's real `initialize_fims()`, `fims_model()`, `fit_fims()`, `FIMSFit`, reporting
and `sdreport` workflow. It preserves the specification → scientific graph →
inference-target boundaries. No branch merge, system-library change or production
API switch has been performed.

## Code and ownership

`R/backend_grant_native.R` is the internal lowering adapter. It produces native
parameter rows, a FIMSFrame and a data-only scientific contract. Its initialization
wrapper resolves scientific IDs to actual `rtmb_name` / `rtmb_level` coordinates,
latent entry years and native density positions. The manifest, scientific units
and trace map are retained in the FIMSFit input. The adapter does not implement
population dynamics, likelihood families, optimization or uncertainty machinery.

[grant-native-scientific-contract.patch](grant-native-scientific-contract.patch)
is a reviewable patch against backend revision
`dea5216f25ff8c4650df4bd2e5b38e3e5d797e61`. It adds:

- Explicit `core` and optional validated `scientific_contract` arguments to native
  initialization. Existing defaults remain; temporary core selection is restored
  on success and error.
- Fixed empirical maturity and selectivity forms with exact zero/one fractions.
- An unfished-equilibrium initial-numbers form without initial cohort or
  first-year deviations. It uses existing offset machinery, fixed at zero here.
- A separately named arithmetic-mean lognormal density with simulation support,
  keeping normalization constants and the observed-data measure.
- Explicit all-mature spawning biomass and full lognormal recruitment mean
  correction, applied only when requested by the scientific contract. The correction
  reads the same native SD parameter as its process density. Native
  female-weighted spawning and median recruitment remain the defaults.
- Explicit kilogram biomass/weight inputs and relative indices. New-unit inputs
  reject inconsistent mass units; values are not relabeled as metric tons, and
  there is no unit-conversion likelihood offset.
- Native extension tests and initialization documentation. One existing unknown-
  maturity error test changes its sentinel from `Empirical` (now valid) to
  `UnknownMaturity`; its purpose and expected rejection are preserved.

Scientific definitions remain in the graph/contract; forms and operators implement
those definitions; the native execution stack owns tapes, maps, fitting and
reporting. The native path uses registered source code and data configuration,
without the kernel experiment's private runtime function rebinding.

## Reproduce

Use an R library satisfying Grant's DESCRIPTION. This run used an isolated library
at `/tmp/fims-grant-native-library`, with **R 4.4.3, RTMB 1.9, TMB 1.9.20 and rlang
1.3.0**. The normal system/user R library was not changed. RTMB 1.9 was built from
the CRAN archive. Local build settings supplied the macOS SDK path and R's bundled
Fortran libraries because the system R compiler configuration points at missing
Fortran paths; these settings were temporary. The latest RTMB 3.0 failed to build
against this installed TMB, so it was not used for validation.

From the architecture repository root, choose a new output directory:

```sh
python3 inst/rtmb/integration/prepare-grant-native.py /tmp/fims-grant-native-review
R_LIBS=/tmp/fims-grant-native-library Rscript inst/rtmb/integration/check-grant-native.R /tmp/fims-grant-native-review /tmp/grant-native-parity.csv
R_LIBS=/tmp/fims-grant-native-library Rscript -e 'testthat::test_local("/tmp/fims-grant-native-review", filter="^(initialize_fims|density_inputs|get_schedule|scientific-contract)$", reporter="summary", stop_on_failure=TRUE)'
```

The preparation script extracts pinned Git objects and applies the patch into a
new directory. It refuses to overwrite an existing directory and never changes
the working tree, index or branch refs. The validation model is read from the
reviewed committed empirical example at architecture revision
`d0b118adf66bf2b8b1bd68b85dcf04f9ff237df9`; the concurrent local edit in the original
example is preserved. Source loading of our compiler/adapter is confined to the
validation harness; the backend package is loaded with its declared dependencies.

## Acceptance evidence

[Native parity results](grant-native-parity.csv): **38 numerical checks passed**.

| Check | Maximum absolute discrepancy |
| --- | ---: |
| States and predictions, including B0 | 9.1e-13 |
| Observation factors, including constants | 1.6e-14 |
| Native process factors | 0 |
| Joint gradient | 1.2e-13 |
| Joint Hessian | 1.5e-13 |
| Fitted working parameters | 1.8e-15 |
| Fitted marginal likelihood | 1.5e-14 |
| Fixed-coordinate covariance from sdreport | 1.1e-15 |
| Fitted native latent modes | 2.4e-15 |
| B0 estimate and standard error | 1.1e-11 |
| Marginal objective after serialized-fit tape rebuild | 0 |
| Sparse-index joint likelihood | 2.9e-14 |

The fitted maximum outer gradient is 4.73e-7; the native fixed-effect Hessian is
positive definite. Three parameter/deviation settings cover the common-point
comparisons. States and normalized factors are compared with the independent
scientific evaluator; derivatives, fitting and uncertainty are compared with the
existing RTMB reference on the same runtime. Parameter-coordinate order is
resolved from native initialization, not assumed.

[Targeted regression results](grant-native-regressions.csv): **237 passing
assertions across 55 test blocks**, with no failures, errors, warnings or skips.
These comprise 223 existing assertions for initialization, density inputs and
schedule construction, and 14 extension assertions. This is not the full backend
suite. The harness additionally checks capability errors, process-SD agreement,
constant empirical fractions, core-option restoration and provenance retention.

Patch SHA-256 for this evidence:
`fb3cdde15568e0e533b2b280c94c32b712875937a68b6c28710854c56360e10c`.

## Scope and next integration gate

This slice estimates R0 and survey catchability, with nine native recruitment
deviations integrated by Laplace. Biology, M, steepness, process SD and prescribed
F are fixed. It supports sparse survey observations in the shared empirical model.

The native adapter currently requires strictly positive prescribed F. Native
Fmort multipliers are constant across years, so the adapter rejects exact zero F
with its source path instead of inserting epsilon fishing mortality. The earlier
kernel-level zero-F evidence is not a native-path acceptance claim. Estimated
process SD, length-based biology, multiple sex/area categories, full uncertainty
coverage, plotting/unit labels and the complete regression suite remain open.

Next, checkpoint the local architecture work separately from unrelated edits,
assemble the integration worktree described in the
[integration plan](../development-plan/GRANT_BACKEND_INTEGRATION.md), and apply this
patch as a distinct backend extension commit. Reconcile package dependencies and
run both full suites on the merged package before redirecting the public fitting
API or extending estimated biological parameters. The adapter and backend patch
are separate review units; no workbook requirement is closed by this slice.
