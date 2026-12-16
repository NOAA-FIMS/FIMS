# Estimated recruitment SD and derived uncertainty, v0.2.0

The v0.2 specification extends the v0.1 annual catch-at-age contract by allowing
`recruitment.sigma` to be fixed or a positive estimated parameter. All state,
catch, BH, observation and IID process equations retain their scientific meaning.
Initial abundance is still unfished, with no first-year latent deviation.
The request version must match the specification version. No automatic migration
or change to v0.1's fixed-SD contract occurs. Installed readers resolve either
schema from the declared version when `schema = NULL`.

The new example `reference-estimated-sd.json` contains 60 years (1980–2039), the
same age 0–10 plus-group biology, prescribed F, and 59 native normal recruitment
deviations. The third independent positive coordinate is sigma; the ordered
working vector is log(R0), log(sigma), log(q). The latent coordinates remain
native u, not u/sigma. Thus process normalizing constants include log(sigma),
recruitment uses exp(u-sigma^2/2), and no latent-transform Jacobian is added.
The bias correction must remain differentiable with respect to estimated sigma.

The independent Python generator uses `random.Random(20261215)`, drawing all
recruitment deviations first, then catch and index observations with lognormal
arithmetic means. Generating R0=1000, sigma=0.45 and q=0.01; observation log SDs
are 0.03 and 0.05. Saved independent states, predictions and factors are checked
with the same absolute 1e-9 / relative 1e-12 rule as the first reference. This is
one simulated realization, not a claim of unbiased estimation or calibration.
The fit gives approximately R0=999.556, sigma=0.507837, q=0.0100243.

## Derived covariance contract

Let alpha be the independent working parameters and u_hat(alpha) the native
latent mode. Let V_alpha be the inverse marginal negative-log-likelihood Hessian,
H_uu the joint conditional latent Hessian, and H_u_alpha its cross block.
Define D = -H_uu^-1 H_u_alpha. The approximate joint covariance is

\[
V = \begin{bmatrix}
V_\alpha & V_\alpha D^T \\
D V_\alpha & H_{uu}^{-1}+D V_\alpha D^T
\end{bmatrix}.
\]

For g(alpha,u), use J_g V J_g^T at the fitted parameters and latent mode.
The implementation uses RTMB sdreport with the fitted marginal Hessian;
independent tests reconstruct this covariance using finite differences of the
scientific evaluator. C++/TMB ADREPORT comparisons also check derived values,
standard errors and the full covariance at a common fitted point.

Derived outputs are B0, annual spawning biomass, recruitment, catch biomass and
survey index. The first-year recruitment is R0, so it has parameter uncertainty
only. The final unobserved age-zero recruitment retains conditional process
uncertainty despite its zero fitted latent mode. Cross-year covariance is kept.
These are Laplace/delta standard errors for latent scientific quantities;
observation noise and future process draws are excluded. Reported point values
are evaluated at conditional latent modes and are not marginal predictive means.

## Boundary and numerical acceptance

A positive scientific support does not guarantee an interior variance estimate.
Freeing sigma in the original deterministic mean-observation example approaches
a variance boundary and produces poorly conditioned marginal curvature. It must
fail uncertainty acceptance rather than return reassuring SEs.

No scientific sigma floor is imposed. The numerical acceptance profile requires
optimizer success, maximum outer/inner gradients below 1e-4/1e-6, positive
marginal/latent Hessians and marginal Hessian reciprocal condition number >=1e-10.
The conditioning threshold is a recorded numerical diagnostic, not a biological
bound or a test that the process variance differs significantly from zero.
Fits near a boundary require further profile or alternate uncertainty analysis.

This extends evidence for IID inference (V-R024), recruitment deviations
(V-R209), and uncertainty infrastructure. Production FIMS wiring, exact-integral
Laplace accuracy, simulation-based calibration, realistic assessments and richer
biological modules remain open; no workbook requirement is marked closed.
