# Fixed length-based biology validation

The v0.3 VB/normal-length assessment passes 80 matched RTMB/C++ checks.
The prior fixed-SD and estimated-SD empirical cases each pass 71 checks after
adding biological product reports, for 222 matched checks across all cases.
The R checks pass 800 assertions, including 284 new biological assertions.
RTMB 1.7/TMB 1.9.20 and C++ CppAD were used, with Homebrew clang 21.1.5 on arm64.

| Case | CSV | Checks |
| --- | --- | ---: |
| Fixed-SD empirical | [results](reference-empirical-fixed-v03.csv) | 71 |
| Estimated-SD empirical | [results](reference-empirical-estimated-v03.csv) | 71 |
| Fixed VB/normal-length biology | [results](reference-vb-biology.csv) | 80 |

The normal CDF probabilities, mean length/SD, mean weight, mean maturity and
joint mature biomass are independently recomputed in C++ from the fixed
coefficients. The VB fixture is not supplied R-computed age products. R also
matches independent Python-erfc products, states and normalized density factors.
Tests verify probability normalization, folded tails, E[Wm] differing from
E[W]E[m], parameter/domain/bin errors, and stale-product detection.

All prior matched tolerances remain unchanged. The three newly reported
biological products add nine empirical-case comparisons; the VB case also
compares length probabilities and mean/SD at three common parameter points.
The original archived numerical reference assets are unchanged.

| VB comparison | Maximum absolute error |
| --- | ---: |
| joint.report.probability_length.0 | 4.44089e-16 |
| joint.report.mean_weight_at_age.0 | 6.66134e-16 |
| joint.report.reproductive_output_at_age.0 | 8.88178e-16 |
| joint.nll.scientific.0 | 1.13687e-13 |
| joint.gradient.0 | 1.16245e-11 |
| marginal.nll.0 | 4.54747e-13 |
| fit.scientific_covariance | 7.12248e-11 |
| fit.derived_covariance | 1.66066e-07 |

The fit gives approximately R0=999.575, recruitment SD=0.506516 and q=0.0100243.
Derived covariance remains conditional on the fixed biological coefficients.
This is a binned biological snapshot, with age selection, one combined-sex group,
normal tails folded into terminal bins, and a representative terminal age.
It does not validate estimable growth, continuous length integrals, length-dependent
selection, fecundity, or production FIMS C++ registry wiring. No source requirement
is closed by this fixed-module implementation.

Run from the repository root:

```sh
Rscript inst/inference/check-rtmb-cpp.R --vb-biology /tmp/vb-biology.csv
```

See the [mathematical contract](../../scientific-model/equations/reference-vb-biology-v0.3.md)
for timing, units, assumptions and equations. Next, add length-observation factors
before attempting estimable biological coefficients and uncertainty.

## Source fingerprints

SHA-256 fingerprints identify this implementation snapshot.

| Repository path | SHA-256 |
| --- | --- |
| `R/model_specification.R` | `0def46510026af6604e80001c060695113d5413cc30010b9b38273a64c059c89` |
| `R/scientific_biology.R` | `aa40fd8920e0032e5f8a10f410e2c51aaba02173211382c47e67e5f0994d417a` |
| `R/scientific_model.R` | `009efef42e1cdc732482b07465ef84ea24c589b7d44f5e01f2a4da4a989ba547` |
| `R/inference_target.R` | `be79377bb78cc2e64d1f1a5859a023fe78b6830f1e2c880cfcb318677e9a6c77` |
| `R/backend_rtmb.R` | `44f0b13112d4d1019914ac87196dd4ff83e4e4e7e3975fd4f3876df67328a47e` |
| `inst/model-specification/examples/reference-vb-biology.json` | `f0d37e3c45a7e3900278ee55d62ddc617558c699b65b8e992707ac3fe4f1f1fe` |
| `inst/inference/targets/reference-vb-biology-marginal-likelihood.json` | `843eff2c0db6b2f43fdf2915698f550fe66c5cf199058061ecf0968106a9d77c` |
| `inst/scientific-model/reference-cases/build-reference-vb-biology.py` | `33abda6d552959a45345af5c8ab733e2b7e886129e4848ebeee401c3cb5774a5` |
| `tests/testthat/fixtures/model-architecture/inference/reference_target.cpp` | `f0af32b794a9159813199067f8495ac4251a46e6b2a1ca4e34c9a81960b119a2` |
| `inst/inference/check-rtmb-cpp.R` | `d9035462c2262e01a9bd3c405b5fab78203b31b5078a02c3401fc9821ae62359` |
