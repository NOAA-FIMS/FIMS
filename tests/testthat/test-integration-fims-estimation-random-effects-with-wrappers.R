testthat::skip_if(
  Sys.getenv("RUN_SLOW_TESTS") != "true",
  "Skipping: RUN_SLOW_TESTS is not set to true."
)

load(testthat::test_path("fixtures", "integration_test_data.RData"))

# Set the iteration ID to 1 for accessing specific input/output list
iter_id <- 1

# Extract model input and output data for the specified iteration
om_input <- om_input_list[[iter_id]]
om_output <- om_output_list[[iter_id]]

test_that("1. estimation test with recruitment re on log_r", {
  #' @description Test that the estimation run of FIMS with recruitment random effects on log_r matches expected behavior.
  fims_data <- FIMS::FIMSFrame(data_big)

  # Clear any previous FIMS settings
  clear()

  # The initial numbers at age are set from the operating model below, so
  # they are Free.
  parameters <- setup_default_parameters(
    data = fims_data,
    initial_numbers = "Free"
  ) |>
    dplyr::mutate(
      label = dplyr::if_else(
        module_name == "Recruitment" & label == "log_devs",
        "log_r",
        label
      ),
      # The recruitment sd names its target, so it follows the rename.
      target_label = dplyr::if_else(target_label %in% "log_devs", "log_r", target_label)
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Fleet",
        fleet = "fleet1",
        label = "Fmort",
        timing = seq_along(om_output[["f"]]),
        value = om_output[["f"]]
      ),
      by = c("module_name", "fleet", "label", "timing")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Catchability",
        fleet = "survey1",
        label = "q",
        value = om_output[["survey_q"]][["survey1"]]
      ),
      by = c("module_name", "fleet", "label")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Selectivity",
        fleet = "survey1",
        label = c("inflection_point", "slope"),
        value = c(1.5, 2)
      ),
      by = c("module_name", "fleet", "label")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Recruitment",
        label = c("R0", "sd"),
        value = c(om_input[["R0"]], exp(om_input[["logR_sd"]]))
      ),
      by = c("module_name", "label")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Maturity",
        label = c("inflection_point", "slope"),
        value = c(om_input[["A50.mat"]], om_input[["slope.mat"]])
      ),
      by = c("module_name", "label")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "InitialNumbers",
        label = "init_naa",
        age = seq_along(om_output[["N.age"]][1, ]),
        value = om_output[["N.age"]][1, ]
      ),
      by = c("module_name", "label", "age")
    )
  fit_log_r <- fit_fims(
    initialize_fims(parameters = parameters, data = fims_data),
    optimize = TRUE
  )

  # make sure random effects are turned on: one deviation per recruitment year after the first
  #' @description Test that the random effects parameters are correctly set up for log_r.
  env <- fit_log_r@obj[["env"]]
  re_log_r <- env[["parList"]](par = env[["last.par.best"]])[["Recruitment.log_r"]]
  expect_length(re_log_r, get_n_years(fims_data) - 1)
  expect_equal(
    object = unique(names(env[["par"]])[env[["random"]]]),
    expected = "Recruitment.log_r"
  )
  expect_true(all(is.finite(re_log_r)))

  clear()
})

test_that("2. compare recruitment log_devs vs log_r implementations", {
  #' @description Test comparing log_r and log_devs recruitment random effects implementations.
  fims_data <- FIMS::FIMSFrame(data_big)

  # Fit log_r and log_devs with the same OM starting values
  clear()
  # The initial numbers at age are set from the operating model below, so
  # they are Free.
  parameters_log_devs <- setup_default_parameters(
    data = fims_data,
    initial_numbers = "Free"
  ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Fleet",
        fleet = "fleet1",
        label = "Fmort",
        timing = seq_along(om_output[["f"]]),
        value = om_output[["f"]]
      ),
      by = c("module_name", "fleet", "label", "timing")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Catchability",
        fleet = "survey1",
        label = "q",
        value = om_output[["survey_q"]][["survey1"]]
      ),
      by = c("module_name", "fleet", "label")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Selectivity",
        fleet = "survey1",
        label = c("inflection_point", "slope"),
        value = c(1.5, 2)
      ),
      by = c("module_name", "fleet", "label")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Recruitment",
        label = c("R0", "sd"),
        value = c(om_input[["R0"]], exp(om_input[["logR_sd"]]))
      ),
      by = c("module_name", "label")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Maturity",
        label = c("inflection_point", "slope"),
        value = c(om_input[["A50.mat"]], om_input[["slope.mat"]])
      ),
      by = c("module_name", "label")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "InitialNumbers",
        label = "init_naa",
        age = seq_along(om_output[["N.age"]][1, ]),
        value = om_output[["N.age"]][1, ]
      ),
      by = c("module_name", "label", "age")
    )

  parameters_log_r <- parameters_log_devs |>
    dplyr::mutate(
      label = dplyr::if_else(
        module_name == "Recruitment" & label == "log_devs",
        "log_r",
        label
      ),
      # The recruitment sd names its target, so it follows the rename.
      target_label = dplyr::if_else(target_label %in% "log_devs", "log_r", target_label)
    )

  fit_log_r <- fit_fims(
    initialize_fims(parameters = parameters_log_r, data = fims_data),
    optimize = TRUE
  )

  # Fit log_devs
  clear()
  fit_log_devs <- fit_fims(
    initialize_fims(parameters = parameters_log_devs, data = fims_data),
    optimize = TRUE
  )

  # Compare log_r and log_devs outputs
  #' @description Test that the `nll_components` from both `fit_log_r` and `fit_log_devs` runs are approximately equal within a tolerance of 0.001.
  # The recruitment process is named by its target, log_r or log_devs.
  expect_equal(unname(fit_log_r@report[["nll_components"]]), unname(fit_log_devs@report[["nll_components"]]), tolerance = .001)
  #' @description Test that the `expected_recruitment` from both `fit_log_r` and `fit_log_devs` runs are approximately equal within a tolerance of 0.001.
  expect_equal(fit_log_r@report[["expected_recruitment"]], fit_log_devs@report[["expected_recruitment"]], tolerance = .001)

  clear()
})

