# Three-layer directory and dependency structure

Branch: `dev-rtmb-model-architecture`. This is a scaffold and migration contract,
not an implemented specification compiler. The branch starts from the validated
`dev-rtmb-feature-investigation` baseline so existing kernels, package entry point
and pinned references remain available. It is a stacked architecture branch;
`main` has not been changed or merged into this work.

## Package-compatible layout

Keep executable package R files directly in `R/`. Standard package loading does
not recursively load an arbitrary `R/specification/` tree. Express architectural
ownership with file/function boundaries there, and use `inst/` for shipped schemas,
model examples, equation definitions and numerical profiles.

```text
FIMS/
├── R/                                  # Flat package implementation
│   ├── fims_rtmb.R                     # Existing experimental entry point
│   ├── model_specification*.R           # Reserved: builders/validation/normalization
│   ├── scientific_model*.R              # Reserved: canonical model and equations
│   ├── inference_target*.R              # Reserved: maps/target manifests/uncertainty
│   └── backend_rtmb*.R                  # Reserved: RTMB lowering and execution
├── inst/
│   ├── model-specification/
│   │   ├── schema/                     # Versioned user-specification schemas
│   │   └── examples/                   # Complete readable analyst examples
│   ├── scientific-model/
│   │   ├── schema/                     # Canonical scientific representation
│   │   ├── equations/                  # Equation/factor contracts and assumptions
│   │   └── reference-cases/             # Independent numeric reference cases
│   ├── inference/
│   │   ├── targets/                    # Statistical target/parameter manifests
│   │   └── numerical-profiles/         # Backend versions, solvers and tolerances
│   └── rtmb/                           # Existing validated experimental code
│       ├── development-plan/           # Requirements, phases and layer contracts
│       ├── fixtures/                   # Existing pinned FIMS/SS references
│       └── technical-gaps/             # Existing framework evidence/benchmarks
├── tests/testthat/                      # Flat test files
│   ├── test-model-specification*.R      # Reserved: user-spec contracts
│   ├── test-scientific-model*.R          # Reserved: canonical/equation contracts
│   ├── test-inference-target*.R          # Reserved: targets/maps/Jacobians
│   ├── test-backend-rtmb*.R              # Reserved: execution and cross-layer tests
│   └── fixtures/model-architecture/
│       ├── specification/
│       ├── scientific-model/
│       └── inference/
└── vignettes/                          # Analyst/developer walkthroughs
```

Names containing `*` are file-family conventions for future implementation; empty
R files or fake tests have not been created. The new asset/fixture directories
contain purpose READMEs so Git preserves the structure. No schemas or complete
scientific reference cases are claimed to exist in those new directories yet.
Existing Rcpp/C++ and package-facing functionality remains in place.

## Layer ownership and allowed dependencies

| Boundary | Owns | Allowed dependencies |
| --- | --- | --- |
| User specification | User names, data/sample IDs, dimensions/units, component declarations, priors/processes, validation and schema migrations | Backend-neutral component/scientific signatures; no RTMB types or DLL IDs |
| Scientific representation | States, equations/factors, supports, constraints, timing, measures and derived quantities | Normalized scientific inputs; no optimizer/tape settings or backend registry |
| Inference target | Free/fixed/shared coordinates, transforms/Jacobians, latent integration and report mapping for a declared target | Canonical scientific model and a recorded inference request |
| RTMB backend | AD-compatible kernels, scheduling, numerical solvers, tape lifecycle, optimization/sampling and computational reports | Scientific equation contracts, target manifest and numerical profile |
| Public orchestration | Normalize → scientific model → target → execution → scientific report | Coordinates the boundaries without becoming a second source of model equations |

The mathematical model must be inspectable without reading backend code. A
numerical approximation or compatibility offset that changes model behavior must
have an explicit contract and provenance. Shared/fixed parameters have stable
scientific identities; array offsets and AD coordinates are lowered implementation
details. All reports retain a source map back to user fields and equation IDs.

## Asset and fixture rules

- Schemas and examples are data, never dynamically executed R callbacks. A future
  R builder may produce the same normalized representation as serialized input.
- Scientific equation definitions identify units, supports, assumptions, limiting
  cases, factor constants and requirement IDs. Canonical representation is not a
  dump of an RTMB objective or runtime environment.
- Shipped reference cases document an independent derivation. Test-specific invalid
  inputs and expected normalization failures live under test fixtures; reference
  shared assets rather than copying them without a reason.
