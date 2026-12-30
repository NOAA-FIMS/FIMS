# Catch-at-age model: predictions
#
# catch_at_age() predicts everything the likelihood compares with data:
# biology and mortality, then the population year by year, then each fleet's
# catch, index and compositions. fims_model() (R/core_model.R) calls it, then
# adds the likelihood and reports.
#
# RTMB records the arithmetic the first time it runs (the "tape") and then
# evaluates the tape and its derivatives in C++, so this R code runs only when
# the model is built. Because of that, an `if` on an estimated value would be
# decided once, at the starting values, and never revisited. Branch only on
# data.
#
# Inputs, both from initialize_fims():
# - `module_parameters`: parameters grouped by module and fleet, e.g.,
#   module_parameters$Selectivity$fleet1$slope. A parameter that varies by
#   year is a matrix with 1 row per year.
# - `model_data`: dimensions (n_years, ages), 1 entry per population
#   (`populations`: module types and growth inputs) and 1 per fleet
#   (`fleets`: selectivity type, units, observed compositions, length bins,
#   age-to-length key or rebin weights, ageing error).
#
# Conventions:
# - Rows are model years 1 to n_years. Numbers at age and biomass have 1 more
#   row, the start of the year after the last model year.
# - The index and spawning biomass are at the start of the year (index =
#   q * S * N, with no mortality within the year). q comes from each fleet's
#   Catchability form (R/module_catchability.R). Catch is over the whole year
#   (Baranov).
# - Recruitment in year y comes from spawning biomass in year y - 1.
# - Catch and index are computed for model years only.
# - Annual F is the fully selected F only when selectivity reaches 1 (see
#   R/module_selectivity.R).

#' Predictions of the catch-at-age model
#'
#' The model has 1 population, the first element of
#' `model_data[["populations"]]`.
#'
#' @param module_parameters Parameters grouped by module (group_parameters()).
#' @param model_data The `model_data` element of initialize_fims().
#' @return A list with `biology`, `population` and `fleets` (a list by fleet).
#' @noRd
catch_at_age <- function(module_parameters, model_data) {
  population_data <- model_data[["populations"]][[1]]
  # TODO: make biology, population and the fleet predictions strict lists
  # (strict_list() in R/utils.R), as the parameters, model data and report
  # inputs are. A misspelled name read from them gives NULL, and RTMB then
  # stops with an error that does not name it.
  biology <- population_biology(module_parameters, model_data, population_data)
  population <- population_dynamics(
    module_parameters, model_data, population_data, biology
  )
  catchability <- catch_at_age_catchability(
    module_parameters, model_data, biology, population
  )
  fleets <- fleet_predictions(catchability, model_data, biology, population)
  # A data type with its own expected values adds them to its fleet's
  # predictions.
  for (data_set in model_data[["likelihoods"]]) {
    fleet <- data_set[["fleet"]]
    fleets[[fleet]] <- data_type_predictions(
      fleets[[fleet]], data_set, model_data, population, biology
    )
  }
  list(
    biology = biology,
    population = population,
    fleets = fleets
  )
}

# Biology and mortality ------------------------------------------------------

