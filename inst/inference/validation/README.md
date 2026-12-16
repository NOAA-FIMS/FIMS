# Initial reference RTMB / C++ comparison

The latest [maturity report](estimable-maturity.md) records 542 matched checks
across seven cases. The earlier [length-weight report](estimable-length-weight.md) records 462 matched
checks across six cases, with a validation-workspace note for the concurrent
pinned-example edit. The earlier [length-CV report](estimated-length-cv.md) adds the six-parameter
case with 80 matched checks. The earlier [estimable growth report](estimable-growth.md) records 302 matched
checks across four cases. The earlier [fixed length-based biology report](fixed-length-biology.md) records
222 matched checks across all three cases. The earlier [estimated-SD and derived uncertainty report](estimated-sd-and-uncertainty.md)
adds 124 matched comparisons across both cases. This page preserves the initial
56-check snapshot and its original source fingerprints.

All 56 comparisons passed with RTMB 1.7, TMB 1.9.20 and the C++ CppAD
framework. The local compiler was Homebrew clang 21.1.5 on arm64 macOS.
This is the complete annual catch-at-age reference model with two unknowns,
nine native IID recruitment deviations, fixed process SD and normalized
lognormal catch/index factors. It is an independent test fixture, not the
production FIMS DLL or C++ object/registry wiring.

Run from the repository root:

```sh
Rscript inst/inference/check-rtmb-cpp.R /tmp/fims-reference-cpp-results.csv
```

The runner compiles a temporary copy of
`tests/testthat/fixtures/model-architecture/inference/reference_target.cpp`,
then releases its objects, unloads the temporary DLL and removes build files.
On macOS, if SDKROOT is unset, it resolves the SDK with `xcrun` for the process
and restores the original environment. No user compiler configuration changes.

The [archived CSV](reference-rtmb-cpp.csv) records every metric and its own
absolute/relative tolerance. The pass rule is absolute error <= absolute
tolerance + relative tolerance * abs(reference), with finite values required.
Independent saved-reference tolerances and old FIMS/SS fixtures are unchanged.

| Comparison | Maximum absolute error |
| --- | ---: |
| joint.nll.scientific.0 | 1.42109e-14 |
| joint.gradient.0 | 3.01981e-14 |
| joint.hessian.0 | 8.52651e-14 |
| marginal.nll.0 | 0 |
| marginal.gradient.0 | 5.32907e-15 |
| marginal.latent_modes.0 | 1.97758e-16 |
| fit.working_parameters | 0 |
| fit.scientific_parameters | 0 |
| fit.working_covariance | 5.58581e-16 |
| fit.scientific_covariance | 5.6616e-10 |

Joint values, states, density factors, gradients and Hessians agree at three
common points, including nonzero deviations. Marginal values, gradients and
latent modes agree at three common outer-parameter points. Both backends fit
successfully, passing outer-gradient checks. At the common fitted point, both
latent gradients pass, both Laplace determinant reconstructions agree, and the
full marginal covariance agrees in working and scientific coordinates.

The fit gives approximately R0=1006.74, q=0.0100879, and marginal NLL=81.53016.
Scientific covariance uses the full transformed matrix, including its off-diagonal
term. Marginal curvature is computed by `stats::optimHess` on the AD gradient in
both backends; its tolerance is separate from common-point target comparisons.

Agreement between backends checks implementation of the same Laplace
approximation. It does not establish its accuracy against the exact marginal
integral. Other outstanding gates include production FIMS wiring, estimated
process SD, derived-quantity uncertainty, simulation-based calibration and
realistic assessment fixtures. No source requirement is marked closed.

## Source fingerprints

SHA-256 hashes identify the source inputs used for this archived run. They do
not replace a rerun after changes.

| Repository path | SHA-256 |
| --- | --- |
| `R/model_specification.R` | `540b88678022a2c12fd0cde5a327492b7138bda1dc4cc649a7099df064a9f3d3` |
| `R/scientific_model.R` | `4f80178556af76dfb9f35cfd7d1f9431666b0b31e5e6c1d65b68c224220616de` |
| `R/inference_target.R` | `abda33ef7804294d8a99f092b79d7b1cf36c29237f659716e3056df2ade18394` |
| `R/backend_rtmb.R` | `7b8c804cc31a5d8113113fae80576ac30a108adc8afe84127c2ada9e2492bab9` |
| `inst/model-specification/examples/reference-catch-at-age-iid.json` | `76fe130da18667247cc5be70168c710b23e10bdabf0ac9f6ef71f6f892421525` |
| `inst/inference/targets/reference-catch-at-age-marginal-likelihood.json` | `76bc6dd6228f8a7ac59d2a81966aa31d8c210be7f010615cc4bea1b14966d7dc` |
| `tests/testthat/fixtures/model-architecture/inference/reference_target.cpp` | `b34030a3c9634bb09e62008834aed1bccb0983f80f8b929248b40136cd4c046f` |
| `inst/inference/check-rtmb-cpp.R` | `8a2528108483cc668ce0d702afbc957578bc94b18ecd918d19a1d8ef8804e2f8` |
