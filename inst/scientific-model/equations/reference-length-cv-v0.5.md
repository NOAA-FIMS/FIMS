# Estimated length-at-age CV, v0.5.0

The v0.5 specification permits the positive, age-invariant biological length CV
to be estimated along with Linf/k. Earlier contracts keep their fixed-CV rule.
t0, weight and maturity coefficients remain fixed. Length CV and recruitment
log SD are distinct scientific parameters and have distinct likelihood roles.

The scientific length model remains

\[
\mu_a=L_\infty(1-e^{-k(a+\tau_b-t_0)}),\qquad
\sigma_{L,a}=CV_L\mu_a.
\]

Folded normal bin probabilities, the normalized conditional length-at-age
multinomial, and joint weight/maturity integration remain exactly as in v0.4.
No new observations are generated: the v0.4 realization, counts and all density
constants are reused unchanged. The new independent reference adds only the
scientific CV coordinate (generating value 0.1) and versioned declarations.

The example has six independent log working coordinates, in scientific-ID order:
CV_L, k, Linf, R0, recruitment SD and q. The transform is exp, with no likelihood
optimization-coordinate Jacobian. Native recruitment deviations remain the
Laplace integration variables. Biological probabilities and products are
recomputed on tape; fixed-growth cases retain their validated cache policy.

The fit gives approximately CV_L=0.0980712 (SE 0.0016947), k=0.198170,
Linf=80.5920 cm, R0=989.718, recruitment SD=0.507678 and q=0.0100243.
The maximum outer/inner gradients are about 4.3e-10 and 7.5e-13. Marginal
curvature is positive definite with reciprocal condition number about 1.08e-4.
An alternate CV/growth start reaches the same local solution, and fixing CV at
0.1 gives the nested five-coordinate likelihood. The free-CV fit improves that
likelihood without dropping constants or adding a prior/Jacobian.

The full six-parameter covariance and derived biomass/recruitment/catch/index
covariance include CV uncertainty and its cross-covariances. These are still
Laplace/delta quantities conditional on fixed t0/weight/maturity coefficients.
They exclude observation noise and future process draws. Numerical Hessian
acceptance checks are shared with the earlier targets; errors now refer to
variance boundaries generally, since either length CV or recruitment SD can
approach a boundary. No artificial CV floor is imposed.

Tests compare all six joint gradients with finite differences of the independent
scientific evaluator, normal widths and integrated products, unchanged data and
reference factors, multiple starts, nested likelihoods and full covariance.
The matched C++ implementation independently differentiates the CV-dependent
normal probabilities and passes objectives, gradients, Hessians, modes, fits and
derived covariance. This is local identification evidence for one design, not
calibration or general support for SS's other age/time-dependent variability
models. No workbook requirement is marked closed.
