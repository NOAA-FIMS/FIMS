# Events: what happens at each point of the year
#
# The schedule (R/schedule.R) lists each year's events in order, and
# step_year() (R/step_year.R) runs them. Each event is 1 function here,
# found by the name in the event's `run`, and get_schedule() prints that
# name. Every event function takes the state of the population, the event
# and the biology by category (schedule_biology()), and returns the state.
#
# The state holds numbers at age by category at the current time, this
# year's rates, the catch taken so far this year, and the records of each
# year, which the model reports and the likelihood reads.
#
# Where to find each process:
# - Natural and fishing mortality: event_mortality() reads M and F by
#   category, made by schedule_biology() from the modules.
# - Recruitment: event_recruitment(), from the stock-recruit and recruitment
#   process modules (R/recruitment.R).
# - Ageing: event_ageing().
# - Transitions between categories: event_transition(), from the forms in
#   R/transitions.R.

#' Set the year's rates: Z by category, and F by fleet and category
#'
#' Rates are constant within the year. The year after the last model year
#' uses the last year's rates. With no fishing (the unfished history), Z is
#' M.
#' @noRd
event_mortality <- function(state, event, biology) {
  row <- min(state[["year"]], biology[["n_years"]])
  for (category in event[["categories"]]) {
    by_category <- biology[["categories"]][[category]]
    if (state[["unfished"]]) {
      state[["Z"]][[category]] <- by_category[["mortality_M"]][row, ]
    } else {
      state[["Z"]][[category]] <- by_category[["mortality_Z"]][row, ]
      for (fleet in by_category[["fleets"]]) {
        state[["F"]][[fleet]][[category]] <-
          biology[["fleets"]][[fleet]][["fishing_mortality_at_age"]][[category]][row, ]
        state[["catch"]][[fleet]][[category]] <- 0
      }
    }
  }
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
  biomass <- list()
  output <- list()
  for (category in event[["categories"]]) {
    by_category <- biology[["categories"]][[category]]
    mature_females <- by_category[["proportion_female"]] *
      state[["numbers"]][[category]] *
      by_category[["proportion_mature_at_age"]][year, ]
    biomass[[category]] <- sum(
      mature_females * by_category[["weight_at_age"]][year, ]
    )
    output[[category]] <- if (is.null(by_category[["fecundity_at_age"]])) {
      biomass[[category]]
    } else {
      sum(mature_females * by_category[["fecundity_at_age"]][year, ])
    }
    state[["records"]][["spawning_biomass_by_category"]][[category]][year] <-
      biomass[[category]]
  }
  state[["records"]][["spawning_biomass"]][year] <-
    Reduce(`+`, biomass[event[["categories"]]])
  state[["records"]][["spawning_output"]][year] <-
    Reduce(`+`, output[event[["categories"]]])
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
  fleet_biology <- biology[["fleets"]][[fleet]]
  read <- survey_read_label(fleet, event[["fraction"]])
  for (category in event[["categories"]]) {
    state[["records"]][["survey"]][[read]][[category]][year, ] <-
      fleet_biology[["catchability"]][[category]][year] *
        fleet_biology[["selectivity"]][[category]][year, ] *
        state[["numbers"]][[category]]
  }
  state
}

#' A fleet's catch numbers at age over the year
#'
#' The catch is taken over each interval between events (decline() in
#' R/step_year.R), so this event at the end of the year records it.
#' @noRd
event_catch <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  year <- state[["year"]]
  fleet <- event[["fleet"]]
  for (category in event[["categories"]]) {
    state[["records"]][["catch_numbers_at_age"]][[fleet]][[category]][year, ] <-
      state[["catch"]][[fleet]][[category]]
  }
  state
}

#' Ageing at the end of the year
#'
#' Each age moves up 1. The oldest age is a plus group that also keeps its
#' own survivors. The youngest age is empty until recruitment.
#' @noRd
event_ageing <- function(state, event, biology) {
  # RTMB: lets c(0, value) and `x[i] <- value` keep AD values.
  "c" <- RTMB::ADoverload("c")
  "[<-" <- RTMB::ADoverload("[<-")
  n_ages <- biology[["n_ages"]]
  for (category in event[["categories"]]) {
    survivors <- state[["numbers"]][[category]]
    aged <- c(0, survivors[-n_ages])
    aged[n_ages] <- aged[n_ages] + survivors[n_ages]
    state[["numbers"]][[category]] <- aged
  }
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
    from_curve <- call_module(
      recruitment_functions, recruitment[["type"]],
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
    state[["numbers"]][[category]][1] <- if (is.null(share)) {
      recruits
    } else {
      recruits * share
    }
  }
  state
}

#' A transition at the year boundary: fish move along its flows
#'
#' Every flow takes its proportion of the numbers before any fish move, so
#' the flows of 1 transition act at once (R/transitions.R). Numbers are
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
  transition <- biology[["transitions"]][[event[["name"]]]]
  flows <- transition[["flows"]]
  entering <- state[["year"]] + 1
  proportions <- transition[["proportions"]][[
    min(entering, length(transition[["proportions"]]))
  ]]
  numbers <- state[["numbers"]]
  for (flow in seq_len(nrow(flows))) {
    from <- flows[["from"]][flow]
    to <- flows[["to"]][flow]
    moved <- proportions[[flow]] * numbers[[from]]
    state[["numbers"]][[from]] <- state[["numbers"]][[from]] - moved
    state[["numbers"]][[to]] <- state[["numbers"]][[to]] + moved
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
  recruitment = event_recruitment
)
