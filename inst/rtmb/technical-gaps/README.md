# RTMB / C++ TMB investigation

Start with [REPORT.md](REPORT.md) for findings, evidence, scope, and priorities.

Run from the FIMS repository root:

```sh
Rscript inst/rtmb/technical-gaps/run.R /tmp/framework-comparison
```

This is a separate research harness, not part of `rtmb_load()` or the twelve
standalone prototype suites. It needs RTMB, TMB, Matrix, and a C++ compiler.
It compiles the same fixture under TMBad and CppAD in the output directory;
generated shared libraries and objects are not checked in. The checked-in
`results/` snapshots contain numerical checks, compatibility probes, timings,
and provenance for the local baseline and current-release runs.

The process exits unsuccessfully if a matched-model assertion fails. Probe errors
are deliberately retained as findings, not silently discarded or treated as
automatic evidence of a general framework limitation. Benchmark numbers are
kernel- and host-specific. No production model equations are changed here.
