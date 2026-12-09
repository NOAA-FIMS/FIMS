# Run from repository root: Rscript inst/rtmb/check-all.R
# Fresh R processes isolate each suite's globals and RTMB tapes. No FIMS/SS
# executable, network access, or fixture refresh is needed for these checks.
checks <- c(
  "check-biology.R", "check-population.R", "check-catch-solver.R",
  "check-modules.R", "check-assessment.R", "check-age-composition.R",
  "check-length-composition.R", "check-survey.R", "check-fims-parity.R",
  "check-ss-parity.R", "check-ss-trajectory.R", "check-ss-hybrid.R"
)
for (check in checks) {
  cat("Running", check, "\n")
  status <- system2(file.path(R.home("bin"), "Rscript"), shQuote(file.path("inst/rtmb", check)))
  if (status != 0L) stop(check, " failed with status ", status)
}
cat("All", length(checks), "standalone check scripts passed.\n")
