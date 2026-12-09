# Run from repository root. Requires RTMB, TMB, Matrix, and a C++ compiler.
# All compilation products go to the requested output directory, never the repo.
args <- commandArgs(trailingOnly = TRUE)
out <- if (length(args)) args[1] else tempfile("rtmb-tmb-gaps-")
dir.create(out, recursive = TRUE, showWarnings = FALSE)
out <- normalizePath(out, mustWork = TRUE)
source_dir <- normalizePath("inst/rtmb/technical-gaps", mustWork = TRUE)
source(file.path(source_dir, "models.R"))
stopifnot(requireNamespace("RTMB"), requireNamespace("TMB"), requireNamespace("Matrix"))
flags <- Sys.getenv("FIMS_GAP_FLAGS", "-O2 -g0")
frameworks <- c("TMBad", "CppAD")
build <- file.path(out, "build")
dir.create(build, showWarnings = FALSE)
compile_times <- list()
for (framework in frameworks) {
  name <- paste0("gap_", tolower(framework))
  cpp <- file.path(build, paste0(name, ".cpp"))
  key <- paste(unname(tools::md5sum(file.path(source_dir, "comparison.cpp"))),
    packageVersion("TMB"), framework, flags)
  keyfile <- paste0(cpp, ".key")
  cached <- file.exists(TMB::dynlib(file.path(build, name))) && file.exists(keyfile) &&
    identical(readLines(keyfile), key)
  elapsed <- NA_real_
  if (!cached) {
    file.copy(file.path(source_dir, "comparison.cpp"), cpp, overwrite = TRUE)
    previous <- setwd(build)
    elapsed <- system.time(TMB::compile(basename(cpp), flags = flags,
      framework = framework, openmp = FALSE))["elapsed"]
    setwd(previous)
    writeLines(key, keyfile)
  }
  dyn.load(TMB::dynlib(file.path(build, name)))
  compile_times[[framework]] <- data.frame(backend = framework, seconds = elapsed, cached = cached)
}

