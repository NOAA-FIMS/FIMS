# Three-layer model architecture and development contracts

Priority clarification incorporated on 15 December 2026. This is the organizing
architecture for the requirements plan, not an additional implementation backlog
unrelated to the workbook. Every work package and requirement needs evidence
across these boundaries; a process/documentation item demonstrates preservation
of model meaning rather than inventing a scientific equation.

## The three representations

| Layer | Primary reader and purpose | Owns | Does not own |
| --- | --- | --- | --- |
| 1. User-facing model specification | Assessment analyst and model developer; state the intended assessment clearly | Named dimensions/units, module choices, timing, data/sample identities, parameter relationships and supports, latent processes, priors, defaults and run intent | AD objects, DLL/registry IDs, flattened backend offsets or optimizer work arrays |
| 2. Mathematical scientific model | Assessment scientist and statistician; make the model independently reviewable | States, equations, probability factors, constraints, event order, observation operators, parameter/latent identities, measures and derived quantities | Rcpp object ownership, tape scheduling, vectorization and backend-specific memory layout |
| 3. Computation and statistical inference | Inference engineer and numerical reviewer; evaluate the declared model/target correctly | Lowering to kernels, parameter maps/transforms, target construction, marginalization, AD, optimization/sampling, uncertainty, solvers, reports and lifecycle | Undocumented changes to scientific assumptions, likelihood constants, unit conventions, recruitment bias or parameter meaning |

Model and inference intent are related but distinguishable. A process distribution
and a prior are part of the declared probabilistic model. Choosing conditional
versus marginal inference, an optimizer, which coordinates are used numerically,
and a sampler is a separate recorded run request. Fixing or sharing parameters
must have an explicit effect on the declared parameter space; it cannot be an
unreported change made by backend plumbing.

```mermaid
flowchart LR
  U[User model specification] --> V[Validate and normalize]
  V --> M[Canonical scientific model]
  M --> Q[Independent numeric reference]
  M --> C[Lower computational and inference plan]
  I[Inference request] --> C
  C --> R[RTMB execution]
  R --> O[Scientific reports and uncertainty]
  M --> O
  U --> T[Source and parameter trace map]
  M --> T
  C --> T
  O --> T
```

The canonical representation is backend-neutral scientific data, not an
alternative unstructured R objective. A numeric reference evaluator checks
selected cases independently. Production kernels may remain efficient reusable
R/RTMB functions; they are implementations of registered equations, not the only
place where those equations and their assumptions exist.

## 1. User-facing specification

The user should be able to answer these questions from a saved, readable model:

- What populations/groups/areas and ages/length bins are represented? What are
  the physical units and observation sample units?
- Which biological, state-transition and observation models are selected, and
  how are groups/fleets related?
- When do recruitment, birthdays, spawning, mortality, sampling and movement
  happen? Which year does each recruitment value enter?
- Which scientific quantities are fixed, unknown, shared, derived or latent?
  What supports, priors/process densities and starting values apply?
- What data sample is fitted to what prediction? Are counts, proportions,
  effective sample sizes, conditional samples, missing observations and ageing
  error declared explicitly?
- What statistical target and numerical settings does this particular run use?

Use stable semantic IDs (`recruitment.R0`, `fleet.trawl.selection.a50`) and named
axes. Normalize shared values into explicit references, rather than SS-style
numeric sentinels such as a fixed male growth value of zero meaning “copy female”.
Expose useful simple-model defaults while preserving the resolved values for
reproducibility. The advanced path must express richer models without editing an
objective function or bypassing validation.

The following is an **illustrative fragment of a proposed schema**, not a new
implemented FIMS API or a complete runnable assessment:

```r
model_spec <- list(
  schema_version = "proposed-0.1",
  dimensions = list(year = 2000:2009, age = 0:20, group = "stock"),
  recruitment = list(
    equation = "beverton_holt", R0 = "recruitment.R0", h = "recruitment.h",
    latent_deviation = "recruitment.dev", entry = "next_year"
  ),
  unknowns = list(
    recruitment.R0 = list(support = "positive", initial = 1000),
    recruitment.h = list(support = c(0.2, 1), initial = 0.75),
    recruitment.sigma = list(support = "positive", initial = 0.3)
  ),
  latent_processes = list(
    recruitment.dev = list(
      distribution = "normal", mean = 0, sd = "recruitment.sigma", index = "year"
    )
  )
)
fit_request <- list(
  target = "marginal_likelihood", integrate = "recruitment.dev",
  optimizer = "nlminb"
)
```

