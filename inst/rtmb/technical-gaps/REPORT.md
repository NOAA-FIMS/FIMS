# RTMB versus C++ TMB: technical gaps and measured differences

Investigation date: 2026-12-09. Scope: framework capabilities and performance,
with implications for replacing the FIMS backend. This is a bounded technical
audit, not certification that every TMB model can be translated unchanged.

## Main finding

**We did not find a missing statistical core in the matched models tested.**
RTMB and compiled C++ TMB agreed on likelihoods, derivatives, random-effects
integration, sparse Gaussian models, parameter maps, reporting, and uncertainty.
The practical gaps are AD-compatible coding, version-specific defects, some
low-level interface differences, and costs outside taped likelihood evaluation.
Full FIMS estimation and production-scale performance remain separate work.

“RTMB versus TMB” needs two distinctions. RTMB is an R frontend using TMB/TMBad;
C++ TMB can use either TMBad or CppAD. FIMS already selects **TMBad**, so an R
versus C++ comparison using TMBad on both sides is the relevant primary control.
CppAD is included as a third backend, rather than conflating frontend and AD-engine
differences. See the [RTMB manual](https://cran.r-project.org/web/packages/RTMB/RTMB.pdf)
and FIMS's [backend configuration](../../include/interface/TMB/config.h).

## Evidence and boundaries

Two local configurations were tested, each against the **same C++ source compiled
twice**, once per AD engine:

| R frontend | TMB package | C++ comparison engines | Recorded checks |
| --- | --- | --- | --- |
| RTMB 1.7 | 1.9.20 | TMBad and CppAD | 169/169 passed |
| RTMB 2.0 | 1.9.25 | TMBad and CppAD | 169/169 passed |

These are recorded numerical checks, including self-consistency checks, not 169
different model families. Compatibility probes intentionally include failures
and counterexamples and are reported separately. A successful probe is inspected
for its actual value/derivative; merely accepting an argument is not evidence of
compatibility.

The statistical fixtures are:

1. Gaussian regression with three coefficients and estimated observation SD.
2. Gaussian regression with ten iid Gaussian random intercepts and estimated
   observation/random-effect SDs.
3. A forty-state sparse GMRF, with prior scale fixed for an identifiable covariance
   comparison. Parameter-dependent sparse precision is additionally tested in a
   separate AD probe.
4. A Poisson model with one Gaussian random intercept. Its Laplace value and
   gradient are checked against an independently calculated mode and curvature;
   numerical quadrature is a separate reference for approximation error.

Gaussian marginal likelihoods are also checked against an independent dense
covariance calculation. Gradients are checked at multiple parameter values.
Covariances and derived-quantity uncertainties are compared at a **common** point,
avoiding differences caused merely by optimizer stopping. The largest recorded
error in the current-release checks was about `3.2e-9`, including finite-difference
reference error. No FIMS/SS tolerances or saved fixtures were changed.

Host: R 4.4.3, macOS Sequoia 15.8.3, aarch64. C++ flags: `-O2 -g0`, fixture OpenMP
disabled. The TMB version also changes between the two release pairs, so a change
between pairs is not, by itself, attribution to RTMB source alone.
Sources, checks, timings, session information, and source hashes are saved under
[results](results/). The Linux CI workflow repeats the experiments separately;
the checked-in timing numbers below are local measurements, not Linux results.

## Capability and compatibility matrix

| Area | Observed result | Interpretation |
| --- | --- | --- |
| Objective, gradient, fixed-effect Hessian | Matched across R/TMBad, C++/TMBad, and C++/CppAD | No gap found in these models |
| Laplace approximation | Gaussian cases matched exact marginal likelihood; Poisson cases matched independently calculated Laplace | Supported; not proof of every latent-variable model |
| Non-Gaussian integration accuracy | Poisson NLL was `13.9976173166` by all three Laplace implementations versus `13.9952163124` by quadrature | Shared approximation error, not an RTMB discrepancy |
| Sparse GMRF and joint precision | Likelihood, gradients, covariance, and joint precision matched | Sparse random effects are not intrinsically missing |
| Parameter-dependent sparse matrix | Ordinary `Matrix::Diagonal(..., x=AD_value)` failed; explicit `RTMB::AD()` construction worked with analytic derivatives | An R coding/dispatch constraint with a working route |
| Fixed/shared parameter maps | Shared factor levels and fixed entries matched | Supported; FIMS still needs its own parameter-schema adapter |
| `REPORT`, `ADREPORT`, `sdreport` | Values, covariance, and standard errors matched | Framework support exists; the prototype does not yet expose full FIMS reports |
| Bias correction | Corrected latent nonlinear report and corrected SD agreed in the Gaussian random-effects probe | Supported in this tested case |
| Simulation | Fixed and iid-random Gaussian simulations matched under a common seed | Requires `OBS()`/distribution-aware RTMB coding; Poisson simulation was not tested |
| Profiling fixed effects | `profile="beta"` values/gradients agreed | Supported in this probe |
| `intern=TRUE` | RTMB and C++/TMBad agreed, including an exact marginal Hessian; CppAD rejected it | AD-backend difference, not an R-frontend deficiency |
| Default random-effect `obj$he()` | Rejected by all three under the default non-internal route | Shared interface limitation; do not mislabel as RTMB-only |
| Nested differentiation | Nested tape through the third derivative of exp matched analytic values | Supported in the tested construction |
| Ordinary estimated-value `if` | RTMB rejected it; C++ recorded one branch and returned the wrong result after crossing it | Both need AD-safe conditionals; RTMB's rejection is protective |
| Recorded conditional | Arithmetic indicators in RTMB and `CondExp` in C++ agreed across branches | Working route, with the usual nonsmooth-boundary concerns |
| Mutable data after taping | Neither frontend's objective changed until retaping | Shared tape lifecycle rule |
| Low-level untaped evaluation | `obj$env$f(..., type="double")` returned NULL in RTMB but a number in C++ TMB | Confirmed low-level API difference; public `fn/gr/report` worked |

The [introduction](https://cran.r-project.org/web/packages/RTMB/vignettes/RTMB-introduction.html)
explains RTMB's response marking for simulation and diagnostics. The
[advanced vignette](https://cran.r-project.org/web/packages/RTMB/vignettes/RTMB-advanced.html)
explains tape reuse, nested derivatives, and vectorized operations. These
capabilities should not be inferred absent simply because the FIMS prototype has
not implemented their application-specific workflows.

### A confirmed version-specific numerical defect

For `f(x) = -expm1(-x)` at `x=0.2`, the function value is approximately
`0.1812692469` and its derivative is `exp(-0.2) = 0.8187307531`.

| Backend | Function value | Gradient |
| --- | --- | --- |
| RTMB 1.7 / TMB 1.9.20 | Correct | **-1.1812692469**, incorrect |
| C++ TMBad and CppAD / TMB 1.9.20 | Correct | Correct |
| RTMB 2.0 / TMB 1.9.25 | Correct | Correct |

The same issue affects a plus-group expression involving `1 / -expm1(-exp(x))`.
A simple uncomposed `expm1(x)` test passed, demonstrating why primitive and
composition-level derivative checks are both needed. Existing prototype kernels
already use `RTMB::pexp()` for this calculation; this investigation did not change
production equations or their workaround.

RTMB 2.0 also passed native AD-aware integration and bracketed root-finding
probes. The corresponding public helpers were not exported by 1.7. Calling
ordinary `stats::integrate()` inside an AD objective failed in both releases;
an explicit custom-adjoint bridge worked, including second derivatives.
That is a supported-interface distinction, not mathematical impossibility.

Earlier source-install work also found that RTMB 2.0 failed against TMB 1.9.20
headers (`combinom_calc_logZ` / `combinom_calc_logitp` missing); the tested current
pair uses TMB 1.9.25. This install failure was observed before this audit and was
not rerun here. Do not infer the true minimum compatible TMB version from the two
working pairs. Pin and test the **pair**, including dependencies.

## Performance: distinguish four execution phases

The benchmark is the same 4,000-observation Gaussian regression, with three
coefficients and one free log SD. RTMB is written once with vectorized densities
and once with a scalar R loop. Both were numerically checked against the C++
model. The C++ source uses a scalar loop and the same likelihood constants.

Median of three measurements on the current release pair; parameters alternate
between two precomputed values to defeat same-point caching. Construction is
`MakeADFun`/taping time and **excludes C++ compilation**. Warm call times include
the R entry point. Small values are close to the timer's resolution; these are
exploratory host-specific measurements, not a general ranking.

| Implementation | Construction (ms) | Objective (us/call) | Gradient (us/call) | Report (us/call) | Simulate (us/call) |
| --- | ---: | ---: | ---: | ---: | ---: |
| RTMB vector | 5 | 110 | 226 | 110 | 265 |
| RTMB loop | 168 | 111 | 233 | 8,400 | 158,000 |
| TMBad | 6 | 109 | 216 | 20 | 100 |
| CppAD | 2 | 86 | 228 | 20 | 100 |

The taped objective/gradient costs were similar for these kernels. In contrast,
the scalar R loop cost roughly 28 times as much to tape as C++/TMBad, roughly
420 times as much to report, and roughly 1,580 times as much to simulate on this
run. Those ratios describe this deliberately scalar example, not FIMS. Vectorizing
the R objective substantially reduced those construction/report/simulation costs.
R is re-executed for report and simulation paths even though likelihood/gradient
evaluation uses a native tape.

The conclusion is **not** “R models are necessarily slower” or “everything runs
at identical speed.” Benchmark construction, taped evaluation, reporting,
simulation, and the optimizer/inner solver separately, with equivalent equations,
data, parameter maps, AD backend, and stopping rules.

## Remaining technical risks and next experiments

| Priority | Gap or uncertainty | Next acceptance test |
| --- | --- | --- |
| P0 | Version-specific numerical correctness | Keep paired-version CI and analytic/composed-function derivative probes; retain the current workaround until a dependency-policy change is reviewed |
| P1 | Real FIMS random-effects estimation has not been ported/compared | Match a stock assessment with recruitment deviations, identical priors/bias conventions/maps, and compare joint/marginal NLL, gradients, fit, derived SEs, and diagnostics |
| P1 | Large-model time and **peak native memory** are unmeasured here | Benchmark realistic years × ages × fleets × groups and latent dimensions in separate processes; include construction, fitting, reports, simulation, and peak RSS |
| P1 | Existing C++ kernels are not automatically callable through arbitrary R numeric interfaces with AD preserved | Inventory FIMS kernels, test AD-compatible R equivalents, and evaluate native bindings/custom adjoints for hot or unsupported kernels |
| P1 | FIMS input/output and fitting API integration is incomplete | Adapt parameter registry/maps, FIMSFrame inputs, report names/shapes, FIMSFit diagnostics, projections, and serialization/worker reconstruction |
| P2 | Parallel execution/build configuration is not benchmarked | Test native tape parallelism and independent-process fits on supported builds; keep R callbacks outside OpenMP execution |

RTMB custom R adjoints have a documented thread-safety restriction: callbacks
into R cannot run in OpenMP threads. That does not establish that RTMB has no
native tape parallelism. This audit deliberately compiled the fixtures without
OpenMP and makes no measured parallel-speed or large-memory claim. Model-specific
C++ compilation flags and library-level RTMB configuration are also different
deployment surfaces. See [TMB's compilation/configuration interface](https://cran.r-project.org/web/packages/TMB/TMB.pdf).

### What this means for FIMS

The current RTMB assessment's lack of a recruitment-deviation prior and fitted
random effects is an **implementation gap**, because the framework's generic
random-effects machinery passed the matched tests. Likewise, multiple fleets
and further biology options must not be labeled framework limitations merely
because the prototype currently supports a narrower model.

The current [fit_fims implementation](../../../R/fimsfit.R) constructs a TMB model
with `DLL="FIMS"`, a `p/re` parameter schema, FIMS maps, and FIMS-specific report
handling. The [C++ objective](../../../src/FIMS.cpp) updates module parameters
through the registry before evaluating the model. Our RTMB functions instead
consume ordinary model/parameter lists. Matching the names of the `MakeADFun`
object's methods does **not** provide those missing adapters.

The highest-value next step is a matched FIMS recruitment-random-effects model,
followed by realistic performance/memory measurements. This supplies evidence
about the actual replacement decision rather than only a frontend demonstration.

## Reproduce and inspect

From the repository root, with RTMB, TMB, Matrix, and a working C++ toolchain:

```sh
Rscript inst/rtmb/technical-gaps/run.R /tmp/framework-comparison
```

The runner compiles only temporary copies of `comparison.cpp`, using both AD
engines. It caches builds by source hash, TMB version, engine, and flags. The
current-release library was installed in a temporary directory; default R package
installations were unchanged. Local SDK/Fortran paths used to build that library
were process-specific toolchain fixes, not findings about model capability.

`checks.csv` contains assertions. `probes.csv` contains expected failures and
measured alternatives, and must be read before interpreting a run as overall
compatibility. `timings.csv` contains medians and ranges; `provenance.R` and
`session-info.txt` identify the environment and experiment-source hashes.
`compile-times.csv` may report cached builds rather than a new compile timing.
The [CI workflow](../../../.github/workflows/compare-rtmb-tmb.yml) uploads equivalent
raw artifacts.

## Subsequent estimable-growth regression

The later v0.4 model-architecture check found an incorrect k derivative in the
installed RTMB 1.7 vector-expm1 growth path, although values agreed. The earlier
matched probes did not establish correctness of this new composed path. The
new AD growth implementation uses the equivalent explicit-exp expression, with
an analytic derivative regression and matched C++/finite-difference checks.
See the [v0.4 contract](../../scientific-model/equations/reference-growth-length-data-v0.4.md)
for the reproducing values and scope. Original probe results remain unchanged.
