# Annual catch-at-age reference model, v0.1.0

This contract describes `reference.catch_at_age.iid`, the complete JSON example
in `inst/model-specification/examples/`. It defines the first supported schema
slice, not a working fitting API. No canonical graph compiler or RTMB adapter is
provided by these assets. The schema is intentionally closed to unsupported
features. Further scientific variants require explicit schema evolution.

## Domain, parameters and units

Years are 2000–2009; ages are 0–10, with age 10 a plus group. There is one area,
one combined-sex population, one lethal fleet and one nonlethal biomass survey.
Age arrays follow the declared ascending age coordinates; annual F follows years.
Abundance is fish, weight kg/fish, biomass kg, rates year^-1, and time years.
Survey q has units relative-index/kg. Maturity and selection are dimensionless.
The empirical weight and maturity schedules are constant across years and within
each year; no length distribution, ageing error or composition data are implied.

| Scientific ID | Meaning | Reference declaration |
| --- | --- | --- |
| `recruitment.R0` | Unfished annual recruits, fish | Positive unknown; initial 900; generating value 1000 |
| `recruitment.h` | BH steepness, dimensionless | Fixed 0.75; valid scientific range (0.2,1) |
| `recruitment.sigma` | SD of log recruitment deviations | Fixed 0.3; positive |
| `biology.M` | Natural mortality, year^-1 | Fixed 0.2; strictly positive for equilibrium |
| `survey.q` | Survey biomass conversion | Positive unknown; initial 0.012; generating value 0.01 |
| `recruitment.dev[y]` | Native log recruitment deviation | Nine latent values for entry years 2001–2009 |

No priors are specified. R0 is shared by initialization and BH recruitment through
one parameter ID. There are only two independent free scientific parameters.
F, selection, biology, observation SDs and process SD are fixed in this first case.
A later slice can estimate process SD after identifiability and boundary checks.

## Event order and deterministic equations

Each equation ID below is version 0.1.0. Let A=10, R0=R_0, h=0.75, M=0.2,
w_a be weight, m_a maturity, s_a fleet selection and v_a survey selection.
No density is attached to the deterministic state variables.

**`initial.unfished`** initializes the first observed year before fishing:

\[
N_{2000,a}=R_0 e^{-Ma}\quad(a<A),\qquad
N_{2000,A}=\frac{R_0 e^{-MA}}{1-e^{-M}}.
\]

**`reference.B0`** is computed from this same unfished equilibrium, including
spawning survival under natural mortality alone:

\[
B_0=\sum_a N_{2000,a}e^{-0.25M}w_am_a.
\]

This is a pre-exploitation initialization, not a fished equilibrium. The first
year's age-zero recruitment is R0, with no latent deviation or process factor.

**`mortality.total`**, **`catch.baranov`**, **`spawning.biomass`** and
**`survey.biomass`** apply to the beginning-year abundance:

\[
Z_{y,a}=M+F_y s_a,\qquad
\widehat C_y=\sum_a N_{y,a}\frac{F_y s_a}{Z_{y,a}}
(1-e^{-Z_{y,a}})w_a,
\]
\[
B_y=\sum_a N_{y,a}e^{-0.25Z_{y,a}}w_am_a,\qquad
\widehat I_y=q\sum_a N_{y,a}e^{-0.5Z_{y,a}}w_av_a.
\]

Catch is annual retained biomass with full retention. Spawning occurs one quarter
of the year after recruitment; survey sampling occurs halfway through the year.
They use the same within-year total mortality. There is no catch solver or
conditioning on observed catch. F=0 gives exactly zero predicted catch; a positive
catch datum then has no valid lognormal mean and must be rejected for this slice.
Missing observations are omitted samples; zero is never a missing-value sentinel.

**`survival.advance`** advances surviving fish at year end, for y<2009:

\[
N_{y+1,a}=N_{y,a-1}e^{-Z_{y,a-1}}\quad(1\leq a<A),
\]
\[
N_{y+1,A}=N_{y,A-1}e^{-Z_{y,A-1}}+N_{y,A}e^{-Z_{y,A}}.
\]

**`recruitment.bh`** supplies age zero at the next year's start:

\[
\bar R_{y+1}=\frac{4hR_0B_y}{B_0(1-h)+(5h-1)B_y},\qquad
N_{y+1,0}=\bar R_{y+1}\exp(u_{y+1}-\sigma_R^2/2).
\]

There is no SS spawning-biomass offset. Conditional on B_y, expected recruitment
is exactly the BH value under the declared normal process. Setting all u to zero
gives median recruitment, not mean recruitment. No unobserved 2010 process value
or density is included in this assessment target. A forecast would declare it.

## Probability factors and measures

**`process.recruitment.iid`** contributes one independent density for each entry
year 2001–2009, with respect to native du_y:

\[
u_y\sim N(0,\sigma_R^2),\quad
-\log p(u_y)=\log\sigma_R+\tfrac12\log(2\pi)+\frac{u_y^2}{2\sigma_R^2}.
\]

**`observation.catch.lognormal`** and **`observation.index.lognormal`** each
contribute one density per declared sample. Given trajectory and parameters, all
samples are conditionally independent of each other. Sample IDs are globally
unique. Only one sample per stream/year is allowed in v0.1.0.
For either observation x with arithmetic prediction mu>0 and log SD d:

\[
\log x\sim N(\log\mu-d^2/2,d^2),
\]
\[
-\log p(x)=\log x+\log d+\tfrac12\log(2\pi)
+\frac{(\log x-\log\mu+d^2/2)^2}{2d^2}.
\]

The log(x) term is the observation change-of-measure factor, retained exactly
once. It is not an optimization-coordinate Jacobian. Constants are included.
The synthetic observations equal the generating arithmetic predictions; they
are a deterministic reference design, not random lognormal draws.

## Inference contract and execution gate

The separate request in `inst/inference/targets/` defines

\[
L(R_0,q)=\int_{\mathbb R^9}p(C,I,u\mid R_0,q)\,du.
\]

The intended implementation uses Laplace approximation in native u coordinates,
with inner modes and latent Hessian diagnostics exposed. The marginal negative
log likelihood approximation is f(theta,u_hat) + log|H_uu|/2 - 9 log(2pi)/2,
where f is the joint negative log density above. The process normalizing constants
already occur in f. A failed inner solve or nonpositive latent Hessian is an error,
not a successful fit with fabricated uncertainty.

Optimize alpha=log(R0), beta=log(q); likelihood optimization adds no density
Jacobian for these optimization coordinates. Priors are absent. Report R0, q,
latent modes, N, B, recruitment, catch and index with named axes. Later covariance
reports must transform the full marginal covariance and identify conditional
latent uncertainty separately. The saved independent case provides no fitted covariance; the experimental RTMB
fit now reports marginal R0/q covariance after diagnostic checks.

The independent Python recurrence supplies states and predictions at a common
parameter point; it does not establish Laplace accuracy, AD gradients, fitted
identifiability or C++ parity. The R validator/normalizer is implemented, and
the closed-variant scientific graph and double evaluator now match the independent
joint factors. Parameter/target lowering and the first RTMB fit now pass
common-point comparisons, gradient checks and independent numerical Laplace
reconstruction. The independent C++ fixture now matches latent modes, marginal
fits and covariance. Production FIMS C++ wiring and derived uncertainty remain
required before full inference acceptance.

## Validation boundary

JSON Schema checks types, supported choices, required fields and numeric scalar
bounds. It cannot alone resolve parameter references or coordinate relationships.
The companion artifact check verifies the complete example's age/year order,
array lengths, parameter references, scientific domains, data keys, sharing and
latent entry years. The R normalizer now supplies these semantic checks with user field paths
before any model is taped. Version 0.1.0 has no
implicit defaults and no migration from older prototypes.

## Requirements trace and remaining evidence

This first slice provides design and common-point numeric evidence for WP01
(architecture), WP06 (population/biology) and WP10 (recruitment/inference).
Source requirement V-R180 maps to `biology.natural_mortality`, `initial.unfished`
and `mortality.total`; V-R216 maps to `recruitment`, `recruitment.bh` and the
independent BH identity checks; V-R024 maps to `recruitment.process`,
`process.recruitment.iid` and the declared marginal target. V-R209 maps to latent
entry-year IDs and their density factors. None is closed: estimated process SD,
fitted use, uncertainty and matched C++ evidence remain necessary, along with
the broader acceptance criteria in the requirements register.
