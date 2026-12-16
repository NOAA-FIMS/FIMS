# Independent scientific reference case

`reference-catch-at-age-v0.1.json` records a double-precision scalar evaluation of
the complete model example at R0=1000, q=0.01 and nine zero recruitment deviations.
It includes initial/unfished quantities, ten annual abundance/spawning/catch/index
predictions, 29 normalized density factors and their joint negative log density.
It is not a marginal-likelihood or fitted reference.

`build-reference-catch-at-age.py` uses only Python's standard library and imports
no FIMS or RTMB kernel. Its default mode checks saved values, synthetic observations,
cohort mass conservation and base BH identities. Tolerances are absolute 1e-9 plus
relative 1e-12 via `math.isclose` (maximum of these bounds). Regeneration requires
an explicit `--write` after scientific review. Existing FIMS/SS fixtures are unchanged.

The new R scientific evaluator matches every saved state, prediction and density
factor at the stated tolerance. The next gate is matching these in RTMB, then
independently checking derivatives, latent modes and marginal inference.


`reference-estimated-sd-v0.2.json` records the independent 60-year simulated case,
including generating R0/sigma/q, 59 native deviations, full trajectory and 179
normalized density factors. `build-reference-estimated-sd.py` uses Python's
standard library and a recorded seed, checking assets by default and requiring
`--write` to regenerate them. It imports no FIMS/RTMB kernel. The paired model
and request explicitly declare v0.2.0; the v0.1 saved reference is unchanged.

`reference-vb-biology-v0.3.json` adds an independent Python-erfc normal-CDF case
with all length probabilities, weight/maturity products and complete assessment
reference values. `build-reference-vb-biology.py` checks its paired model/request
and numeric case by default; `--write` explicitly regenerates only these new
v0.3 assets. Existing v0.1/v0.2 reference assets remain pinned.

`reference-growth-length-data-v0.4.json` extends the unchanged v0.3 realization
with 11 independently generated length-at-age samples, seed 20261216, and their
normalized multinomial factors. `build-reference-growth-length-data.py` loads the
independent v0.3 builder as trusted local code, adds the samples and checks only
its own new v0.4 assets. It imports no FIMS/RTMB kernel and does not regenerate
older assets. Its generating coordinates include Linf=80 and k=0.2.

`reference-length-cv-v0.5.json` and `build-reference-length-cv.py` reuse the
independent v0.4 realization unchanged, adding a free CV declaration and generating
CV=0.1 coordinate. Default execution verifies the new assets; `--write` regenerates
only the v0.5 model/request/reference files. Previous assets remain pinned.

`reference-length-weight-v0.6.json` is built by
`build-reference-length-weight.py`, which reads the pinned v0.5 independent
reference and adds 41 new weight observations/densities using seed 20261217.
Generating mean weight at 50 cm is 1.25 kg/fish and exponent is 3. The same
physical curve and assessment realization are retained. Default mode verifies
these new assets; `--write` regenerates only v0.6 assets.

`reference-maturity-v0.7.json` and `build-reference-maturity.py` reuse the v0.6
realization and add 11 independent binomial groups, seed 20261218. The double
reference retains combinatorial constants and uses stable logit formulas. Default
execution verifies only these new assets; `--write` regenerates v0.7 assets.
