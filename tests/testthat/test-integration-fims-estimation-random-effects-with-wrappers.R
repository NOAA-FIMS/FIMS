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

  parameters <- setup_default_parameters(data = fims_data) |>
    dplyr::mutate(
      label = dplyr::if_else(
        module_name == "Recruitment" & label == "log_devs",
        "log_r",
        label
      )
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Fleet",
        fleet = "fleet1",
        label = "log_Fmort",
        timing = seq_along(om_output[["f"]]),
        value = log(om_output[["f"]])
      ),
      by = c("module_name", "fleet", "label", "timing")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Fleet",
        fleet = "survey1",
        label = "log_q",
        value = log(om_output[["survey_q"]][["survey1"]])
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
        label = c("log_rzero", "log_sd"),
        value = c(log(om_input[["R0"]]), om_input[["logR_sd"]])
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
        module_name = "Population",
        label = "log_init_naa",
        age = seq_along(om_output[["N.age"]][1, ]),
        value = log(om_output[["N.age"]][1, ])
      ),
      by = c("module_name", "label", "age")
    )
  fit_log_r <- fit_fims(
    initialize_fims(parameters = parameters, data = fims_data),
    optimize = TRUE
  )

  # make sure random effects are turned on: one deviation per recruitment year after the first
  #' @description Test that the random effects parameters are correctly set up for log_r.
  re_log_r <- fit_log_r@obj[["env"]][["parameters"]][["re"]]
  expect_length(re_log_r, get_n_years(fims_data) - 1)
  expect_true(all(is.finite(re_log_r)))

  clear()
})

test_that("2. compare recruitment log_devs vs log_r implementations", {
  #' @description Test comparing log_r and log_devs recruitment random effects implementations.
  fims_data <- FIMS::FIMSFrame(data_big)

  # Fit log_r and log_devs with the same OM starting values
  clear()
  parameters_log_devs <- setup_default_parameters(data = fims_data) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Fleet",
        fleet = "fleet1",
        label = "log_Fmort",
        timing = seq_along(om_output[["f"]]),
        value = log(om_output[["f"]])
      ),
      by = c("module_name", "fleet", "label", "timing")
    ) |>
    dplyr::rows_update(
      y = tibble::tibble(
        module_name = "Fleet",
        fleet = "survey1",
        label = "log_q",
        value = log(om_output[["survey_q"]][["survey1"]])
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
        label = c("log_rzero", "log_sd"),
        value = c(log(om_input[["R0"]]), om_input[["logR_sd"]])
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
        module_name = "Population",
        label = "log_init_naa",
        age = seq_along(om_output[["N.age"]][1, ]),
        value = log(om_output[["N.age"]][1, ])
      ),
      by = c("module_name", "label", "age")
    )

  parameters_log_r <- parameters_log_devs |>
    dplyr::mutate(
      label = dplyr::if_else(
        module_name == "Recruitment" & label == "log_devs",
        "log_r",
        label
      )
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
  expect_equal(fit_log_r@report[["nll_components"]], fit_log_devs@report[["nll_components"]], tolerance = .001)
  #' @description Test that the `expected_recruitment` from both `fit_log_r` and `fit_log_devs` runs are approximately equal within a tolerance of 0.001.
  expect_equal(fit_log_r@report[["expected_recruitment"]], fit_log_devs@report[["expected_recruitment"]], tolerance = .001)
  #' @description Test that the `time_optimization` from `fit_log_r` is within 10% of that from `fit_log_devs`.
  expect_lte(fit_log_r@run_time[["time_optimization"]], 1.1 * fit_log_devs@run_time[["time_optimization"]])
  #' @description Test that the `time_sdreport` from `fit_log_r` is within 10% of that from `fit_log_devs`.
  expect_lte(fit_log_r@run_time[["time_sdreport"]], 1.1 * fit_log_devs@run_time[["time_sdreport"]])

  clear()
})
