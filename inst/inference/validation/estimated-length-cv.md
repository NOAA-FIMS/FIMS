# Estimated length-at-age CV validation

The v0.5 six-parameter reference fit passes 80 matched RTMB/C++ checks and the
full R architecture regression passes 879 assertions. Existing v0.4 observation
and count data are reused unchanged. The new parameter is the positive biological
length CV; it is distinct from the native recruitment-process SD.

| Parameter | Generating value | Fit | Approximate SE |
| --- | ---: | ---: | ---: |
| Length CV | 0.1 | 0.0980712 | 0.0016947 |
| k, /year | 0.2 | 0.198170 | 0.0022841 |
| Linf, cm | 80 | 80.5920 | 0.52325 |
| R0, fish | 1000 | 989.718 | 15.107 |
| Recruitment log SD | 0.45 | 0.507678 | 0.07516 |
| q, relative/kg | 0.01 | 0.0100243 | 0.00007546 |

Marginal NLL is about 530.8799. Maximum outer/inner gradients are about 4.3e-10
and 7.5e-13; marginal Hessian reciprocal condition number is about 1.08e-4.
An alternate growth/CV start agrees with the fitted solution. The free-CV
likelihood improves the nested fixed-CV fit, with all constants retained.
Full parameter/derived covariance includes CV cross-covariances. t0, weight
and maturity remain fixed, and one realization does not establish calibration.

The [CSV](reference-length-cv.csv) records all checks and their tolerances.
RTMB 1.7/TMB 1.9.20 and C++ CppAD were used, with Homebrew clang 21.1.5 on arm64.
The existing C++ coefficient-slot mapping independently handles CV; no shared
R biological products or altered previous reference data are introduced.

| Comparison | Maximum absolute error |
| --- | ---: |
| joint.nll.scientific.0 | 1.05729e-11 |
| joint.gradient.0 | 9.09495e-13 |
| joint.hessian.0 | 5.82077e-11 |
| marginal.nll.0 | 4.43379e-12 |
| marginal.gradient.0 | 7.27596e-12 |
| fit.scientific_covariance | 2.8777e-10 |
| fit.derived_covariance | 2.63622e-07 |

Run from the repository root:

```sh
Rscript inst/inference/check-rtmb-cpp.R --length-cv /tmp/length-cv.csv
```

See the [mathematical contract](../../scientific-model/equations/reference-length-cv-v0.5.md)
for variance conventions and uncertainty scope. Calibration, additional variability
shapes, t0/weight/maturity estimation and production FIMS C++ wiring remain open.
No source requirement is marked closed.

## Source fingerprints

SHA-256 fingerprints identify the implementation snapshot.

| Repository path | SHA-256 |
| --- | --- |
| `R/model_specification.R` | `f9f22fcedf7d8bc9ff41bc7999df05d00ee0dc343aa7fa3c16dddef7f3ae6ee0` |
| `R/scientific_biology.R` | `7a0c7fa6fdec666a9052a30afbc73eb6caeca65d25df22d70a860756546c2e39` |
| `R/scientific_model.R` | `6d000b443915a9cb81cfc4b9cd8b89b311f9fd71cd376b070df5ab0cc94ff47b` |
| `R/inference_target.R` | `8db5d47c10cfe7102e280b2b8dc0edfa865bf7bc7eef43c84231ecf496081717` |
| `R/backend_rtmb.R` | `1a46910bc4ab4fdd70b83494bb74278ccfe5b96d044aab9ca8c86ce0952be0ed` |
| `inst/model-specification/examples/reference-length-cv.json` | `4157a3261b98b798377e40c72f803ebdf55096ac30207e8a6cecb5a4320c9791` |
| `inst/inference/targets/reference-length-cv-marginal-likelihood.json` | `79c7a0da3939a9ef727f7c1c9a86e22510c8ec2f207e86d7891b99b22b891660` |
| `inst/scientific-model/reference-cases/build-reference-length-cv.py` | `1af14328fdaaed50bf4afa24acb53d46a0bb1054c39d493d30cd6f1883edac34` |
| `tests/testthat/fixtures/model-architecture/inference/reference_target.cpp` | `7c08e7191ee84baa0c0b79bc9b4e42c77339b1b3ca2efa058bc643ecb7600b06` |
| `inst/inference/check-rtmb-cpp.R` | `b66c50e65749bff5157041cd039ee0ffe40cead2b0fab4261a7d6470b1498c5d` |
