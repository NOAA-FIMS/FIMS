# The schedule core: 1 year step for history, unfished history and the year
# after the last
#
# schedule_model() is the model function of the "AgeStructured" and
# "LengthStructured" model types
# (model_functions in R/core_model.R). It makes the biology by category
# (schedule_biology()), runs the history and the unfished history with the
# same year step (step_year()), and returns the quantities the likelihood and
# the report read, by name (model_quantities in R/core_model.R).
#
# step_year() runs the year's events (R/core_schedule_events.R) in the order of
# the schedule (R/build_schedule.R). Between 2 events,
# apply_mortality_and_catch() applies M and F: numbers decline by exp(-Z * dt),
# and each fleet takes its Baranov catch for the interval.
#
# The numbers of a population are 1 [category, bin] matrix, with 1 row per
# row of the category table and 1 column per bin. The bins are the ages, or
# the population length bins of a length-structured model
# (`model_data[["bins"]]`), and the dimnames are `category` and `age` or
# `length` (model_bins in R/core_model.R). Most names in this file say "at
# age", and in a length-structured model they hold values by length bin,
# which the report names "at length" (by_length_bin()). Each
# by-bin input of the year step is a matrix of the same shape, made once
# before the first year (year_step_inputs()), so numbers only meet matrices
# of their own shape. A vector by bin times a [category, bin] matrix would be
# recycled down its columns with no error, and with 1 category the result
# would still be right. Every row or column taken from the numbers keeps
# `drop = FALSE`, so 1 category stays a matrix.
#
# Conventions:
# - Rows of the records are model years 1 to n_years. Numbers at age and
#   the spawning quantities have 1 more row, the start of the year after the
#   last model year, which uses the last year's rates.
# - Rates are constant between 2 rates events, which the schedule sets at
#   each edge of a fishing window.

#' Run 1 year's events
#'
#' Each event runs for every population before the next event, so a later
#' event could read several populations at the same time of year. The model
#' has 1 population.
#'
#' @param populations A list of population states (new_state()), at the
#'   start of the year.
#' @param events The year's events, in order.
#' @param biology A list with the biology of each population
#'   (schedule_biology()).
#' @return The population states after the year's events. Events at the year
#'   boundary leave them at the start of the next year.
#' @noRd
step_year <- function(populations, events, biology) {
  "[<-" <- RTMB::ADoverload("[<-")
  for (population in seq_along(populations)) {
    state <- populations[[population]]
    for (category in seq_len(nrow(state[["numbers"]]))) {
      state[["records"]][["numbers_at_age"]][[category]][state[["year"]], ] <-
        state[["numbers"]][category, , drop = FALSE]
    }
    # Each fleet's catch of the year, which apply_mortality_and_catch() and
    # event_pulse() add to.
    state[["catch"]] <- lapply(state[["catch"]], function(catch) 0)
    populations[[population]] <- state
  }
  time <- 0
  for (event in events) {
    for (population in seq_along(populations)) {
      state <- apply_mortality_and_catch(
        populations[[population]], event[["fraction"]] - time,
        biology[[population]]
      )
      populations[[population]] <- event_functions[[event[["run"]]]](
        state, event, biology[[population]]
      )
    }
    time <- event[["fraction"]]
  }
  populations
}

#' Apply natural and fishing mortality between 2 events
#'
#' Numbers decline by exp(-Z * dt), and each fleet takes its Baranov catch
#' of the interval of `dt` years, F / Z * N * (1 - exp(-Z * dt)), with N at
#' the start of the interval. Z and F are the rates of the interval, which
#' event_mortality() sets (R/core_schedule_events.R), and the fleets of F are
#' those fishing in it. A fleet's F and catch have 1 row per category it
#' fishes (`reach`).
#'
#' @param state The population state.
#' @param dt The length of the interval, in years. 0 changes nothing.
#' @param biology The biology of the population (schedule_biology()).
#' @noRd
apply_mortality_and_catch <- function(state, dt, biology) {
  if (dt == 0) {
    return(state)
  }
  survival <- exp(-state[["Z"]] * dt)
  for (fleet in names(state[["F"]])) {
    rows <- biology[["fleets"]][[fleet]][["reach"]]
    state[["catch"]][[fleet]] <- state[["catch"]][[fleet]] +
      state[["F"]][[fleet]] / state[["Z"]][rows, , drop = FALSE] *
        state[["numbers"]][rows, , drop = FALSE] *
        (1 - survival[rows, , drop = FALSE])
  }
  state[["numbers"]] <- state[["numbers"]] * survival
  state
}

#' The name of a survey read: its fleet and its time in each year
#'
#' A read at the same time each year is named by that fraction of the year,
#' such as "survey1@0.5". A read whose time changes by year is named by its
#' times in year order, such as "survey1@0.5/0.52/0.48".
#'
#' @param fleet The fleet name.
#' @param fractions The read's fraction of the year in each model year.
#' @noRd
survey_read_label <- function(fleet, fractions) {
  if (length(unique(fractions)) == 1) {
    fractions <- fractions[1]
  }
  paste0(fleet, "@", paste(fractions, collapse = "/"))
}

#' A population state at the start of the first year
#'
#' The youngest age of `numbers` holds the first year's recruits. Those of a
#' category that recruits enter within the year are recorded and leave the
#' youngest age empty, so they enter at their time (event_recruitment()).
#'
#' @param biology The output of schedule_biology().
#' @param schedule The `schedule` element of the model data.
#' @param numbers Numbers at age in the first year, [category, age].
#' @param recruits The recruits known at the start, a list by category of
#'   vectors by year, the model years then the year after the last, or NULL
#'   for the first year's recruits from `numbers` alone.
#' @noRd
new_state <- function(biology, schedule, numbers, recruits = NULL) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  n_years <- biology[["n_years"]]
  n_bins <- biology[["n_bins"]]
  n_categories <- length(biology[["categories"]])
  by_category <- function(n_rows) {
    lapply(seq_len(n_categories), function(category) {
      matrix(0, n_rows, n_bins)
    })
  }
  read_labels <- schedule[["survey_reads"]][["read"]]
  fleets <- names(biology[["fleets"]])
  fishing_fleets <- names(
    biology[["by_year"]][[1]][["fishing_mortality_at_age"]]
  )
  has_states <- !is.null(biology[["categories"]][[1]][["log_numbers_at_age"]])
  # The first year's recruits are the youngest age of the initial numbers,
  # or, in a length-structured model, `first_year_recruitment` times each
  # category's share (schedule_biology()).
  if (is.null(recruits)) {
    recruits <- lapply(seq_len(n_categories), function(category) {
      by_year <- numeric(n_years + 1)
      by_year[1] <- if (is.null(biology[["recruit_size"]])) {
        numbers[category, 1]
      } else {
        biology[["first_year_recruitment"]] *
          biology[["per_recruit"]][["recruits"]][category]
      }
      by_year
    })
  }
  within_year <- schedule[["recruitment_fraction"]][, 1] > 0
  if (any(within_year)) {
    numbers[within_year, 1] <- 0
  }
  list(
    year = 1,
    # Numbers at age, [category, age].
    numbers = numbers,
    # Z, [category, age], and by fleet F and catch, 1 row per category the
    # fleet fishes. event_mortality() sets Z and F, and step_year() sets each
    # fishing fleet's catch to 0 at the start of the year.
    Z = NULL,
    F = list(),
    catch = lapply(
      stats::setNames(fishing_fleets, fishing_fleets), function(fleet) 0
    ),
    # A misspelled name read from the records stops, rather than giving NULL.
    records = strict_list(list(
      numbers_at_age = by_category(n_years + 1),
      spawning_biomass = numeric(n_years + 1),
      spawning_biomass_by_category = lapply(
        seq_len(n_categories), function(category) numeric(n_years + 1)
      ),
      spawning_output = numeric(n_years + 1),
      expected_recruitment = numeric(n_years + 1),
      # The recruits of each category by the year they enter.
      expected_recruitment_by_category = recruits,
      log_expected_recruitment = numeric(n_years - 1),
      survey = lapply(
        stats::setNames(read_labels, read_labels),
        function(read) by_category(n_years)
      ),
      catch_numbers_at_age = lapply(
        stats::setNames(fleets, fleets),
        function(fleet) by_category(n_years)
      ),
      # The mean of the states by category, [year, age] from the 2nd model
      # year and the 2nd age (event_states()), with states only.
      log_predicted_numbers_at_age = if (has_states) {
        lapply(seq_len(n_categories), function(category) {
          matrix(0, n_years - 1, n_bins - 1)
        })
      }
    ))
  )
}