#' Natural mortality, maturity, growth, selectivity and fishing mortality
#' @noRd
population_biology <- function(module_parameters, model_data, population_data) {
  n_years <- model_data[["n_years"]]
  ages <- model_data[["ages"]]
  module_types <- population_data[["module_types"]]

  # Maturity in each model year and the year after the last
  # (maturity_by_year()). Empirical maturity is data and has no parameters,
  # so there is no Maturity group.
  maturity_parameters <- if (utils::hasName(module_parameters, "Maturity")) {
    module_parameters[["Maturity"]]
  } else {
    list()
  }
  proportion_mature_at_age <- maturity_by_year(
    module_types[["maturity"]], maturity_parameters, ages, n_years,
    population_data[["maturity_inputs"]]
  )

  # Growth gives weight at age and, for length-based growth, the
  # distribution of length at age, by year when a growth parameter varies by
  # year. Its non-parameter inputs (weight data, or ages and a length grid)
  # come from initialize_fims(). EWAA growth has no parameters, so there is
  # no Growth group.
  growth_parameters <- if (utils::hasName(module_parameters, "Growth")) {
    module_parameters[["Growth"]]
  }
  growth <- evaluate_growth(
    module_types[["growth"]], population_data[["growth_inputs"]],
    growth_parameters, n_years
  )
  check_growth_output(growth, module_types[["growth"]], length(ages), n_years)
  weight_at_age <- growth[["weight_at_age"]]
  if (!is.matrix(weight_at_age)) {
    # The same in every year, including the year after the last model year.
    weight_at_age <- RTMB::matrix(weight_at_age, n_years + 1, length(ages), byrow = TRUE)
  }
  # M at age in each model year, from the NaturalMortality form, which can
  # read weight at age.
  mortality_M <- natural_mortality_at_age(
    module_types[["natural_mortality"]],
    module_parameters[["NaturalMortality"]], ages, n_years, weight_at_age,
    population_data[["natural_mortality_inputs"]]
  )

  # Capture F at age = annual fishing mortality * selectivity at age, by
  # fleet. Every fleet adds its removal F to Z, which is capture F unless
  # some of its discards survive (R/module_retention.R). A survey has Fmort
  # fixed at -200, so its F is about 0.
  selectivity <- list()
  fishing_mortality_at_age <- list()
  retention <- list()
  removal_mortality <- list()
  for (fleet in names(model_data[["fleets"]])) {
    module_types_fleet <- model_data[["fleets"]][[fleet]][["module_types"]]
    selectivity[[fleet]] <- evaluate_by_year(
      selectivity_forms, module_types_fleet[["selectivity"]], ages,
      module_parameters[["Selectivity"]][[fleet]], n_years
    )
    annual_f <- per_year(
      module_parameters[["Fleet"]][[fleet]][["Fmort"]], n_years
    )
    fishing_mortality_at_age[[fleet]] <- annual_f * selectivity[[fleet]]
    removal_mortality[[fleet]] <- fishing_mortality_at_age[[fleet]]
    if (length(module_types_fleet[["retention"]]) > 0) {
      retention[[fleet]] <- fleet_retention(
        module_types_fleet[["retention"]],
        module_parameters[["Retention"]][[fleet]], ages, n_years
      )
      removal_mortality[[fleet]] <- removal_mortality_at_age(
        fishing_mortality_at_age[[fleet]], retention[[fleet]]
      )
    }
  }
  mortality_F <- Reduce(`+`, removal_mortality)

  biology <- list(
    mortality_M = mortality_M,
    proportion_female = module_parameters[["Population"]][["proportion_female"]],
    proportion_mature_at_age = proportion_mature_at_age,
    growth = growth,
    weight_at_age = weight_at_age,
    selectivity = selectivity,
    fishing_mortality_at_age = fishing_mortality_at_age,
    mortality_F = mortality_F,
    mortality_Z = mortality_M + mortality_F,
    sum_selectivity = Reduce(`+`, selectivity),
    retention = retention
  )
  # mortality_F is removal F. With retention, capture F is reported beside
  # it.
  if (length(retention) > 0) {
    biology[["mortality_F_capture"]] <- Reduce(`+`, fishing_mortality_at_age)
  }
  biology
}

# Population dynamics --------------------------------------------------------

