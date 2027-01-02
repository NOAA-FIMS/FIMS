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
# - Natural and fishing mortality: event_mortality() sets Z and F by
#   category at each edge of a fishing window, from the rates that
#   schedule_biology() and fleet_biology() make from the modules.
#   apply_mortality_and_catch() in R/core_schedule_step_year.R applies them
#   between events, event_pulse() takes the catch of a window of length 0,
#   and event_catch() records each fleet's catch at the end of its window.
# - Recruitment: event_recruitment(), from the stock-recruit and recruitment
#   process modules (R/module_recruitment.R), at the year boundary or at each
#   category's time in the year.
# - Ageing: event_ageing().
# - Transitions between categories: event_transition(), from the forms in
#   R/setup_transitions.R.
# - States of numbers at age: event_states(), from the Population
#   log_numbers_at_age rows.

#' Set the rates until the next rates event: Z, and F by fleet
#'
#' The fleets of the event's `fishing` fish until the next rates event. Each
#' has F at age divided by the length of its fishing window, so its F over
#' the window is the F of the year, and its window takes the year's catch.
#' Z is M plus the removal F of those fleets. The year after the last model
#' year uses the last year's rates. With no fishing, as in the unfished
#' schedule (unfished_schedule()), Z is M. The schedule sets the rates of
#' every category at once (build_schedule()), so Z is the whole [category,
#' age] matrix, and each fleet's F has 1 row per category it fishes.
#' @noRd
event_mortality <- function(state, event, biology) {
  rates <- biology[["by_year"]][[state[["year"]]]]
  removal <- fishing_removal(event[["fishing"]], rates, biology)
  state[["Z"]] <- rates[["mortality_M"]] + removal
  state[["F"]] <- list()
  for (fleet in names(event[["fishing"]])) {
    state[["F"]][[fleet]] <- rates[["fishing_mortality_at_age"]][[fleet]] /
      event[["fishing"]][[fleet]]
  }
  state
}

#' The removal F of some fleets, summed into a [category, age] matrix
#'
#' Each fleet's removal F at age of the year is divided by its value in
#' `lengths`. Fleets are summed in the order of the biology, as
#' category_biology() sums them, so a fleet fishing the whole year gives
#' the same Z.
#'
#' @param lengths Numbers to divide by, named by fleet, such as the lengths
#'   of their fishing windows.
#' @param rates The rates of the year (year_step_inputs()).
#' @param biology The biology of the population (schedule_biology()).
#' @noRd
fishing_removal <- function(lengths, rates, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  mortality_M <- rates[["mortality_M"]]
  removal <- array(0, dim(mortality_M), dimnames(mortality_M))
  fleets <- names(rates[["removal_mortality_at_age"]])
  for (fleet in fleets[fleets %in% names(lengths)]) {
    rows <- biology[["fleets"]][[fleet]][["reach"]]
    removal[rows, ] <- removal[rows, , drop = FALSE] +
      rates[["removal_mortality_at_age"]][[fleet]] / lengths[[fleet]]
  }
  removal
}

#' A pulse: fleets that take their catch at 1 time
#'
#' A fishing window of length 0, the limit of a short window with the same F.
#' M has no time to act, so the fleets of the event's `fishing` share the
#' fish by F alone. Numbers decline by exp(-R), where R is the sum of their
#' removal F, and each fleet catches F / R * N * (1 - exp(-R)) of its
#' categories, with F its capture F.
#' @noRd
event_pulse <- function(state, event, biology) {
  rates <- biology[["by_year"]][[state[["year"]]]]
  fleets <- names(event[["fishing"]])
  removal <- fishing_removal(
    stats::setNames(rep(1, length(fleets)), fleets), rates, biology
  )
  # (1 - exp(-R)) / R. expm1() keeps it exact for small R, and 1e-200
  # keeps it at 1, not 0 / 0, where no fleet removes fish.
  caught <- -expm1(-(removal + 1e-200)) / (removal + 1e-200)
  for (fleet in fleets) {
    rows <- biology[["fleets"]][[fleet]][["reach"]]
    state[["catch"]][[fleet]] <- state[["catch"]][[fleet]] +
      rates[["fishing_mortality_at_age"]][[fleet]] *
        state[["numbers"]][rows, , drop = FALSE] *
        caught[rows, , drop = FALSE]
  }
  state[["numbers"]] <- state[["numbers"]] * exp(-removal)
  state
}