#' The history: every model year, then the start of the year after the last
#'
#' The history runs the schedule's events from the initial numbers, and the
#' unfished history runs the unfished schedule's events (unfished_schedule())
#' from the unfished numbers, with R0 recruits.
#'
#' @inheritParams new_state
#' @param events The events of each year: the schedule's `events` or
#'   `unfished_events`.
#' @return The state of the population after the last step, with its
#'   records.
#' @noRd
run_history <- function(biology, schedule, events, numbers, recruits = NULL) {
  "[<-" <- RTMB::ADoverload("[<-")
  n_years <- biology[["n_years"]]
  state <- new_state(biology, schedule, numbers, recruits)
  state[["records"]][["expected_recruitment"]][1] <-
    if (is.null(biology[["recruit_size"]])) {
      sum(numbers[, 1, drop = FALSE])
    } else {
      Reduce(`+`, lapply(
        state[["records"]][["expected_recruitment_by_category"]],
        function(by_year) by_year[1]
      ))
    }
  # The model has 1 population.
  populations <- list(state)
  set_year <- function(populations, year) {
    lapply(populations, function(state) {
      state[["year"]] <- year
      state
    })
  }
  for (year in seq_len(n_years)) {
    populations <- step_year(
      set_year(populations, year), events[[year]], list(biology)
    )
  }
  # The start of the year after the last: its numbers, spawning at the last
  # year's fraction with the last year's rates and fishing windows, and the
  # recruits that enter within that year.
  last_year <- Filter(function(event) {
    event[["run"]] %in% c("mortality", "pulse", "spawning_output") ||
      (event[["run"]] == "recruitment" && !event[["boundary"]])
  }, events[[n_years]])
  step_year(set_year(populations, n_years + 1), last_year, list(biology))[[1]]
}

# Biology by category -----------------------------------------------------------

#' Rates, biology and initial numbers by category, from the modules
#'
#' Each module is called once per module set (module_sets()), and each
#' category reads its set's values. The steps run in this order, as each
#' reads the ones before it.
#'
#' @param module_parameters Parameters grouped by module (group_parameters()).
#' @param model_data The `model_data` element of initialize_fims().
#' @return A list with `n_years`, `n_bins`, `categories` (by category: rates
#'   and biology by year and age, and the recruitment share), `fleets` (by
#'   fleet: selectivity, F and q by category), the `growth` of each growth
#'   set at the start of the year, and by event time (event_times()) the
#'   growth of each set (`growth_at_time`) and the weight at age of each
#'   category (`weight_at_time`), the `transitions` with the proportion of
#'   each flow by age, initial
#'   and unfished numbers at age (`numbers`, `unfished_numbers`),
#'   `proportion_female`, the inputs of each year's step (`by_year`,
#'   year_step_inputs()), `per_recruit` (unfished numbers and spawning output
#'   per recruit, per_recruit()) and `recruitment`. Numbers and proportion
#'   female are [category, age] matrices. A length-structured model also has
#'   the `growth_matrix` and `recruit_size` of each category and the
#'   `first_year_recruitment` (new_state()).
#' @noRd
schedule_biology <- function(module_parameters, model_data) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector.
  "[<-" <- RTMB::ADoverload("[<-")
  schedule <- model_data[["schedule"]]
  n_years <- model_data[["n_years"]]
  bins <- model_data[["bins"]]
  # How the bins of the model type grow (model_bins in R/core_model.R).
  bin_setup <- model_bins[[model_data[["model_type"]]]]
  bin_column <- bin_setup[["column"]]
  grows_within_year <- bin_setup[["grows_within_year"]]
  n_categories <- schedule[["n_categories"]]
  population_data <- model_data[["populations"]][[1]]
  module_types <- population_data[["module_types"]]
  by_set <- function(values, prefix) {
    module_sets(values, prefix, schedule[["sets"]], n_categories)
  }

  # Growth gives weight at age, or at length in a length-structured model.
  # EWAA growth has no parameters.
  growth_parameters <- if (utils::hasName(module_parameters, "Growth")) {
    by_set(module_parameters[["Growth"]], "Growth")
  } else {
    list(set = rep(1, n_categories), values = list(list()))
  }
  growth_of_sets <- function(fractions) {
    lapply(growth_parameters[["values"]], function(values) {
      output <- evaluate_growth(
        module_types[["growth"]], population_data[["growth_inputs"]], values,
        n_years, fractions
      )
      check_growth_output(
        output, module_types[["growth"]], length(bins), n_years
      )
      output
    })
  }
  # Growth at the start of the year, which numbers at age, biomass, and M
  # read, and at the time of each event that reads it (event_times()).
  growth <- growth_of_sets(0)
  growth_at_time <- at_event_times(
    schedule[["event_times"]], growth, growth_of_sets
  )
  # Weight at age by category, [year, age] with the year after the last.
  weight_name <- paste0("weight_at_", bin_column)
  category_weight <- function(growth_by_set) {
    lapply(growth_by_set, function(output) {
      weight_by_year(output[[weight_name]], n_years, length(bins))
    })[growth_parameters[["set"]]]
  }
  weight_at_age <- category_weight(growth)
  weight_at_time <- lapply(growth_at_time, category_weight)
  # Inputs by population length bin, by category (read_category_input()). A
  # length-structured model reads them at its bins. An age-structured model
  # reads their mean at age over the length at age of growth at the spawning
  # time, when spawning reads them (mean_at_age_of_bins()).
  by_length <- function(type) {
    if (!utils::hasName(schedule, type)) {
      return(NULL)
    }
    if (bin_column == "length") {
      return(schedule[[type]])
    }
    Map(function(values, set) {
      if (!is.null(values)) {
        mean_at_age_of_bins(
          values, growth_at_time[["spawning"]][[set]],
          schedule[["population_length_bins"]]
        )
      }
    }, schedule[[type]], growth_parameters[["set"]])
  }
  # Maturity at the spawning time in each model year and the year after the
  # last (maturity_by_year()), from the same event time as spawning weight.
  # Fish in a length bin keep it until the year boundary, so a
  # length-structured model reads maturity at the bins themselves.
  # Empirical maturity is data and has no parameters, so every category
  # reads the same values. EmpiricalAtLength maturity is data by category.
  maturity <- if (utils::hasName(module_parameters, "Maturity")) {
    by_set(module_parameters[["Maturity"]], "Maturity")
  } else {
    list(set = rep(1, n_categories), values = list(list()))
  }
  maturity_at_length <- by_length("maturity_at_length")
  proportion_mature <- if (!is.null(maturity_at_length)) {
    lapply(maturity_at_length, function(values) {
      maturity_by_year(
        module_types[["maturity"]], list(), bins, n_years,
        list(maturity_at_length = values)
      )
    })
  } else {
    proportion_mature_by_set <- lapply(maturity[["values"]], function(values) {
      maturity_by_year(
        module_types[["maturity"]], values, bins, n_years,
        population_data[["maturity_inputs"]],
        if (grows_within_year) {
          schedule[["event_times"]][["spawning"]][seq_len(n_years)]
        } else {
          0
        }
      )
    })
    proportion_mature_by_set[maturity[["set"]]]
  }
  # Fecundity by category at the bins, or NULL for a category with no
  # fecundity data.
  fecundity <- by_length("fecundity_at_length") %||%
    schedule[["fecundity_at_age"]]
  spawning_weight <- weight_at_time[["spawning"]]
  # With maturity by length, the mature fish of an age are its longer fish,
  # so they weigh more than the mean fish of the age, and with fecundity by
  # length they spawn more. Spawning multiplies proportion mature by weight
  # and fecundity at age, so an age-structured model reads these for the
  # mature fish, E[m W] / E[m] and E[m f] / E[m]. Spawning output per fish is
  # then E[m f], not E[m] E[f]. Fecundity by age is the same for every fish of
  # an age, and a length-structured model multiplies bin by bin, so neither
  # needs this.
  if (bin_column == "age" && !is.null(maturity_at_length)) {
    lower_edges <- schedule[["population_length_bins"]]
    fecundity_by_bin <- if (utils::hasName(schedule, "fecundity_at_length")) {
      schedule[["fecundity_at_length"]]
    }
    for (category in seq_len(n_categories)) {
      maturity_values <- schedule[["maturity_at_length"]][[category]]
      growth_of_category <- growth_at_time[["spawning"]][[
        growth_parameters[["set"]][category]
      ]]
      spawning_weight[[category]] <- mature_weight_at_age(
        maturity_values, growth_of_category, lower_edges
      )
      if (!is.null(fecundity_by_bin[[category]])) {
        # An age with no mature fish has E[m] of 0, so 1e-300 keeps its
        # fecundity at 0, not 0 / 0.
        fecundity[[category]] <- mean_at_age_of_bins(
          maturity_values * fecundity_by_bin[[category]],
          growth_of_category, lower_edges
        ) / (proportion_mature[[category]] + 1e-300)
      }
    }
  }
  # Natural mortality by category, from the NaturalMortality form with the
  # category's set of values, and the category's weight at age for a form
  # that reads weight.
  mortality <- by_set(
    module_parameters[["NaturalMortality"]], "NaturalMortality"
  )
  mortality_M <- lapply(seq_len(n_categories), function(category) {
    natural_mortality_at_age(
      module_types[["natural_mortality"]],
      mortality[["by_category"]][[category]], bins, n_years,
      weight_at_age[[category]],
      population_data[["natural_mortality_inputs"]]
    )
  })
  fleets <- lapply(
    stats::setNames(names(model_data[["fleets"]]), names(model_data[["fleets"]])),
    function(fleet) {
      fleet_biology(
        fleet, module_parameters, model_data, by_set, n_categories,
        growth_at_time
      )
    }
  )
  categories <- category_biology(
    module_parameters, schedule, by_set, mortality_M, proportion_mature,
    weight_at_age, spawning_weight, fecundity, fleets
  )
  labels <- category_labels(schedule[["categories"]])
  # 1 value or 1 per age (check_rows_by_age()).
  proportion_female <- lapply(categories, function(by_category) {
    rep(by_category[["proportion_female"]], length.out = length(bins))
  })
  # In a length-structured model, fish grow at the year boundary by the
  # growth matrix of their category, and recruits enter the bins by their
  # recruit size (R/module_growth.R). Fish grow at the boundary, so these are
  # the values at the start of the year. NULL in an age-structured model.
  of_category <- function(name) {
    lapply(growth, `[[`, name)[growth_parameters[["set"]]]
  }
  grows_at_boundary <- bin_setup[["boundary_event"]] == "growth"
  biology <- list(
    n_years = n_years,
    n_bins = length(bins),
    categories = categories,
    fleets = fleets,
    growth = growth,
    event_times = schedule[["event_times"]],
    growth_at_time = growth_at_time,
    weight_at_time = weight_at_time,
    growth_matrix = if (grows_at_boundary) of_category("growth_matrix"),
    recruit_size = if (grows_at_boundary) {
      category_age_matrix(
        of_category("recruit_size"), labels, bins, "recruit_size",
        'dplyr::filter(parameters, module_name == "Growth")', bin_column
      )
    },
    transitions = transitions_by_year(
      module_parameters, schedule, bins, grows_within_year
    ),
    proportion_female = category_age_matrix(
      proportion_female, labels, bins, "proportion_female",
      'dplyr::filter(parameters, label == "proportion_female")', bin_column
    ),
    by_year = year_step_inputs(
      categories, fleets, n_years, labels, bins, bin_column
    )
  )
  shares <- numeric(n_categories)
  for (category in schedule[["recruits_enter"]]) {
    shares[category] <- categories[[category]][["recruitment_proportion"]]
  }
  # Unfished numbers are the equilibrium of the first year, so they use its
  # rates, times, and transitions.
  biology[["per_recruit"]] <- per_recruit(
    schedule[["unfished_events"]][[1]], biology, shares,
    schedule[["recruitment_fraction"]][, 1]
  )
  biology[["recruitment"]] <- recruitment_inputs(
    module_parameters, population_data, schedule, biology
  )
  biology[["unfished_numbers"]] <- biology[["recruitment"]][["rzero"]] *
    biology[["per_recruit"]][["numbers"]]
  biology[["numbers"]] <- initial_numbers_by_category(
    module_parameters, model_data, population_data, biology, by_set, labels,
    bin_column
  )
  # A length bin holds fish of many ages, so the first year's recruits are
  # not a bin of the initial numbers (new_state()). Equilibrium initial
  # numbers are the unfished numbers times exp(log_init_rzero_offset), so
  # they hold R0 exp(log_init_rzero_offset) recruits. Free initial numbers
  # have no offset, so their recruits are taken as R0.
  if (grows_at_boundary) {
    initial <- module_parameters[["InitialNumbers"]]
    log_offset <- if (utils::hasName(initial, "log_init_rzero_offset")) {
      initial[["log_init_rzero_offset"]]
    } else {
      0
    }
    biology[["first_year_recruitment"]] <-
      biology[["recruitment"]][["rzero"]] * exp(log_offset)
  }
  # A misspelled name read from the biology stops, rather than giving NULL.
  strict_list(biology)
}