checks <- list(); probes <- list(); timings <- list()
compare <- function(feature, backend, quantity, actual, expected, tolerance = 1e-7) {
  error <- if (length(actual) != length(expected)) Inf else if (!length(actual)) 0 else
    max(abs(as.numeric(actual) - as.numeric(expected)))
  pass <- is.finite(error) && error <= tolerance
  checks[[length(checks) + 1L]] <<- data.frame(feature, backend, quantity,
    max_abs_error = error, tolerance, pass)
  if (!pass) cat("DIFFERENCE:", feature, backend, quantity, error, "\n")
}
probe <- function(feature, backend, expr, inspect = function(x) {
  if (is.null(names(x))) paste(x, collapse = "; ") else
    paste(names(x), format(x, digits = 16), sep = "=", collapse = "; ")
}) {
  answer <- tryCatch(list(status = "returned", value = inspect(force(expr))),
    error = function(e) list(status = "error", value = conditionMessage(e)))
  probes[[length(probes) + 1L]] <<- data.frame(feature, backend,
    status = answer$status, detail = substr(answer$value, 1, 1500))
  invisible(answer)
}
make <- function(backend, data, parameters = gap_parameters(data), map = gap_map(data), ...) {
  if (backend == "RTMB") RTMB::MakeADFun(gap_rtmb(data), parameters,
    random = if (data$kind %in% c(1L, 2L, 9L)) "u" else NULL, map = map, silent = TRUE, ...)
  else TMB::MakeADFun(data, parameters, DLL = paste0("gap_", tolower(backend)),
    random = if (data$kind %in% c(1L, 2L, 9L)) "u" else NULL, map = map, silent = TRUE, ...)
}
backends <- c("RTMB", frameworks)
objects <- list(); points <- list()
for (kind in 0:2) {
  feature <- c("fixed_gaussian", "iid_random_laplace", "sparse_gmrf_laplace")[kind + 1L]
  cat("Comparing", feature, "\n")
  data <- gap_data(kind)
  parameters <- gap_parameters(data)
  objs <- lapply(backends, function(b) make(b, data))
  names(objs) <- backends
  objects[[feature]] <- objs
  for (backend in backends) {
    obj <- objs[[backend]]
    # Gaussian latent effects give an independent, exact marginal likelihood.
    compare(feature, backend, "analytic_marginal_nll", obj$fn(obj$par),
      gap_marginal(data, parameters))
    for (shift in c(0, .05)) {
      x <- objs$RTMB$par + shift
      compare(feature, backend, paste0("nll_shift_", shift), obj$fn(x), objs$RTMB$fn(x))
      compare(feature, backend, paste0("gradient_shift_", shift), obj$gr(x), objs$RTMB$gr(x))
      analytic <- function(z) {
        pp <- parameters
        pp$beta <- z[1:3]; pp$log_sd <- z[4]
        if (kind == 1L) pp$log_tau <- z[5]
        gap_marginal(data, pp)
      }
      numerical <- vapply(seq_along(x), function(i) {
        hi <- lo <- x
        hi[i] <- hi[i] + 1e-5; lo[i] <- lo[i] - 1e-5
        (analytic(hi) - analytic(lo)) / 2e-5
      }, numeric(1))
      compare(feature, backend, paste0("analytic_gradient_shift_", shift),
        obj$gr(x), numerical, 1e-6)
    }
  }
  fits <- lapply(objs, function(obj) stats::optim(obj$par, obj$fn, obj$gr,
    method = "BFGS", control = list(reltol = 1e-12, maxit = 1000)))
  point <- fits$RTMB$par
  points[[feature]] <- point
  reports <- list()
  for (backend in backends) {
    obj <- objs[[backend]]
    compare(feature, backend, "optimizer_code", fits[[backend]]$convergence, 0, 0)
    compare(feature, backend, "optimum_nll", obj$fn(fits[[backend]]$par),
      objs$RTMB$fn(point), 1e-6)
    # Compare uncertainty at one common point, not differently stopped fits.
    obj$fn(point)
    sdr <- suppressWarnings(if (backend == "RTMB") RTMB::sdreport(obj,
      par.fixed = point, getJointPrecision = TRUE) else TMB::sdreport(obj,
      par.fixed = point, getJointPrecision = TRUE))
    reports[[backend]] <- sdr
    obj$fn(point)
    compare(feature, backend, "REPORT_eta", obj$report()$eta, objs$RTMB$report()$eta)
    if (kind == 0L) compare(feature, backend, "exact_hessian", obj$he(point), objs$RTMB$he(point))
    probe(paste0(feature, "_pdHess"), backend, sdr$pdHess)
  }
  for (backend in backends) {
    compare(feature, backend, "fixed_covariance", reports[[backend]]$cov.fixed, reports$RTMB$cov.fixed, 1e-6)
    compare(feature, backend, "ADREPORT_value", reports[[backend]]$value, reports$RTMB$value)
    compare(feature, backend, "ADREPORT_sd", reports[[backend]]$sd, reports$RTMB$sd, 1e-6)
    if (kind > 0L) compare(feature, backend, "joint_precision",
      as.matrix(reports[[backend]]$jointPrecision), as.matrix(reports$RTMB$jointPrecision), 1e-6)
  }
  if (kind %in% 0:1) {
    sims <- lapply(objs, function(obj) { set.seed(731); obj$simulate()$y })
    for (backend in backends) {
      compare(feature, backend, "seeded_simulation", sims[[backend]], sims$RTMB, 1e-10)
    }
  }
}

# A non-Gaussian case: compare the same Laplace approximation, separately from
# its shared approximation error relative to independent numerical quadrature.
data <- gap_poisson_data()
for (b in backends) {
  obj <- make(b, data)
  for (shift in c(0, .1)) {
    x <- obj$par + shift
    reference <- function(z) {
      p <- gap_parameters(data); p$beta <- z
      gap_poisson_reference(data, p)
    }
    numerical <- vapply(seq_along(x), function(i) {
      hi <- lo <- x; hi[i] <- hi[i] + 1e-4; lo[i] <- lo[i] - 1e-4
      (reference(hi) - reference(lo)) / 2e-4
    }, numeric(1))
    compare("poisson_random_laplace", b, paste0("analytic_laplace_nll_", shift),
      obj$fn(x), reference(x), 1e-7)
    compare("poisson_random_laplace", b, paste0("analytic_laplace_gradient_", shift),
      obj$gr(x), numerical, 1e-6)
  }
  probe("poisson_laplace_vs_quadrature", b,
    c(laplace = obj$fn(obj$par),
      quadrature = gap_poisson_reference(data, gap_parameters(data), quadrature = TRUE)))
}

