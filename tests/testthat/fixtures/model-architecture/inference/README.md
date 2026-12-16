# Independent inference reference fixture

`reference_target.cpp` implements the annual catch-at-age scientific contract
independently in C++/TMB. It is a comparison fixture, not a production FIMS DLL.
It retains likelihood constants, native IID deviations, previous-year BH timing,
the first-year equilibrium and the terminal plus group. Parameter roles are
passed explicitly; no scientific parameter ID is hard-coded in the C++ source.

`Rscript inst/inference/check-rtmb-cpp.R` compiles a temporary copy and compares
it with the new RTMB target, including fits and covariance. See the archived
[comparison evidence](../../../../../inst/inference/validation/README.md).
The default testthat suite does not invoke the compiler; this is a separate
validation command requiring TMB, RTMB and a C++ toolchain.

The fixture now accepts fixed or estimated process SD explicitly and ADREPORTs
B0, spawning biomass, recruitment, catch and index. Pass `--estimated-sd` to the
runner for the v0.2 simulated assessment. Both cases compare derived standard
errors and full covariance as well as targets, modes, gradients and fits.

For `--vb-biology`, C++ independently computes normal length probabilities and
biological products from eight fixed coefficients and the declared bins/snapshot.
It receives zero placeholder age products for this case, so R-computed products
cannot mask a C++ integration error. Empirical cases still receive their direct
age schedules. The runner compares biological products in all cases.

`--growth-data` exercises estimable Linf/k and normalized conditional length-at-age
multinomials. C++ receives explicit biological working-slot maps and observed bin
counts, recomputing all biological products and count factors independently.

`--length-cv` exercises the v0.5 six-parameter case. The same independent C++
coefficient-slot mapping already supports estimated CV; no special shared R
biological products are introduced. The counts/observations match v0.4 exactly.

`--length-weight` adds exact-length conditional individual weight observations
and the reference-length power parameterization. C++ receives the reference
length and raw sample lengths/weights and independently evaluates their densities.

`--maturity` adds mature/examined counts at exact lengths and two free maturity
coefficients. C++ independently constructs logits from the scientific slots and
evaluates normalized binomial factors; biological products and full covariance
are compared with the R/RTMB implementation.
