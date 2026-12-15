# Estimable growth with conditional length-at-age counts, v0.4.0

The v0.4 specification extends the VB/normal-length biological model by permitting
positive Linf and k to be estimated or fixed. CV, t0, length-weight and maturity
coefficients remain fixed. The existing R0/q and optional recruitment-SD roles
are unchanged. This version requires a length-at-age observation stream and
matching v0.4 request. Earlier versions keep their fixed-growth contracts.

## Sampling and probability model

Each length sample declares a globally unique sample ID, year, known exact age,
and integer bin counts. Its fish are sampled independently, without selection
on length, conditional on the known age and fixed sample size. Age means a known
age evaluated at the declared biological snapshot fraction; a sample at the
terminal modeled age is exact-age data, not a pooled age-plus sample. The stock
plus group still uses its representative terminal-age biological distribution.

The sample bins are exactly those in the biological model, with folded normal
tails. The observation stream does not represent catch compositions, commercial
conditional-age-at-length sampling, proportions/ESS, ageing error, repeated
measurements, or selected research samples. Such designs need their own factors.
The recorded year must belong to the model axis; growth is constant across years
in this version, so its probabilities depend on age and snapshot, not year.

For sample j at age a_j, with counts n_jl and N_j=sum_l n_jl:

\[
(n_{j1},...,n_{jK})\mid a_j,N_j\sim\mathrm{Multinomial}(N_j,P_{a_j,1},...,P_{a_j,K}),
\]
\[
-\log p(n_j)=\sum_l\log\Gamma(n_{jl}+1)-\log\Gamma(N_j+1)
-\sum_{l:n_{jl}>0}n_{jl}\log P_{a_j,l}.
\]

The normalization constant is included. The density uses counting measure on
counts conditional on N_j. Zero counts contribute zero, including when the
corresponding probability rounds to zero; zero-count terms are omitted using
a static data mask. No epsilon or artificial probability floor is inserted.
A positive count with zero predicted probability has zero likelihood.

These factors multiply the existing catch, index and native recruitment-process
factors. Samples are conditionally independent given model parameters; their
fish are separate from other observation streams. Data cannot be reused as
independent factors without declaring the sampling dependence.

## Scientific coordinates and numerical lowering

The example estimates log(k), log(Linf), log(R0), log(sigma_R), log(q) in canonical
scientific-ID order. The transform is exp and adds no density Jacobian for this
likelihood optimization. Recruitment deviations retain native integration
coordinates and the process-SD bias convention. Length data have no latent
coordinate or unspecified effective sample size.

The compiled graph stores biological products at starting values and labels them
`initial_estimated_coefficients`; these products serve inspection only. For
estimated biology, scientific evaluation recomputes products at the supplied
coordinates and RTMB recomputes them on tape. Fixed survival/F terms may be cached.
Fixed-growth versions still cache validated biological products. Changing the
coefficients requires recompilation, and graph/plan consistency checks prevent
stale products being treated as fitted quantities.

`scientific_biology_products(graph, parameters = c(biology.k=...,biology.linf=...))`
requires the estimated biological coordinates explicitly. It never silently
uses initial estimates for an estimated-growth inspection. Derived biomass,
recruitment, catch and index covariance now includes growth uncertainty and its
cross-covariance with all other fitted parameters and latent states. It remains
a Laplace/delta approximation, excluding observation noise.

## Reference design and identification

The independent generator reuses the unchanged v0.3 assessment realization and
adds 200 independently simulated lengths at each age 0–10, year 2010, using
`random.Random(20261216)`. It folds each draw into the declared bins and saves the
11 count vectors. Generating Linf=80 cm and k=0.2/year. Starts are 72 and 0.24.

The fit gives approximately Linf=80.5683 cm (SE 0.5321) and k=0.1981425/year
(SE 0.002324), with correlation about -0.941. R0=989.656, recruitment SD=0.507693
and q=0.0100243. Two different growth starts converge to the same local solution;
marginal curvature is positive definite with reciprocal condition number about
1.12e-4. This is evidence of local identification for this design, not global
identification or calibration across stocks. At least two sampled ages are
required when both Linf and k are estimated; this is necessary but not sufficient.

## AD regression and verification

The installed RTMB 1.7/TMB 1.9.20 path through vector `expm1` produced correct
growth values but an incorrect k derivative in this new parameter-dependent
calculation. For Linf=72, k=0.24 and age offsets 1–11, the analytic derivative of
sum(mean length) with respect to log(k) is about 227.251; that path returned about
-929.069. The equivalent `1-exp(-k*offset)` expression gives the analytic result.

The AD growth kernel therefore uses explicit exp. The double scientific reference
uses -expm1 for accurate numeric evaluation. Their common-point values and all
five free-coordinate derivatives agree within recorded tolerances. The manifest
records the numerical expression and an analytic k-derivative regression checks
this path. This workaround is specific evidence from the installed version; it
is not a claim about all RTMB versions. Extreme parameter values can still yield
invalid probabilities and must not be hidden by a probability floor.

Matched C++ recomputes biological probabilities with the same scientific
coefficients and independently evaluates the multinomial constants. Comparisons
cover joint/marginal values, gradients, Hessians, modes, fitted parameters and full
derived covariance. Independent Python factors and finite differences of the
scientific R evaluator provide additional checks. Production FIMS C++ wiring,
full SS sampling designs, CV/t0/weight/maturity estimation and simulation-based
calibration remain open; no workbook requirement is marked closed.