# Shared/fixed factor maps: two betas share a level, the third is held fixed.
data <- gap_data(0L)
parameters <- gap_parameters(data); parameters$beta <- c(.2, .2, .1)
map <- list(beta = factor(c(1, 1, NA)), log_tau = factor(NA))
mapped <- lapply(backends, function(b) make(b, data, parameters, map)); names(mapped) <- backends
for (b in backends) {
  compare("factor_map", b, "free_parameter_count", length(mapped[[b]]$par), 2, 0)
  compare("factor_map", b, "nll", mapped[[b]]$fn(mapped[[b]]$par), mapped$RTMB$fn(mapped$RTMB$par))
  compare("factor_map", b, "gradient", mapped[[b]]$gr(mapped[[b]]$par), mapped$RTMB$gr(mapped$RTMB$par))
}

# Probes record behavior; unsupported options are findings rather than a reason
# to hide all the other measurements. A successful call alone is not parity.
data <- gap_data(1L)
for (b in backends) {
  probe("intern_TRUE", b, {
    obj <- make(b, data, intern = TRUE)
    x <- obj$par
    finite_hessian <- vapply(seq_along(x), function(i) {
      hi <- lo <- x; hi[i] <- hi[i] + 1e-5; lo[i] <- lo[i] - 1e-5
      as.numeric((obj$gr(hi) - obj$gr(lo)) / 2e-5)
    }, numeric(length(x)))
    c(nll = obj$fn(obj$par), expected = gap_marginal(data, gap_parameters(data)),
      max_gradient_difference = max(abs(obj$gr(obj$par) - objects$iid_random_laplace[[b]]$gr(obj$par))),
      random_indices_remaining = length(obj$env$random),
      max_Hessian_fd_error = max(abs(obj$he(obj$par) - finite_hessian)))
  })
  probe("profile_beta", b, {
    obj <- make(b, data, profile = "beta")
    c(free = length(obj$par), nll = obj$fn(obj$par), gradient = obj$gr(obj$par))
  })
  probe("bias_correction", b, {
    obj <- objects$iid_random_laplace[[b]]
    point <- points$iid_random_laplace
    obj$fn(point)
    sdr <- if (b == "RTMB") RTMB::sdreport(obj, par.fixed = point,
      bias.correct = TRUE, bias.correct.control = list(sd = TRUE)) else
      TMB::sdreport(obj, par.fixed = point,
        bias.correct = TRUE, bias.correct.control = list(sd = TRUE))
    summary(sdr, "report")
  }, inspect = function(x) paste(capture.output(print(x, digits = 16)), collapse = " | "))
  probe("random_exact_he_method", b, objects$iid_random_laplace[[b]]$he(objects$iid_random_laplace[[b]]$par))
}
for (kind in 3:8) {
  label <- c("ordinary_parameter_branch", "expm1", "normal_cdf", "recorded_conditional",
    "composed_expm1", "plus_group_expm1")[kind - 2L]
  data <- gap_data(kind)
  for (b in backends) {
    probe(label, b, {
      obj <- make(b, data)
      value <- function(x) c(x = x, fn = obj$fn(x), gr = as.numeric(obj$gr(x)), he = as.numeric(obj$he(x)))
      # Cross both sides of a branch without rebuilding the tape.
      c(value(-.4), value(.2), value(0))
    })
  }
}
probe("unsupported_base_R_integrate", "RTMB", {
  obj <- RTMB::MakeADFun(function(p) stats::integrate(function(t) exp(-p$x * t), 0, 1)$value,
    list(x = 1), silent = TRUE)
  c(obj$fn(obj$par), obj$gr(obj$par))
})
probe("custom_adjoint_bridge", "RTMB", {
  integral <- RTMB::ADjoint(
    function(x) stats::integrate(function(t) exp(-x * t), 0, 1)$value,
    function(x, y, dy) dy * ((x + 1) * exp(-x) - 1) / x^2,
    name = "gap_integral")
  obj <- RTMB::MakeADFun(function(p) integral(p$x), list(x = 1), silent = TRUE)
  c(value = obj$fn(1), analytic_value = 1 - exp(-1),
    gradient = as.numeric(obj$gr(1)), analytic_gradient = 2 * exp(-1) - 1,
    hessian = as.numeric(obj$he(1)), analytic_hessian = 2 - 5 * exp(-1))
})
for (helper in c("integrate", "uniroot")) {
  probe(paste0("public_AD_", helper), "RTMB", {
    native <- getExportedValue("RTMB", helper)
    fn <- if (helper == "integrate") function(p) {
      native(function(t) exp(-p$x * t), 0, 1)$value
    } else function(p) native(function(z) z^2 - p$x, c(0, 10), tol = 1e-10)$root
    obj <- RTMB::MakeADFun(fn, list(x = 1), silent = TRUE)
    c(value = obj$fn(1), gradient = as.numeric(obj$gr(1)), hessian = as.numeric(obj$he(1)))
  })
}
for (fixed in c(FALSE, TRUE)) {
  probe(paste0("isolated_concatenation_", if (fixed) "explicit_AD" else "base_R"), "RTMB", {
    env <- new.env(parent = baseenv())
    fn <- if (fixed) quote(function(p) sum(c(RTMB::AD(0), p$x)^2)) else
      quote(function(p) sum(c(0, p$x)^2))
    fn <- eval(fn, envir = env)
    obj <- RTMB::MakeADFun(fn, list(x = 1), silent = TRUE)
    c(value = obj$fn(1), gradient = as.numeric(obj$gr(1)), hessian = as.numeric(obj$he(1)))
  })
}
for (b in c("RTMB", "TMBad")) {
  probe("data_change_requires_retape", b, {
    d <- gap_data(0L)
    env <- list2env(d, parent = emptyenv())
    obj <- if (b == "RTMB") RTMB::MakeADFun(gap_rtmb(env), gap_parameters(d),
      map = gap_map(d), silent = TRUE) else make(b, d)
    before <- obj$fn(obj$par)
    if (b == "RTMB") env$y <- env$y + 1 else obj$env$data$y <- obj$env$data$y + 1
    unchanged <- obj$fn(obj$par)
    obj$retape()
    c(before = before, after_data_change = unchanged, after_retape = obj$fn(obj$par))
  })
}
probe("nested_tape_third_derivative", "RTMB", {
  inner <- RTMB::MakeTape(exp, 0)$jacfun()
  obj <- RTMB::MakeADFun(function(p) inner(p$x), list(x = .2), silent = TRUE)
  c(value = obj$fn(.2), gradient = as.numeric(obj$gr(.2)),
    hessian = as.numeric(obj$he(.2)), analytic_all = exp(.2))
})
for (fixed in c(FALSE, TRUE)) {
  probe(paste0("parameterized_sparse_Q_", if (fixed) "explicit_AD" else "ordinary_Matrix"), "RTMB", {
    fn <- function(p) {
      Q <- if (fixed) RTMB::AD(Matrix::Diagonal(3)) * exp(p$x) else
        Matrix::Diagonal(3, x = rep(exp(p$x), 3))
      -RTMB::dgmrf(c(.2, -.3, .5), Q = Q, log = TRUE)
    }
    obj <- RTMB::MakeADFun(fn, list(x = .2), silent = TRUE)
    c(value = obj$fn(.2), gradient = as.numeric(obj$gr(.2)),
      hessian = as.numeric(obj$he(.2)), analytic_gradient = -1.5 + .19 * exp(.2),
      analytic_hessian = .19 * exp(.2))
  })
}
for (b in backends) {
  probe("untaped_double_evaluation", b, {
    obj <- make(b, gap_data(0L))
    value <- obj$env$f(obj$par, type = "double")
    list(is_numeric = is.numeric(value), length = length(value), value = value)
  }, inspect = function(x) paste(capture.output(str(x)), collapse = " | "))
}
probe("portable_object_names", "RTMB_vs_TMB", {
  c(only_RTMB = paste(setdiff(names(objects$fixed_gaussian$RTMB), names(objects$fixed_gaussian$TMBad)), collapse = ","),
    only_TMB = paste(setdiff(names(objects$fixed_gaussian$TMBad), names(objects$fixed_gaussian$RTMB)), collapse = ","))
})

