# Exercise the package entry point without compiling or loading FIMS.
# The installed source-directory lookup is replaced with this checkout's inst/rtmb.
# Package testthat runs use the real system.file() lookup instead.
target <- new.env(parent = asNamespace("testthat"))
sys.source("R/fims_rtmb.R", envir = target)
source_path <- normalizePath("inst/rtmb", mustWork = TRUE)
target$system.file <- function(...) source_path
testthat::test_file("tests/testthat/test-fims_rtmb.R", env = target,
  load_helpers = FALSE, stop_on_failure = TRUE
)
