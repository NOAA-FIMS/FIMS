test_that("prior initialization accepts scalar and annual hyperparameters", {
  on.exit(clear())
  fleet <- methods::new(Fleet)
  fleet$log_Fmort[] <- rep(log(0.2), 4)
  for (family in list(stats::gaussian(), lognormal())) {
    prior <- initialize_prior_distribution(
      fleet, "log_Fmort", family,
      mean = c(1, 1, 2, 2), sd = 0.5
    )
    expect_equal(vapply(0:3, function(i) prior$expected_values$get(i)$value, numeric(1)), c(1, 1, 2, 2))
    expect_equal(prior$log_sd$get(0)$value, log(0.5))
    expect_length(prior$expected_values, 4)
    prior <- initialize_prior_distribution(fleet, "log_Fmort", family)
    expect_length(prior$expected_values, 1)
  }
  expect_error(initialize_prior_distribution(fleet, "log_Fmort", mean = 1:2), "length 1 or 4")
  expect_error(initialize_prior_distribution(fleet, "log_Fmort", sd = 0), "positive")
  expect_error(initialize_prior_distribution(fleet, "log_Fmort", mean = NA_real_), "finite")
  expect_error(initialize_prior_distribution(fleet, "log_Fmort", sd = Inf), "finite")
  expect_error(initialize_prior_distribution(fleet, "missing"), "VariableVector")
  expect_error(initialize_prior_distribution(fleet, "log_Fmort", family = poisson()), "family")
})

# A distribution-only objective verifies Rcpp registration and model wiring.
test_that("annual priors reach the FIMS objective through Rcpp", {
  on.exit(clear())
  for (family in list(stats::gaussian(), lognormal())) {
    clear()
    selectivity <- methods::new(LogisticSelectivity)
    selectivity$slope[] <- c(1, 2, 4)
    selectivity$slope$set_estimation_types("fixed_effects")
    prior <- initialize_prior_distribution(
      selectivity, "slope",
      family = family, mean = c(0, 1, 3), sd = 2
    )
    CreateTMBModel()
    obj <- TMB::MakeADFun(
      data = list(), parameters = list(p = get_fixed(), re = get_random()),
      DLL = "FIMS", silent = TRUE
    )
    expected <- if (family$family == "gaussian") {
      -sum(dnorm(c(1, 2, 4), c(0, 1, 3), 2, log = TRUE))
    } else {
      -sum(dlnorm(c(1, 2, 4), c(0, 1, 3), 2, log = TRUE))
    }
    expect_equal(obj$fn(), expected)
    expect_equal(sum(obj$report()$nll_components), expected)
    TMB::FreeADFun(obj)
  }
  clear()
})

# Output finalization expands scalar means for reporting. Initial values must
# remain equivalent so rebuilding the model preserves the configured prior.
test_that("output finalization preserves scalar prior means", {
  on.exit(clear())
  for (family in list(stats::gaussian(), lognormal())) {
    clear()
    data <- FIMSFrame(data_big)
    parameters <- suppressMessages(setup_default_parameters(data))
    input <- initialize_fims(parameters, data)
    selectivity <- methods::new(LogisticSelectivity)
    selectivity$slope[] <- c(1, 2, 4)
    prior <- initialize_prior_distribution(
      selectivity, "slope",
      family = family, mean = 2, sd = 0.5
    )
    CreateTMBModel()
    output <- input$model$get_output()
    expect_type(output, "character")
    expect_equal(
      vapply(0:2, function(i) prior$expected_values$get(i)$value, numeric(1)),
      rep(2, 3)
    )
    expect_equal(
      vapply(0:2, function(i) prior$log_sd$get(i)$value, numeric(1)),
      rep(log(0.5), 3)
    )
    CreateTMBModel()
    obj <- TMB::MakeADFun(
      data = list(), parameters = list(p = get_fixed(), re = get_random()),
      DLL = "FIMS", silent = TRUE
    )
    expected <- if (family$family == "gaussian") {
      -sum(dnorm(c(1, 2, 4), 2, 0.5, log = TRUE))
    } else {
      -sum(dlnorm(c(1, 2, 4), 2, 0.5, log = TRUE))
    }
    # Priors are reported before process and data components.
    expect_equal(unname(obj$report()$nll_components[1]), expected)
    TMB::FreeADFun(obj)
  }
})

# A likelihood-free fit has a known optimum and curvature. This checks that
# each annual hyperparameter controls the corresponding estimated target.
test_that("annual prior fits recover analytical modes and curvature", {
  on.exit(clear())
  mean <- c(0.8, 1.2, 2.4)
  sd <- c(0.3, 0.4, 0.5)
  for (family in list(stats::gaussian(), lognormal())) {
    clear()
    selectivity <- methods::new(LogisticSelectivity)
    selectivity$slope[] <- c(1, 2, 4)
    selectivity$slope$set_estimation_types("fixed_effects")
    prior <- initialize_prior_distribution(
      selectivity, "slope",
      family = family, mean = mean, sd = sd
    )
    CreateTMBModel()
    obj <- TMB::MakeADFun(
      data = list(), parameters = list(p = get_fixed(), re = get_random()),
      DLL = "FIMS", silent = TRUE
    )
    fit <- stats::nlminb(obj$par, obj$fn, obj$gr, lower = 0.01)
    mode <- if (family$family == "gaussian") mean else exp(mean - sd^2)
    curvature <- if (family$family == "gaussian") 1 / sd^2 else 1 / (sd * mode)^2
    expect_equal(fit$convergence, 0L)
    expect_equal(unname(fit$par), mode, tolerance = 1e-6)
    expect_lt(max(abs(obj$gr(fit$par))), 1e-5)
    expect_equal(
      unname(stats::optimHess(fit$par, obj$fn, obj$gr)),
      diag(curvature),
      tolerance = 1e-5
    )
    TMB::FreeADFun(obj)
  }
})
