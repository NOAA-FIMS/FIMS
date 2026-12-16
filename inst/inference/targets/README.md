# Statistical target contracts

`reference-catch-at-age-marginal-likelihood.json` is now an executable experimental
request for the complete reference model, validated by
`compile_inference_target()`. It identifies two positive unknowns and one native
IID process, with Laplace integration, normalized densities, no priors and no
optimization-coordinate Jacobian. The native integration measure is dimension
independent; its coordinate count comes from the scientific graph.

`inference-request-v0.1.schema.json` publishes the closed structural contract.
The R validator uses the same registered schema; tests check that the published
asset is synchronized. Semantic validation checks the model/process IDs and
requires each scientific free parameter exactly once. Unsupported requests fail
rather than silently becoming another target.

A compiled plan records the normalized request, scientific graph, independent
working slots, fixed values, initial coordinates, and a manifest with identities,
units/source paths, fingerprints, numerical conventions and equation versions.
The public fitting entry point is `fit_rtmb_model()`; see the
[inference workflow](../README.md). General posterior targets, alternate latent
coordinates, model variants and request migrations are not supported in v0.1.0.


The v0.2 request/schema files support optional estimated recruitment SD, with two
or three free scientific parameters as declared by the matching v0.2 graph.
Request and specification versions must match. The simulated estimated-SD case
uses three independent log coordinates and native latent deviations, with the
same density and Jacobian conventions. Derived uncertainty uses RTMB sdreport
and the fitted marginal Hessian; see the v0.2 scientific contract.

The v0.3 request/schema accepts the fixed VB/normal-length biology extension.
The only free coordinates remain R0/q and optionally recruitment SD. Model and
request versions must match; biological coefficients cannot silently enter the
working vector. The new full example has 60 years and three free parameters.

V0.4 supports up to five free coordinates, resolving Linf/k only when declared
estimated in the scientific model. The request version must still match the
specification. Conditional length-at-age factors add normalized likelihood terms,
not latent coordinates or priors. The manifest records parameter-dependent
biological evaluation and its numerical expression.

V0.5 resolves up to six free positive coordinates, adding the biological CV
coefficient to the v0.4 roles. The latent integration measure, constants and
likelihood Jacobian conventions are unchanged. Model and request versions must
still match, and t0/weight/maturity coefficients remain fixed.

V0.6 resolves up to eight free positive coordinates, adding the reference-weight
and exponent roles. Conditional weight factors add no latent coordinates or
optimization Jacobian. Model/request versions must match, and the fixed reference
length is part of the scientific model rather than a backend tuning setting.

V0.7 resolves up to ten free positive coordinates, adding logistic maturity
L50 and direct slope. Model/request versions must match. Conditional binomial
factors add neither latent coordinates nor priors; counting-measure constants
are retained. The same native recruitment Laplace target is fitted.