The first executable schema example must also specify biology, mortality, fleets,
observations, units, priors/bias conventions and initialization. The fragment
shows the separation of intent from numerical execution, not a recommendation to
make every user write low-level parameter dictionaries.

Layer-1 acceptance:

1. A minimal assessment is concise and a realistic case can be expressed without
   arbitrary callbacks or backend offsets.
2. Typed validation catches wrong axes, units, bin orientation, parameter sharing,
   count/proportion conventions, unsupported timing and circular state definitions.
   Messages identify the user's field/sample/parameter, not an internal pointer.
3. Save/load preserves meaning, defaults and stable IDs. Equivalent supported
   syntaxes normalize to the same canonical model. Schema migrations are explicit.
4. An analyst can inspect the fully resolved specification before fitting and can
   change biology/data assumptions independently of optimizer settings.

## 2. Mathematical representation of the scientific model

Define a canonical model graph containing:

- Data and index sets with dimension/coordinate labels and units.
- Scientific parameters, supports, fixed/shared constraints and derived values.
- Latent states/processes, their distributions and integration measures.
- Ordered deterministic transitions and observation/measurement operators.
- Observation, process and prior probability factors, including normalization
  constants and independence/conditional-sampling assumptions.
- Derived outputs, forecast transitions and reference-point definitions.

Each equation/factor has a stable ID, version, signature, assumptions, units,
valid domain and source requirement links. Separating this representation from
implementation makes a generated mathematical model report and independent
scientific review possible. The same transition definitions must drive assessment
and forecasting; separate inconsistent equations are not acceptable.

### Illustrative annual age-structured slice

Let $y,a,g,f,l$ index year, age, biological group, fleet and length bin. Let
$N_{y,a,g}$ be beginning-year abundance, $M_{y,a,g}$ annual natural mortality,
$F_{y,f}$ apical fishing mortality, and $s_{y,f,a,g}$ effective selection. For the
annual age-aggregated Baranov model:

$$
F_{y,f,a,g}=F_{y,f}s_{y,f,a,g},\qquad
Z_{y,a,g}=M_{y,a,g}+\sum_f F_{y,f,a,g}.
$$

$$
C^N_{y,f,a,g}=N_{y,a,g}\frac{F_{y,f,a,g}}{Z_{y,a,g}}
(1-e^{-Z_{y,a,g}}),\qquad
S_{y,a,g}=N_{y,a,g}e^{-Z_{y,a,g}}.
$$

Natural deaths use $M/Z$ in the same equation. Their sum with all fleet catches
and surviving fish must equal beginning abundance. The zero-rate limit must be
defined. Nonterminal cohorts advance one age; the terminal plus group combines
incoming and retained survivors. Recruitment enters the first age at its declared
event, not at a year inferred from an array offset.

If $p_{y,a,g,l}$ is the length distribution and selection is length-dependent:

$$
s_{y,f,a,g}=\sum_l p_{y,a,g,l}s_{y,f,g,l},\qquad
\bar W^{\mathrm{selected}}_{y,f,a,g}=
\frac{\sum_l p_{y,a,g,l}s_{y,f,g,l}W_{y,g,l}}
     {\sum_l p_{y,a,g,l}s_{y,f,g,l}}.
$$

The zero-vulnerability case needs a defined prediction/error policy. The formulas
above describe an age-aggregated approximation with declared biological evaluation
times; they do not claim to model continuous within-age length-selective depletion.
An alternative state/transition model must be named explicitly.

With maturity $m_{y,a,g,l}$, fecundity $b_{y,a,g,l}$ and spawning fraction $\tau$:

$$
B_y=\sum_{a,g}N_{y,a,g}e^{-\tau Z_{y,a,g}}
\sum_l p^{\mathrm{spawn}}_{y,a,g,l}m_{y,a,g,l}b_{y,a,g,l}.
$$

Thus expected reproductive output is the expectation of the **joint product**,
not the product of marginal mean weight and maturity. Units determine whether
$B$ is mature biomass, eggs or another reproductive measure. Nonreproductive
groups and first-mature-age rules are explicit, independent of group names.

For a declared previous-year Beverton-Holt model:

$$
\bar R_y=\frac{4hR_0B_{y-1}}
{B_0(1-h)+(5h-1)B_{y-1}},\qquad
R_y=\bar R_y\exp(u_y-\tfrac12 b_y\sigma_R^2),
\quad u_y\sim N(0,\sigma_R^2).
$$

Group allocation fractions sum to one. The roles of expected, bias-adjusted and
realized recruitment differ. A same-year variant uses $B_y$ with a scientifically
valid event order; zero-age spawning contribution can avoid a circular equation.
Other variants require an explicit simultaneous-state solution rather than merely
reordering a loop.

A compatibility offset such as SS's $B+0.100$ changes expected recruitment and
therefore belongs in the declared model variant. It cannot be a hidden backend
“stability fix”. By contrast, a CDF approximation is a numerical method with an
explicit accuracy/compatibility contract. A finite hybrid catch solver's residual
and F limits must be exposed; it cannot silently claim exact catch conditioning.

### Probability model and inference boundary

Let $\theta$ denote scientific parameters, $u$ latent processes and $X(\theta,u)$
the deterministic state trajectory. Define the joint sampling/process model:

$$
p(y,u\mid\theta)=
\prod_j p(y_j\mid X(\theta,u),\theta)
\prod_k p(u_k\mid\theta).
$$

Priors $p(\theta)$ are separately declared factors. Each datum and process factor
retains its ID. Counts versus proportions/ESS, gamma-function constants,
Dirichlet-multinomial dispersion, CAAL conditioning and shared-sample dependence
are scientific/statistical choices, not backend convenience settings.

For each new feature, first document the model support and factorization, then
supply a double-precision known-value/reference case. Mathematical acceptance
includes dimensions, units, conservation/normalization, special/limiting cases,
initial/boundary conditions, identifiability assumptions and combined-feature
cases. A model that merely returns a finite objective has not passed this gate.

## 3. Computational and statistical inference implementation

Lower the canonical graph and run request into a **target manifest** and execution
plan. The manifest identifies data/model/equation versions and hashes, parameter
maps, working coordinates, fixed values, latent integration variables, priors,
Jacobian factors, likelihood constants, numerical profiles and result axes.
It provides source maps from user fields to scientific nodes to backend slots and
reported estimates. This replaces implicit coupling through pointer IDs or
positional array conventions.

The computational parameter registry resolves sharing/fixing once, expands named
coordinates and lowers free working parameters $\alpha$ via $\theta=T(\alpha)$.
Reuse fixed biological products only within a well-defined parameter/data/tape
lifecycle. Lowering can vectorize, cache or schedule operations, but must preserve
the canonical equations. Inference must make these targets distinct:

| Target | Definition / required distinction |
| --- | --- |
| Conditional/joint likelihood optimization | Optimize the specified conditional/joint target with fixed versus free latent values recorded |
| Marginal likelihood | $p(y\mid\theta)=\int p(y,u\mid\theta)du$; record integration variables and Laplace/other approximation |
| Penalized likelihood | State the additional penalties/priors and their scales explicitly |
| Joint posterior | $p(\theta,u\mid y)\propto p(y,u\mid\theta)p(\theta)$, with the declared measure |
| Marginal posterior | Integrate the declared latent variables; do not silently replace it by the joint mode |

Resolve fixed/shared constraints into independent free scientific coordinates
first. A coefficient shared by two fleets is one scientific variable; duplicate
references must not accidentally duplicate its prior. Any deliberately separate
prior factors must be explicit. The density-transform formula below uses a
bijective transform of those free coordinates. Expanding them deterministically
to the full fixed/shared reporting vector can have a rectangular Jacobian for
covariance propagation, but has no ordinary density-Jacobian determinant.