#' Growth at the time of each event that reads it
#'
#' Fractions are data, so times with the same fractions share 1 evaluation,
#' and a time at the start of every year is the growth at the start of the
#' year, with no more on the tape.
#'
#' @param times The fractions of each event time (event_times()).
#' @param at_start The growth of each set at the start of the year.
#' @param growth_of_sets A function of the fractions that gives the growth of
#'   each set at them.
#' @return A list by event time of the growth of each set.
#' @noRd
at_event_times <- function(times, at_start, growth_of_sets) {
  time_keys <- vapply(times, paste, character(1), collapse = "/")
  each_key <- unique(time_keys)
  growth_by_key <- lapply(each_key, function(key) {
    fractions <- times[[match(key, time_keys)]]
    if (all(fractions == 0)) at_start else growth_of_sets(fractions)
  })
  stats::setNames(growth_by_key[match(time_keys, each_key)], names(times))
}

#' Weight at age by year from a growth output
#'
#' @param weight_at_age A growth module's weight at age: 1 value per age,
#'   the same in every year, or a [year, age] matrix.
#' @param n_years The number of model years.
#' @param n_bins The number of bins.
#' @return A [year, age] matrix with the year after the last model year.
#' @noRd
weight_by_year <- function(weight_at_age, n_years, n_bins) {
  if (is.matrix(weight_at_age)) {
    return(weight_at_age)
  }
  RTMB::matrix(weight_at_age, n_years + 1, n_bins, byrow = TRUE)
}

#' The rates and biology of each category
#'
#' Z is M plus removal F, summed over the fleets that fish the category. A
#' category no fleet fishes, such as females when only males are caught, has
#' F of 0. Removal F is less than capture F when discards survive
#' (R/module_retention.R).
#'
#' @inheritParams schedule_biology
#' @param schedule The `schedule` element of the model data.
#' @param by_set A function of a module's parameters and the start of their
#'   flat names that gives the module's sets (module_sets()).
#' @param mortality_M,proportion_mature,weight_at_age,spawning_weight_at_age
#'   By category, [year, age] matrices. Proportion mature and spawning weight
#'   are at the spawning fraction, and weight at age at the start of the
#'   year. Spawning weight is the mean weight of the mature fish.
#' @param fecundity By category, a [year, age] matrix of the mean fecundity
#'   of the mature fish at the spawning fraction, or NULL for a category with
#'   no fecundity data.
#' @param fleets The biology by fleet (fleet_biology()).
#' @return A list by category with `mortality_M`, `mortality_F`,
#'   `mortality_F_capture` (with retention only), `mortality_Z`, `fleets`
#'   (the fleets that fish it), `sum_selectivity`, `proportion_mature_at_age`,
#'   `weight_at_age`, `spawning_weight_at_age`, `fecundity_at_age` (spawning
#'   weight at age with no fecundity data), `proportion_female`,
#'   `recruitment_proportion` (1 with no
#'   recruitment split), `log_survival_devs` (NULL with no survival
#'   deviations) and `log_numbers_at_age` (NULL with no states).
#' @noRd
category_biology <- function(module_parameters, schedule, by_set,
                             mortality_M, proportion_mature, weight_at_age,
                             spawning_weight_at_age, fecundity, fleets) {
  population <- module_parameters[["Population"]]
  female <- by_set(population["proportion_female"], "Population")
  shares <- if (utils::hasName(population, "recruitment_proportion")) {
    by_set(population["recruitment_proportion"], "Population")
  }
  survival <- if (utils::hasName(population, "log_survival_devs")) {
    by_set(population["log_survival_devs"], "Population")
  }
  # Each category reads its own rows of the states (per_category).
  states <- if (utils::hasName(population, "log_numbers_at_age")) {
    by_set(population["log_numbers_at_age"], "Population")
  }
  has_retention <- any(vapply(fleets, function(fleet) {
    !is.null(fleet[["retention"]])
  }, logical(1)))
  lapply(seq_len(schedule[["n_categories"]]), function(category) {
    mortality_M_category <- mortality_M[[category]]
    fleets_reaching <- names(Filter(function(fleet) {
      category %in% fleet[["reach"]]
    }, fleets))
    sum_over_fleets <- function(name) {
      at_age <- lapply(fleets_reaching, function(fleet) {
        fleets[[fleet]][[name]][[category]]
      })
      if (length(at_age) > 0) {
        Reduce(`+`, at_age)
      } else {
        array(0, dim(mortality_M_category))
      }
    }
    mortality_F <- sum_over_fleets("removal_mortality_at_age")
    list(
      mortality_M = mortality_M_category,
      mortality_F = mortality_F,
      mortality_F_capture = if (has_retention) {
        sum_over_fleets("fishing_mortality_at_age")
      },
      mortality_Z = mortality_M_category + mortality_F,
      fleets = fleets_reaching,
      sum_selectivity = Reduce(`+`, lapply(fleets, function(fleet) {
        fleet[["selectivity"]][[category]]
      })),
      proportion_mature_at_age = proportion_mature[[category]],
      weight_at_age = weight_at_age[[category]],
      spawning_weight_at_age = spawning_weight_at_age[[category]],
      # With no fecundity data, spawning output is spawning biomass
      # (read_category_input()).
      fecundity_at_age = if (is.null(fecundity[[category]])) {
        spawning_weight_at_age[[category]]
      } else {
        fecundity[[category]]
      },
      proportion_female =
        female[["by_category"]][[category]][["proportion_female"]],
      # A model with axes needs the split (check_by_category_rows()), so
      # with none the 1 category gets every recruit.
      recruitment_proportion = if (is.null(shares)) {
        1
      } else {
        shares[["by_category"]][[category]][["recruitment_proportion"]]
      },
      log_survival_devs = if (!is.null(survival)) {
        survival[["by_category"]][[category]][["log_survival_devs"]]
      },
      # A [year, age] matrix from the 2nd model year and the 2nd age.
      log_numbers_at_age = if (!is.null(states)) {
        states[["by_category"]][[category]][["log_numbers_at_age"]]
      }
    )
  })
}

