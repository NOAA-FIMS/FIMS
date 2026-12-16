# Helper data for tests that fit or run a model ----
# Used by test-add_process.R, test-fimsfit.R, test-get_estimates.R,
# test-initialize_fims.R, test-run_modified_pars_fims.R and
# test-simulate_fims.R.
# 10 years of data_big keep the models fast. Weight at age has 1 more year,
# for the start of the year after the last model year.
data_10_years <- FIMS::data_big |>
  dplyr::filter(
    is.na(timing) |
      timing <= dplyr::if_else(type == "weight_at_age", 11, 10)
  ) |>
  FIMSFrame()