For MLE, changing optimization coordinates alone does not add a posterior-density
Jacobian. For a posterior defined on scientific coordinates and evaluated in
working coordinates, include the appropriate transformation Jacobian exactly once:

$$
\log p_\alpha(\alpha,u\mid y)=
\log p_\theta(T(\alpha),u\mid y)+\log|\det J_T(\alpha)|.
$$

For example, if $R_0=\exp(\alpha)$ and the prior on $R_0$ is lognormal, evaluating
its density at $\exp(\alpha)$ and adding $\alpha$ must recover the corresponding
normal density for $\alpha$. A prior already specified directly on working
coordinates needs its own explicit convention. Transforming latent integration
coordinates also requires correct density/measure handling; a Laplace
approximation can change under nonlinear latent reparameterization, so comparisons
must align the integration coordinates and approximation.

Uncertainty must refer to the fitted target. Use the appropriate marginal or
conditional Hessian, preserve full covariance through transformations, and check
natural-scale/derived uncertainty:

$$
\Sigma_\theta\approx J_T\Sigma_\alpha J_T^\mathsf{T},\qquad
\mathrm{Var}(g(\theta))\approx J_g\Sigma_\theta J_g^\mathsf{T}.
$$

Expose optimization, inner-solver, sampling, Hessian and catch-root failures.
Benchmark construction, objective/gradient evaluation, reporting, simulation,
optimization and peak native memory separately. Version-pair and numerical
compatibility profiles are computational policy, recorded rather than global
ambient state. Initial support can remain RTMB; the architecture need not build
multiple production backends at once to keep the scientific representation neutral.

## Deliverables for the first reference slice

Before expanding the scientific feature catalog, deliver one small but complete
age-structured model with BH recruitment, an IID latent recruitment process,
catch/index observations and explicit fixed/shared parameters. Keep enough
quantities fixed to make the validation case identifiable.

| Artifact | Review question |
| --- | --- |
| Versioned user-spec schema and minimal/realistic examples | Can an analyst express, save, load and change the assessment without editing objective code? |
| Canonical scientific model and generated equation/assumption report | Can a scientist reconstruct the state equations, densities, supports and timing without reading RTMB implementation? |
| Independent numeric reference cases | Are states, likelihood factors, constants and limiting cases correct independently of AD? |
| Parameter/target manifest and RTMB lowering | Are maps, latent integration, transforms, priors/Jacobians and report coordinates explicit and reproducible? |
| Matched C++/RTMB fitted assessment | Do common-point targets, latent modes, gradients, fits, covariance and derived uncertainty agree? |
| Analyst workflow and error examples | Are defaults, invalid inputs, unsupported combinations and failed fits understandable? |

Keep the current kernels and pinned fixtures during migration. Introduce the
boundaries incrementally around a vertical slice; do not combine an uncontrolled
repository-wide rewrite with changes to scientific equations. Proposed internal
components are a specification validator/normalizer, scientific equation/factor
registry, reference evaluator, parameter/target compiler and RTMB execution/report
adapter. Names and source locations are design choices to settle in WP01.

## Every feature's review pack

1. **Specification contract:** user example, typed inputs, names/axes/units,
   defaults, sharing, data/sample semantics, validation and schema migration.
2. **Mathematical contract:** equation/factor IDs, supports, event order,
   assumptions, density/measure conventions and independently computed examples.
3. **Computation/inference contract:** lowered parameter map and target manifest,
   AD-safe kernels, integration/solver choices, uncertainty/report mapping,
   resource/lifecycle behavior and failures.
4. **Cross-layer trace:** source requirement → user field → scientific node →
   computational parameter/factor → reported quantity → acceptance evidence.

An analyst/API maintainer reviews the specification, a scientific/statistical
reviewer the mathematical model, and an inference/numerical reviewer the execution.
For non-scientific requirements such as installation or documentation, demonstrate
that the scientific/statistical target is preserved and the intended user task
works. All three concerns still apply, but not every requirement needs a new
formula or gradient test.