#' The proportion of each flow by age, from each transition's form
#'
#' By year when a process or formula varies the transition by year, or its
#' time does, else 1 set. A transition at a fraction t of the year reads age
#' a + t, so a Logistic transition moves p(a + t) of the fish of age a. Fish
#' in a length bin keep it until they grow at the year boundary, so a
#' transition of a length-structured model reads the bin at any time.
#'
#' @inheritParams category_biology
#' @param bins The value of each bin: the age in years, or the midpoint of a
#'   length bin.
#' @param grows_within_year TRUE when the bin values grow with time in the
#'   year, as ages do (model_bins).
#' @return The schedule's transitions, each with `proportions`, a list by
#'   year.
#' @noRd
transitions_by_year <- function(module_parameters, schedule, bins,
                                grows_within_year = TRUE) {
  lapply(schedule[["transitions"]], function(transition) {
    values <- module_parameters[["Transition"]][[transition[["name"]]]]
    fraction <- transition[["fraction"]]
    n_value_years <- max(vapply(transition[["positions"]], nrow, integer(1)))
    if (length(unique(fraction)) > 1) {
      n_value_years <- length(fraction)
    }
    transition[["proportions"]] <- lapply(seq_len(n_value_years), function(year) {
      time <- fraction[min(year, length(fraction))]
      at_time <- if (grows_within_year) bins + time else bins
      transition_proportions(transition, values, at_time, year)
    })
    transition
  })
}

#' Numbers at age in the first year, [category, age]
#'
#' From the InitialNumbers form with the category's set of values.
#' Equilibrium reads the category's unfished numbers and the deviations of
#' the cohorts, which every category shares. The youngest age holds the
#' first year's recruits, which enter at their time (new_state()).
#'
#' @inheritParams category_biology
#' @param biology The biology so far (schedule_biology()).
#' @param labels The category labels (category_labels()).
#' @param population_data The population's element of `model_data`.
#' @param bin_column The name of the bins, "age" or "length" (model_bins).
#' @noRd
initial_numbers_by_category <- function(module_parameters, model_data,
                                        population_data, biology, by_set,
                                        labels, bin_column = "age") {
  bins <- model_data[["bins"]]
  initial <- by_set(module_parameters[["InitialNumbers"]], "InitialNumbers")
  cohort_devs <- cohort_log_devs(
    biology[["recruitment"]][["initial_devs"]], length(bins)
  )
  n_categories <- length(biology[["categories"]])
  initial_numbers <- lapply(seq_len(n_categories), function(category) {
    initial_numbers_at_age(
      population_data[["module_types"]][["initial_numbers"]],
      initial[["by_category"]][[category]],
      list(
        x = bins,
        unfished_numbers_at_age = biology[["unfished_numbers"]][category, ],
        cohort_log_devs = cohort_devs
      )
    )
  })
  category_age_matrix(
    initial_numbers, labels, bins, "initial_numbers",
    'dplyr::filter(parameters, module_name == "InitialNumbers")', bin_column
  )
}

#' Vectors by age, 1 per category, as 1 [category, age] matrix
#'
#' Each vector must have 1 value per age. rbind() would recycle a shorter
#' vector with no error. The build checks the ages of the parameter rows
#' (check_rows_by_age()), so this stop is a last guard.
#'
#' @param by_category A list with 1 vector by age per category, in the order
#'   of the category table.
#' @param labels The category labels (category_labels()).
#' @param bins The value of each bin: the age, or the midpoint of a length
#'   bin.
#' @param name The name of the values, such as "mortality_M".
#' @param find_rows Code that finds the parameter or data rows the values
#'   come from, for the message.
#' @param bin_column The name of the bins, "age" or "length" (model_bins).
#' @return A matrix with 1 row per category and 1 column per bin, with
#'   dimnames `category` and `bin_column`.
#' @noRd
category_age_matrix <- function(by_category, labels, bins, name, find_rows,
                                bin_column = "age") {
  n_values <- lengths(by_category)
  wrong <- match(TRUE, n_values != length(bins))
  bin_words <- if (bin_column == "age") "ages" else "length bins"
  if (!is.na(wrong)) {
    cli::cli_abort(c(
      "x" = "{.val {name}} has {.val {n_values[wrong]}} value{?s} by
      {bin_column} for the category {.val {labels[wrong]}}.",
      "i" = "Every category has 1 value for each of the model's
      {.val {length(bins)}} {bin_words}.",
      "i" = "Check the rows with {.code {find_rows}}."
    ))
  }
  values <- do.call(rbind, by_category)
  dimnames(values) <- stats::setNames(
    list(labels, bins), c("category", bin_column)
  )
  values
}

#' The by-age inputs of the year step, as [category, age] matrices by year
#'
#' Made once before the first year, so the year step only multiplies
#' matrices of the shape of the numbers at age (R/core_schedule_step_year.R).
#'
#' @param categories The biology by category (schedule_biology()).
#' @param fleets The biology by fleet (fleet_biology()).
#' @param n_years The number of model years.
#' @param labels The category labels (category_labels()).
#' @param bins The value of each bin: the age, or the midpoint of a length
#'   bin.
#' @param bin_column The name of the bins, "age" or "length" (model_bins).
#' @return A list by year, the model years then the year after the last.
#'   Each has `mortality_M`, and at the spawning fraction
#'   `proportion_mature_at_age`, `spawning_weight_at_age`, and
#'   `fecundity_at_age`, all [category, age], and by fleet `catchability` and
#'   `selectivity`, [category, age], and capture F
#'   (`fishing_mortality_at_age`) and removal F (`removal_mortality_at_age`),
#'   1 row per category the fleet fishes, for the fleets that fish. Each is
#'   the F of the whole year, which event_mortality() spreads over the
#'   fleet's fishing window. A fleet that reads its selectivity by length
#'   has its selectivity at each survey read by the read's label in
#'   `selectivity_at_read`, [category, age] (fleet_length_curves()). The
#'   year after the last has the rates, catchability and selectivity of the
#'   last model year. With survival deviations, `survival_deviation` is
#'   [category, age] in each model year from the 2nd to the last, 0 at the
#'   youngest age, and NULL in the 1st year and the year after the last.
#' @noRd
year_step_inputs <- function(categories, fleets, n_years, labels, bins,
                             bin_column = "age") {
  # RTMB: lets c(0, value) keep AD values.
  "c" <- RTMB::ADoverload("c")
  fishing_fleets <- Filter(function(fleet) length(fleet[["reach"]]) > 0, fleets)
  has_survival_devs <- !is.null(categories[[1]][["log_survival_devs"]])
  # Where the values of each input by category come from, for the message
  # of category_age_matrix().
  rows_of <- c(
    mortality_M =
      'dplyr::filter(parameters, module_name == "NaturalMortality")',
    proportion_mature_at_age =
      'dplyr::filter(parameters, module_name == "Maturity")',
    spawning_weight_at_age =
      'dplyr::filter(get_data(data), type == "weight_at_age")',
    fecundity_at_age = paste(
      "dplyr::filter(get_data(data), type %in%",
      'c("fecundity_at_age", "fecundity_at_length"))'
    )
  )
  of_fleet <- function(fleet, condition) {
    sprintf('dplyr::filter(parameters, fleet == "%s"%s)', fleet, condition)
  }
  lapply(seq_len(n_years + 1), function(year) {
    rate_year <- min(year, n_years)
    # Row `row` of each category's [year, age] matrix `name`.
    in_year <- function(name, row) {
      category_age_matrix(
        lapply(categories, function(by_category) by_category[[name]][row, ]),
        labels, bins, name, rows_of[[name]], bin_column
      )
    }
    # Row `rate_year` of each fishing fleet's F at age `name`, for the
    # categories it fishes.
    fleet_rates <- function(name) {
      Map(function(fleet, fleet_name) {
        rows <- fleet[["reach"]]
        category_age_matrix(
          lapply(fleet[[name]][rows], function(at_age) at_age[rate_year, ]),
          labels[rows], bins, name, of_fleet(fleet_name, ""), bin_column
        )
      }, fishing_fleets, names(fishing_fleets))
    }
    list(
      mortality_M = in_year("mortality_M", rate_year),
      proportion_mature_at_age = in_year("proportion_mature_at_age", year),
      spawning_weight_at_age = in_year("spawning_weight_at_age", year),
      fecundity_at_age = in_year("fecundity_at_age", year),
      # The rows of log_survival_devs start in the 2nd year and the 2nd age.
      survival_deviation = if (has_survival_devs && year > 1 &&
        year <= n_years) {
        category_age_matrix(
          lapply(categories, function(by_category) {
            c(0, by_category[["log_survival_devs"]][year - 1, ])
          }),
          labels, bins, "log_survival_devs",
          'dplyr::filter(parameters, label == "log_survival_devs")', bin_column
        )
      },
      fishing_mortality_at_age = fleet_rates("fishing_mortality_at_age"),
      removal_mortality_at_age = fleet_rates("removal_mortality_at_age"),
      # q is 1 value per category and year, the same at every age.
      catchability = Map(function(fleet, name) {
        category_age_matrix(
          lapply(fleet[["catchability"]], function(by_year) {
            rep(by_year[rate_year], length(bins))
          }),
          labels, bins, "catchability",
          of_fleet(name, ', module_name == "Catchability"'), bin_column
        )
      }, fleets, names(fleets)),
      selectivity = Map(function(fleet, name) {
        category_age_matrix(
          lapply(fleet[["selectivity"]], function(at_age) at_age[rate_year, ]),
          labels, bins, "selectivity",
          of_fleet(name, ', module_name == "Selectivity"'), bin_column
        )
      }, fleets, names(fleets)),
      # The reads of every fleet, by read. `c` here is RTMB's, which keeps AD
      # values, so base::c joins the fleets' lists of reads.
      selectivity_at_read = do.call(base::c, unname(Map(function(fleet, name) {
        lapply(fleet[["selectivity_at_read"]], function(by_category) {
          category_age_matrix(
            lapply(by_category, function(at_age) at_age[rate_year, ]),
            labels, bins, "selectivity",
            of_fleet(name, ', module_name == "Selectivity"'), bin_column
          )
        })
      }, fleets, names(fleets))))
    )
  })
}

