# Logistic maturity estimation, v0.7.0

V0.7 adds conditional binomial maturity observations and permits positive L50 and
logistic slope to be estimated. The example retains estimated growth, length CV,
reference weight/exponent, R0, recruitment SD and q, giving ten free positive
coordinates. M, steepness and t0 remain fixed. Earlier versions retain fixed
maturity coefficients. Model and request versions must match.

## Scientific model, sampling and units

For exact known length ell in cm,

\[
\eta(\ell)=s(\ell-L_{50}),\qquad m(\ell)=\mathrm{logistic}(\eta(\ell)).
\]

L50 has units cm, slope s has units 1/cm and is the direct logistic coefficient.
No hidden percentile conversion or minimum-mature-age rule is implied. Each
sample records a unique ID, year, exact length, mature count y and examined
count n. These are integer counts with n>0 and 0<=y<=n; classification is error
free. Samples are independent and unselected for maturity conditional on length,
and their fish are separate from the other observation streams.

Lengths are conditioned on, not fitted as population frequencies. The likelihood
does not model length error, maturity misclassification, proportions/ESS,
within-sample dependence, histological-stage transitions or selected samples.
At least two distinct lengths are required when both coefficients are estimated;
estimated maturity also requires both observed outcome classes. These necessary
design checks do not establish identification or exclude complete separation.
All-mature/all-immature individual rows remain valid, and all-one-class datasets
are permitted when the maturity coefficients are fixed.

\[
y_j\mid n_j,\ell_j\sim\mathrm{Binomial}(n_j,m(\ell_j)),
\]
\[
-\log p(y_j)=-\log {n_j\choose y_j}
+y_j\,\mathrm{softplus}(-\eta_j)+(n_j-y_j)\,\mathrm{softplus}(\eta_j).
\]

The density is with respect to counting measure, conditional on examined count
and exact length, and includes the binomial coefficient. The double reference
uses softplus(x)=max(x,0)+log1p(exp(-abs(x))). RTMB/C++ use the logit-scale robust
binomial density. This avoids 0*log(0) and remains finite at extreme finite logits
without probability floors or clipping. Analytic gradient is n*logistic(eta)-y.

## Population and inference consequences

The population still uses a single declared biological snapshot and the folded
normal length distribution. Spawning output is

\[
b_a=\sum_l P_{a,l} W_l m_l,
\]

not the product of marginal weight and maturity means. Estimated maturity changes
B0 and annual spawning biomass consistently, and affects previous-year BH
recruitment. The reproductive measure remains combined-group mature biomass,
not sex-specific egg production or spawning activity. Weight residuals are
assumed independent of maturity conditional on length, as in the v0.6 contract.

L50 and slope use log working coordinates. The likelihood has no added density
Jacobian or maturity prior, and maturity observations add no latent coordinate.
Native recruitment deviations remain the Laplace integration variables.
Biological products are recomputed on tape and derived covariance includes
maturity uncertainty and all fitted/latent cross-covariances. Individual maturity
status variation and future-observation noise are not added to scientific-output
SEs; the population transition uses expected biological products.

## Reference design and evidence

The independent Python generator reuses the v0.6 realization unchanged and adds
11 groups of 60 fish, exact lengths 15,20,...,65 cm, year 2010, with seed 20261218.
Generating L50=40 cm and slope=0.2/cm; starting values are 38 and 0.15.
The fit gives approximately L50=40.4957 cm (SE 0.6032) and slope=0.229686/cm
(SE 0.01805). An alternate start (44,0.25) reaches the same local solution. A separate test
estimates maturity with all other biological coefficients fixed, checking both
its joint gradient and fit; AD buffers do not assume growth is also free.
Marginal curvature is positive definite with reciprocal condition number about
1.01e-4. These are local checks for one realization, not calibration evidence.

Independent normalized Python factors, stats::dbinom checks, extreme-logit
values/analytic derivatives, ten-coordinate finite differences and matched C++
objectives/modes/Hessians/fits/covariance are checked. t0 estimation, classification
error, dependence, other maturity forms, production FIMS wiring and calibration
remain open. No workbook requirement is marked closed.