# Separate taping from warm execution. These are measurements of these kernels,
# not an assessment-scale benchmark or a claim about all R/C++ code.
for (n in c(40L, 4000L)) {
  data <- gap_data(0L, n)
  parameters <- gap_parameters(data)
  constructors <- list(RTMB_vector = function() make("RTMB", data),
    RTMB_loop = function() RTMB::MakeADFun(gap_rtmb(data, loop = TRUE), parameters,
      map = gap_map(data), silent = TRUE),
    TMBad = function() make("TMBad", data), CppAD = function() make("CppAD", data))
  reference <- make("RTMB", data)
  for (backend in names(constructors)) {
    construction <- numeric(3)
    for (repetition in seq_len(3)) {
      construction[repetition] <- system.time(obj <- constructors[[backend]]())["elapsed"]
    }
    built <- stats::median(construction)
    obj$fn(obj$par); obj$gr(obj$par)
    compare(paste0("benchmark_n_", n), backend, "nll", obj$fn(obj$par), reference$fn(reference$par))
    compare(paste0("benchmark_n_", n), backend, "gradient", obj$gr(obj$par), reference$gr(reference$par), 1e-6)
    # Changing parameters defeats same-point caching and better represents an
    # optimizer. Both points are prepared outside the timed section.
    eval_points <- list(obj$par, obj$par + rep_len(c(.01, .005, -.005, .01), length(obj$par)))
    for (method in c("fn", "gr", "report", "simulate")) {
      iterations <- if (method %in% c("fn", "gr")) {
        if (n == 40L) 5000L else 1000L
      } else if (n == 40L) 1000L else if (backend == "RTMB_loop") 5L else 200L
      elapsed <- replicate(3, system.time(for (i in seq_len(iterations)) {
        obj[[method]](eval_points[[1L + i %% 2L]])
      })["elapsed"])
      timings[[length(timings) + 1L]] <- data.frame(n, backend, method,
        construction_seconds = unname(built), iterations,
        min_construction_seconds = min(construction), max_construction_seconds = max(construction),
        median_seconds_per_call = stats::median(elapsed) / iterations,
        min_seconds_per_call = min(elapsed) / iterations,
        max_seconds_per_call = max(elapsed) / iterations)
    }
  }
}

