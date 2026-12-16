# Logistic maturity estimation validation

The v0.7 ten-parameter assessment passes 80 matched RTMB/C++ checks. Seven
reference cases pass 542 matched checks altogether. The R regression set passes
1,028 assertions (954 previous plus 74 maturity assertions), including normalized
binomial factors, extreme logits, all ten gradients, multiple starts and a fit
with growth/weight fixed. RTMB 1.7/TMB 1.9.20 and C++ CppAD were used, with
Homebrew clang 21.1.5 on arm64 macOS.

## Validation snapshot

Legacy regressions used `/tmp/fims-maturity-validation` with current source and
the pinned initial example from committed checkpoint `d0b118ad`. The concurrent
local edit to that example was left untouched and excluded from this snapshot.
The new maturity case also passed directly in the working checkout. No reference
values or tolerances were changed. The installed-interface check used an isolated
temporary package, not a full FIMS rebuild.

| Parameter | Generating value | Fit | Approximate SE |
| --- | ---: | ---: | ---: |
| Maturity L50, cm | 40 | 40.4957 | 0.6032 |
| Maturity slope, /cm | 0.2 | 0.229686 | 0.01805 |
| Weight at 50 cm, kg/fish | 1.25 | 1.23555 | 0.01591 |
| Weight exponent | 3 | 2.96166 | 0.02119 |
| Length CV | 0.1 | 0.0980712 | 0.0016947 |
| k, /year | 0.2 | 0.198167 | 0.0022841 |
| Linf, cm | 80 | 80.5926 | 0.52327 |
| R0, fish | 1000 | 1010.75 | 21.594 |
| Recruitment log SD | 0.45 | 0.506101 | 0.07484 |
| q, relative/kg | 0.01 | 0.0100243 | 0.00007546 |

The maturity coefficients have correlation about -0.00072. The marginal Hessian
is positive definite with reciprocal condition number about 1.01e-4. A different
maturity start reaches the same local solution. M, steepness and t0 remain fixed.
These are local checks for one realization, not simulation-based calibration.

| Regression case | CSV | Checks |
| --- | --- | ---: |
| Fixed-SD empirical | [results](reference-empirical-fixed-v07.csv) | 71 |
| Estimated recruitment SD | [results](reference-process-sd-v07.csv) | 71 |
| Fixed VB biology | [results](reference-fixed-biology-v07.csv) | 80 |
| Estimated growth | [results](reference-growth-v07.csv) | 80 |
| Estimated length CV | [results](reference-cv-v07.csv) | 80 |
| Estimated weight relationship | [results](reference-weight-v07.csv) | 80 |
| Estimated maturity | [results](reference-maturity.csv) | 80 |

| Maturity-case comparison | Maximum absolute error |
| --- | ---: |
| joint.nll.scientific.0 | 1.02318e-11 |
| joint.gradient.0 | 2.95586e-12 |
| joint.hessian.0 | 2.32831e-10 |
| marginal.nll.0 | 3.97904e-12 |
| marginal.gradient.0 | 3.63798e-12 |
| fit.scientific_covariance | 6.08168e-10 |
| fit.derived_covariance | 1.94181e-07 |

Maturity data are independent counts conditional on exact length, with error-free
classification. The mature-count binomial coefficient is included. Pure R and
Python use a stable softplus logit expression; RTMB/C++ use robust logit densities.
Zero/all-mature rows and logits +/-1000 have finite values and correct analytic
gradients. No clipping or probability floor is introduced. The full covariance
includes maturity/other-parameter and latent-state cross-covariances.

Run from the repository root with valid pinned examples:

```sh
Rscript inst/inference/check-rtmb-cpp.R --maturity /tmp/maturity.csv
```

See the [mathematical contract](../../scientific-model/equations/reference-maturity-v0.7.md)
for design restrictions, units and uncertainty scope. Production FIMS wiring,
t0 estimation, classification error, other maturity forms and calibration remain
open. No workbook requirement is marked closed.

## Source fingerprints

SHA-256 fingerprints identify this source and input snapshot.

| Repository path | SHA-256 |
| --- | --- |
| `R/model_specification.R` | `aa1e036bc4242cf25cae74ed32420a0d2a3aa4980804f9514e415e5b94af84da` |
| `R/scientific_biology.R` | `379a85194f38ad3ab113b4a3ca3357495aeafc89da43975e4f1136a51bd53c45` |
| `R/scientific_model.R` | `d6df6a84c759bd8642038921aa91e0d763af2430c551298d246af4a5d45a442c` |
| `R/inference_target.R` | `b5bbd9534fc5eb0488727d7adf073e2031f9bd03978a59d96eb12e9bbb0ca021` |
| `R/backend_rtmb.R` | `4de1887a7c595abf1b8428da673be6f8ef797df0550c94520f5cc9b748c19a9f` |
| `inst/model-specification/examples/reference-maturity.json` | `d4b1ec41d2deaff0466e3e373f31cdebbcaeea2b69c1aa8c460b144c7ddce73a` |
| `inst/inference/targets/reference-maturity-marginal-likelihood.json` | `bcd702e5b2023409cca622b9328027c333e4637d500f0c8b5f81fe8a0f00745f` |
| `inst/scientific-model/reference-cases/build-reference-maturity.py` | `04805afcda1413e4012d120843906c9881a1905edad00711501a88951072550c` |
| `tests/testthat/fixtures/model-architecture/inference/reference_target.cpp` | `f03c4d3923ce0914c9d0278c70eff0d1406dc08224557e12c8f86fa3a83185d1` |
| `inst/inference/check-rtmb-cpp.R` | `a72aff8ea22193a303ca09425f050d5635482cd7e0d3176f941e2d7d015bdf5a` |
| `inst/model-specification/examples/reference-catch-at-age-iid.json` at `d0b118ad` | `76fe130da18667247cc5be70168c710b23e10bdabf0ac9f6ef71f6f892421525` |
