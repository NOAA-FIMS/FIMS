# Estimated process SD and derived uncertainty validation

Both cases pass 62 matched RTMB/C++ comparisons, for 124 total, using RTMB 1.7,
TMB 1.9.20 and C++ CppAD with Homebrew clang 21.1.5 on arm64 macOS. The R checks
also pass 516 assertions, including independent Python states/densities, sigma
gradients, full derived delta covariance, and the weak-variance-boundary case.

| Case | Years / deviations | Free scientific coordinates | Approximate fitted values |
| --- | --- | --- | --- |
| Fixed SD v0.1 | 10 / 9 | R0, q | R0=1006.739, q=0.0100879; sigma fixed 0.3 |
| Estimated SD v0.2 | 60 / 59 | R0, sigma, q | R0=999.556, sigma=0.507837, q=0.0100243 |

The new independent simulation has generating sigma=0.45 and is one realization.
It is not simulation-based calibration. The original deterministic example with
sigma freed approaches the zero-variance boundary and fails the numerical Hessian
conditioning check, producing no accepted covariance.

Run from the repository root:

```sh
Rscript inst/inference/check-rtmb-cpp.R /tmp/fims-fixed-sd-derived.csv
Rscript inst/inference/check-rtmb-cpp.R --estimated-sd /tmp/fims-estimated-sd.csv
```

The [fixed-SD CSV](reference-fixed-sd-derived.csv) and
[estimated-SD CSV](reference-estimated-sd.csv) retain all tolerances and results.
The existing 56-check initial snapshot is preserved separately. No prior tolerance
was widened. Added derived comparisons use their declared covariance/SE tolerances,
separately from target and saved-reference tolerances.

| Comparison | Fixed SD maximum absolute error | Estimated SD maximum absolute error |
| --- | ---: | ---: |
| joint.nll.scientific.0 | 1.42109e-14 | 0 |
| joint.gradient.0 | 3.01981e-14 | 5.08749e-12 |
| marginal.nll.0 | 0 | 5.68434e-14 |
| marginal.gradient.0 | 5.32907e-15 | 6.36646e-12 |
| fit.scientific_covariance | 5.6616e-10 | 6.15046e-11 |
| fit.derived_values | 9.09495e-13 | 1.04592e-11 |
| fit.derived_standard_errors | 3.1207e-11 | 1.03e-10 |
| fit.derived_covariance | 2.03727e-08 | 1.76718e-07 |

Full derived covariance includes parameter/latent uncertainty and cross-year terms.
Values are conditional-mode predictions and SEs use the Laplace/delta approximation;
new observation noise and future process draws are excluded. Independent R tests
also reconstruct the covariance from marginal parameter curvature, conditional
latent curvature, and finite differences of the scientific evaluator.

This is a validation fixture, not production FIMS C++ wiring. Accuracy against
exact integration, calibration, boundary profiles, and broader biology remain open.
No source requirement is marked closed.

## Source fingerprints

SHA-256 fingerprints identify the source inputs for this snapshot.

| Repository path | SHA-256 |
| --- | --- |
| `R/model_specification.R` | `bf0fbaf45907d0bb1df4d5fa4b03ce327ed84e3d3fdacdc9b8fd6d5032e9265c` |
| `R/scientific_model.R` | `9c032db57beb74fb060e306a0d15f790e1ce56c12ab785c05295360e12f0c32d` |
| `R/inference_target.R` | `c0791fa75f504ba6019e21eabae06ffb386ac6e7f4d6e75ae4b360f496f8e7ca` |
| `R/backend_rtmb.R` | `2c4d1f55a9b82f2f801f2bc2e16aabc34249ed7f5261cd26c2fd1b34754f1c6a` |
| `inst/model-specification/examples/reference-estimated-sd.json` | `448e3c4ecce054d99f98702873d9a3647d7f623021f0941a69c5999187fb6d4c` |
| `inst/inference/targets/reference-estimated-sd-marginal-likelihood.json` | `1a44eed691d06ad5086c686ca7fd304e95440e00916833e8751fc492e58a786a` |
| `tests/testthat/fixtures/model-architecture/inference/reference_target.cpp` | `4cad806860ad45bca46855caa44fcf99f5172c3ada634d9fd303fc4c7d3907f9` |
| `inst/inference/check-rtmb-cpp.R` | `9bb67e30e70850a646ce966ea3eec103360d91a9c28de1040089b711db81ec8b` |
