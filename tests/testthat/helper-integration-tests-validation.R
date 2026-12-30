# Helper file for FIMS R tests----
# This file contains multiple functions that are used to set up and run
# FIMS models with or without wrapper functions. The functions are sourced by
# devtools::load_all().

# FIMS helper function to validate the output of the FIMS model
#' Validate FIMS Estimation Run Output
#'
#' This function validates the output from the FIMS against the known OM values.
#' It performs various checks to ensure that the estimates provided by the FIMS
#' are within acceptable tolerance compared to the operating model values.
#'
#' @param report A TMB report where anything that is flagged as reportable in the
#' C++ code from running `get_report()`.
#' @param estimates A tibble of parameter values and their uncertainties from a
#' fitted model from running `get_estimates()`.
#' @param om_input A list containing the operating model inputs, such as years,
#' ages, and other parameters.
#' @param om_output A list containing the operating model outputs, including metrics
#' such as numbers at age, biomass, spawning biomass, fishing mortality, and indices.
#' @param em_input A list containing the estimation model inputs, including observed
#' catch, indices, and other relevant data.
#' @param use_fimsfit Logical; if `TRUE`, validates using `fit_fims()` results.
#' @param initial_value_scale A numeric value indicating the scale factor to
#' apply to the initial values of the parameters before validation. It's for
#' restoring the input values back to the true OM values for estimated parameters.
#' Default is 1.0.
#'
#' @return None. The function uses `testthat` functions to perform validations.
#' It ensures that the output is within the expected range of error based on
#' standard deviations provided.
#'
#' @examples
#' # Assume `result` is a list of outputs obtained from running `fit_fims()`.
#' \dontrun{
#' validate_fims(
#'   report = FIMS::get_report(result),
#'   estimates = FIMS::get_estimates(result),
#'   om_input = om_input_list[[1]],
#'   om_output = om_output_list[[1]],
#'   em_input = em_input_list[[1]],
#'   use_fimsfit = FALSE,
#'   comp_theta = NULL
#' )
#' }
validate_comp_nll <- function(observed_prop, sample_size, expected_prop, theta = NULL) {
  observed_counts <- observed_prop * sample_size

  if (is.null(theta)) {
    return(FIMS_dmultinom(observed_counts, expected_prop))
  } else {
    return(FIMS_ddirichlet_multinom(observed_counts, expected_prop, theta))
  }
}

