# Computational and statistical inference assets

This directory owns recorded statistical-target manifests and numerical profiles.
Targets distinguish conditional/marginal likelihood, penalized likelihood and
joint/marginal posterior, including parameter measures and latent integration.
Profiles record numerical implementation choices without silently changing science.

- `targets/`: parameter maps, transforms/Jacobians and declared target contracts.
- `numerical-profiles/`: backend versions, solver/AD policies and tolerances.

Executable implementations will live in flat `R/inference_target*.R` and
`R/backend_rtmb*.R` files. They are planned, not stubbed as completed functions.
See the [directory contract](../rtmb/development-plan/DIRECTORY_STRUCTURE.md).