#' Selectivity, fishing mortality, retention and catchability of 1 fleet, by
#' category
#'
#' Capture F at age = annual F * the category's multiplier * selectivity at
#' age, for the categories the fleet fishes (`reach`). With no
#' Fmort_multiplier rows, the multiplier is 1. A fleet with retention has its
#' retention by category (NULL with none). With no retention, removal F at
#' age is capture F (R/module_retention.R). A catchability form that reads the
#' expected index without q, such as Power, has q = 1 here, and its q is
#' applied after the year loop (apply_index_catchability()).
#'
#' A curve read by length gives selectivity or retention at age at the
#' catch time, and its own selectivity at each survey read and weight and
#' key of each part of the catch (fleet_length_curves()). These are empty
#' lists for a fleet whose curves are by age.
#' @noRd
fleet_biology <- function(fleet, module_parameters, model_data, by_set,
                          n_categories, growth_at_time) {
  n_years <- model_data[["n_years"]]
  bins <- model_data[["bins"]]
  fleet_data <- model_data[["fleets"]][[fleet]]
  selectivity_type <- fleet_data[["module_types"]][["selectivity"]]
  retention_type <- fleet_data[["module_types"]][["retention"]]
  by_length <- if (utils::hasName(fleet_data, "curves_by_length")) {
    fleet_data[["curves_by_length"]]
  }
  fleet_parameters <- module_parameters[["Fleet"]][[fleet]]
  prefix <- paste("Fleet", fleet, sep = ".")
  selectivity_sets <- by_set(
    module_parameters[["Selectivity"]][[fleet]],
    paste("Selectivity", fleet, sep = ".")
  )
  retention_sets <- if (length(retention_type) > 0) {
    by_set(
      module_parameters[["Retention"]][[fleet]],
      paste("Retention", fleet, sep = ".")
    )
  }
  length_curves <- if (length(by_length) > 0) {
    fleet_length_curves(
      fleet, fleet_data, selectivity_sets, retention_sets, growth_at_time,
      model_data
    )
  }
  selectivity <- if ("selectivity" %in% by_length) {
    length_curves[["selectivity"]]
  } else {
    selectivity_by_set <- lapply(
      selectivity_sets[["values"]],
      function(values) {
        evaluate_by_year(
          selectivity_forms, selectivity_type, bins, values, n_years
        )
      }
    )
    selectivity_by_set[selectivity_sets[["set"]]]
  }
  annual_f <- by_set(fleet_parameters["Fmort"], prefix)
  reads_index <- catchability_reads_index(
    fleet_data[["module_types"]][["catchability"]]
  )
  catchability <- if (!reads_index) {
    by_set(
      module_parameters[["Catchability"]][[fleet]],
      paste("Catchability", fleet, sep = ".")
    )
  }
  multiplier <- if (utils::hasName(fleet_parameters, "Fmort_multiplier")) {
    by_set(fleet_parameters["Fmort_multiplier"], prefix)
  }
  reach <- model_data[["schedule"]][["reach"]][[fleet]]
  fishing_mortality_at_age <- lapply(seq_len(n_categories), function(category) {
    if (!category %in% reach) {
      return(NULL)
    }
    fmort <- annual_f[["by_category"]][[category]][["Fmort"]]
    at_age <- per_year(fmort, n_years) * selectivity[[category]]
    if (!is.null(multiplier)) {
      at_age <- at_age *
        multiplier[["by_category"]][[category]][["Fmort_multiplier"]]
    }
    at_age
  })
  # Retention by category, from the category's set of Retention values, and
  # removal F at age (R/module_retention.R).
  retention <- NULL
  removal_mortality <- fishing_mortality_at_age
  if (length(retention_type) > 0) {
    retention <- if ("retention" %in% by_length) {
      Map(function(set, at_age) {
        values <- retention_sets[["values"]][[set]]
        list(
          retention_at_age = at_age,
          discard_mortality_at_age = discard_mortality_at_age(
            values[["discard_mortality"]], n_years, length(bins)
          )
        )
      }, retention_sets[["set"]], length_curves[["retention_at_age"]])
    } else {
      retention_by_set <- lapply(retention_sets[["values"]], function(values) {
        fleet_retention(retention_type, values, bins, n_years)
      })
      retention_by_set[retention_sets[["set"]]]
    }
    removal_mortality <- Map(function(at_age, by_category) {
      if (!is.null(at_age)) removal_mortality_at_age(at_age, by_category)
    }, fishing_mortality_at_age, retention)
  }
  list(
    reach = reach,
    selectivity = selectivity,
    fishing_mortality_at_age = fishing_mortality_at_age,
    retention = retention,
    removal_mortality_at_age = removal_mortality,
    catchability = lapply(seq_len(n_categories), function(category) {
      if (reads_index) {
        return(rep(1, n_years))
      }
      fleet_catchability(
        fleet_data, catchability[["by_category"]][[category]], n_years
      )
    }),
    selectivity_at_read = length_curves[["selectivity_at_read"]] %||% list(),
    weight_at_time = length_curves[["weight_at_time"]] %||% list(),
    key_at_time = length_curves[["key_at_time"]] %||% list(),
    curve_group = length_curves[["curve_group"]]
  )
}

#' The recruitment inputs: R0, the stock-recruit and process parameters, and
#' unfished spawning output per recruit
#'
#' Recruitment is for the whole population, so its parameters have 1 set.
#' Unfished spawning output per recruit (phi_0) is that of the equilibrium of
#' the first year (per_recruit() in R/core_per_recruit.R).
#' @noRd
recruitment_inputs <- function(module_parameters, population_data, schedule,
                               biology) {
  recruitment_parameters <- module_parameters[["Recruitment"]]
  recruitment_process <- population_data[["module_types"]][["recruitment_process"]]
  # Equilibrium initial numbers read the log_devs up to the first year, 1 per
  # cohort in the first-year numbers at age (check_parameter_years()).
  # Recruitment reads those of the later years, 1 per year from year 2.
  process_values <- recruitment_parameters[[recruitment_process]]
  n_initial_devs <- length(process_values) - (biology[["n_years"]] - 1)
  list(
    type = population_data[["module_types"]][["recruitment"]],
    process = recruitment_process,
    lag = schedule[["recruitment_lag"]],
    # The categories recruits enter, each recorded with its share of a
    # year's recruits (event_recruitment()).
    categories = schedule[["recruits_enter"]],
    rzero = recruitment_parameters[["R0"]],
    stock_recruit_parameters = recruitment_parameters[setdiff(
      names(recruitment_parameters),
      c(names(recruitment_process_functions), "sd")
    )],
    process_values = process_values[
      n_initial_devs + seq_len(biology[["n_years"]] - 1)
    ],
    initial_devs = process_values[seq_len(n_initial_devs)],
    phi_0 = biology[["per_recruit"]][["spawning_output"]]
  )
}

# The model -------------------------------------------------------------------

