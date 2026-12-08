# Source this file, then call rtmb_load(). No FIMS DLL or package mutation.
rtmb_load <- function(path = "inst/rtmb", envir = parent.frame()) {
  files <- c(
    "biology.R", "population.R", "fleet.R", "catch-solver.R", "modules.R",
    "engine.R", "fims-parity.R", "ss-parity.R", "ss-trajectory.R", "assessment.R"
  )
  paths <- file.path(path, files)
  if (!all(file.exists(paths))) stop("RTMB source directory is incomplete: ", path)
  for (file in paths) sys.source(file, envir = envir)
  invisible(envir)
}
