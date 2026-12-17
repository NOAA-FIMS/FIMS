# Merged RTMB architecture validation

Integration work started 16 December and continued 17 December 2026. Branch:
`dev-rtmb-architecture-integration`. Worktree:
`/tmp/fims-rtmb-architecture-integration`.

## Revision and concern boundaries

Architecture checkpoints:

- `5de51466`: length-based maturity with independent scientific/reference checks.
- `4a8492db`: scientific-graph adapters, native extension and initial evidence.

The branch merges Grant's backend through
`e83663a4448e7baac252a806592de9fd415c8040`. It includes the intervening retention,
observation registration, density construction, empirical maturity and fecundity
changes, preserving their native interfaces. The only text conflict was the name
used for an intentionally unknown maturity form in a rejection test; Grant's
`KnifeEdge` sentinel was retained.

The user-facing specification and scientific graph remain separate from native
parameter tables, scheduling, densities, RTMB maps, optimization and reports.
The adapter now lowers empirical maturity to Grant's native maturity data instead
of replacing that form. Mean recruitment and all-mature spawning are explicit
scientific choices; native defaults retain their previous meanings. Production
execution remains in Grant's R/RTMB engine. C++ is retained as an independent
validation oracle, not a production compilation dependency.

## Integration fixes

- Restore `jsonlite` to Imports for the specification reader; keep RTMB >=1.9 in
  Imports once; retain the backend's no-production-compilation configuration.
- Require the verified stockplotr 0.17.0 interface used by native plotting tests.
  Only the isolated validation library was updated.
- Give arithmetic-mean lognormal observations a distinct output label and register
  them through `fims_density()`, with matching draw, check, OSA and formula writer.
  Add real-model tape/plain-R and retape tests for this new family.
- Add the empirical selectivity label's age rule so native module checks can
  validate its rows. Reuse native empirical maturity and its input validation.
- Fix the standalone API checker to avoid loading unrelated native test helpers.
- Refine successful reference `nlminb` fits only when the AD gradient still fails
  acceptance. At most three positive-curvature Newton steps, with backtracking,
  must improve the gradient and preserve the objective within 1e-10 roundoff.
  The original gradient, curvature and conditioning requirements remain in force;
  the policy and accepted-step count are recorded in the inference manifest and
  fit diagnostics. This resolves an RTMB 1.9 alternate-start regression without
  loosening its test tolerances.

## Validation status

Validation completed on 17 December 2026:

| Gate | Result |
| --- | --- |
| Full default package suite | 4,147 passing assertions in 655 test blocks across 128 files; zero failures/errors |
| Permanent native-bridge regression | 14 additional passing assertions in two blocks |
| Combined package result | **4,161 passing assertions; zero failures/errors** |
| Native shared model | 38 numerical parity checks, including states, normalized factors, derivatives, fits, covariance, latent modes, B0 uncertainty, serialized-fit rebuilding and sparse observations |
| Standalone reference suites | All 12 check scripts passed |
| Independent C++ inference cases | All seven cases and **542 comparisons passed** |
| Model/request schema checks | Versions v0.1 through v0.7 passed |
| Installed package | Installation and installed specification → graph → native FIMSFit check passed; no production FIMS C++ DLL loaded |
| Reproducible backend patch | Fresh extraction of the pinned backend plus the binary-capable patch passed all 38 native checks |

[Per-file package results](merged-package-tests.csv),
[C++ case summary](merged-cpp-summary.csv), and
[skip/warning notices](merged-test-notices.txt) retain the detailed evidence.

The full package rerun used an independent snapshot of the corrected integration
source with its prepared fit caches. Its 248 tracked code, data and test files
were verified identical to the integration worktree, excluding the test-generated
scale fixture. The new native-bridge test was run separately on the worktree and
is included in the combined count; it now runs in the normal package suite/CI.
Generated fit caches and the changed tracked scale fixture were not committed.

The default suite reports 15 skipped cases/groups: 14 are protected by upstream
`RUN_SLOW_TESTS` gates, and one is an existing size-checking gap outside module
functions. Four warnings come from upstream error/diagnostic tests: an ignored
column, a non-function form argument and two deliberately high-gradient fits.
These are documented rather than suppressed. The optional slow/Bayesian suite was
not enabled; no all-platform or slow-suite acceptance is claimed.

The unrelated JSON edit in the original architecture worktree remains untouched.
The public graph-fitting API remains the experimental reference implementation;
this branch enables the explicit native adapter without silently routing unsupported
biological variants to it. Exact zero prescribed F, estimated process SD, joint
length-dependent biology, projections through the graph adapter and full plotting
unit coverage remain outside the native slice. No workbook requirement is closed.

Runtime: R 4.4.3, RTMB 1.9, TMB 1.9.20, rlang 1.3.0, stockplotr 0.17.0. Local checks
cover this runtime only, not every CI platform or supported version pair.