#' Numbers at age, recruitment and spawning biomass, 1 year at a time
#' @noRd
population_dynamics <- function(module_parameters, model_data, population_data,
                                biology) {
  # RTMB: lets `x[i] <- value` and c(1, value) keep AD values that depend on
  # parameters when `x` starts as a plain matrix of zeros.
  "[<-" <- RTMB::ADoverload("[<-")
  "c" <- RTMB::ADoverload("c")
  n_years <- model_data[["n_years"]]
  n_ages <- model_data[["n_ages"]]
  module_types <- population_data[["module_types"]]
  mortality_M <- biology[["mortality_M"]]
  mortality_Z <- biology[["mortality_Z"]]
  proportion_female <- biology[["proportion_female"]]
  proportion_mature_at_age <- biology[["proportion_mature_at_age"]]
  weight_at_age <- biology[["weight_at_age"]]

  recruitment_parameters <- module_parameters[["Recruitment"]]
  # The process ("log_devs" or "log_r") holds 1 value per year from year 2
  # (n_years - 1 values). Equilibrium initial numbers add 1 value ahead of
  # those for each cohort in the first-year numbers at age
  # (check_parameter_years()).
  recruitment_process <- module_types[["recruitment_process"]]
  process_values <- recruitment_parameters[[recruitment_process]]
  n_initial_devs <- length(process_values) - (n_years - 1)
  rzero <- recruitment_parameters[["R0"]]
  # The model has no spawning biomass before the first year, so the expected
  # recruitment of the cohorts is that of the equilibrium: log R0 plus the
  # offset on log R0. None with Free initial numbers, which have no offset.
  initial_log_expected_recruitment <- if (n_initial_devs > 0) {
    rep(
      log(rzero) +
        module_parameters[["InitialNumbers"]][["log_init_rzero_offset"]],
      n_initial_devs
    )
  } else {
    numeric(0)
  }
  initial_log_recruitment <- call_module(
    recruitment_process_functions, recruitment_process,
    log_expected_recruitment = initial_log_expected_recruitment,
    process_value = process_values[seq_len(n_initial_devs)]
  )
  # Every other Recruitment parameter belongs to the stock-recruit function.
  # An unused log_r (when log_devs is the process) is left out too.
  stock_recruit_parameters <- recruitment_parameters[setdiff(
    names(recruitment_parameters),
    c(names(recruitment_process_functions), "sd")
  )]
  stock_recruit_functions <- lapply(recruitment_forms, `[[`, "evaluate")
  # Survival deviations, a [year, age] matrix from the 2nd model year and the
  # 2nd age, or NULL with no rows (add_survival_deviation_rows()).
  population_parameters <- module_parameters[["Population"]]
  has_survival_devs <- utils::hasName(
    population_parameters, "log_survival_devs"
  )
  survival_devs <- if (has_survival_devs) {
    population_parameters[["log_survival_devs"]]
  }
  # The states of numbers at age, a [year, age] matrix from the 2nd model
  # year and the 2nd age, or NULL with no rows
  # (add_log_numbers_at_age_rows()).
  has_states <- utils::hasName(population_parameters, "log_numbers_at_age")
  log_numbers_at_age <- if (has_states) {
    population_parameters[["log_numbers_at_age"]]
  }
  # Unfished spawning biomass per recruit, from first-year biology.
  phi_0 <- spawning_biomass_per_recruit(
    mortality_M[1, ], proportion_female,
    proportion_mature_at_age[1, ], weight_at_age[1, ]
  )

  numbers_at_age <- matrix(0, n_years + 1, n_ages)
  unfished_numbers_at_age <- matrix(0, n_years + 1, n_ages)
  spawning_biomass <- numeric(n_years + 1)
  unfished_spawning_biomass <- numeric(n_years + 1)
  # `log_expected_recruitment` is the log of median recruitment, the mean of
  # each process value: from the equilibrium for the cohorts in the
  # first-year numbers at age, then from the
  # stock-recruit curve (no bias correction). `expected_recruitment` is the
  # realized number of recruits, including the deviation.
  expected_recruitment <- numeric(n_years + 1)
  log_expected_recruitment <- c(
    initial_log_expected_recruitment, numeric(n_years - 1)
  )
  # The mean of each state: the log numbers predicted from the year before.
  log_predicted_numbers_at_age <- matrix(0, n_years - 1, n_ages - 1)

  for (year in seq_len(n_years + 1)) {
    if (year == 1) {
      # First year: unfished numbers are the equilibrium age structure from
      # R0 and first-year M. Numbers at age come from the InitialNumbers form.
      unfished_numbers_at_age[1, ] <- rzero *
        numbers_per_recruit(mortality_M[1, ])
      numbers_at_age[1, ] <- initial_numbers_at_age(
        module_types[["initial_numbers"]],
        module_parameters[["InitialNumbers"]],
        list(
          age = model_data[["ages"]],
          unfished_numbers_at_age = unfished_numbers_at_age[1, ],
          log_rzero = log(rzero),
          initial_log_recruitment = initial_log_recruitment
        )
      )
    } else {
      # Recruits (youngest age) from last year's spawning biomass.
      recruitment_from_curve <- call_module(
        stock_recruit_functions, module_types[["recruitment"]],
        spawning_biomass = spawning_biomass[year - 1], phi_0 = phi_0,
        parameters = stock_recruit_parameters
      )
      if (year <= n_years) {
        position <- n_initial_devs + year - 1
        log_expected_recruitment[position] <- log(recruitment_from_curve)
        numbers_at_age[year, 1] <- exp(call_module(
          recruitment_process_functions, recruitment_process,
          log_expected_recruitment = log_expected_recruitment[position],
          process_value = process_values[position]
        ))
      } else {
        # The year after the last model year has no deviation.
        numbers_at_age[year, 1] <- recruitment_from_curve
      }
      unfished_numbers_at_age[year, 1] <- rzero

      # Older ages: survivors of last year's previous age. The oldest age is
      # a plus group that also keeps its own survivors.
      survivors <- numbers_at_age[year - 1, ] * exp(-mortality_Z[year - 1, ])
      numbers_at_age[year, -1] <- survivors[-n_ages]
      numbers_at_age[year, n_ages] <- numbers_at_age[year, n_ages] +
        survivors[n_ages]
      # The deviation multiplies the summed plus group. The year after the
      # last model year has none, as for recruitment.
      if (!is.null(survival_devs) && year <= n_years) {
        numbers_at_age[year, -1] <- numbers_at_age[year, -1] *
          exp(survival_devs[year - 1, ])
      }
      # The states replace the predicted numbers above the youngest age. The
      # prediction subtracts Z on the log scale, and the plus group is the
      # log of the sum of its 2 sources (logspace_add()), so neither step
      # leaves the log scale. The year after the last model year has no
      # state, as for recruitment.
      if (has_states && year <= n_years) {
        log_survivors <- log(numbers_at_age[year - 1, ]) -
          mortality_Z[year - 1, ]
        log_predicted_numbers_at_age[year - 1, ] <- c(
          log_survivors[seq_len(n_ages - 2)],
          RTMB::logspace_add(log_survivors[n_ages - 1], log_survivors[n_ages])
        )
        numbers_at_age[year, -1] <- exp(log_numbers_at_age[year - 1, ])
      }

      unfished_survivors <- unfished_numbers_at_age[year - 1, ] *
        exp(-mortality_M[year - 1, ])
      unfished_numbers_at_age[year, -1] <- unfished_survivors[-n_ages]
      unfished_numbers_at_age[year, n_ages] <-
        unfished_numbers_at_age[year, n_ages] + unfished_survivors[n_ages]
    }
    expected_recruitment[year] <- numbers_at_age[year, 1]
    # 1 year at a time, because proportion_female can be a vector by age.
    spawning_biomass[year] <- sum(
      proportion_female * numbers_at_age[year, ] *
        proportion_mature_at_age[year, ] * weight_at_age[year, ]
    )
    unfished_spawning_biomass[year] <- sum(
      proportion_female * unfished_numbers_at_age[year, ] *
        proportion_mature_at_age[year, ] * weight_at_age[year, ]
    )
  }

  population <- list(
    numbers_at_age = numbers_at_age,
    unfished_numbers_at_age = unfished_numbers_at_age,
    expected_recruitment = expected_recruitment,
    log_expected_recruitment = log_expected_recruitment,
    spawning_biomass = spawning_biomass,
    biomass = RTMB::rowSums(numbers_at_age * weight_at_age),
    unfished_biomass = RTMB::rowSums(unfished_numbers_at_age * weight_at_age),
    unfished_spawning_biomass = unfished_spawning_biomass,
    # Depletion is relative to unfished spawning biomass in the first year.
    spawning_biomass_ratio = spawning_biomass / unfished_spawning_biomass[1]
  )
  # Only a model with states has their mean, so other models record no more
  # on the tape.
  if (has_states) {
    population[["log_predicted_numbers_at_age"]] <- log_predicted_numbers_at_age
  }
  population
}

