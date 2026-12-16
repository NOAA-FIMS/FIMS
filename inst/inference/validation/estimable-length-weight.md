# Reference-length weight estimation validation

The v0.6 eight-parameter assessment passes 80 matched RTMB/C++ checks. The six
reference cases pass 462 matched checks altogether. R regression checks cover
954 assertions (879 previous plus 75 length-weight assertions), including exact
continuous densities, reference-length invariance, eight-coordinate numerical
gradients and alternate starts. RTMB 1.7/TMB 1.9.20 and C++ CppAD were used,
with Homebrew clang 21.1.5 on arm64 macOS.

## Validation workspace note

Regressions were run in `/tmp/fims-length-weight-validation`, containing the
current implementation and the pinned
`inst/model-specification/examples/reference-catch-at-age-iid.json` from committed
checkpoint `13b072ca`. A concurrent local edit to that example was preserved and
excluded from the validation snapshot. No other reference values were substituted
or regenerated. The new length-weight case also passed directly in the working
checkout. These results describe the stated source snapshot, not that unrelated
local modification.

| Parameter | Generating value | Fit | Approximate SE |
| --- | ---: | ---: | ---: |
| Weight at 50 cm, kg/fish | 1.25 | 1.23555 | 0.01591 |
| Weight exponent | 3 | 2.96166 | 0.02119 |
| Length CV | 0.1 | 0.0980712 | 0.0016947 |
| k, /year | 0.2 | 0.198167 | 0.0022841 |
| Linf, cm | 80 | 80.5926 | 0.52327 |
| R0, fish | 1000 | 1010.75 | 21.593 |
| Recruitment log SD | 0.45 | 0.506059 | 0.07484 |
| q, relative/kg | 0.01 | 0.0100243 | 0.00007546 |

The weight-scale/exponent correlation is about 0.242, and marginal Hessian
reciprocal condition number is about 1.01e-4. An alternate weight start reaches
the same local solution. All fixed-error observations are one independent
realization, not simulation-based calibration. t0 and maturity remain fixed.

| Regression case | CSV | Checks |
| --- | --- | ---: |
| Fixed-SD empirical | [results](reference-empirical-fixed-v06.csv) | 71 |
| Estimated recruitment SD | [results](reference-process-sd-v06.csv) | 71 |
| Fixed VB biology | [results](reference-fixed-biology-v06.csv) | 80 |
| Estimated growth | [results](reference-growth-v06.csv) | 80 |
| Estimated length CV | [results](reference-cv-v06.csv) | 80 |
| Estimated reference weight/exponent | [results](reference-length-weight.csv) | 80 |

| Weight-case comparison | Maximum absolute error |
| --- | ---: |
| joint.nll.scientific.0 | 1.09708e-11 |
| joint.gradient.0 | 2.72848e-12 |
| joint.hessian.0 | 2.32831e-10 |
| marginal.nll.0 | 4.66116e-12 |
| marginal.gradient.0 | 3.63798e-12 |
| fit.scientific_covariance | 9.29106e-10 |
| fit.derived_covariance | 2.43424e-07 |

The power relation is an arithmetic conditional mean at an explicit reference
length. Independent Python individual-weight densities retain the data log(w)
term and all constants. C++ independently applies the reference scale to both
population products and exact sample lengths; it receives no R-computed products.
No prior tolerance was widened and existing reference assets remain pinned.

Run from the repository root with valid pinned examples:

```sh
Rscript inst/inference/check-rtmb-cpp.R --length-weight /tmp/length-weight.csv
```

See the [mathematical contract](../../scientific-model/equations/reference-length-weight-v0.6.md)
for sampling, units, conditional independence and uncertainty scope. Production
FIMS wiring, maturity/t0 estimation, richer sampling/errors and calibration
remain open. No source requirement is marked closed.

## Source fingerprints

SHA-256 fingerprints identify the implementation and new-case inputs. The
pinned-example digest is for committed `13b072ca`, not the concurrent edit.

| Repository path | SHA-256 |
| --- | --- |
| `R/model_specification.R` | `9d1ec134faea537f85aeaa7fcf6d6271f7b072f4bee3b3077acca1f996bf4a1a` |
| `R/scientific_biology.R` | `379a85194f38ad3ab113b4a3ca3357495aeafc89da43975e4f1136a51bd53c45` |
| `R/scientific_model.R` | `c3e778d59cad7dbc1c318fd60a25e806ed0b89e6fb8f8ca515cd314125470e5e` |
| `R/inference_target.R` | `11cfbe685f397ab90dd05778803693f392a829d24c052476761759521fc4a340` |
| `R/backend_rtmb.R` | `f67e99a340f05fdd4b2a91f7b845c1d46f98ebe838771c8485037beddf648ef8` |
| `inst/model-specification/examples/reference-length-weight.json` | `f910d72ff53453b7b1dc13ee0f8f7e0c0551f8e9eb61da0b654bc4fac2c141c3` |
| `inst/inference/targets/reference-length-weight-marginal-likelihood.json` | `c0f1020eda43dbf431cb90076a5f069ef04b3dce70ac877adabddbe15e93736d` |
| `inst/scientific-model/reference-cases/build-reference-length-weight.py` | `12522fde9158e878595bea9adf60fcb0815b1226510e86a0a8b853a83f197baa` |
| `tests/testthat/fixtures/model-architecture/inference/reference_target.cpp` | `9831d9d34fe0200a5527779afc47efd0de13effe674c119156a7b32d2c6ebc8d` |
| `inst/inference/check-rtmb-cpp.R` | `3752577bfe44288909b94ad38e8c063e7c11cb2ecfbd328aee46b6a5f4b76ce1` |
| `inst/model-specification/examples/reference-catch-at-age-iid.json` at `13b072ca` | `76fe130da18667247cc5be70168c710b23e10bdabf0ac9f6ef71f6f892421525` |
