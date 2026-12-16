# Scientific model representation assets

This directory owns the backend-independent mathematical model: typed states,
equations, probability factors, supports, constraints, event ordering, units and
independently derived reference cases. The v0.2 extension estimates positive
recruitment SD and declares the same derived scientific quantities with a
Laplace/delta uncertainty contract.

- `schema/`: canonical scientific-model representation.
- `equations/`: scientific/statistical contracts with stable IDs and versions.
- `reference-cases/`: independent numeric evidence and provenance.

The closed-variant compiler and double evaluator now live in
`R/scientific_model.R`. The experimental interfaces are
`compile_scientific_model()`, `evaluate_scientific_model()` and
`scientific_model_report()`. The graph is data only, with registered equation
versions, temporal edges, scientific IDs, normalized source paths and explicit
probability factors. See the [graph contract](schema/README.md).

After installing this checkout:

```r
path <- system.file("model-specification/examples/reference-catch-at-age-iid.json",
                    package = "FIMS")
graph <- FIMS::compile_scientific_model(FIMS::read_model_specification(path))
cat(FIMS::scientific_model_report(graph), sep = "\n")
result <- FIMS::evaluate_scientific_model(
  graph, parameters = c(recruitment.R0 = 1000, survey.q = 0.01),
  deviations = setNames(rep(0, 9), 2001:2009)
)
result$joint_negative_log_density
```

All ten annual states/predictions and 29 density factors match the independent
Python case at the declared tolerance. This is a joint-density evaluator, not
marginal inference, an AD objective or a fitting API. Native latent deviations
must be explicit. The first parameter/target compiler and RTMB adapter are now supplied; see the
[inference workflow](../inference/README.md). The independent C++ fixture now matches objectives, gradients, fits and
covariance; production FIMS wiring and broader inference validation remain required.
See the [directory contract](../rtmb/development-plan/DIRECTORY_STRUCTURE.md).

The v0.3 `vb_normal_length` biological subgraph now supports fixed von Bertalanffy
growth, normal length-at-age variation, power weight and logistic length maturity.
`scientific_biology_products(graph)` exposes its age/length probability matrix and
products. Spawning uses the joint expectation E[weight*maturity]. See the
[biological contract](equations/reference-vb-biology-v0.3.md); its assumptions
include a single declared within-year snapshot and folded normal tails.

V0.4 adds estimable Linf/k and conditional length-at-age multinomial factors, with
integer counts and full normalization constants. It records initial biological
products only as an inspection reference; numeric evaluation and RTMB recompute
the biological subgraph at supplied parameters. The fitted biological products
can be inspected with `scientific_biology_products(graph, parameters =
fit$estimates[c("biology.k", "biology.linf")])`. See the
[v0.4 contract](equations/reference-growth-length-data-v0.4.md) for sampling,
identification evidence and the installed-RTMB vector-expm1 derivative regression.

V0.5 extends the parameter-dependent biological subgraph to constant length CV.
Use `scientific_biology_products(graph, parameters = fit$estimates[c(
"biology.cv", "biology.k", "biology.linf")])` to inspect fitted biology.
The [CV contract](equations/reference-length-cv-v0.5.md) distinguishes length
variability from recruitment-process variation and records uncertainty scope.

V0.6 adds reference-length weight estimation and conditional weight factors.
The population integrates the conditional arithmetic weight mean and joint
weight/maturity product. Exact-length observations use the direct power curve,
not the stock length bins. Weight coefficient uncertainty and cross-covariance
are propagated through the existing derived quantities. See the
[length-weight contract](equations/reference-length-weight-v0.6.md) for units,
reference-length equivalence, sampling and fixed-coefficient scope.

V0.7 adds logistic maturity estimation with normalized conditional binomial
factors and explicit error-free classification. Native counts are handled with
a robust logit likelihood, including zero/all-mature rows. Maturity products are
recomputed on tape and their uncertainty enters B0/spawning/recruitment outputs.
See the [maturity contract](equations/reference-maturity-v0.7.md).