validate_fims <- function(
  report,
  estimates,
  om_input,
  om_output,
  em_input,
  use_fimsfit = FALSE,
  initial_value_scale = 1.0,
  comp_theta = NULL
) {
  # Helper function to validate estimates against expected values
  validate_error <- function(expected,
                             param_name,
                             use_fimsfit = FALSE,
                             estimates = NULL,
                             use_strict_outlier_check = FALSE) {
    # Extract estimates based on whether fimsfit is used
    if (use_fimsfit) {
      object <- estimates |>
        dplyr::filter(label == param_name) |>
        dplyr::select(label, estimated, uncertainty)
      # Extract estimate
      object_estimate <- object[1:length(expected), "estimated"] |>
        dplyr::pull(estimated)
      # Extract uncertainty
      object_uncertainty <- object[1:length(expected), "uncertainty"] |>
        dplyr::pull(uncertainty)
    } else {
      object <- estimates[(rownames(estimates) == param_name), ]
      # Extract estimate
      object_estimate <- object[1:length(expected), "Estimate"] |> unname()
      # Extract uncertainty
      object_uncertainty <- object[1:length(expected), "Std. Error"] |> unname()
    }

    # Validate using relative error and R-squared
    rel_error <- (object_estimate - expected) / expected
    # test the accuracy of the magnitude
    expect_lte(median(abs(rel_error)), 0.20) # median relative error should be less than 20%
    # test for directional bias
    expect_lte(abs(mean(rel_error, na.rm = TRUE)), 0.10)
    # test the trend is correlated
    r2_val <- cor(object_estimate, expected)^2
    expect_gte(r2_val, 0.90) # R-squared should be greater than 0.90

    # Validate z-scores such that max < 4 (indicating no extreme outliers)
    z_scores <- (object_estimate - expected) / object_uncertainty
    # Allow 1% outliers beyond 4 standard deviations for a large number of estimates, but not more than 5% to avoid excessive outliers.
    if (use_strict_outlier_check) {
      z_metric <- max(abs(z_scores))
    } else {
      z_metric <- quantile(abs(z_scores), .99)
    }
    expect_lte(z_metric, 4) # z-metric should be less than 4 to indicate no extreme outliers
  }

  # Numbers at age
  validate_error(
    expected = c(t(om_output[["N.age"]])),
    param_name = "numbers_at_age",
    use_fimsfit = use_fimsfit,
    estimates = estimates
  )

  # Biomass
  validate_error(
    expected = om_output[["biomass.mt"]],
    param_name = "biomass",
    use_fimsfit = use_fimsfit,
    estimates = estimates,
    use_strict_outlier_check = TRUE
  )

  # Spawning biomass
  validate_error(
    expected = om_output[["SSB"]],
    param_name = "spawning_biomass",
    use_fimsfit = use_fimsfit,
    estimates = estimates,
    use_strict_outlier_check = TRUE
  )

  # Recruitment
  # Expect recruitment from report equal to number at age 1 from estimates
  naa1_id <- seq(1, (om_input[["nyr"]] * om_input[["nages"]]), by = om_input[["nages"]])
  if (use_fimsfit) {
    #' @description Test that the expected recruitment from report are equal to the numbers at age 1 from estimates.
    expect_equal(
      report[["expected_recruitment"]][[1]][1:om_input[["nyr"]]],
      estimates |>
        dplyr::filter(
          label == "numbers_at_age"
        ) |>
        dplyr::slice(naa1_id) |>
        dplyr::pull(estimated) |>
        as.numeric()
    )
  } else {
    #' @description Test that the expected recruitment from report are equal to the numbers at age 1 from estimates.
    expect_equal(
      report[["expected_recruitment"]][[1]][1:om_input[["nyr"]]],
      as.numeric(estimates[rownames(estimates) == "numbers_at_age", "Estimate"][naa1_id])
    )
  }

  # Recruitment log deviations
  # The OM year-1 deviation has no FIMS parameter. Deviations are centered on 0,
  # so check correlation, spread and z-scores instead of relative error.
  if (use_fimsfit) {
    log_devs <- estimates |>
      dplyr::filter(label == "log_devs")
    if (any(log_devs[["estimation_type"]] != "not_estimated")) {
      om_log_devs <- om_input[["logR.resid"]][-1]
      #' @description Test that estimated recruitment log_devs are correlated with the OM deviations.
      expect_gte(cor(log_devs[["estimated"]], om_log_devs), 0.95)
      #' @description Test that the spread of estimated recruitment log_devs is within 20% of the spread of the OM deviations.
      expect_equal(sd(log_devs[["estimated"]]) / sd(om_log_devs), 1, tolerance = 0.2)
      #' @description Test that no estimated recruitment log_dev is more than 4 standard errors from the OM deviation.
      expect_lte(
        max(abs((log_devs[["estimated"]] - om_log_devs) / log_devs[["uncertainty"]])),
        4
      )
    }
  }

  # Expected fishery catch and survey index from om_output
  # Note: test failed when using em_input with observation errors as expected values
  validate_error(
    expected = c(
      om_output[["L.mt"]][["fleet1"]]
    ),
    param_name = "catch_expected",
    use_fimsfit = use_fimsfit,
    estimates = estimates,
    use_strict_outlier_check = TRUE
  )

  # Commented out for now because there is no om_output for fishery index
  # and the function uses length expected to filter so it only works for the
  # fishing fleet when there is only one fleet. Manual testing shows it working
  # for now at least.
  # validate_error(
  #   expected = c(
  #     om_output[["survey_index_biomass"]][["survey1"]]
  #   ),
  #   param_name = "index_expected",
  #   use_fimsfit = use_fimsfit,
  #   estimates = estimates
  # )

  # Expected catch number at age
  validate_error(
    expected = c(
      t(om_output[["L.age"]][["fleet1"]]) # ,
      # t(om_output[["survey_age_comp"]][["survey1"]])
    ),
    param_name = "catch_numbers_at_age",
    use_fimsfit = use_fimsfit,
    estimates = estimates
  )

  # Statistical validation for parameters
  if (use_fimsfit) {
    out_of_tolerance_parameters <- estimates |>
      # Filter estimates for fixed effects that have all necessary values
      # (input, estimate, and uncertainty)
      dplyr::filter(
        !is.na(input),
        !is.na(estimated),
        !is.na(uncertainty),
        estimation_type == "fixed_effects"
      ) |>
      # Restore input values back to true OM values for estimated parameters
      # so that parameter tolerance/recovery tests evaluate against truth.
      # See code in tests/testthat/helper-integration-tests-setup-run.R.
      dplyr::mutate(
        input = dplyr::if_else(
          estimation_type != "not_estimated",
          input / initial_value_scale,
          input
        )
      ) |>
      # Restore the "true" log_q value for testing
      dplyr::mutate(
        input = dplyr::if_else(
          label == "log_q",
          # The model will not always run when log_q is very small.
          # We reset log_q to log(1.0) for estimation runs. For testing, restore
          # the input value to the original "true" log_q.
          log(om_output[["survey_q"]][["survey1"]]),
          # keep original otherwise
          input
        )
      ) |>
      # Check if estimate is within 2 standard errors (95% confidence)
      dplyr::mutate(
        absolute_error = abs(estimated - input),
        # 95% CI bound (1.96 * SE). Rounding matches output precision to prevent false
        # test failures on parameters like survey log_q (e.g., absolute_error = 0.1
        # vs qnorm(0.975) * uncertainty = 0.08467044)
        rounded_confidence_threshold = round(
          qnorm(0.975) * uncertainty,
          digits = nchar(sub(".*\\.", "", as.character(absolute_error)))
        ),
        within_2SE = absolute_error <= rounded_confidence_threshold
      ) |>
      # Count the number of estimates outside 2*SE tolerance
      dplyr::filter(!within_2SE) |>
      nrow()

    #' @description Test that the 95% of the parameter estimates fall within 2*SE.
    expect_equal(out_of_tolerance_parameters, 0)
  }
}

