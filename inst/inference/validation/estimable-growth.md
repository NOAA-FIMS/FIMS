# Estimable growth with length-at-age validation

The v0.4 five-parameter assessment passes 80 matched RTMB/C++ checks. R checks
pass 849 assertions across the specification/scientific/inference cases, including
49 new growth/count-data assertions. R0, recruitment SD and q remain estimated;
Linf and k are now anchored by independent conditional length-at-age samples.
RTMB 1.7/TMB 1.9.20 and C++ CppAD were used, with Homebrew clang 21.1.5 on arm64.

| Parameter | Generating value | Fit | Approximate SE |
| --- | ---: | ---: | ---: |
| Linf, cm | 80 | 80.5683 | 0.5321 |
| k, /year | 0.2 | 0.1981425 | 0.002324 |
| R0, fish | 1000 | 989.656 | 15.18 |
| Recruitment log SD | 0.45 | 0.507693 | 0.07516 |
| q, relative/kg | 0.01 | 0.0100243 | 0.00007546 |

Growth correlation is about -0.941. The marginal Hessian is positive definite,
with reciprocal condition number about 1.12e-4. Starts (Linf,k)=(72,0.24) and
(85,0.16) reach the same local solution. This checks local identification for one
realization and design, not global identification or simulation-based calibration.
CV, t0, weight and maturity coefficients remain fixed.

| Regression case | Archived CSV | Checks |
| --- | --- | ---: |
| Fixed-SD empirical | [results](reference-empirical-fixed-v04.csv) | 71 |
| Estimated-SD empirical | [results](reference-empirical-estimated-v04.csv) | 71 |
| Fixed VB biology | [results](reference-fixed-biology-v04.csv) | 80 |
| Estimable growth + length counts | [results](reference-growth-length-data.csv) | 80 |

All 302 matched checks pass. Prior tolerances and prior archived reference assets
are unchanged. New composition factors retain their multinomial constants and
use a static positive-count mask to avoid 0*log(0). No probability floor is added.

| Growth-case comparison | Maximum absolute error |
| --- | ---: |
| joint.nll.scientific.0 | 1.04592e-11 |
| joint.gradient.0 | 3.92131e-13 |
| joint.hessian.0 | 1.74623e-10 |
| marginal.nll.0 | 5.22959e-12 |
| marginal.gradient.0 | 1.09139e-11 |
| fit.scientific_parameters | 1.36056e-06 |
| fit.scientific_covariance | 1.71752e-10 |
| fit.derived_covariance | 3.94881e-07 |

The installed RTMB 1.7 vector-expm1 path failed the analytic k derivative while
matching values. The AD kernel uses the equivalent explicit-exp expression;
an analytic derivative regression and independent scientific finite differences
check the workaround. The earlier technical-gap report now points to this new
composed-path finding; its original probe results are preserved.

The graph marks initial biological products explicitly. The adapter recomputes
parameter-dependent probabilities/products on tape, and full derived covariance
includes growth uncertainty. Exact-age, unselected, independent biological samples
are assumed. These are not catch compositions or commercial CAAL samples.

Run from the repository root:

```sh
Rscript inst/inference/check-rtmb-cpp.R --growth-data /tmp/growth-length-data.csv
```

See the [mathematical contract](../../scientific-model/equations/reference-growth-length-data-v0.4.md)
for sampling, constants, numerical policy and limitations. Production FIMS wiring,
estimating other biological coefficients, ageing/length errors, broader sampling
designs and calibration remain open. No source requirement is marked closed.

## Source fingerprints

SHA-256 fingerprints identify this implementation snapshot.

| Repository path | SHA-256 |
| --- | --- |
| `R/model_specification.R` | `5431abd3ef9b38af27169346ab8d8164e737be06e8f2cdc52d32b8cfb7374156` |
| `R/scientific_biology.R` | `7a0c7fa6fdec666a9052a30afbc73eb6caeca65d25df22d70a860756546c2e39` |
| `R/scientific_model.R` | `508ae3a5bc30a4faa9a1b19b4a5a2c9827dd5202c76ca2e046b2836d9088f7c8` |
| `R/inference_target.R` | `69019ecf77276b03793dce71379070c3f6570b409ab0d6daf8669aa4869d7e74` |
| `R/backend_rtmb.R` | `1d984dde79c994e482f458cddf9ec1296c4e239dc60ec98f0b33f7b8f5b01ae2` |
| `inst/model-specification/examples/reference-growth-length-data.json` | `cff54372ac7f61285d973726e7502a6c5ffc152d2653acee56a98ece387e6299` |
| `inst/inference/targets/reference-growth-length-data-marginal-likelihood.json` | `8b289db92f2288aed456d4adc5be041324e9cadbe9ebfad9f67eb0d3964be061` |
| `inst/scientific-model/reference-cases/build-reference-growth-length-data.py` | `e07be4773963e635544b266083867cf2abfb26c83eada7f6af85770d60e92b9d` |
| `tests/testthat/fixtures/model-architecture/inference/reference_target.cpp` | `7c08e7191ee84baa0c0b79bc9b4e42c77339b1b3ca2efa058bc643ecb7600b06` |
| `inst/inference/check-rtmb-cpp.R` | `af3c1f75ce17fb0a83dafc3a6bcacee0c53ccb572481ac98671f260fce5c5e72` |