# Fleet predictions ----------------------------------------------------------

#' q of each fleet in each year
#'
#' A form that reads the expected index without q, E, such as Power, gets E
#' in the units of the fleet's index data: the sum over ages of selectivity
#' * numbers at age, times weight at age for an index in weight.
#'
#' @return A list by fleet of q, 1 value per model year.
#' @noRd
catch_at_age_catchability <- function(module_parameters, model_data, biology,
                                      population) {
  n_years <- model_data[["n_years"]]
  numbers_at_age <- population[["numbers_at_age"]][seq_len(n_years), ]
  catchability <- list()
  for (fleet in names(model_data[["fleets"]])) {
    fleet_data <- model_data[["fleets"]][[fleet]]
    module_type <- fleet_data[["module_types"]][["catchability"]]
    index_without_q <- NULL
    if (catchability_reads_index(module_type)) {
      selected <- biology[["selectivity"]][[fleet]] * numbers_at_age
      index_without_q <- if (fleet_data[["observed_index_units"]] == "number") {
        RTMB::rowSums(selected)
      } else {
        weight_at_age <- fleet_weight_at_age(fleet_data, biology, n_years)
        RTMB::rowSums(selected * weight_at_age)
      }
    }
    catchability[[fleet]] <- fleet_catchability(
      fleet_data, module_parameters[["Catchability"]][[fleet]], n_years,
      index_without_q
    )
  }
  catchability
}