#' Predictions of the schedule core
#'
#' The model has 1 population. Its quantities are kept by category. The
#' names of model_quantities hold the pooled values: sums over categories
#' for numbers, biomass and catch, and means weighted by numbers at age for
#' rates and proportions at age.
#'
#' @param module_parameters Parameters grouped by module (group_parameters()).
#' @param model_data The `model_data` element of initialize_fims().
#' @return A list with `biology` and `population` (pooled), `fleets`,
#'   `observations` (by data component), `population_by_category` (by
#'   population quantity, a list by category, when there is more than 1) and
#'   `report_fleets` (the fleet quantities in the order of the report's fleet
#'   groups). A length-structured model names them by length bin
#'   (by_length_bin()).
#' @noRd
schedule_model <- function(module_parameters, model_data) {
  # RTMB: lets c() keep AD values, for the mean of the states.
  "c" <- RTMB::ADoverload("c")
  schedule <- model_data[["schedule"]]
  biology <- schedule_biology(module_parameters, model_data)
  fished <- apply_index_catchability(
    module_parameters, model_data, biology,
    run_history(
      biology, schedule, schedule[["events"]], biology[["numbers"]]
    )[["records"]]
  )
  # In every year, each category's unfished recruits are R0 times its share
  # (per_recruit()), which in an age-structured model are its unfished
  # numbers at the youngest age.
  unfished_recruits <- lapply(
    seq_along(biology[["categories"]]), function(category) {
      rep(
        biology[["recruitment"]][["rzero"]] *
          biology[["per_recruit"]][["recruits"]][category],
        biology[["n_years"]] + 1
      )
    }
  )
  unfished <- run_history(
    biology, schedule, schedule[["unfished_events"]],
    biology[["unfished_numbers"]], unfished_recruits
  )[["records"]]
  categories <- biology[["categories"]]
  weight_at_age <- lapply(categories, `[[`, "weight_at_age")
  biomass <- function(numbers_at_age) {
    Map(function(numbers, weight) {
      RTMB::rowSums(numbers * weight)
    }, numbers_at_age, weight_at_age)
  }
  by_category <- list(
    numbers_at_age = fished[["numbers_at_age"]],
    expected_recruitment = fished[["expected_recruitment_by_category"]],
    unfished_numbers_at_age = unfished[["numbers_at_age"]],
    biomass = biomass(fished[["numbers_at_age"]]),
    unfished_biomass = biomass(unfished[["numbers_at_age"]]),
    spawning_biomass = fished[["spawning_biomass_by_category"]],
    unfished_spawning_biomass = unfished[["spawning_biomass_by_category"]]
  )
  sum_over <- function(values) Reduce(`+`, values)
  population <- list(
    numbers_at_age = sum_over(by_category[["numbers_at_age"]]),
    unfished_numbers_at_age = sum_over(by_category[["unfished_numbers_at_age"]]),
    expected_recruitment = fished[["expected_recruitment"]],
    log_expected_recruitment = fished[["log_expected_recruitment"]],
    spawning_biomass = fished[["spawning_biomass"]],
    spawning_output = fished[["spawning_output"]],
    biomass = sum_over(by_category[["biomass"]]),
    unfished_biomass = sum_over(by_category[["unfished_biomass"]]),
    unfished_spawning_biomass = unfished[["spawning_biomass"]],
    # Depletion is relative to unfished spawning biomass in the first year.
    spawning_biomass_ratio =
      fished[["spawning_biomass"]] / unfished[["spawning_biomass"]][1]
  )
  # The mean of the states, in the order of their parameter values, so the
  # process reads each state's mean at its position: the [year, age] matrix
  # of the 1 category, or 1 vector with each category's values at its rows'
  # positions (parameter_sets()).
  predicted <- fished[["log_predicted_numbers_at_age"]]
  if (!is.null(predicted)) {
    sets <- schedule[["sets"]][["Population.log_numbers_at_age"]]
    positions <- unlist(lapply(seq_along(predicted), function(category) {
      sets[["positions"]][[sets[["set"]][category]]]
    }))
    population[["log_predicted_numbers_at_age"]] <- if (is.null(positions)) {
      predicted[[1]]
    } else {
      do.call(c, lapply(predicted, flatten_by_year))[order(positions)]
    }
  }
  fleets <- schedule_fleet_predictions(model_data, biology, fished)
  # A data type's own expected values for a data set with no axis levels are
  # added to its fleet's predictions, before the data components copy them.
  for (component in schedule[["components"]]) {
    if (component[["is_fleet_level"]]) {
      fleet <- component[["fleet"]]
      fleets[[fleet]] <- schedule_data_type_predictions(
        fleets[[fleet]], component, model_data, biology, by_category
      )
    }
  }
  observations <- component_predictions(
    model_data, biology, fished, fleets, by_category
  )
  groups <- schedule[["fleet_groups"]]
  model <- list(
    biology = schedule_reported_biology(
      biology, by_category, seq_along(categories)
    ),
    population = population,
    fleets = fleets,
    observations = observations,
    report_fleets = c(
      fleets[groups[["fleet"]][is.na(groups[["component"]])]],
      observations[stats::na.omit(groups[["component"]])]
    )
  )
  if (length(categories) > 1) {
    model[["population_by_category"]] <- population_by_category(
      biology, by_category, fished, model_data
    )
  }
  # Each category's growth matrix and recruit size, which the report gives
  # in a length-structured model (report_model()).
  if (!is.null(biology[["growth_matrix"]])) {
    model[["biology"]][["growth_matrix"]] <- biology[["growth_matrix"]]
    model[["biology"]][["recruit_size"]] <- biology[["recruit_size"]]
  }
  # The names a length-structured model reports, which its densities read.
  if (model_data[["model_type"]] == "LengthStructured") {
    for (name in intersect(
      c("biology", "population", "population_by_category"), names(model)
    )) {
      model[[name]] <- by_length_bin(model[[name]])
    }
    for (name in c("fleets", "observations", "report_fleets")) {
      model[[name]] <- lapply(model[[name]], by_length_bin)
    }
  }
  model
}

#' The rates, proportions and weights at age of some categories, by the
#' names of model_quantities
#'
#' With 1 category these are its values. With more, each is the mean over
#' the categories weighted by numbers at age at the start of the year, and
#' the youngest age by each category's recruits of the year. Recruits that
#' enter at the year boundary are the youngest age at the start of the year.
#' Those that enter within the year are not, so with only those the youngest
#' age would have no fish to weight by. The report reads them for every
#' category.
#'
#' @param biology The output of schedule_biology().
#' @param by_category The population quantities by category.
#' @param categories The categories to pool.
#' @param weight_at_age TRUE to add the mean weight at age. The report does
#'   not read it, so only a data type's own expected values pool it, and
#'   other models record no more on the tape.
#' @noRd
schedule_reported_biology <- function(biology, by_category, categories,
                                      weight_at_age = FALSE) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  # In a length-structured model the first bin holds fish of many ages, so
  # it is weighted by its numbers at the start of the year.
  numbers <- by_category[["numbers_at_age"]][categories]
  if (is.null(biology[["recruit_size"]])) {
    numbers <- Map(
      function(numbers_at_age, recruits) {
        numbers_at_age[, 1] <- recruits
        numbers_at_age
      }, numbers, by_category[["expected_recruitment"]][categories]
    )
  }
  pooled <- function(name) {
    values <- lapply(biology[["categories"]][categories], `[[`, name)
    if (length(values) == 1) {
      return(values[[1]])
    }
    rows <- seq_len(nrow(values[[1]]))
    weighted <- Map(function(value, numbers_at_age) {
      value * numbers_at_age[rows, ]
    }, values, numbers)
    Reduce(`+`, weighted) / Reduce(`+`, lapply(numbers, function(x) x[rows, ]))
  }
  reported <- list(
    mortality_M = pooled("mortality_M"),
    mortality_F = pooled("mortality_F"),
    mortality_Z = pooled("mortality_Z"),
    proportion_mature_at_age = pooled("proportion_mature_at_age"),
    sum_selectivity = pooled("sum_selectivity"),
    growth = biology[["growth"]][[1]]
  )
  # With retention, capture F beside mortality_F, which is removal F
  # (R/module_retention.R).
  if (!is.null(biology[["categories"]][[1]][["mortality_F_capture"]])) {
    reported[["mortality_F_capture"]] <- pooled("mortality_F_capture")
  }
  if (weight_at_age) {
    reported[["weight_at_age"]] <- pooled("weight_at_age")
  }
  reported
}

#' Add a data type's own expected values on the schedule core
#'
#' The expected-value function reads the state of the data set's categories
#' (data_type_predictions()): every category for a data set with no axis
#' levels, otherwise those of its levels, such as the females. Numbers and
#' biomass are sums over the categories, and the biology is their mean
#' (schedule_reported_biology()). Data types without their own expected
#' values make no state, so their models record no more on the tape.
#'
#' @param predictions The predictions the data set reads.
#' @param component The data set's component.
#' @param model_data The `model_data` element of initialize_fims().
#' @param biology The output of schedule_biology().
#' @param by_category The population quantities by category.
#' @return `predictions`, with the data type's quantities added.
#' @noRd
schedule_data_type_predictions <- function(predictions, component,
                                           model_data, biology, by_category) {
  if (is.null(observation_types()[[component[["data_type"]]]][["expected"]])) {
    return(predictions)
  }
  categories <- component[["categories"]]
  sum_over <- function(name) Reduce(`+`, by_category[[name]][categories])
  data_type_predictions(
    predictions, component[["likelihood"]], model_data,
    population = list(
      numbers_at_age = sum_over("numbers_at_age"),
      biomass = sum_over("biomass"),
      spawning_biomass = sum_over("spawning_biomass")
    ),
    biology = schedule_reported_biology(
      biology, by_category, categories,
      weight_at_age = TRUE
    )
  )
}

