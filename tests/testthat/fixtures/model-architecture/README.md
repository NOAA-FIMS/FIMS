# Three-layer architecture fixtures

Use `specification/`, `scientific-model/` and `inference/` for small test-specific
inputs/expected structures at each boundary. Corresponding executable test files
belong directly in `tests/testthat/`, using the file families defined in the
[directory contract](../../../../inst/rtmb/development-plan/DIRECTORY_STRUCTURE.md).

These directories contain scaffolding guidance only. Existing pinned scientific
references stay in `inst/rtmb/fixtures/`; no passing contract test is implied by
these READMEs. New tests must verify implemented behavior against independent
expected results, including cross-layer source maps and meaningful failures.