checks <- do.call(rbind, checks); probes <- do.call(rbind, probes)
utils::write.csv(checks, file.path(out, "checks.csv"), row.names = FALSE)
utils::write.csv(probes, file.path(out, "probes.csv"), row.names = FALSE)
utils::write.csv(do.call(rbind, timings), file.path(out, "timings.csv"), row.names = FALSE)
utils::write.csv(do.call(rbind, compile_times), file.path(out, "compile-times.csv"), row.names = FALSE)
source_md5 <- tools::md5sum(file.path(source_dir, c("comparison.cpp", "models.R", "run.R")))
names(source_md5) <- basename(names(source_md5))
dput(list(generated_utc = format(Sys.time(), tz = "UTC"),
  versions = sapply(c("RTMB", "TMB", "Matrix", "RcppEigen"), function(p) as.character(packageVersion(p))),
  R = R.version.string, platform = R.version$platform, flags = flags,
  openmp_in_fixture = FALSE, alternating_benchmark_parameters = TRUE, source_md5 = source_md5),
  file = file.path(out, "provenance.R"))
capture.output(sessionInfo(), file = file.path(out, "session-info.txt"))
cat(sum(checks$pass), "of", nrow(checks), "matched comparisons passed. Results:", out, "\n")
cat("Probe errors are recorded findings; inspect probes.csv before interpreting them.\n")
if (any(!checks$pass)) stop("Matched-model differences detected; see checks.csv")