#' Each population quantity of the report by category
#'
#' The same names, in the same order and layout, as population_quantities()
#' in R/output_report.R, each a list with 1 value per category.
#' @noRd
population_by_category <- function(biology, by_category, records, model_data) {
  categories <- biology[["categories"]]
  n_years <- model_data[["n_years"]]
  each <- function(values) lapply(values, flatten_by_year)
  rate <- function(name) each(lapply(categories, `[[`, name))
  catch_by_category <- lapply(seq_along(categories), function(category) {
    Filter(Negate(is.null), lapply(names(biology[["fleets"]]), function(fleet) {
      if (category %in% biology[["fleets"]][[fleet]][["reach"]]) {
        fleet_data <- model_data[["fleets"]][[fleet]]
        numbers <- records[["catch_numbers_at_age"]][[fleet]][[category]]
        # Catch weight at the midpoint of the fleet's fishing window, as in
        # observation_predictions().
        catch_weight <- fleet_weight_at_time(
          biology, fleet, catch_time_name(fleet)
        )
        weight <- fleet_weight_at_age(
          fleet_data, catch_weight[[category]][seq_len(n_years), ]
        )
        list(numbers = numbers, weight = numbers * weight)
      }
    }))
  })
  total_catch <- function(name) {
    lapply(catch_by_category, function(by_fleet) {
      # A category no fleet fishes catches 0, so the report has the same
      # years for every category.
      if (length(by_fleet) == 0) {
        return(numeric(n_years))
      }
      Reduce(`+`, lapply(by_fleet, function(catch) {
        RTMB::rowSums(catch[[name]])
      }))
    })
  }
  numbers <- by_category[["numbers_at_age"]]
  quantities <- list(
    biomass = by_category[["biomass"]],
    # Each category's recruits by the year they enter, at their time.
    expected_recruitment = by_category[["expected_recruitment"]],
    mortality_F = rate("mortality_F"),
    mortality_M = rate("mortality_M"),
    mortality_Z = rate("mortality_Z"),
    numbers_at_age = each(numbers),
    proportion_mature_at_age = rate("proportion_mature_at_age"),
    spawning_biomass = by_category[["spawning_biomass"]],
    sum_selectivity = rate("sum_selectivity"),
    total_catch_numbers = total_catch("numbers"),
    total_catch_weight = total_catch("weight"),
    unfished_biomass = by_category[["unfished_biomass"]],
    unfished_numbers_at_age = each(by_category[["unfished_numbers_at_age"]]),
    unfished_spawning_biomass = by_category[["unfished_spawning_biomass"]],
    spawning_biomass_ratio = Map(function(spawning, unfished) {
      spawning / unfished[1]
    }, by_category[["spawning_biomass"]], by_category[["unfished_spawning_biomass"]])
  )
  if (!is.null(categories[[1]][["mortality_F_capture"]])) {
    quantities <- append(
      quantities, list(mortality_F_capture = rate("mortality_F_capture")),
      after = match("mortality_F", names(quantities))
    )
  }
  quantities
}

#' Catch, index and compositions by fleet, summed over categories
#'
#' Each fleet's index comes from its primary survey read (survey_reads()),
#' at the fleet's time in each year, or at 0 for a fleet with no survey data.
#' Its compositions come from its catch if it has catch data, otherwise from
#' that read. Those of its retained or discarded catch come from that part of
#' its catch.
#'
#' @param model_data The `model_data` element of initialize_fims().
#' @param biology The output of schedule_biology().
#' @param records The records of the history.
#' @return A list by fleet of predicted quantities, named as in
#'   model_quantities.
#' @noRd
schedule_fleet_predictions <- function(model_data, biology, records) {
  reads <- model_data[["schedule"]][["survey_reads"]]
  all_categories <- seq_along(biology[["categories"]])
  predictions <- list()
  for (fleet in names(model_data[["fleets"]])) {
    primary <- reads[["read"]][reads[["fleet"]] == fleet & reads[["primary"]]]
    predictions[[fleet]] <- observation_predictions(
      model_data[["fleets"]][[fleet]], fleet, all_categories, primary,
      biology, records, model_data[["n_years"]]
    )
  }
  predictions
}

#' Expected values of each data component
#'
#' A component's expected values sum the categories its data rows cover, at
#' its time of year. A component with no axis levels, read at its fleet's
#' time or from its catch, is the fleet's own quantities
#' (`is_fleet_level`, set by schedule_model_inputs()). A data type's own
#' expected values for a component with axis levels read the state of its
#' categories (schedule_data_type_predictions()).
#'
#' @inheritParams schedule_fleet_predictions
#' @param fleets The output of schedule_fleet_predictions(), with the data
#'   types' own expected values.
#' @param by_category The population quantities by category.
#' @return A list by component name of predicted quantities, named as the
#'   fleet's.
#' @noRd
component_predictions <- function(model_data, biology, records, fleets,
                                  by_category) {
  schedule <- model_data[["schedule"]]
  reads <- schedule[["survey_reads"]]
  lapply(schedule[["components"]], function(component) {
    fleet <- component[["fleet"]]
    if (component[["is_fleet_level"]]) {
      return(fleets[[fleet]])
    }
    primary <- reads[["read"]][reads[["fleet"]] == fleet & reads[["primary"]]]
    read <- if (component[["source"]] == "catch") {
      primary
    } else {
      component[["read"]]
    }
    observation_predictions(
      component[["fleet_data"]], fleet, component[["categories"]], read,
      biology, records, model_data[["n_years"]]
    ) |>
      schedule_data_type_predictions(
        component, model_data, biology, by_category
      )
  })
}