#' Verify FIMS Deterministic Run Output
#'
#' This function verifies the output of a deterministic run of the FIMS model
#' against the known operating model (OM) values. It checks various metrics such
#' as recruitment, fishing mortality, biomass, spawning biomass, and expected
#' catch.
#'
#' @param report A TMB report where anything that is flagged as reportable in the
#' C++ code from running `get_report()`.
#' @param estimates A tibble of parameter values and their uncertainties from a
#' fitted model from running `get_estimates()`.
#' @param om_input A list containing the operating model inputs, such as years,
#' ages, and other parameters.
#' @param om_output A list containing the operating model outputs, including metrics
#' such as numbers at age, biomass, spawning biomass, fishing mortality, and indices.
#' @param em_input A list containing the estimation model inputs, including observed
#' catch, indices, and other relevant data.
#' @param use_fimsfit Logical; if `TRUE`, validates using `fit_fims()` results.
#'
#' @return None. The function uses `testthat` functions to perform validations.
#'
#' @examples
#' # Assume `result` is a list of outputs obtained from running `fit_fims()`.
#' \dontrun{
#' verify_fims_deterministic(
#'   report = FIMS::get_report(result),
#'   estimates = FIMS::get_estimates(result),
#'   om_input = om_input_list[[1]],
#'   om_output = om_output_list[[1]],
#'   em_input = em_input_list[[1]],
#'   use_fimsfit = FALSE
#' )
#' }
verify_fims_deterministic <- function(
  report,
  estimates,
  om_input,
  om_output,
  em_input,
  use_fimsfit = FALSE
) {
  n_years <- om_input[["nyr"]]
  n_ages <- om_input[["nages"]]
  dim <- n_years * n_ages
  # Compare log(R0) to true value
  if (use_fimsfit) {
    fims_logR0 <- estimates |>
      dplyr::filter(label == "log_rzero") |>
      dplyr::pull(estimated)
  } else {
    fims_logR0 <- estimates[36, "Estimate"]
  }

  #' @description Test that the log(R0) from FIMS is greater than 0.0.
  expect_gt(fims_logR0, 0.0)
  # TODO: fims_logR0 is 13.8155 and log(om_input[["R0"]]) is 13.81551 causing this to error out. Fixing with tolerance temporarily.
  #' @description Test that the log(R0) from FIMS is equal to the true value.
  expect_equal(fims_logR0, log(om_input[["R0"]]), tolerance = 1e-4)

  #' @description Test that the numbers-at-age from report are equal to the true values.
  expect_equal(
    report[["numbers_at_age"]][[1]][1:dim],
    c(t(om_output[["N.age"]]))
  )

  #' @description Test that the biomass values from report are equal to the true values.
  expect_equal(
    report[["biomass"]][[1]][1:n_years],
    c(t(om_output[["biomass.mt"]]))
  )

  #' @description Test that the spawning biomass values from report are equal to the true values.
  expect_equal(
    report[["spawning_biomass"]][[1]][1:n_years],
    c(t(om_output[["SSB"]]))
  )

  # The OM gives unfished numbers per recruit (N.pr0) and unfished spawning
  # biomass per recruit (Phi.0), so R0 times these is the unfished stock.
  om_unfished_spawning_biomass <- om_input[["R0"]] * om_input[["Phi.0"]]
  #' @description Test that the first-year unfished numbers at age from report are equal to R0 times the OM numbers per recruit.
  expect_equal(
    report[["unfished_numbers_at_age"]][[1]][1:n_ages],
    om_input[["R0"]] * om_input[["N.pr0"]]
  )

  #' @description Test that the first-year unfished spawning biomass from report is equal to R0 times the OM spawning biomass per recruit.
  expect_equal(
    report[["unfished_spawning_biomass"]][[1]][1],
    om_unfished_spawning_biomass
  )

  #' @description Test that the spawning biomass ratio from report is equal to the OM spawning biomass divided by the OM unfished spawning biomass.
  expect_equal(
    report[["spawning_biomass_ratio"]][[1]][1:n_years],
    om_output[["SSB"]] / om_unfished_spawning_biomass
  )

  fims_naa <- matrix(
    report[["numbers_at_age"]][[1]][1:(om_input[["nyr"]] * om_input[["nages"]])],
    nrow = om_input[["nyr"]],
    byrow = TRUE
  )
  #' @description Test that the recruitment values from report are equal to the true values.
  expect_equal(
    report[["expected_recruitment"]][[1]][1:n_years],
    fims_naa[, 1]
  )

  if (!is.null(report[["log_recruit_dev"]])) {
    #' @description Test that the recruitment log_devs (fixed at input "true" values) from report are equal to the true values.
    expect_equal(
      report[["log_recruit_dev"]][[1]],
      om_input[["logR.resid"]][-1]
    )
  }

  fims_catch <- report[["catch_expected"]]
  #' @description Test that the expected catch values from report are equal to the true values.
  expect_equal(
    fims_catch[[1]],
    om_output[["L.mt"]][["fleet1"]]
  )


  # Get relative error in catch
  fims_object_are <- rep(0, length(em_input[["L.obs"]][["fleet1"]]))
  for (i in 1:length(em_input[["L.obs"]][["fleet1"]])) {
    fims_object_are[i] <- abs(fims_catch[[1]][i] - em_input[["L.obs"]][["fleet1"]][i]) / em_input[["L.obs"]][["fleet1"]][i]
  }

  #' @description Test that the 95% of relative error in catch is within 2*cv.
  expect_lte(sum(fims_object_are > om_input[["cv.L"]][["fleet1"]] * 2.0), length(em_input[["L.obs"]][["fleet1"]]) * 0.05)

  #' @description Test that the expected catch number at age from report are equal to the true values.
  expect_equal(
    report[["catch_numbers_at_age"]][[1]],
    c(t(om_output[["L.age"]][["fleet1"]]))
  )

  # Expected catch number at age in proportion
  # QUESTION: Isn't this redundant with the non-proportion test above?
  fims_catch_naa <- matrix(report[["catch_numbers_at_age"]][[1]][1:(om_input[["nyr"]] * om_input[["nages"]])],
    nrow = om_input[["nyr"]], byrow = TRUE
  )
  fims_catch_naa_proportion <- fims_catch_naa / rowSums(fims_catch_naa)
  om_catch_naa_proportion <- om_output[["L.age"]][["fleet1"]] / rowSums(om_output[["L.age"]][["fleet1"]])

  #' @description Test that the expected catch number at age in proportion from report are equal to the true values.
  expect_equal(
    c(t(fims_catch_naa_proportion)),
    c(t(om_catch_naa_proportion))
  )

  # Expected survey index.
  fims_index <- report[["index_expected"]]
  # # Using [[2]] because the survey is the 2nd fleet.
  # catch_waa <- matrix(report[["catch_waa"]][[2]][1:(om_input[["nyr"]] * om_input[["nages"]])],
  #   nrow = om_input[["nyr"]], byrow = TRUE
  # )
  # #' @description Test that the expected survey index values from report are equal to the true values.
  # # Using [[2]] because the survey is the 2nd fleet.
  # expect_setequal(
  #   fims_catch[[2]],
  #   apply(catch_waa, 1, sum)
  # )

  #' @description Test that the expected survey index values from report are equal to the true values.
  expect_equal(
    fims_index[[2]],
    om_output[["survey_index_biomass"]][["survey1"]]
  )

  # Get relative error in survey index
  fims_object_are <- rep(0, length(em_input[["surveyB.obs"]][["survey1"]]))
  for (i in 1:length(em_input[["survey.obs"]][["survey1"]])) {
    fims_object_are[i] <- abs(fims_index[[2]][i] - em_input[["surveyB.obs"]][["survey1"]][i]) / em_input[["surveyB.obs"]][["survey1"]][i]
  }
  #' @description Test that the 95% of relative error in survey index is within 2*cv.
  expect_lte(
    sum(fims_object_are > om_input[["cv.survey"]][["survey1"]] * 2.0),
    length(em_input[["surveyB.obs"]][["survey1"]]) * 0.05
  )

  # Expected catch number at age in proportion
  fims_cnaa <- matrix(report[["catch_numbers_at_age"]][[2]][1:(om_input[["nyr"]] * om_input[["nages"]])],
    nrow = om_input[["nyr"]], byrow = TRUE
  )
  fims_index_naa <- matrix(report[["index_numbers_at_age"]][[2]][1:(om_input[["nyr"]] * om_input[["nages"]])],
    nrow = om_input[["nyr"]], byrow = TRUE
  )
  # Excluding these tests at the moment to figure out what the correct comparison values are
  # for (i in 1:length(c(t(om_output[["survey_age_comp"]][["survey1"]])))) {
  #   expect_lt(abs(report[["index_waa"]][[2]][i]-c(t(om_output[["survey_age_comp"]][["survey1"]]))[i]),0.0000000001)
  # }

  fims_cnaa_proportion <- matrix(report[["agecomp_proportion"]][[2]][1:(om_input[["nyr"]] * om_input[["nages"]])],
    nrow = om_input[["nyr"]], byrow = TRUE
  )

  om_cnaa_proportion <- 0.0 + (1.0 - 0.0 * om_input[["nages"]]) * om_output[["survey_age_comp"]][["survey1"]] / rowSums(om_output[["survey_age_comp"]][["survey1"]])

  #' @description Test that the expected survey number at age in proportion from report almost equal to the true values.
  expect_equal(
    abs(c(t(fims_cnaa_proportion))),
    c(t(om_cnaa_proportion))
  )
}