#' The weight at age of 1 fleet in the model years
#'
#' The fleet's own weight at age if it has one, otherwise the population's.
#' @noRd
fleet_weight_at_age <- function(fleet_data, biology, n_years) {
  if (utils::hasName(fleet_data, "weight_at_age")) {
    fleet_data[["weight_at_age"]]
  } else {
    biology[["weight_at_age"]][seq_len(n_years), ]
  }
}

#' Catch, index and compositions by fleet (model years only)
#'
#' @param catchability q by fleet (catch_at_age_catchability()).
#' @return A list by fleet of predicted quantities, named as in the report.
#'   Their order is the order of the report.
#' @noRd
fleet_predictions <- function(catchability, model_data, biology, population) {
  n_years <- model_data[["n_years"]]
  numbers_at_age <- population[["numbers_at_age"]][seq_len(n_years), ]
  predictions <- list()
  for (fleet in names(model_data[["fleets"]])) {
    fleet_data <- model_data[["fleets"]][[fleet]]
    catch_and_index <- catch_and_index_predictions(
      fleet, fleet_data, catchability[[fleet]], biology, numbers_at_age,
      n_years
    )
    # Compositions come from the catch numbers if the fleet has catch data,
    # otherwise from the index numbers. Those of the retained or discarded
    # catch come from that part of the catch numbers.
    numbers_for_composition <- if (fleet_data[["has_catch"]]) {
      catch_and_index[["catch_numbers_at_age"]]
    } else {
      catch_and_index[["index_numbers_at_age"]]
    }
    age_to_length <- age_to_length_predictions(
      fleet_data, biology, numbers_for_composition, n_years
    )
    compositions <- composition_predictions(
      fleet_data, numbers_for_composition, age_to_length[["key"]],
      catch_and_index
    )
    predictions[[fleet]] <- c(
      catch_and_index,
      compositions[["age"]],
      age_to_length[["derived"]],
      compositions[["length"]],
      age_to_length[["conditional_age_at_length"]],
      retained_and_discarded_compositions(
        fleet_data, catch_and_index, age_to_length[["key"]]
      )
    )
  }
  predictions
}

