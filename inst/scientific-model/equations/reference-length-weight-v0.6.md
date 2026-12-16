# Length-weight observations and reference weight, v0.6.0

V0.6 adds independent individual weight measurements conditional on exact known
length, and permits the positive power-law weight scale/exponent to be estimated.
Growth/CV, R0, recruitment SD and q retain their earlier roles. t0 and maturity
remain fixed. The example has eight independent positive scientific parameters.

## Scientific parameterization and units

The weight relation is

\[
\mu_W(\ell)=W_{ref}(\ell/L_{ref})^\beta.
\]

The required reference length is a fixed positive design constant in cm. W_ref
is arithmetic mean weight at that length, in kg/fish; beta is dimensionless.
`biology.length_weight.alpha` references the W_ref parameter ID in this version,
and `reference_length` explicitly declares its meaning. The example uses 50 cm.
Earlier contracts retain their original numeric-cm coefficient parameterization.
No automatic migration or silent reinterpretation occurs.

The conventional numeric-cm coefficient is a=W_ref/L_ref^beta. Thus W_ref=1.25
kg/fish at 50 cm and beta=3 reproduce the previous a=1e-5 kg/fish/cm^3 curve.
The reference form avoids treating the scale as an extrapolated weight at 1 cm
and reduces its correlation with the exponent. Changing reference length with
a corresponding change of W_ref preserves the physical curve and likelihood.
Covariance transformations between parameterizations must retain the full
cross-covariance, especially when beta is estimated. Likelihood optimization
adds no density-transform Jacobian; priors would need an explicit coordinate
and measure contract if introduced later.

## Observation density and sampling

Each new sample declares a unique ID, model year, positive exact length and
positive individual weight. Fish are independent conditional on supplied lengths
and are separate from the other observation streams. Lengths are conditioned on:
there is no likelihood for their frequency, no length error, and no use of these
sampled lengths as an additional growth composition. Selection depending on
unmodeled body-weight residuals would require a different observation model.

For known log SD d and weight w_j at length ell_j:

\[
\log w_j\sim N(\log\mu_W(\ell_j)-d^2/2,d^2),
\]
\[
-\log p(w_j\mid\ell_j)=\log w_j+\log d+\tfrac12\log(2\pi)
+\frac{(\log w_j-\log\mu_W(\ell_j)+d^2/2)^2}{2d^2}.
\]

The measure is d weight, in kg/fish; the log(w_j) data Jacobian and all constants
are included once. The mean relation is arithmetic, not median. Measurement/
individual-weight residual SD is fixed at 0.08 in this example and is distinct
from length CV and recruitment log SD. No latent weight process is added.

The population uses conditional mean W at each representative length bin, and
spawning still integrates the joint length-dependent product of W and maturity.
Residual weight variation is assumed independent of maturity conditional on length;
finite-fish mass variation is not part of the deterministic state transition.
The current uncertainty is Laplace/delta uncertainty for scientific quantities,
not new-weight predictive variation. Maturity and t0 uncertainty remain excluded.

## Identification and reference evidence

Without independent weight information, R0 and the overall weight scale can trade
off through their biomass product. V0.6 requires the weight observation stream,
and at least two distinct sampled lengths when both W_ref and beta are estimated.
This necessary design condition is not a general proof of identification.

The independent Python generator retains the v0.5 realization and adds 41 weight
samples at lengths 10,12,...,90 cm, year 2010, using random.Random(20261217).
Generating W_ref=1.25 and beta=3; starting values are 1.1 and 2.8. Exact-length
measurements use the power curve directly, rather than binning the supplied
lengths. The saved reference adds their normalized densities before the native
recruitment-process factors. The old population and biological reference values
represent the same physical curve to floating-point precision.

The fit gives approximately W_ref=1.23555 (SE 0.01591) and beta=2.96166
(SE 0.02119), with correlation about 0.242. R0=1010.75, recruitment SD=0.506059
and q=0.0100243. The marginal Hessian is positive definite with reciprocal
condition number about 1.01e-4. An alternate weight start reaches the same local
solution. This is local evidence for one realization and known error SD.

Tests check exact-length lognormal densities/constants, reference-length
invariance, parameter domains, sample identities, independent Python targets,
eight-coordinate numerical gradients, multiple starts and covariance propagation.
Matched C++ computes the power curve, individual-weight factors and all affected
states independently. Production FIMS wiring, maturity/t0 estimation, correlated
sampling/error models, predictive calibration and richer SS variants remain open.
No workbook requirement is marked closed.