- Numerical profiles identify tested RTMB/TMB pairs and numerical methods. They do
  not silently choose a different probability model or inference target.
- Do not commit compiled objects, native tapes, transient fit environments, machine-
  specific input paths or downloaded executables as architecture fixtures.
- New tests are executable, meaningful contracts as implementations land. A README
  scaffold is not a passing feature test or accepted requirement.

## First vertical slice and migration order

1. Define the minimal user specification and canonical scientific schema for one
   identifiable age-structured assessment, including an IID recruitment process.
2. Add an independently checked state/density reference and a generated readable
   model description; settle constants, event timing and parameter measures.
3. Implement the parameter/target manifest and an RTMB adapter around existing
   kernels. Match maps, transforms/Jacobians and marginal/joint targets explicitly.
4. Compare a fitted C++/RTMB assessment at common parameter points and through
   optimization, latent modes, covariance and derived uncertainty.
5. Add the stable public workflow and documentation only after these boundaries
   agree, preserving the existing experimental entry path during the transition.

Use [LAYER_CONTRACTS.md](LAYER_CONTRACTS.md) for the scientific/inference details,
[README.md](README.md) for the release phases and
[V1_ACCEPTANCE.md](V1_ACCEPTANCE.md) for requirement closure. Package exports,
source-file migration and production-backend selection are subsequent reviewed
implementation steps; this scaffold does not move existing kernels or flip the
backend used by `fit_fims()`.

## First contract assets supplied

The v0.1.0 annual catch-at-age slice now has a
[user schema](../../model-specification/schema/README.md),
[complete synthetic example](../../model-specification/examples/README.md),
[mathematical contract](../../scientific-model/equations/reference-catch-at-age-v0.1.md),
[independent scalar case](../../scientific-model/reference-cases/README.md) and
[separate inference request](../../inference/targets/README.md).
Development checks validate schema/cross-field relationships and the saved
numeric case. R validation/normalization is now implemented in `R/model_specification.R`,
with exported experimental read/validate/normalize functions and field-path errors.
The closed-variant scientific compiler, report and independent-checked double
evaluator now live in `R/scientific_model.R`. The first
request/target compiler and RTMB marginal-likelihood adapter now live in
`R/inference_target.R` and `R/backend_rtmb.R`, with manifest and diagnostic checks.
The independent C++ reference fixture now passes 56 matched comparisons,
including fits and covariance; evidence is in `inst/inference/validation/`.
General graph interchange, production FIMS C++ wiring and broader inference
acceptance remain planned. These
assets do not close a source requirement or change the package fitting backend.


The v0.2 specification/request extension now supports estimated process SD and
Laplace/delta uncertainty for derived quantities. Both fixed- and estimated-SD
reference cases pass matched C++ objectives, modes, fits and derived covariance.
The original fixed-SD saved reference remains pinned. Production FIMS wiring,
calibration, broader biology and full source-requirement acceptance remain open.

The v0.3 fixed biological subgraph lives in `R/scientific_biology.R`, with
versioned schemas/examples, mathematical equations and an independent Python
case. Empirical-age and fixed length-based biology share the population and
inference path. Estimable biology, length-observation factors and additional
SS variants remain open; the fixed module demonstration closes no requirement.

The v0.4 specification and reference case add length-at-age multinomial data and
estimable Linf/k through the same graph and target path. Dynamic products remain
on tape; fixed-growth versions keep their validated cache. Matched C++, numeric
gradients and multiple-start curvature checks support the reference fit. CV/t0,
weight/maturity estimation, richer sampling designs and full calibration remain open.

The v0.5 example adds estimated constant length CV using the same independent
length-at-age observations. It verifies six-parameter gradients, nested fixed-CV
likelihoods and covariance propagation against C++. Other variability shapes,
t0/weight/maturity estimation and full calibration remain open.

V0.6 adds conditional individual weight measurements and reference-length weight
parameters through the same specification/graph/target pipeline. It verifies
reference-parameterization equivalence, eight-coordinate gradients, multiple
starts and full covariance against C++. Maturity/t0 and richer errors/designs
remain open; no requirement is marked closed by one reference assessment.

V0.7 adds conditional binomial maturity data and estimable L50/slope through
the same graph/target pipeline. It checks extreme-logit count densities, local
identification, ten-coordinate gradients and full covariance against C++. t0,
classification errors, other maturity forms and calibration remain open.