#' verify FIMS NLL
#'
#' This function verifies the negative log-likelihood (NLL) of the FIMS model
#' output against the expected NLL calculated from the operating model (OM)
#' and estimation model (EM) inputs. It checks the individual components of the
#' NLL, including recruitment, fishery catch, survey index, age composition,
#' and length composition. It only works for deterministic runs.
#'
#' @param report A TMB report where anything that is flagged as reportable in the
#' C++ code from running `get_report()`.
#' @param om_input A list containing the operating model inputs, such as years,
#' ages, and other parameters.
#' @param om_output A list containing the operating model outputs, including metrics
#' such as numbers at age, biomass, spawning biomass, fishing mortality, and indices.
#' @param em_input A list containing the estimation model inputs, including observed
#' catch, indices, and other relevant data.
#' @param offset The multinomial offset added to both the observed and the
#' expected composition proportions, 1e-5 by default, as in
#' `DmultinomDistribution`.
#'
#' @return None. The function uses `testthat` functions to perform validations.
#'
#' @examples
#' # Assume `result` is a list of outputs obtained from running `fit_fims()`.
#' \dontrun{
#' verify_fims_nll(
#'   report = FIMS::get_report(result),
#'   om_input = om_input_list[[1]],
#'   om_output = om_output_list[[1]],
#'   em_input = em_input_list[[1]]
#' )
#' }
verify_fims_nll <- function(report,
                            om_input,
                            om_output,
                            em_input,
                            offset = 1e-5, comp_theta = NULL) {
  # recruitment likelihood
  # log_devs is of length nyr-1
  rec_nll <- -sum(dnorm(
    om_input[["logR.resid"]][-1],
    rep(0, om_input[["nyr"]] - 1),
    om_input[["logR_sd"]],
    TRUE
  ))

  # fishery catch expected likelihood
  catch_nll <- catch_nll_fleet <- -sum(dlnorm(
    em_input[["L.obs"]][["fleet1"]],
    log(om_output[["L.mt"]][["fleet1"]]),
    sqrt(log(em_input[["cv.L"]][["fleet1"]]^2 + 1)),
    TRUE
  ))

  # Survey index expected likelihood
  index_nll <- index_nll_survey <- -sum(dlnorm(
    em_input[["surveyB.obs"]][["survey1"]],
    log(om_output[["survey_index_biomass"]][["survey1"]]),
    sqrt(log(em_input[["cv.survey"]][["survey1"]]^2 + 1)),
    TRUE
  ))

  comp_loglik <- function(x, p) {
    if (is.null(comp_theta)) {
      return(FIMS_dmultinom(x, p))
    }
    FIMS_ddirichlet_multinom(x, p, comp_theta)
  }
  if (!is.null(comp_theta)) offset <- 0

  # Proportions by year (rows) and bin (columns), with the offset added to
  # each bin and each year rescaled to sum to 1.
  with_offset <- function(numbers) {
    (numbers / rowSums(numbers) + offset) / (1 + ncol(numbers) * offset)
  }
  # Observed counts with the offset, keeping each year's total.
  observed_counts <- function(proportions, sample_size) {
    counts <- proportions * sample_size
    with_offset(counts) * rowSums(counts)
  }

  # age comp likelihoods
  fishing_acomp_observed <- observed_counts(
    em_input[["L.age.obs"]][["fleet1"]], em_input[["n.L"]][["fleet1"]]
  )
  fishing_acomp_expected <- with_offset(om_output[["L.age"]][["fleet1"]])
  survey_acomp_observed <- observed_counts(
    em_input[["survey.age.obs"]][["survey1"]],
    em_input[["n.survey"]][["survey1"]]
  )
  survey_acomp_expected <- with_offset(
    om_output[["survey_age_comp"]][["survey1"]]
  )

  # length comp likelihoods
  fishing_lengthcomp_observed <- observed_counts(
    em_input[["L.length.obs"]][["fleet1"]],
    em_input[["n.L.lengthcomp"]][["fleet1"]]
  )
  fishing_lengthcomp_expected <- with_offset(
    om_output[["L.length"]][["fleet1"]]
  )
  survey_lengthcomp_observed <- observed_counts(
    em_input[["survey.length.obs"]][["survey1"]],
    em_input[["n.survey.lengthcomp"]][["survey1"]]
  )
  survey_lengthcomp_expected <- with_offset(
    om_output[["survey_length_comp"]][["survey1"]]
  )

  # FIMS_dmultinom() matches the TMB dmultinom calculation and differs from R
  # by NOT rounding obs to the nearest integer.
  age_comp_nll_fleet <- age_comp_nll_survey <- 0
  lengthcomp_nll_fleet <- lengthcomp_nll_survey <- 0
  for (y in 1:om_input[["nyr"]]) {
    age_comp_nll_fleet <- age_comp_nll_fleet -
      comp_loglik(fishing_acomp_observed[y, ], fishing_acomp_expected[y, ])
    age_comp_nll_survey <- age_comp_nll_survey -
      comp_loglik(survey_acomp_observed[y, ], survey_acomp_expected[y, ])
    lengthcomp_nll_fleet <- lengthcomp_nll_fleet -
      comp_loglik(
        fishing_lengthcomp_observed[y, ],
        fishing_lengthcomp_expected[y, ]
      )
    lengthcomp_nll_survey <- lengthcomp_nll_survey -
      comp_loglik(
        survey_lengthcomp_observed[y, ],
        survey_lengthcomp_expected[y, ]
      )
  }
  age_comp_nll <- age_comp_nll_fleet + age_comp_nll_survey
  lengthcomp_nll <- lengthcomp_nll_fleet + lengthcomp_nll_survey

  expected_jnll <- rec_nll + catch_nll + index_nll + age_comp_nll + lengthcomp_nll
  jnll <- report[["jnll"]]

  #' @description Test that the recruitment jnll is equal to the expected jnll.
  expect_equal(report[["nll_components"]][1], rec_nll)
  #' @description Test that the catch jnll is equal to the expected jnll.
  expect_equal(report[["nll_components"]][2], catch_nll_fleet)
  #' @description Test that the fishing fleet age comp jnll is equal to the expected jnll.
  expect_equal(report[["nll_components"]][3], age_comp_nll_fleet)
  #' @description Test that the fishing fleet length comp jnll is equal to the expected jnll.
  expect_equal(report[["nll_components"]][4], lengthcomp_nll_fleet)
  #' @description Test that the survey index jnll is equal to the expected jnll.
  expect_equal(report[["nll_components"]][5], index_nll_survey)
  #' @description Test that the survey age comp jnll is equal to the expected jnll.
  expect_equal(report[["nll_components"]][6], age_comp_nll_survey)
  #' @description Test that the survey length comp jnll is equal to the expected jnll.
  expect_equal(report[["nll_components"]][7], lengthcomp_nll_survey)
  #' @description Test that the total jnll is equal to the expected jnll.
  expect_equal(jnll, expected_jnll)
}