test_that("3. a correlated process on 2 selectivity parameters estimates its correlation", {
  fims_data <- FIMS::FIMSFrame(data_big)
  # Fleet1's selectivity spans the ages (inflection point 5, slope 0.8), so
  # the age compositions inform the deviations of both parameters. The
  # deviations are simulated with sds 0.5 and 0.15 and a correlation of -0.6,
  # a free value of -0.75, as -0.75 / sqrt(1 + 0.75^2) = -0.6. The sds are held at those
  # values and the correlation is estimated from 0, for 3 data sets. The test
  # checks the sign of each estimate, and how get_estimates() reports the
  # estimate of seed 1.
  sds <- c(inflection_point = 0.5, slope = 0.15)
  truth <- setup_default_parameters(data = fims_data) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Selectivity",
        fleet = "fleet1",
        label = c("inflection_point", "slope"),
        value = c(5, 0.8)
      ),
      by = c("module_name", "fleet", "label")
    ) |>
    add_process(
      cbind(inflection_point, slope) ~ 1 + (1 | year),
      module_name = "Selectivity",
      fleet = "fleet1"
    ) |>
    dplyr::mutate(
      value = dplyr::case_when(
        label == "sd" & target_label %in% names(sds) ~ sds[target_label],
        label == "cholesky_correlation" ~ -0.75,
        .default = value
      ),
      estimation_type = dplyr::if_else(
        label == "sd" & target_label %in% names(sds),
        "constant", estimation_type
      )
    )
  # 1 data set per seed. Only the convergence code and estimates are kept, so
  # 1 fit is in memory at a time.
  fits <- lapply(1:3, function(seed) {
    simulated <- withr::with_seed(seed, {
      truth |>
        dplyr::mutate(estimation_type = dplyr::if_else(
          label == "cholesky_correlation", "constant", estimation_type
        )) |>
        initialize_fims(data = fims_data) |>
        fit_fims(optimize = FALSE) |>
        simulate_fims(random_effects = "redraw")
    })
    fit <- truth |>
      dplyr::mutate(value = dplyr::if_else(
        label == "cholesky_correlation", 0, value
      )) |>
      # Estimated yearly Fmort pull the ML correlation estimate toward +1.
      dplyr::mutate(estimation_type = dplyr::if_else(
        label == "Fmort", "constant", estimation_type
      )) |>
      initialize_fims(data = FIMSFrame(simulated[[1]][["data"]])) |>
      fit_fims(optimize = TRUE)
    list(
      convergence = get_opt(fit)[["convergence"]],
      estimates = get_estimates(fit)
    )
  })
  convergence <- vapply(fits, function(fit) fit[["convergence"]], numeric(1))
  correlations <- vapply(fits, function(fit) {
    dplyr::filter(
      fit[["estimates"]], label == "inflection_point:slope_correlation"
    )[["estimated"]]
  }, numeric(1))
  free_row <- dplyr::filter(
    fits[[1]][["estimates"]],
    label == "inflection_point:slope_cholesky_correlation"
  )
  correlation_row <- dplyr::filter(
    fits[[1]][["estimates"]], label == "inflection_point:slope_correlation"
  )
  free_value <- free_row[["estimated"]]

  #' @description Test that the fits with a correlated process on 2 selectivity parameters converge for the 3 data sets.
  expect_equal(object = convergence, expected = rep(0, 3))
  #' @description Test that get_estimates() lists the estimated free value of the correlation with a finite standard error.
  expect_equal(object = nrow(free_row), expected = 1)
  expect_true(is.finite(free_row[["uncertainty"]]))
  #' @description Test that get_estimates() reports the correlation x / sqrt(1 + x^2) of the free value x, with the delta-method standard error se(x) / (1 + x^2)^1.5.
  expect_equal(
    object = c(correlation_row[["estimated"]], correlation_row[["uncertainty"]]),
    expected = c(
      free_value / sqrt(1 + free_value^2),
      free_row[["uncertainty"]] / (1 + free_value^2)^1.5
    ),
    tolerance = 1e-8
  )
  #' @description Test that each of the 3 estimated correlations has the sign of the -0.6 the deviations were simulated with.
  expect_lt(object = max(correlations), expected = 0)
  #' @description Test that none of the 3 estimated correlations went to -1.
  expect_gt(object = min(correlations), expected = -0.95)

  clear()
})
