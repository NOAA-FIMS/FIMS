# Fixed length-based biological modules, v0.3.0

The v0.3 specification adds a `vb_normal_length` biological option to the annual
catch-at-age assessment. Empirical age schedules remain available. All eight
new biological coefficients are explicit fixed scientific parameters with stable
IDs and units. R0/q and optionally recruitment-process SD remain estimable.
Estimating growth, length variation, weight or maturity is not supported by this
version; current derived uncertainty is conditional on these fixed coefficients.

The complete `reference-vb-biology.json` specifies length in cm, weight in kg/fish,
Linf=80 cm, k=0.2/year, t0=-0.5 year, CV=0.1, weight alpha=1e-5 and beta=3,
maturity L50=40 cm and logistic slope=0.2/cm. It uses edges 0,5,...,100 cm and an
explicit biological evaluation fraction tau_b=0.5. The timing contract remains
`constant_within_year`: age-specific products evaluated at this one snapshot are
used for catch, spawning and survey. Event-specific growth is future work.

## Registered equations

For each declared age a, `biology.growth.vb` defines

\[
\mu_a=L_\infty\{1-\exp[-k(a+\tau_b-t_0)]\},\qquad
\sigma_a=CV\mu_a.
\]

Linf, k and CV are positive; t0 must precede the first evaluation age. The
terminal age uses this same representative distribution for its entire plus
group, rather than a mixture of untracked older ages.

For nominal increasing edges e_0,...,e_K, representative lengths are
l_j=(e_{j-1}+e_j)/2. Actual bin boundaries are -infinity,e_1,...,e_(K-1),infinity.
`biology.length.normal` defines

\[
P_{a,j}=\Phi((c_j-\mu_a)/\sigma_a)-\Phi((c_{j-1}-\mu_a)/\sigma_a).
\]

The first and last bins absorb the full normal tails. Outer nominal edges only
define representative lengths. This folds tails, including negative normal
lengths, into terminal bins; it does not truncate and renormalize a normal law.
Probabilities are nonnegative and sum to one for every age. Numerical evaluation
uses the normal CDF; no SS/ADMB CDF approximation is selected by this option.

`biology.weight.power` and `biology.maturity.logistic` define

\[
W_j=\alpha l_j^\beta,\qquad
m_j=\{1+\exp[-s(l_j-L_{50})]\}^{-1}.
\]

Alpha has units kg/fish/cm^beta, beta is dimensionless, and s has units 1/cm.
The slope is the direct logistic coefficient; it is not an undocumented
percentile-based maturity parameterization.

`biology.integrate.products` defines

\[
\bar W_a=\sum_j P_{a,j}W_j,\quad
\bar m_a=\sum_j P_{a,j}m_j,\quad
b_a=\sum_j P_{a,j}W_jm_j.
\]

Catch and the biomass survey use mean weight Wbar with their existing age
selection. Spawning biomass and B0 use b_a, the joint expectation, in place of
Wbar_a*mbar_a. Thus the BH reference and annual spawning trajectory use the same
reproductive convention. Reproductive output is mature biomass (kg/fish), not
egg production. A length-dependent fecundity module remains future work.
These sums integrate the declared binned representation; they are not exact
continuous length integrals. Length-bin sensitivity remains an assessment check.

## Lowering, evidence and scope

The compiled scientific graph records the five biological equation nodes, their
parameter identities, source paths, length axis, fixed products and dependencies.
`scientific_biology_products()` exposes the full probability matrix and products.
Compilation rejects unsupported estimated biological coefficients. Runtime graph
validation detects changed coefficients or stale cached products.

Because coefficients are fixed, the RTMB adapter uses double-precision products
computed once for the validated plan. This establishes fixed-biological-product
wiring, not AD derivatives for estimable biology. The independent C++ fixture
recomputes the growth/CDF/weight/maturity sums from scientific coefficients;
it is not supplied the R-computed biological products for the VB case.

The independent Python generator `build-reference-vb-biology.py` uses only the
standard library, including erfc for the normal CDF, and the recorded seed
20261215. It saves all biological products, states, observations and normalized
density factors. The 60-year example retains the v0.2 recruitment and observation
simulation design. No existing saved reference is regenerated.

Acceptance checks compare all products and states, probability normalization,
normal-tail behavior, the joint-product distinction, invalid coefficients/bins,
cache invalidation, common-point targets/gradients, fits and derived covariance.
Existing empirical-age examples are rerun through the same updated adapters.
This is evidence toward the growth/weight/maturity work packages; it does not
close requirements for estimability, uncertainty or the full SS feature catalog.