#' Spawning output and spawning biomass at the event's fraction of the year
#'
#' Spawning output, which recruitment reads, uses fecundity at age.
#' Spawning biomass uses weight at age. With no fecundity data they are the
#' same. Proportion mature and weight at age are those at the spawning
#' fraction (schedule_biology()). Each is summed over categories.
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
  biomass <- RTMB::rowSums(
    mature_females * in_rows(at_age[["spawning_weight_at_age"]])
  )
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
#' numbers are those after the mortality and catch since the start of the
#' year. The record is that of the event's `read`, which has 1 time each
#' year.
#' @noRd
event_survey <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  year <- state[["year"]]
  fleet <- event[["fleet"]]
  rows <- event[["categories"]]
  at_age <- biology[["by_year"]][[year]]
  read <- event[["read"]]
  surveyed <- at_age[["catchability"]][[fleet]][rows, , drop = FALSE] *
    at_age[["selectivity"]][[fleet]][rows, , drop = FALSE] *
    state[["numbers"]][rows, , drop = FALSE]
  for (row in seq_along(rows)) {
    state[["records"]][["survey"]][[read]][[rows[row]]][year, ] <-
      surveyed[row, , drop = FALSE]
  }
  state
}

#' A fleet's catch numbers at age over its fishing window
#'
#' The catch is taken over each interval between events
#' (apply_mortality_and_catch() in R/core_schedule_step_year.R), and in a
#' pulse (event_pulse()), so this event at the end of the fleet's window
#' records it. The catch has 1 row per category the fleet fishes (`reach`).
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
#' included. The year after the last has none, and the unfished schedule
#' leaves them out (`event[["survival_deviations"]]` is FALSE).
#' @noRd
event_ageing <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  n_bins <- biology[["n_bins"]]
  rows <- event[["categories"]]
  survivors <- state[["numbers"]][rows, , drop = FALSE]
  aged <- survivors
  aged[, -1] <- survivors[, -n_bins, drop = FALSE]
  aged[, 1] <- 0
  aged[, n_bins] <- aged[, n_bins, drop = FALSE] +
    survivors[, n_bins, drop = FALSE]
  deviation <- biology[["by_year"]][[state[["year"]] + 1]][[
    "survival_deviation"
  ]]
  if (!is.null(deviation) && event[["survival_deviations"]]) {
    aged <- aged * exp(deviation[rows, , drop = FALSE])
  }
  state[["numbers"]][rows, ] <- aged
  state
}

#' Growth at the end of the year, in a length-structured model
#'
#' The fish of each category move between length bins by the growth matrix
#' of their category and year, G[from, to], whose rows sum to 1
#' (R/module_growth.R). So fish are moved, not lost, and the last bin keeps
#' the fish that stay in it. Growth matrices by year have 1 per model year
#' and 1 for the year after the last.
#' @noRd
event_growth <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  for (category in event[["categories"]]) {
    growth_matrix <- biology[["growth_matrix"]][[category]]
    if (is.list(growth_matrix)) {
      growth_matrix <- growth_matrix[[state[["year"]]]]
    }
    state[["numbers"]][category, ] <-
      state[["numbers"]][category, , drop = FALSE] %*% growth_matrix
  }
  state
}

