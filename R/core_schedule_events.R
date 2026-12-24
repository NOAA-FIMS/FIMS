# Events: what happens at each point of the year
#
# The schedule (R/build_schedule.R) lists each year's events in order, and
# step_year() (R/core_schedule_step_year.R) runs them. Each event is 1 function
# here, found by the name in the event's `run`, and get_schedule() prints that
# name. Every event function takes the state of the population, the event
# and the biology by category (schedule_biology()), and returns the state.
#
# The state holds numbers at age at the current time, 1 [category, age]
# matrix, this year's rates, the catch taken so far this year, and the
# records of each year by category, which the model reports and the
# likelihood reads. An event acts on the rows of its categories, and reads
# its by-age inputs as [category, age] matrices of the year
# (year_step_inputs() in R/core_schedule_step_year.R).
#
# Where to find each process:
# - Natural and fishing mortality: event_mortality() sets the year's Z and F
#   by category, made by schedule_biology() and fleet_biology() from the
#   modules. apply_mortality_and_catch() in R/core_schedule_step_year.R applies
#   them between events, and event_catch() records each fleet's catch.
# - Recruitment: event_recruitment(), from the stock-recruit and recruitment
#   process modules (R/module_recruitment.R).
# - Ageing: event_ageing().
# - Transitions between categories: event_transition(), from the forms in
#   R/setup_transitions.R.
# - States of numbers at age: event_states(), from the Population
#   log_numbers_at_age rows.

#' Set the year's rates: Z, and F by fleet
#'
#' Rates are constant within the year. The year after the last model year
#' uses the last year's rates. With no fishing (the unfished history), Z is
#' M. The schedule sets the rates of every category at once
#' (build_schedule()), so Z is the whole [category, age] matrix, and each
#' fleet's F has 1 row per category it fishes.
#' @noRd
event_mortality <- function(state, event, biology) {
  rates <- biology[["by_year"]][[state[["year"]]]]
  if (state[["unfished"]]) {
    state[["Z"]] <- rates[["mortality_M"]]
    return(state)
  }
  state[["Z"]] <- rates[["mortality_Z"]]
  state[["F"]] <- rates[["fishing_mortality_at_age"]]
  # Each fleet's catch of the year, which apply_mortality_and_catch() adds to.
  state[["catch"]] <- lapply(state[["F"]], function(mortality_F) 0)
  state
}

#' Spawning output and spawning biomass at the event's fraction of the year
#'
#' Spawning output, which recruitment reads, uses fecundity at age.
#' Spawning biomass uses weight at age. With no fecundity data they are the
#' same. Each is summed over categories.
#' @noRd
event_spawning_output <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  year <- state[["year"]]
  rows <- event[["categories"]]
  at_age <- biology[["by_year"]][[year]]
  in_rows <- function(values) values[rows, , drop = FALSE]
  mature_females <- in_rows(biology[["proportion_female"]]) *
    in_rows(state[["numbers"]]) *
    in_rows(at_age[["proportion_mature_at_age"]])
  # By category.
  biomass <- RTMB::rowSums(mature_females * in_rows(at_age[["weight_at_age"]]))
  output <- RTMB::rowSums(
    mature_females * in_rows(at_age[["fecundity_at_age"]])
  )
  for (row in seq_along(rows)) {
    state[["records"]][["spawning_biomass_by_category"]][[rows[row]]][year] <-
      biomass[row]
  }
  state[["records"]][["spawning_biomass"]][year] <- sum(biomass)
  state[["records"]][["spawning_output"]][year] <- sum(output)
  state
}

#' A survey's numbers at age at the event's fraction of the year
#'
#' q * selectivity * numbers, by category, at the time of the survey. The
#' numbers have declined by exp(-Z * fraction) since the start of the year.
#' @noRd
event_survey <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  year <- state[["year"]]
  fleet <- event[["fleet"]]
  rows <- event[["categories"]]
  at_age <- biology[["by_year"]][[year]]
  read <- survey_read_label(fleet, event[["fraction"]])
  surveyed <- at_age[["catchability"]][[fleet]][rows, , drop = FALSE] *
    at_age[["selectivity"]][[fleet]][rows, , drop = FALSE] *
    state[["numbers"]][rows, , drop = FALSE]
  for (row in seq_along(rows)) {
    state[["records"]][["survey"]][[read]][[rows[row]]][year, ] <-
      surveyed[row, , drop = FALSE]
  }
  state
}

#' A fleet's catch numbers at age over the year
#'
#' The catch is taken over each interval between events
#' (apply_mortality_and_catch() in R/core_schedule_step_year.R), so this event
#' at the end of the year records it. The
#' catch has 1 row per category the fleet fishes (`reach`).
#' @noRd
event_catch <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  year <- state[["year"]]
  fleet <- event[["fleet"]]
  rows <- event[["categories"]]
  catch_rows <- match(rows, biology[["fleets"]][[fleet]][["reach"]])
  for (row in seq_along(rows)) {
    category <- rows[row]
    state[["records"]][["catch_numbers_at_age"]][[fleet]][[category]][year, ] <-
      state[["catch"]][[fleet]][catch_rows[row], , drop = FALSE]
  }
  state
}

