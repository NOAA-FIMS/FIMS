# Model configurations for the tests of the schedule core ----
# Used by test-integration-partition.R and tools/identity/identity.R. Each
# configuration uses 1 option of the model: a process, a prior, a likelihood,
# a growth type, a form of a module type with a table of forms, or a data
# set.
# helper-ageing-error.R, helper-integration-tests-setup-function.R, and
# helper-module-forms.R give ageing_error_rows(), with_delta_method_sd() and
# with_increment_growth(), and with_form().

#' Model configurations, each with a parameter tibble and a data frame
#'
#' @return A named list of 45 configurations. Each is a list with
#'   `parameters` and `data`, a data frame for FIMSFrame(). The data of a
#'   configuration with von Bertalanffy or increment growth have no weight at
#'   age.
core_configurations <- function() {
  quiet <- function(expr) suppressMessages(suppressWarnings(expr))
  data_4_model <- FIMSFrame(data_big)
  ages <- get_ages(data_4_model)
  years <- get_start_year(data_4_model):get_end_year(data_4_model)
  default_parameters <- setup_default_parameters(data = data_4_model)

  # Data ----
  data_von_bertalanffy <- data_big_growth
  # The survey index and age composition with normal likelihoods, the
  # composition in numbers.
  data_normal <- data_big |>
    dplyr::mutate(
      is_index = type == "index",
      is_survey_comp = type == "age_comp" & fleet %in% "survey1",
      observed = dplyr::if_else(is_survey_comp, observed * 200, observed),
      unit = dplyr::if_else(is_survey_comp, "number", unit),
      uncertainty = dplyr::case_when(
        is_index ~ "~ dnorm(mean = index_expected, sd = 0.1)",
        is_survey_comp ~ "~ dnorm(mean = agecomp_expected, sd = 1)",
        .default = uncertainty
      )
    ) |>
    dplyr::select(-"is_index", -"is_survey_comp")
  # A normal composition with a different sd in each cell.
  data_normal_sd_by_cell <- data_normal |>
    dplyr::mutate(uncertainty = dplyr::if_else(
      type == "age_comp" & fleet %in% "survey1",
      paste0(
        "~ dnorm(mean = agecomp_expected, sd = ",
        1 + age / 10 + (timing %% 3) / 7, ")"
      ),
      uncertainty
    ))
  # Every composition with both multinomial offsets 1e-3, not the 1e-5 a
  # formula without them gives.
  data_multinomial_given_offsets <- data_big |>
    dplyr::mutate(uncertainty = dplyr::if_else(
      grepl("dmultinom", uncertainty),
      sub(
        "\\s*\\)\\s*$", ", offset_expected = 1e-3, offset_observed = 1e-3)",
        uncertainty
      ),
      uncertainty
    ))
  caal_rows <- tidyr::expand_grid(
    timing = years, length = c(300, 400, 500), age = ages
  ) |>
    dplyr::mutate(
      type = "conditional_age_at_length", fleet = "fleet1",
      observed = 1 / length(ages), unit = "proportion",
      uncertainty = paste(
        "~ dmultinom(prob = conditional_age_at_length_proportion,",
        "size = 50)"
      )
    )
  data_caal_growth <- dplyr::bind_rows(data_von_bertalanffy, caal_rows)
  data_caal_key_from_data <- dplyr::bind_rows(
    data_big,
    dplyr::mutate(
      caal_rows,
      observed = observed * 50, unit = "number",
      uncertainty = paste(
        "~ dnorm(mean = conditional_age_at_length_proportion,",
        "sd = 1)"
      )
    ),
    ageing_error_rows()
  )
  data_ageing_error <- dplyr::bind_rows(
    data_big, ageing_error_rows(),
    ageing_error_rows(diag(length(ages)), timing = 10)
  )
  data_zero_catch <- dplyr::mutate(data_big, observed = dplyr::if_else(
    type == "catch" & timing == 3, 0, observed
  ))
  data_missing <- dplyr::mutate(data_big, observed = dplyr::case_when(
    type == "index" & timing %in% c(4, 9) ~ -999,
    type == "age_comp" & fleet == "fleet1" & timing %in% c(5, 6) ~ -999,
    type == "length_comp" & fleet == "survey1" & timing == 7 ~ -999,
    .default = observed
  ))
  data_age_only <- dplyr::filter(data_big, type != "length_comp")

  # Parameters ----
  frame_von_bertalanffy <- FIMSFrame(data_von_bertalanffy)
  von_bertalanffy_parameters <- setup_default_parameters(
    data = frame_von_bertalanffy
  ) |>
    dplyr::mutate(estimation_type = dplyr::if_else(
      module_name == "Growth" & !startsWith(label, "reference_age"),
      "fixed_effects", estimation_type
    ))
  # k by year, 0.3 in the 20th year and 0.18 in the others, so lengths are
  # carried along cohorts.
  is_k <- von_bertalanffy_parameters[["module_name"]] %in% "Growth" &
    von_bertalanffy_parameters[["label"]] == "growth_coefficient"
  growth_by_year_parameters <- dplyr::bind_rows(
    von_bertalanffy_parameters[!is_k, ],
    dplyr::slice(von_bertalanffy_parameters[is_k, ], rep(1, length(years))) |>
      dplyr::mutate(
        timing = years, value = dplyr::if_else(years == years[20], 0.3, 0.18)
      )
  )
  estimated_sd <- function(fleet, label) {
    tibble::tibble(
      module_name = "Data", fleet = fleet, label = label, value = log(0.2),
      estimation_type = "fixed_effects"
    )
  }
  log_r0 <- log(default_parameters[["value"]][
    default_parameters[["label"]] == "R0"
  ])
  # log_r reads no deviations before the 2nd year, so the initial numbers are
  # Free.
  log_r_parameters <- setup_default_parameters(
    data = data_4_model,
    initial_numbers = "Free"
  ) |>
    dplyr::mutate(
      value = dplyr::if_else(label == "log_devs", log_r0, value),
      label = dplyr::if_else(label == "log_devs", "log_r", label)
    )
  priors_parameters <- von_bertalanffy_parameters |>
    add_process(
      log(q) ~ 1 + ar1(1 | year),
      module_name = "Catchability", fleet = "survey1"
    ) |>
    add_process(
      log(Fmort) ~ cut(year, c(-Inf, 15, Inf)),
      module_name = "Fleet", fleet = "fleet1"
    ) |>
    add_priors(
      slope ~ normal(mean = 1, sd = 0.5),
      module_name = "Selectivity", fleet = "fleet1"
    ) |>
    add_priors(
      log(Fmort) ~ normal(mean = -3, sd = 1),
      module_name = "Fleet", fleet = "fleet1"
    ) |>
    add_priors(
      log(log_q_sd) ~ normal(mean = log(0.2), sd = 0.5),
      module_name = "Catchability", fleet = "survey1"
    ) |>
    add_priors(
      log(sd) ~ normal(mean = log(0.4), sd = 0.2),
      module_name = "Recruitment"
    ) |>
    add_priors(
      log(mean_length_young) ~ normal(mean = log(280), sd = 0.1),
      module_name = "Growth"
    ) |>
    add_priors(
      log(mean_length_old - mean_length_young) ~
        normal(mean = log(440), sd = 0.1),
      module_name = "Growth"
    )
  # A prior on a parameter by year with a mean for each year, on the log
  # scale.
  per_year_prior <- add_priors(
    default_parameters, log(Fmort) ~ normal(mean = -1, sd = 0.5),
    module_name = "Fleet", fleet = "fleet1"
  )
  per_year_mean <- per_year_prior |>
    dplyr::filter(label == "Fmort", fleet %in% "fleet1") |>
    dplyr::mutate(
      label = "expected_mean", value = -(seq_along(label)) / 10,
      estimation_type = "constant", target_label = "log_Fmort",
      distribution_type = "prior", distribution = "Dnorm"
    )
  per_year_prior <- per_year_prior |>
    dplyr::filter(!(target_label %in% "log_Fmort" & label == "expected_mean")) |>
    dplyr::bind_rows(per_year_mean)
  # A process with 1 sd for each year.
  process_sd_by_year <- add_process(
    default_parameters, log(Fmort) ~ 1 + (1 | year),
    module_name = "Fleet", fleet = "fleet1",
    estimation_type = "fixed_effects",
    sd = list(value = 0.5, estimation_type = "constant")
  )
  sd_rows <- dplyr::filter(
    process_sd_by_year, label == "sd", target_label %in% "log_Fmort"
  )
  process_sd_by_year <- process_sd_by_year |>
    dplyr::filter(!(label == "sd" & target_label %in% "log_Fmort")) |>
    dplyr::bind_rows(
      dplyr::slice(sd_rows, rep(1, length(years))) |>
        dplyr::mutate(timing = years, value = 0.3 + years / 100)
    )
  with_default_parameters <- function(data) {
    list(
      parameters = quiet(setup_default_parameters(data = FIMSFrame(data))),
      data = data
    )
  }

  configurations <- list(
    default = list(parameters = default_parameters, data = data_big),
    log_r = list(parameters = log_r_parameters, data = data_big),
    iid_inflection_point = list(
      parameters = add_process(
        default_parameters, inflection_point ~ 1 + (1 | year),
        module_name = "Selectivity", fleet = "fleet1"
      ),
      data = data_big
    ),
    ar1_log_q_blocks = list(
      parameters = add_process(
        default_parameters,
        log(q) ~ cut(year, c(-Inf, 15, Inf)) + ar1(1 | year),
        module_name = "Catchability", fleet = "survey1"
      ),
      data = data_big
    ),
    rw_slope = list(
      parameters = add_process(
        default_parameters, slope ~ rw(1 | year),
        module_name = "Selectivity", fleet = "survey1"
      ),
      data = data_big
    ),
    iid_log_M_age_year = list(
      parameters = add_process(
        default_parameters, log(M) ~ 1 + (1 | age:year),
        module_name = "NaturalMortality", data = data_4_model
      ),
      data = data_big
    ),
    correlated_selectivity = list(
      parameters = add_process(
        default_parameters, cbind(inflection_point, slope) ~ 1 + (1 | year),
        module_name = "Selectivity", fleet = "fleet1"
      ),
      data = data_big
    ),
    penalized_log_q = list(
      parameters = add_process(
        default_parameters, log(q) ~ 1 + (1 | year),
        module_name = "Catchability", fleet = "survey1",
        estimation_type = "fixed_effects",
        sd = list(value = 0.3, estimation_type = "constant")
      ),
      data = data_big
    ),
    blocks_log_Fmort = list(
      parameters = add_process(
        default_parameters, log(Fmort) ~ cut(year, c(-Inf, 10, 20, Inf)),
        module_name = "Fleet", fleet = "fleet1"
      ),
      data = data_big
    ),
    process_sd_by_year = list(parameters = process_sd_by_year, data = data_big),
    priors = list(parameters = priors_parameters, data = data_von_bertalanffy),
    prior_mean_by_year = list(parameters = per_year_prior, data = data_big),
    prior_on_constant = list(
      parameters = add_priors(
        default_parameters, log(R0) ~ normal(mean = 14, sd = 1),
        module_name = "Recruitment"
      ),
      data = data_big
    ),
    lognormal_estimated_sd = list(
      parameters = dplyr::bind_rows(
        default_parameters, estimated_sd("fleet1", "catch_log_sd"),
        estimated_sd("survey1", "index_log_sd")
      ),
      data = data_big
    ),
    normal_estimated_sd = list(
      parameters = dplyr::bind_rows(
        default_parameters, estimated_sd("survey1", "index_log_sd"),
        estimated_sd("survey1", "age_comp_log_sd")
      ),
      data = data_normal
    ),
    normal_sd_by_cell = list(
      parameters = default_parameters, data = data_normal_sd_by_cell
    ),
    multinomial_given_offsets = list(
      parameters = default_parameters, data = data_multinomial_given_offsets
    ),
    von_bertalanffy = list(
      parameters = von_bertalanffy_parameters, data = data_von_bertalanffy
    ),
    delta_method = list(
      parameters = with_delta_method_sd(von_bertalanffy_parameters),
      data = data_von_bertalanffy
    ),
    caal_key_from_growth = list(
      parameters = von_bertalanffy_parameters, data = data_caal_growth
    ),
    growth_by_year = list(
      parameters = growth_by_year_parameters, data = data_von_bertalanffy
    ),
    linear_gamma_increment = list(
      parameters = with_increment_growth(
        von_bertalanffy_parameters, frame_von_bertalanffy,
        "LinearGammaIncrement"
      ),
      data = data_von_bertalanffy
    ),
    linear_normal_increment = list(
      parameters = with_increment_growth(
        von_bertalanffy_parameters, frame_von_bertalanffy,
        "LinearNormalIncrement"
      ),
      data = data_von_bertalanffy
    ),
    caal_key_from_data = list(
      parameters = default_parameters, data = data_caal_key_from_data
    ),
    ageing_error = list(
      parameters = default_parameters, data = data_ageing_error
    ),
    zero_catch = with_default_parameters(data_zero_catch),
    missing_data = with_default_parameters(data_missing),
    age_comp_only = with_default_parameters(data_age_only)
  )
  forms <- FIMS:::declared_forms()
  for (module_name in names(forms)) {
    for (module_type in names(forms[[module_name]])) {
      name <- paste0(FIMS:::pascal_to_snake(module_name), "_", module_type)
      data <- with_form_data(data_big, module_name, module_type)
      configurations[[name]] <- list(
        parameters = with_form(
          default_parameters, FIMSFrame(data), module_name, module_type
        ),
        data = data
      )
    }
  }
  # power starts at 0 and is constant, which makes Power catchability the
  # Linear form. With power estimated from 0.1, the expected index without q
  # is on the tape.
  configurations[["catchability_Power"]][["parameters"]] <-
    configurations[["catchability_Power"]][["parameters"]] |>
    dplyr::mutate(
      is_power = module_name %in% "Catchability" & label %in% "power",
      value = dplyr::if_else(is_power, 0.1, value),
      estimation_type = dplyr::if_else(
        is_power, "fixed_effects", estimation_type
      )
    ) |>
    dplyr::select(-"is_power")
  # Every natural mortality row is constant by default. Here M at the
  # reference age and the weight exponent are estimated, so weight at age is
  # on the tape through M.
  configurations[["natural_mortality_WeightBased"]][["parameters"]] <-
    configurations[["natural_mortality_WeightBased"]][["parameters"]] |>
    dplyr::mutate(estimation_type = dplyr::if_else(
      module_name %in% "NaturalMortality" &
        label %in% c("M_ref", "weight_exponent"),
      "fixed_effects", estimation_type
    ))
  configurations
}
