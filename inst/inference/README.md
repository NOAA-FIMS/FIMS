# Computational and statistical inference assets

The first executable experimental vertical slice now connects a normalized
specification and scientific graph to a recorded target and RTMB execution:

```r
spec <- FIMS::read_model_specification(system.file(
  "model-specification/examples/reference-catch-at-age-iid.json", package = "FIMS"))
graph <- FIMS::compile_scientific_model(spec)
request <- jsonlite::fromJSON(system.file(
  "inference/targets/reference-catch-at-age-marginal-likelihood.json",
  package = "FIMS"), simplifyVector = FALSE)
plan <- FIMS::compile_inference_target(graph, request)
objective <- FIMS::make_rtmb_objective(plan)
fit <- FIMS::fit_rtmb_model(plan)
fit$estimates
fit$covariance
fit$derived_uncertainty$summary
fit$diagnostics
```

Install this checkout before using these exported functions. RTMB >=1.7 is an
optional dependency; this slice was checked with RTMB 1.7/TMB 1.9.20. No default
FIMS backend or existing `fit_fims()` interface changes. The adapter implements
the registered annual catch-at-age IID variant, not a general graph interpreter.

The fit estimates R0 and q, integrating nine native recruitment deviations by
Laplace with fixed process SD in the original v0.1 example. The new v0.2
`reference-estimated-sd.json` / `reference-estimated-sd-marginal-likelihood.json`
case estimates positive process SD with 59 native deviations over 60 years.
Installed schema selection follows the specification version automatically. It includes normalized process and observation
densities, no priors, and no optimization-coordinate density Jacobian. R0 is
shared between initialization and recruitment through one independent coordinate.
Unknown quantities use positive scientific units and log working coordinates.

The manifest records model/request fingerprints, scientific equation versions,
factor IDs, fixed/free coordinates, transforms, measure, and default numerical
settings. Fingerprints use MD5 of R serialization version 2 for provenance; they
are not security digests or a cross-language interchange format. Actual backend
versions and optimizer controls are retained in fit results. Changing a graph or
target requires recompilation. No AD tape or backend handle occurs in the plan.

`make_rtmb_objective(plan, marginal = FALSE)` builds a **joint diagnostic** tape
for comparison, with alpha followed by u. It does not change the requested
marginal fitting target. Reports contain states, conditional-mode predictions,
scientific parameter values, and per-factor joint contributions. The sum of these
contributions is the joint density at the latent mode; the fitted objective also
has the Laplace determinant and normalization terms.

`fit_rtmb_model()` checks outer convergence/gradient, latent gradient, and positive
definite marginal/latent Hessians. It checks the reciprocal condition number of marginal curvature as well, to
reject poorly identified uncertainty near a variance boundary. It returns the full
marginal covariance transformed by J Sigma J^T, preserving the cross-covariance. The marginal
Hessian uses `stats::optimHess` on the Laplace AD gradient. `derived_uncertainty` now reports B0, spawning biomass, recruitment, catch and
index with the full Laplace/delta covariance, including parameter uncertainty,
conditional latent variation, and cross-year covariance. Observation noise and
future process draws are excluded. Latent modes have no standalone unconditional
SE attached. Predictions at conditional modes are not marginal predictive means.
The [v0.2 mathematical contract](../scientific-model/equations/reference-estimated-sd-v0.2.md)
states the covariance construction and boundary acceptance rules.

The deterministic arithmetic-mean reference data give approximately R0=1006.74,
q=0.0100879 and marginal NLL=81.53016. Exact recovery of generating values is not
expected for this reference design. Joint states/factors, independent numerical
latent optimization, Laplace reconstruction, AD/finite-difference gradients,
fit diagnostics and covariance propagation are checked in
`tests/testthat/test-inference-target.R`.

The independent [matched C++ fixture](validation/README.md) now passes 62 comparisons in each of the fixed- and estimated-SD cases
(124 total) of joint/marginal objectives, states/factors, modes, gradients,
Hessians, fits and full covariance. This validates the reference model/target
wiring across implementations; production FIMS C++ wiring remains untested.
Estimated process SD and derived covariance now pass both reference cases.
Additional model variants, variance-boundary profiles, simulation-based calibration,
Laplace accuracy against exact integration and full assessment validation remain required. No
workbook requirement is closed by this demonstration.

The v0.3 `reference-vb-biology.json` model and matching request use the same fit
workflow with fixed length-based biology. The adapter caches the validated fixed
products; it does not estimate biological coefficients or claim their AD gradients.
The matched C++ fixture independently calculates these products from coefficients.
Use `Rscript inst/inference/check-rtmb-cpp.R --vb-biology output.csv` to check
biology, states, targets, fits and derived covariance across implementations.
Derived SEs remain conditional on the fixed biological parameters.

The v0.4 `reference-growth-length-data.json` and matching request estimate Linf/k
using independent conditional length-at-age counts. The same workflow now fits
five log coordinates. CV, t0, weight and maturity coefficients remain fixed.
Dynamic biological products are recalculated on tape and derived covariance
includes growth uncertainty and all fitted cross-covariances. The manifest
records cache policy and the explicit-exp numerical growth expression.

Inspect the fitted biology with:

```r
bio <- FIMS::scientific_biology_products(
  graph, parameters = fit$estimates[c("biology.k", "biology.linf")])
```

The comparison command accepts `--growth-data`. Multiple starts, marginal
curvature, independent gradients and matched C++ give local identification
evidence for this reference design. This does not establish global identification
or calibration for other data. See the v0.4 mathematical and validation reports.

The v0.5 `reference-length-cv.json` and matching request estimate constant length
CV, Linf/k, R0, recruitment SD and q. Biological products and derived covariance
now include CV uncertainty. `--length-cv` runs the matched C++ comparison. Earlier
fixed-CV models and archived cases remain supported. See the v0.5 scientific
contract for nested likelihood and local identification checks.

The v0.6 `reference-length-weight.json` and matching request estimate mean weight
at a required reference length and the power exponent, in addition to the six
previous coordinates. Individual weights have a normalized conditional
lognormal likelihood with known log SD. The adapter recomputes weight products
on tape and propagates their covariance into catch/spawning/index output. The
comparison command is `--length-weight`. t0/maturity remain fixed; the weight
sample lengths are exact covariates, not additional growth compositions.

The v0.7 `reference-maturity.json` and matching request estimate L50/slope as
well as the previous eight coordinates. Exact-length maturity counts use a
normalized robust binomial likelihood. The same full covariance path now
propagates maturity uncertainty into reproductive output and recruitment. The
comparison command accepts `--maturity`; t0, M and steepness remain fixed.