#' Ageing at the end of the year
#'
#' Each age moves up 1. The oldest age is a plus group that also keeps its
#' own survivors. The youngest age is empty until recruitment. Survival
#' deviations of the next year, if any, then multiply each age, plus group
#' included. The unfished history and the year after the last have none.
#' @noRd
event_ageing <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  n_ages <- biology[["n_ages"]]
  rows <- event[["categories"]]
  survivors <- state[["numbers"]][rows, , drop = FALSE]
  aged <- survivors
  aged[, -1] <- survivors[, -n_ages, drop = FALSE]
  aged[, 1] <- 0
  aged[, n_ages] <- aged[, n_ages, drop = FALSE] +
    survivors[, n_ages, drop = FALSE]
  deviation <- biology[["by_year"]][[state[["year"]] + 1]][[
    "survival_deviation"
  ]]
  if (!is.null(deviation) && !state[["unfished"]]) {
    aged <- aged * exp(deviation[rows, , drop = FALSE])
  }
  state[["numbers"]][rows, ] <- aged
  state
}

#' Recruitment at the end of the year, into the youngest age of next year
#'
#' Recruits come from the stock-recruit curve, at the spawning output of the
#' year `recruitment_lag` years before the year they enter, and the
#' recruitment process value of the year they enter. They are split among
#' categories by recruitment_proportion. Recruits after the last model year
#' have no process value. In the unfished history, recruits are R0.
#' @noRd
event_recruitment <- function(state, event, biology) {
  "[<-" <- RTMB::ADoverload("[<-")
  recruitment <- biology[["recruitment"]]
  entering <- state[["year"]] + 1
  if (state[["unfished"]]) {
    recruits <- recruitment[["rzero"]]
  } else {
    spawning_output <- state[["records"]][["spawning_output"]][
      entering - recruitment[["lag"]]
    ]
    stock_recruit_functions <- lapply(recruitment_forms, `[[`, "evaluate")
    from_curve <- call_module(
      stock_recruit_functions, recruitment[["type"]],
      spawning_biomass = spawning_output, phi_0 = recruitment[["phi_0"]],
      parameters = recruitment[["stock_recruit_parameters"]]
    )
    if (entering <= biology[["n_years"]]) {
      log_expected_recruitment <- log(from_curve)
      state[["records"]][["log_expected_recruitment"]][entering - 1] <-
        log_expected_recruitment
      recruits <- exp(call_module(
        recruitment_process_functions, recruitment[["process"]],
        log_expected_recruitment = log_expected_recruitment,
        process_value = recruitment[["process_values"]][entering - 1]
      ))
    } else {
      recruits <- from_curve
    }
  }
  state[["records"]][["expected_recruitment"]][entering] <- recruits
  for (category in event[["categories"]]) {
    share <- biology[["categories"]][[category]][["recruitment_proportion"]]
    state[["numbers"]][category, 1] <- recruits * share
  }
  state
}

#' A transition at the year boundary: fish move along its flows
#'
#' Every flow takes its proportion of the numbers before any fish move, so
#' the flows of 1 transition act at once (R/setup_transitions.R). Numbers are
#' moved, not lost: the fish a flow takes from 1 category are added to
#' another.
#'
#' The event runs at the end of year y, as the fish enter year y + 1, and
#' get_schedule() shows it at the start of year y + 1. Its proportions are
#' those of the year the fish enter, as recruits take the recruitment
#' process value of the year they enter. After the last year, and for a
#' transition constant over years, they are the last proportions.
#' @noRd
event_transition <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  transition <- biology[["transitions"]][[event[["name"]]]]
  flows <- transition[["flows"]]
  entering <- state[["year"]] + 1
  # [flow, age]
  proportions <- transition[["proportions"]][[
    min(entering, length(transition[["proportions"]]))
  ]]
  # Every flow reads the numbers before any fish move, so the result does not
  # depend on the order of the flows.
  numbers <- state[["numbers"]]
  for (flow in seq_len(nrow(flows))) {
    from <- flows[["from"]][flow]
    to <- flows[["to"]][flow]
    moved <- proportions[flow, , drop = FALSE] *
      numbers[from, , drop = FALSE]
    state[["numbers"]][from, ] <- state[["numbers"]][from, , drop = FALSE] -
      moved
    state[["numbers"]][to, ] <- state[["numbers"]][to, , drop = FALSE] + moved
  }
  state
}

#' The states of numbers at age replace the numbers above the youngest age
#'
#' The event runs at the end of year y, after ageing, transitions and
#' recruitment, as the fish enter year y + 1. The log of each category's
#' numbers at this point, the survivors of year y in their new ages and
#' categories, is the mean of the states of year y + 1
#' (log_predicted_numbers_at_age). The numbers then become exp(state). The
#' youngest age keeps its recruits. The schedule has the event only in a
#' model with states, and not at the end of the last model year, as the year
#' after it has no state. The unfished history has no states.
#' @noRd
event_states <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  if (state[["unfished"]]) {
    return(state)
  }
  entering <- state[["year"]] + 1
  for (category in event[["categories"]]) {
    state[["records"]][["log_predicted_numbers_at_age"]][[category]][
      entering - 1,
    ] <- log(state[["numbers"]][category, -1])
    state[["numbers"]][category, -1] <- exp(
      biology[["categories"]][[category]][["log_numbers_at_age"]][
        entering - 1,
      ]
    )
  }
  state
}

# The function of each event, by the name in its `run`.
event_functions <- list(
  mortality = event_mortality,
  spawning_output = event_spawning_output,
  survey = event_survey,
  catch = event_catch,
  ageing = event_ageing,
  transition = event_transition,
  recruitment = event_recruitment,
  states = event_states
)