#' Catch and index of 1 fleet
#'
#' Catch is over the whole year (Baranov). The index is at the start of the
#' year, with no mortality within the year. The expected catch and index are
#' in the units of the fleet's data, numbers or weight.
#'
#' @param fleet The fleet name.
#' @param fleet_data The fleet's element of `model_data[["fleets"]]`.
#' @param catchability The fleet's q, 1 value per model year.
#' @param numbers_at_age Numbers at age in the model years.
#' @return A list of catch and index quantities, by year or by year and age,
#'   and, for a fleet with retention, its retained and discarded catch
#'   (retention_quantities()), and the expected values of its retained and
#'   discarded catch data (retained_and_discarded_expected()).
#' @noRd
catch_and_index_predictions <- function(fleet, fleet_data, catchability,
                                        biology, numbers_at_age, n_years) {
  mortality_Z <- biology[["mortality_Z"]]
  fleet_weight <- fleet_weight_at_age(fleet_data, biology, n_years)

  # Baranov catch equation.
  catch_numbers_at_age <- biology[["fishing_mortality_at_age"]][[fleet]] /
    mortality_Z * numbers_at_age * (1 - exp(-mortality_Z))

  # Index at the start of the year. q can vary by year.
  index_numbers_at_age <- catchability * biology[["selectivity"]][[fleet]] *
    numbers_at_age

  quantities <- list(
    catch_numbers_at_age = catch_numbers_at_age,
    catch_weight_at_age = catch_numbers_at_age * fleet_weight,
    index_numbers_at_age = index_numbers_at_age,
    index_weight_at_age = index_numbers_at_age * fleet_weight
  )
  quantities[["catch_numbers"]] <- RTMB::rowSums(catch_numbers_at_age)
  quantities[["catch_weight"]] <-
    RTMB::rowSums(quantities[["catch_weight_at_age"]])
  quantities[["index_numbers"]] <- RTMB::rowSums(index_numbers_at_age)
  quantities[["index_weight"]] <-
    RTMB::rowSums(quantities[["index_weight_at_age"]])
  quantities[["catch_expected"]] <-
    if (fleet_data[["observed_catch_units"]] == "number") {
      quantities[["catch_numbers"]]
    } else {
      quantities[["catch_weight"]]
    }
  quantities[["index_expected"]] <-
    if (fleet_data[["observed_index_units"]] == "number") {
      quantities[["index_numbers"]]
    } else {
      quantities[["index_weight"]]
    }
  quantities[["log_catch_expected"]] <- log(quantities[["catch_expected"]])
  quantities[["log_index_expected"]] <- log(quantities[["index_expected"]])
  if (utils::hasName(biology[["retention"]], fleet)) {
    quantities <- c(quantities, retention_quantities(
      list(catch_numbers_at_age), list(biology[["retention"]][[fleet]]),
      function(numbers) numbers[[1]] * fleet_weight
    ))
  }
  retained_and_discarded_expected(quantities, fleet_data)
}

