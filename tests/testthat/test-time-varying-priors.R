# Exercise the actual prior functors, including automatic differentiation and
# simulation, without requiring a full population model or MCMC.
test_that("annual independent priors evaluate and simulate every target", {
  skip_if_not_installed("TMB")
  work <- tempfile("annual-priors-")
  dir.create(work)
  original_dir <- getwd()
  objects <- list()
  dll <- NULL
  dll_loaded <- FALSE
  keep_compile_log <- FALSE
  on.exit(
    {
      lapply(objects, TMB::FreeADFun)
      if (dll_loaded) dyn.unload(dll)
      setwd(original_dir)
      if (!keep_compile_log) unlink(work, recursive = TRUE)
    },
    add = TRUE
  )
  source <- test_path("fixtures", "time-varying-priors", "prior.cpp")
  file.copy(source, work)
  include <- test_path("..", "..", "inst", "include")
  if (!dir.exists(include)) {
    include <- system.file("include", package = "FIMS", mustWork = TRUE)
  }
  include <- normalizePath(include, winslash = "/", mustWork = TRUE)
  setwd(work)
  # Homebrew clang may not locate macOS system headers without SDKROOT.
  # Discover the active SDK for this fixture only, preserving explicit settings.
  if (identical(Sys.info()[["sysname"]], "Darwin") &&
    !nzchar(Sys.getenv("SDKROOT")) && nzchar(Sys.which("xcrun"))) {
    sdk <- system2("xcrun", "--show-sdk-path", stdout = TRUE)
    if (length(sdk) == 1L && is.null(attr(sdk, "status")) && dir.exists(sdk)) {
      withr::local_envvar(c(SDKROOT = sdk))
    }
  }
  # MinGW exposes the math constants used by TMB in GNU mode. Strict ISO mode
  # hides constants such as M_LN2, M_1_PI, M_PI_2 and M_E on Windows.
  flags <- paste0('-O0 -g0 -std=gnu++17 -I"', include, '"')
  if (.Platform$OS.type == "windows") {
    # Match src/Makevars.win: TMBad templates can exceed PE/COFF section limits
    # when compiled without optimization.
    flags <- paste(flags, "-Wa,-mbig-obj")
  }
  # A child R process lets us capture native compiler/assembler stderr as well
  # as R output. R sinks alone do not reliably capture child-process messages.
  saveRDS(list(flags = flags, libraries = .libPaths()), "compile-config.rds")
  writeLines(c(
    'config <- readRDS("compile-config.rds")',
    ".libPaths(config$libraries)",
    'TMB::compile("prior.cpp", framework = "TMBad", flags = config$flags)'
  ), "compile-fixture.R")
  rscript <- file.path(
    R.home("bin"),
    if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript"
  )
  status <- system2(rscript, c("--vanilla", "compile-fixture.R"),
    stdout = "compile.log", stderr = "compile.log"
  )
  if (status != 0L) {
    keep_compile_log <- TRUE
    output <- readLines("compile.log", warn = FALSE)
    stop(paste0(
      "Annual prior fixture compilation failed (exit status ", status, ").\n",
      "Compiler output (last 100 lines):\n",
      paste(tail(output, 100L), collapse = "\n"),
      "\nFull compiler log: ", file.path(work, "compile.log")
    ), call. = FALSE)
  }
  dll <- normalizePath(TMB::dynlib("prior"), winslash = "/", mustWork = TRUE)
  dyn.load(dll)
  dll_loaded <- TRUE
  make <- function(x, mean, sd, lognormal = 0L, split = 0L) {
    obj <- TMB::MakeADFun(
      list(mean = mean, log_sd = log(sd), lognormal = lognormal, split = split),
      list(x = x),
      DLL = "prior", silent = TRUE
    )
    objects[[length(objects) + 1L]] <<- obj
    obj
  }
  x <- c(1, 2, 4)
  for (split in c(0L, 1L)) {
    for (mean in list(0, c(0, 1, 3))) {
      for (sd in list(2, c(1, 2, 3))) {
        obj <- make(x, mean, sd, split = split)
        expect_equal(obj$fn(), -sum(dnorm(x, mean, sd, log = TRUE)))
        expect_equal(as.numeric(obj$gr()), (x - mean) / sd^2)
        set.seed(42)
        draws <- replicate(1000, obj$simulate()$simulated)
        expect_equal(rowMeans(draws), rep(mean, length.out = 3), tolerance = 0.2)
        expect_equal(apply(draws, 1, stats::sd), rep(sd, length.out = 3), tolerance = 0.2)
        obj <- make(x, mean, sd, lognormal = 1L, split = split)
        expect_equal(obj$fn(), -sum(dlnorm(x, mean, sd, log = TRUE)))
        expect_equal(as.numeric(obj$gr()), ((log(x) - mean) / sd^2 + 1) / x)
        set.seed(42)
        log_draws <- replicate(1000, log(obj$simulate()$simulated))
        expect_equal(rowMeans(log_draws), rep(mean, length.out = 3), tolerance = 0.2)
        expect_equal(apply(log_draws, 1, stats::sd), rep(sd, length.out = 3), tolerance = 0.2)
      }
    }
  }
  expect_error(make(x, c(0, 1), 1), "length 1 or n_time")
  expect_error(make(x, 0, c(1, 2)), "length 1 or n_time")
  expect_error(make(x, numeric(), 1), "length 1 or n_time")
  expect_error(make(numeric(), 0, 1), "nonempty")
})