#' Recruitment into the youngest age
#'
#' Recruits are labeled by the year they enter. At the year boundary, the end
#' of year y, they enter year y + 1. Within the year they enter year y at
#' the event's time. Each year has 1 number of recruits, split among
#' categories by recruitment_proportion, and each category's recruits enter
#' at its time (recruitment_events() in R/build_schedule.R).
#'
#' The first event of a year's recruits computes them from the stock-recruit
#' curve, at the spawning output of the year `recruitment_lag` years before
#' the year they enter, and the recruitment process value of that year. It
#' records each category's share. Recruits after the last model year have no
#' process value. With a projection whose recruitment is the mean or median
#' of some years (add_projection()), the recruits of each projection year
#' and of the year after the last are that statistic. The curve is also
#' recorded in those years, so the log_r process keeps its mean there. Every
#' event adds the recorded recruits of its categories.
#' The first year's recruits are recorded from the initial numbers, and the
#' unfished history's are R0 times each category's share (run_history() in
#' R/core_schedule_step_year.R). In a length-structured model, each
#' category's recruits enter the length bins by its recruit size.
#' @noRd
event_recruitment <- function(state, event, biology) {
  "[<-" <- RTMB::ADoverload("[<-")
  recruitment <- biology[["recruitment"]]
  year <- if (event[["boundary"]]) state[["year"]] + 1 else state[["year"]]
  if (event[["from_curve"]]) {
    spawning_output <- state[["records"]][["spawning_output"]][
      year - recruitment[["lag"]]
    ]
    stock_recruit_functions <- lapply(recruitment_forms, `[[`, "evaluate")
    from_curve <- call_module(
      stock_recruit_functions, recruitment[["type"]],
      spawning_biomass = spawning_output, phi_0 = recruitment[["phi_0"]],
      parameters = recruitment[["stock_recruit_parameters"]]
    )
    if (year <= biology[["n_years"]]) {
      log_expected_recruitment <- log(from_curve)
      state[["records"]][["log_expected_recruitment"]][year - 1] <-
        log_expected_recruitment
      recruits <- exp(call_module(
        recruitment_process_functions, recruitment[["process"]],
        log_expected_recruitment = log_expected_recruitment,
        process_value = recruitment[["process_values"]][year - 1]
      ))
    } else {
      recruits <- from_curve
    }
    # With fixed projection recruitment (run_history()), each projection year
    # and the year after the last take the mean or median of the recruits of
    # `recruitment_years`, all before the first projection year.
    if (utils::hasName(recruitment, "projected") &&
      year >= recruitment[["projected"]][["first_year"]]) {
      projected <- recruitment[["projected"]]
      past <- state[["records"]][["expected_recruitment"]][projected[["years"]]]
      recruits <- year_statistic(
        lapply(seq_along(past), function(position) past[position]),
        projected[["statistic"]]
      )
    }
    state[["records"]][["expected_recruitment"]][year] <- recruits
    for (category in recruitment[["categories"]]) {
      share <- biology[["categories"]][[category]][["recruitment_proportion"]]
      state[["records"]][["expected_recruitment_by_category"]][[category]][
        year
      ] <- recruits * share
    }
  }
  recruit_size <- biology[["recruit_size"]]
  for (category in event[["categories"]]) {
    recruits <-
      state[["records"]][["expected_recruitment_by_category"]][[category]][year]
    if (is.null(recruit_size)) {
      state[["numbers"]][category, 1] <- state[["numbers"]][category, 1] +
        recruits
    } else {
      state[["numbers"]][category, ] <- state[["numbers"]][category, ] +
        recruits * recruit_size[category, ]
    }
  }
  state
}

#' A transition: fish move along its flows
#'
#' Every flow takes its proportion of the numbers before any fish move, so
#' the flows of 1 transition act at once (R/setup_transitions.R). Numbers are
#' moved, not lost: the fish a flow takes from 1 category are added to
#' another.
#'
#' A transition within the year reads the proportions of its year. A
#' transition at the year boundary runs at the end of year y, as the fish
#' enter year y + 1, and get_schedule() shows it at the start of year y + 1.
#' Its proportions are those of the year the fish enter, as recruits take
#' the recruitment process value of the year they enter. After the last
#' year, and for a transition constant over years, they are the last
#' proportions.
#' @noRd
event_transition <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  transition <- biology[["transitions"]][[event[["name"]]]]
  flows <- transition[["flows"]]
  year <- if (event[["boundary"]]) state[["year"]] + 1 else state[["year"]]
  # [flow, age]
  proportions <- transition[["proportions"]][[
    min(year, length(transition[["proportions"]]))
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
#' after it has no state. The unfished schedule has no states.
#' @noRd
event_states <- function(state, event, biology) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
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
  pulse = event_pulse,
  spawning_output = event_spawning_output,
  survey = event_survey,
  catch = event_catch,
  ageing = event_ageing,
  growth = event_growth,
  transition = event_transition,
  recruitment = event_recruitment,
  states = event_states
)