#' The age-to-length key and conditional age-at-length of 1 fleet
#'
#' The age-to-length key, P(length bin | age), is either a fixed key from the
#' data (1, or 1 per year), or, when initialize_fims() stored rebin weights
#' for the fleet, the growth length distribution moved onto the fleet's
#' length bins, 1 per model year when growth varies by year.
#'
#' @inheritParams catch_and_index_predictions
#' @param numbers_for_composition The numbers at age the compositions come
#'   from, years by ages.
#' @return A list with the `key` (NULL when the fleet has no length data),
#'   the `derived` key quantities that are reported, and
#'   `conditional_age_at_length`. The last 2 are empty lists when the fleet
#'   has none.
#' @noRd
age_to_length_predictions <- function(fleet_data, biology,
                                      numbers_for_composition, n_years) {
  # RTMB: lets `x[i, ] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  key <- if (utils::hasName(fleet_data, "age_to_length_conversion")) {
    fleet_data[["age_to_length_conversion"]]
  }
  derived <- list()
  if (utils::hasName(fleet_data, "rebin_weights")) {
    growth <- biology[["growth"]]
    length_probability <- growth[["length_probability"]]
    # Mean weight at age implied by the fleet's key: weight at each bin's
    # midpoint, averaged over P(length bin | age). Reported only.
    weight_at_bin <- function(year) {
      weight_at_length(
        fleet_data[["length_bin_midpoints"]],
        growth[["length_weight_a"]][year], growth[["length_weight_b"]][year]
      )
    }
    if (is.matrix(length_probability)) {
      key <- age_to_length_conversion_derived(
        length_probability, fleet_data[["rebin_weights"]]
      )
      mean_weight_at_age <- key %*% weight_at_bin(1)
      mean_weight_by_year <- RTMB::matrix(
        as.vector(mean_weight_at_age), n_years, length(mean_weight_at_age),
        byrow = TRUE
      )
    } else {
      # Growth by year has 1 distribution per year, and 1 more for the year
      # after the last model year, which has no fleet predictions.
      key <- lapply(
        length_probability[seq_len(n_years)], age_to_length_conversion_derived,
        rebin_matrix = fleet_data[["rebin_weights"]]
      )
      mean_weight_by_year <- matrix(0, n_years, nrow(key[[1]]))
      for (year in seq_len(n_years)) {
        mean_weight_by_year[year, ] <- key[[year]] %*% weight_at_bin(year)
      }
    }
    derived <- list(
      age_to_length_conversion_derived = key,
      growth_derived_mean_WAA = mean_weight_by_year
    )
  }

  conditional_age_at_length <- list()
  if (utils::hasName(fleet_data, "conditional_age_at_length")) {
    observed <- fleet_data[["conditional_age_at_length"]]
    conditional_age_at_length[["conditional_age_at_length_proportion"]] <-
      expected_conditional_age_at_length(
        numbers_for_composition, key,
        observed[["year"]], observed[["length_bin"]],
        ageing_error = if (utils::hasName(fleet_data, "ageing_error")) {
          fleet_data[["ageing_error"]]
        }
      )
  }
  list(
    key = key, derived = derived,
    conditional_age_at_length = conditional_age_at_length
  )
}

#' Expected age and length compositions of 1 fleet
#'
#' @inheritParams age_to_length_predictions
#' @param age_to_length The fleet's age-to-length key, or NULL.
#' @param catch_and_index Output of catch_and_index_predictions().
#' @return A list with the `age` composition quantities and the `length`
#'   composition quantities (an empty list when the fleet has no key).
#' @noRd
composition_predictions <- function(fleet_data, numbers_for_composition,
                                    age_to_length, catch_and_index) {
  has_age_comp <- utils::hasName(fleet_data, "age_comp")
  age_composition <- evaluate_age_comp(
    numbers_for_composition, if (has_age_comp) fleet_data[["age_comp"]]
  )
  age_quantities <- list(
    agecomp_expected = age_composition[["expected"]],
    agecomp_proportion = age_composition[["proportion"]]
  )
  # Ageing error moves the expected age composition from true to read ages.
  # The length composition below uses true ages.
  if (has_age_comp && utils::hasName(fleet_data, "ageing_error")) {
    ageing_error <- fleet_data[["ageing_error"]]
    age_quantities[["agecomp_expected"]] <- apply_ageing_error(
      age_quantities[["agecomp_expected"]], ageing_error
    )
    age_quantities[["agecomp_proportion"]] <- apply_ageing_error(
      age_quantities[["agecomp_proportion"]], ageing_error
    )
  }

  length_quantities <- list()
  if (!is.null(age_to_length)) {
    length_composition <- evaluate_length_comp(
      age_composition[["proportion"]], age_to_length,
      if (utils::hasName(fleet_data, "length_comp")) fleet_data[["length_comp"]]
    )
    length_quantities <- list(
      lengthcomp_expected = length_composition[["expected"]],
      lengthcomp_proportion = length_composition[["proportion"]],
      catch_numbers_at_length = apply_age_to_length_conversion(
        catch_and_index[["catch_numbers_at_age"]], age_to_length
      ),
      index_numbers_at_length = apply_age_to_length_conversion(
        catch_and_index[["index_numbers_at_age"]], age_to_length
      )
    )
  }
  list(age = age_quantities, length = length_quantities)
}
