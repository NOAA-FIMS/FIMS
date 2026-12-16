# User specification schema v0.1.0

[model-spec-v0.1.schema.json](model-spec-v0.1.schema.json) uses JSON Schema
Draft 2020-12. It defines the first annual age-structured reference slice, with
closed objects and no implicit defaults. This is a proposed versioned contract;
it is not yet a public FIMS constructor or executable fitting interface.

The [complete example](../examples/reference-catch-at-age-iid.json) contains all
biology, dimensions, units, parameters, observations and latent-process choices.
Optimization and integration settings live in a separate inference request.
Only positive R0 and q are estimated in this first slice; other scientific
parameters are fixed. Priors are explicitly empty. Other variants are unsupported.

Structural schema validation does not replace cross-field semantic validation.
`check-reference.py` checks both for this slice, with 12 rejected input cases and
target/reference links. This is a development check, not the future R validator.
Python's `jsonschema` package is required only for this check, not by FIMS:

```sh
python3 inst/model-specification/schema/check-reference.py
python3 inst/scientific-model/reference-cases/build-reference-catch-at-age.py
```

The production-language validator/normalizer now lives in
`R/model_specification.R`, with field-path errors and regression tests in
`tests/testthat/test-model-specification.R`. It interprets only the schema keywords
used by this version and rejects unsupported keywords. It does not implement a
general-purpose JSON Schema engine or scientific graph compiler. The independent
Python development check remains useful for checking the source JSON contract.
The first closed-variant scientific graph compiler is now supplied in
`R/scientific_model.R`. Next: compile its parameter map and statistical target
into an RTMB execution plan.

## Version 0.2.0 extension

`model-spec-v0.2.schema.json` adds optional estimated recruitment process SD via
an explicit version increment and semantic checks. V0.1 keeps fixed process SD.
The model schema remains closed; M/h are fixed and R0/q are estimated in both.
Installed read/validate/normalize calls use `schema = NULL` to resolve the declared
version; an explicit path remains available for development and testing.
The new [simulated example](../examples/reference-estimated-sd.json) and
[scientific contract](../../scientific-model/equations/reference-estimated-sd-v0.2.md)
show the three-parameter case.

## Version 0.3.0 biological modules

`model-spec-v0.3.schema.json` adds a closed `vb_normal_length` option and explicit
cm units. Growth, normal length CV, power length-weight and logistic maturity
coefficients are fixed scientific parameter IDs. The snapshot fraction, bin
edges and folded-tail policy are required. Empirical age schedules remain
available; only v0.3 accepts the length-based biological option.
See the [v0.3 contract](../../scientific-model/equations/reference-vb-biology-v0.3.md).

## Version 0.4.0 growth estimation

`model-spec-v0.4.schema.json` permits positive Linf/k estimation with a required
conditional length-at-age stream. Samples declare known ages, years, independent
unselected sampling and integer bin counts. CV/t0/weight/maturity remain fixed.
Counts must match the biological bins and have positive totals. Both growth
unknowns require at least two sampled ages; curvature and fitting checks still
assess local identification. V0.3 retains its fixed-growth contract.

## Version 0.5.0 length variability

`model-spec-v0.5.schema.json` permits estimated constant length-at-age CV in
addition to Linf/k. The same conditional length counts are used; t0, weight and
maturity remain fixed. The paired request can resolve up to six free positive
coordinates. Earlier versions continue to reject estimated CV.

## Version 0.6.0 length-weight estimation

`model-spec-v0.6.schema.json` requires positive `reference_length` in the power
weight module and adds conditional individual weight observations. The alpha
reference now denotes mean weight at that length, in kg/fish; beta is the power
exponent. Both can be estimated. Earlier versions preserve their numeric-cm
coefficient convention. Positive exact lengths/weights, log SD, unique sample
IDs and at least two distinct lengths (when both coefficients are free) are
validated. t0 and maturity remain fixed.

## Version 0.7.0 maturity estimation

`model-spec-v0.7.schema.json` permits estimated positive L50 and logistic slope
and requires an error-free conditional binomial maturity stream. Samples declare
exact lengths, mature/examined counts and independent unselected sampling. Count
limits, identities, years and necessary design coverage are checked. t0, M and
steepness remain fixed; earlier versions retain fixed maturity coefficients.