#' Catch, index and compositions of a fleet for some categories
#'
#' Each reads weight and length at age at its own time (event_times()): the
#' catch at the midpoint of the fleet's fishing window, and the index at the
#' time of its survey read. The compositions read the time of the numbers
#' they come from, the catch for a fleet with catch data and the index
#' otherwise. A fleet that reads a curve by length has its own weight and
#' age-to-length key for each part of its catch (fleet_length_curves()).
#' Its reported `age_to_length_conversion_derived` is still the key of every
#' fish of an age, and `age_to_length_conversion_selected` is the key of the
#' fish it selects.
#'
#' @param fleet_data The fleet's data and settings (initialize_fleet()).
#' @param fleet The fleet name.
#' @param categories The categories to sum over.
#' @param read The survey read its index comes from (survey_read_label()).
#' @param biology The output of schedule_biology().
#' @param records The records of the history.
#' @param n_years The number of model years.
#' @return A list of predicted quantities, named as in model_quantities.
#' @noRd
observation_predictions <- function(fleet_data, fleet, categories, read,
                                    biology, records, n_years) {
  fleet_values <- biology[["fleets"]][[fleet]]
  fished <- intersect(categories, fleet_values[["reach"]])
  catch_by_category <- records[["catch_numbers_at_age"]][[fleet]][fished]
  index_by_category <- records[["survey"]][[read]][categories]
  catch_time <- catch_time_name(fleet)
  in_weight <- function(numbers_by_category, category_rows, time,
                        part = "selected") {
    in_fleet_weight(
      numbers_by_category, category_rows, fleet_data,
      fleet_weight_at_time(biology, fleet, time, part), n_years
    )
  }
  # The key of a part of the fish of some categories, read by length, or
  # NULL for the key of every fish of an age (age_to_length_key()).
  # `numbers_by_category` is read only with more than 1 group of curves.
  key_at <- function(time, part, numbers_by_category, category_rows) {
    keys <- fleet_values[["key_at_time"]]
    if (length(category_rows) == 0 || !utils::hasName(keys, time) ||
      !utils::hasName(keys[[time]], part)) {
      return(NULL)
    }
    pooled_length_key(
      keys[[time]][[part]][category_rows], numbers_by_category,
      fleet_values[["curve_group"]][category_rows], n_years
    )
  }
  # A fleet that fishes none of the categories catches 0.
  no_catch <- matrix(0, n_years, biology[["n_bins"]])
  catch_and_index <- fleet_totals(
    catch_numbers_at_age = if (length(fished) > 0) {
      Reduce(`+`, catch_by_category)
    } else {
      no_catch
    },
    catch_weight_at_age = if (length(fished) > 0) {
      in_weight(catch_by_category, fished, catch_time)
    } else {
      no_catch
    },
    index_numbers_at_age = Reduce(`+`, index_by_category),
    index_weight_at_age = in_weight(index_by_category, categories, read),
    fleet_data = fleet_data
  )
  # Retention is constant within the year, so each category's retained and
  # discarded catch are shares of its catch over the year.
  retention <- fleet_values[["retention"]]
  if (!is.null(retention)) {
    catch_and_index <- c(catch_and_index, if (length(fished) > 0) {
      retention_quantities(
        catch_by_category, retention[fished],
        function(numbers, part) in_weight(numbers, fished, catch_time, part)
      )
    } else {
      # It fishes no category, so its retained and discarded catch are 0 too.
      retention_quantities(
        list(no_catch), retention[1], function(numbers, part) no_catch
      )
    })
  }
  catch_and_index <- retained_and_discarded_expected(
    catch_and_index, fleet_data
  )
  has_catch <- fleet_data[["has_catch"]]
  numbers_for_composition <- if (has_catch) {
    catch_and_index[["catch_numbers_at_age"]]
  } else {
    catch_and_index[["index_numbers_at_age"]]
  }
  # Length at age of the first growth set, as fleets read 1 key.
  growth_at <- function(time) {
    list(growth = biology[["growth_at_time"]][[time]][[1]])
  }
  composition_time <- if (has_catch) catch_time else read
  index_key_by_length <- key_at(read, "selected", index_by_category, categories)
  age_to_length <- age_to_length_predictions(
    fleet_data, growth_at(composition_time), numbers_for_composition, n_years,
    selected_key = if (has_catch) {
      key_at(catch_time, "selected", catch_by_category, fished)
    } else {
      index_key_by_length
    }
  )
  # The index at length reads the key at its own time, when that differs
  # from the time of the compositions.
  times <- biology[["event_times"]]
  index_key <- if (!is.null(index_key_by_length)) {
    index_key_by_length
  } else if (identical(times[[composition_time]], times[[read]])) {
    age_to_length[["key"]]
  } else {
    age_to_length_key(fleet_data, growth_at(read)[["growth"]], n_years)
  }
  compositions <- composition_predictions(
    fleet_data, numbers_for_composition, age_to_length[["key"]],
    catch_and_index, index_key
  )
  # The retained and discarded fish of each category, R C and (1 - R) C.
  part_numbers <- function(share) {
    Map(function(catch, by_category) {
      share(by_category[["retention_at_age"]]) * catch
    }, catch_by_category, retention[fished])
  }
  part_keys <- list(
    retained = key_at(
      catch_time, "retained", part_numbers(function(kept) kept), fished
    ) %||% age_to_length[["key"]],
    discarded = key_at(
      catch_time, "discarded", part_numbers(function(kept) 1 - kept), fished
    ) %||% age_to_length[["key"]]
  )
  c(
    catch_and_index,
    compositions[["age"]],
    age_to_length[["derived"]],
    compositions[["length"]],
    age_to_length[["conditional_age_at_length"]],
    retained_and_discarded_compositions(
      fleet_data, catch_and_index, part_keys
    )
  )
}

#' Numbers at age by category, in weight, summed over the categories
#'
#' Each category's numbers times the fleet's weight at age
#' (fleet_weight_at_age()).
#'
#' @param numbers_by_category A list of year by age matrices, 1 per category
#'   in `category_rows`.
#' @param category_rows The categories of the matrices.
#' @param fleet_data The fleet's data and settings (initialize_fleet()).
#' @param weight_by_category The population weight at age of each category
#'   at the time the numbers are read, [year, age] matrices with the year
#'   after the last (`weight_at_time` of schedule_biology()).
#' @param n_years The number of model years.
#' @return A year by age matrix.
#' @noRd
in_fleet_weight <- function(numbers_by_category, category_rows, fleet_data,
                            weight_by_category, n_years) {
  Reduce(`+`, Map(function(numbers, category) {
    weight <- fleet_weight_at_age(
      fleet_data, weight_by_category[[category]][seq_len(n_years), ]
    )
    numbers * weight
  }, numbers_by_category, category_rows))
}

#' The population weight at age of the fish a fleet reads, by category
#'
#' The weight of a part of the fish of a fleet that reads a curve by length
#' (fleet_length_curves()), otherwise the weight of every fish of an age.
#'
#' @param biology The output of schedule_biology().
#' @param fleet The fleet name.
#' @param time The event time (event_times()).
#' @param part The part of the fish: "selected", "retained", or "discarded".
#' @return A list of [year, age] matrices, 1 per category.
#' @noRd
fleet_weight_at_time <- function(biology, fleet, time, part = "selected") {
  own <- biology[["fleets"]][[fleet]][["weight_at_time"]]
  if (utils::hasName(own, time) && utils::hasName(own[[time]], part)) {
    return(own[[time]][[part]])
  }
  biology[["weight_at_time"]][[time]]
}

#' A fleet's weight at age: its own rows, else the population's
#'
#' In the years with the fleet's weight-at-age rows, its catch and index
#' weight use them. In the other years they use the population weight at age,
#' from rows with `fleet = NA` or from growth. The years with rows are data
#' (read_fleet_weight_at_age()), so the weight is a sum, not a branch on the
#' tape.
#'
#' @param fleet_data The fleet's data and settings (initialize_fleet()).
#' @param population_weight The population weight at age of 1 category, a
#'   year by age matrix of the model years.
#' @return A year by age matrix.
#' @noRd
fleet_weight_at_age <- function(fleet_data, population_weight) {
  if (!utils::hasName(fleet_data, "weight_at_age")) {
    return(population_weight)
  }
  # has_weight_at_age has 1 value per year, so it is recycled down each age.
  fleet_data[["weight_at_age"]] +
    (1 - fleet_data[["has_weight_at_age"]]) * population_weight
}

#' Apply q to the surveys of the fleets whose q reads their expected index
#'
#' The year step records q * selectivity * numbers at each survey. A form
#' that reads the expected index without q, E, such as Power, cannot give q
#' until the year loop has made E. So the year step records these fleets with
#' q = 1 (fleet_biology()), and their q is applied here, after the year loop.
#' E sums the categories of the fleet's primary read, in the units of its
#' index data, with weight at age at the time of the read.
#' check_catchability_rows() and
#' check_index_catchability_components() have checked that the fleet's rows
#' and index data have no axis levels, so q is the same in every category.
#' q scales every survey read of the fleet. It is the same in every age and
#' category of a year, so it does not change the fleet's compositions.
#'
#' @param module_parameters Parameters grouped by module (group_parameters()).
#' @param model_data The `model_data` element of initialize_fims().
#' @param biology The output of schedule_biology().
#' @param records The records of the history.
#' @return The `records`, with the surveys of these fleets scaled by q.
#' @noRd
apply_index_catchability <- function(module_parameters, model_data, biology,
                                     records) {
  reads <- model_data[["schedule"]][["survey_reads"]]
  n_years <- model_data[["n_years"]]
  categories <- seq_along(biology[["categories"]])
  for (fleet in names(model_data[["fleets"]])) {
    fleet_data <- model_data[["fleets"]][[fleet]]
    module_type <- fleet_data[["module_types"]][["catchability"]]
    if (!catchability_reads_index(module_type)) {
      next
    }
    fleet_reads <- reads[reads[["fleet"]] == fleet, ]
    primary <- fleet_reads[["read"]][fleet_reads[["primary"]]]
    selected <- records[["survey"]][[primary]]
    index_without_q <- if (fleet_data[["observed_index_units"]] == "number") {
      RTMB::rowSums(Reduce(`+`, selected))
    } else {
      RTMB::rowSums(in_fleet_weight(
        selected, categories, fleet_data,
        fleet_weight_at_time(biology, fleet, primary), n_years
      ))
    }
    q <- fleet_catchability(
      fleet_data, module_parameters[["Catchability"]][[fleet]], n_years,
      index_without_q
    )
    for (read in fleet_reads[["read"]]) {
      # q has 1 value per year, so it scales each row of the [year, age]
      # records.
      records[["survey"]][[read]] <- lapply(
        records[["survey"]][[read]], function(numbers) q * numbers
      )
    }
  }
  records
}

#' A fleet's catch and index by year, in its data's units
#'
#' The catch and index quantities of model_quantities, in the order the
#' report gives them.
#' @noRd
fleet_totals <- function(catch_numbers_at_age, catch_weight_at_age,
                         index_numbers_at_age, index_weight_at_age,
                         fleet_data) {
  quantities <- list(
    catch_numbers_at_age = catch_numbers_at_age,
    catch_weight_at_age = catch_weight_at_age,
    index_numbers_at_age = index_numbers_at_age,
    index_weight_at_age = index_weight_at_age
  )
  quantities[["catch_numbers"]] <- RTMB::rowSums(catch_numbers_at_age)
  quantities[["catch_weight"]] <- RTMB::rowSums(catch_weight_at_age)
  quantities[["index_numbers"]] <- RTMB::rowSums(index_numbers_at_age)
  quantities[["index_weight"]] <- RTMB::rowSums(index_weight_at_age)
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
  quantities
}
