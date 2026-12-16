# Complete user model example

[reference-catch-at-age-iid.json](reference-catch-at-age-iid.json) is a complete
v0.1.0 specification for one stock, age 0–10 with a terminal plus group, empirical
biology, prescribed F, Beverton–Holt recruitment, nine IID recruitment deviations,
and annual lognormal catch/biomass-index observations.

Observations are deterministic synthetic arithmetic predictions at R0=1000 and
q=0.01, not random draws. Starting estimates differ from generating values.
Process SD is fixed at 0.3; fixing F and biology keeps the first inference problem
small. This design has not yet passed fitted identifiability checks.

The [mathematical contract](../../scientific-model/equations/reference-catch-at-age-v0.1.md)
and [separate inference request](../../inference/targets/reference-catch-at-age-marginal-likelihood.json)
state timing, all densities, integration measure and coordinate conventions.
The example can now be read and normalized with `FIMS::read_model_specification()`
after installing this checkout, and independently evaluated; it cannot yet be passed
to `fit_fims()` or the existing prototype loader as a new public fitting API.


`reference-estimated-sd.json` is the complete v0.2.0 example: 60 years, estimated
positive recruitment SD, and independently simulated recruitment/catch/index
variation with a recorded seed. Its matching v0.2 request is
`inst/inference/targets/reference-estimated-sd-marginal-likelihood.json`.
The fit is interior and derived covariance is checked against both an independent
delta construction and a matched C++ fixture. One realization is not calibration.

`reference-vb-biology.json` is the v0.3 example using fixed von Bertalanffy growth,
normal length-at-age, power weight and logistic length maturity. Its paired
request is `reference-vb-biology-marginal-likelihood.json`. It fits R0, q and
recruitment SD, with biological coefficients held fixed. The independent case
records every length probability and product as well as the assessment states.

`reference-growth-length-data.json` is the v0.4 five-parameter example. It adds
11 independent unselected length-at-age count samples (200 fish at each age) to
the v0.3 simulated assessment. Its request is
`reference-growth-length-data-marginal-likelihood.json`. Linf/k are estimated
along with R0, recruitment SD and q. Scientific inspection of biological products
requires explicit fitted growth coordinates; starting products are labeled.

`reference-length-cv.json` is the v0.5 example with length CV, Linf/k, R0,
recruitment SD and q estimated. Its request is
`reference-length-cv-marginal-likelihood.json`. Observations are exactly the v0.4
realization, allowing nested fixed/free-CV comparisons without changing data.

`reference-length-weight.json` is the v0.6 example. It retains the earlier
assessment/length-count realization and adds 41 independent weight measurements
at exact lengths 10–90 cm. The weight relation is parameterized by mean weight
at 50 cm plus its exponent. The paired request is
`reference-length-weight-marginal-likelihood.json`, with eight free parameters.

`reference-maturity.json` is the v0.7 ten-parameter case. It adds 11 independent
maturity-count samples (60 fish at each exact length 15–65 cm) to the unchanged
v0.6 realization. Its request is `reference-maturity-marginal-likelihood.json`.
L50/slope uncertainty now enters the spawning/recruitment covariance.
