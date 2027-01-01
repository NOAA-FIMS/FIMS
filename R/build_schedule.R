# The schedule: the order of events within each year
#
# The build makes 1 list of events per model year before the model is
# recorded, and get_schedule() prints it. Each event sets rates, changes
# numbers or observes them, at a fraction of the year, and names its function
# in `event_functions` (R/core_schedule_events.R). step_year()
# (R/core_schedule_step_year.R) runs a year's events in order. Between events,
# numbers decline by exp(-Z dt) and fleets take their catch
# (apply_mortality_and_catch()).
#
# Each fleet fishes in 1 window a year, from its catch rows (catch_windows()
# in R/data_types.R), the whole year by default. Rates are set at each edge
# of a window, so they are constant between 2 edges. A window of length 0 is
# a pulse, an event that takes its catch at once. Each fleet's catch is
# recorded at the end of its window.
#
# Ageing and the states of numbers at age happen at the year boundary, and so
# do recruitment and transitions at time 0. The code runs them as the last
# events of the year before, and get_schedule() prints them at fraction 0, the
# start of the year they begin. Recruitment and transitions with a later time
# happen at that time within the year.

# Events at the same time follow this order of process phases, never the order
# the user wrote things in. At the year boundary: ageing (growth in a
# length-structured model), transitions, then recruitment, so new recruits
# do not move in their first year, then the states of numbers at age, whose
# mean is the numbers after the other 3.
# Within the year: rates, then observations of numbers, then pulses, then the
# record of each fleet's catch, then transitions and recruitment. So a survey
# at the time of a pulse counts the fish before it, a fleet's catch includes
# its pulse, and a survey at the time recruits enter does not count them.
# Change this 1 line to change the rule.
event_phase_order <- c(
  "rates", "observe", "pulse", "catch", "ageing", "growth", "transition",
  "recruitment", "states"
)

#' Read the schedule inputs from the parameter tibble
#'
#' A transition's time is a Transition row with the label
#' `transition_fraction`, which add_transition() writes. Transitions have no
#' module declaration, so this 1 label is named here.
#'
#' @param parameters The parameter tibble.
#' @param years The model years.
#' @return A list with `spawning_fraction` (1 value per model year),
#'   `recruitment_lag`, the `recruitment_fraction` rows, which the build
#'   reads by category (recruitment_fractions()), `transition_fraction` (by
#'   transition name, 1 value per model year), and the `parameters` without
#'   the input rows.
#' @noRd
read_schedule_inputs <- function(parameters, years) {
  # Rows declared `is_input` place events in the year, so the build reads
  # them and leaves them out of the RTMB parameters.
  is_transition_time <- parameters[["module_name"]] %in% "Transition" &
    parameters[["label"]] %in% "transition_fraction"
  is_input <- parameter_rules(parameters)[["is_input"]] | is_transition_time
  rules <- dplyr::filter(declared_rules(), .data[["is_input"]])
  # A row with an input label and another module name is read by nothing, so
  # its value would be lost with no message.
  is_misplaced <- parameters[["label"]] %in% rules[["label"]] & !is_input
  if (any(is_misplaced)) {
    misplaced <- dplyr::distinct(
      parameters[is_misplaced, ], .data[["label"]], .data[["module_name"]]
    )
    needed <- rules[["module_name"]][
      match(misplaced[["label"]], rules[["label"]])
    ]
    misplaced_message <- purrr::pmap_chr(
      list(misplaced[["label"]], misplaced[["module_name"]], needed),
      function(label, module_name, needed) {
        cli::format_inline(
          "{.val {label}} has the {.var module_name} {.val {module_name}},
          not {.val {needed}}."
        )
      }
    )
    names(misplaced_message) <- rep("*", length(misplaced_message))
    cli::cli_abort(c(
      "x" = "Schedule input rows have the wrong {.var module_name}.",
      misplaced_message
    ))
  }
  inputs <- parameters[is_input, ]
  # A row with no estimation_type is constant (initialize_parameters()). A
  # derived row would be read as a fixed value too.
  not_constant <- inputs[!inputs[["estimation_type"]] %in% c("constant", NA), ]
  if (nrow(not_constant) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {unique(not_constant[['label']])}} {?is/are} not constant:
      {.var estimation_type}
      {.val {unique(not_constant[['estimation_type']])}}.",
      "i" = "Schedule inputs place events in the year when the model is
      built, so they are constant.",
      "i" = "Find the rows with {.code dplyr::filter(parameters, label ==
      \"{not_constant[['label']][1]}\", !estimation_type %in%
      c(\"constant\", NA))}."
    ))
  }
  # Recruitment times can differ by category, such as a spring and a fall
  # settlement.
  axes_used <- setdiff(names(inputs), partition_reserved_names)
  has_levels <- !is.na(as.matrix(inputs[axes_used]))
  if (any(has_levels[inputs[["label"]] != "recruitment_fraction", ])) {
    cli::cli_abort(c(
      "x" = "Schedule inputs other than {.val recruitment_fraction} have axis
      levels.",
      "i" = "Spawning, the recruitment lag, and transition times are read
      for the whole population, so their rows have {.code NA} on every
      axis."
    ))
  }
  spawning_fraction <- fraction_by_year(
    dplyr::filter(inputs, .data[["label"]] == "spawning_fraction"),
    cli::format_inline("{.val spawning_fraction}"), years
  )
  transition_rows <- dplyr::filter(
    inputs, .data[["module_name"]] %in% "Transition"
  )
  transition_fraction <- lapply(
    split(transition_rows, transition_rows[["transition_name"]]),
    function(rows) {
      fraction_by_year(
        rows,
        cli::format_inline(
          "{.val transition_fraction} of the transition
          {.val {rows[['transition_name']][1]}}"
        ),
        years
      )
    }
  )
  lag_rows <- dplyr::filter(inputs, .data[["label"]] == "recruitment_lag")
  recruitment_lag <- 1L
  if (nrow(lag_rows) > 0) {
    if (nrow(lag_rows) > 1 || lag_rows[["value"]] < 0 ||
      lag_rows[["value"]] != round(lag_rows[["value"]])) {
      cli::cli_abort(c(
        "x" = "{.val recruitment_lag} is {.val {lag_rows[['value']]}}.",
        "i" = "Give 1 row with a whole number of years, 0 or more."
      ))
    }
    recruitment_lag <- as.integer(lag_rows[["value"]])
  }
  list(
    spawning_fraction = spawning_fraction,
    recruitment_lag = recruitment_lag,
    recruitment_fraction = dplyr::filter(
      inputs, .data[["label"]] == "recruitment_fraction"
    ),
    transition_fraction = transition_fraction,
    parameters = parameters[!is_input, ]
  )
}

#' A fraction of the year in each model year, from its input rows
#'
#' @param rows The rows of 1 input, such as the `spawning_fraction` rows: 1
#'   row with a `timing` of `NA`, or 1 row for each model year.
#' @param name The input's name as message text (cli::format_inline()).
#' @param years The model years.
#' @return 1 fraction per model year, 0 with no rows.
#' @noRd
fraction_by_year <- function(rows, name, years) {
  fraction <- rep(0, length(years))
  if (nrow(rows) == 1 && is.na(rows[["timing"]])) {
    fraction[] <- rows[["value"]]
  } else if (nrow(rows) > 0) {
    if (!setequal(rows[["timing"]], years) ||
      anyDuplicated(rows[["timing"]]) > 0) {
      cli::cli_abort(c(
        "x" = "{name} has rows for the years {.val {rows[['timing']]}}.",
        "i" = "Give 1 row with a {.var timing} of {.code NA}, or 1 row for
        each model year."
      ))
    }
    fraction <- rows[["value"]][match(years, rows[["timing"]])]
  }
  if (any(fraction < 0 | fraction >= 1)) {
    cli::cli_abort(c(
      "x" = "{name} has values outside 0 to 1: {.val {unique(fraction)}}.",
      "i" = "It is a fraction of the year, from 0 up to but not including
      1."
    ))
  }
  fraction
}

#' 1 event of the schedule
#'
#' @param fraction The fraction of the year, 0 to 1.
#' @param kind "rates", "change" or "observe".
#' @param name The name shown by get_schedule().
#' @param run The name of its function in `event_functions`.
#' @param phase Its phase in `event_phase_order`, for ties.
#' @param categories The rows of the category table it acts on.
#' @param needs,makes The names it reads and makes, for the check pass. A
#'   name made in 1 year ends in the year, in brackets.
#' @param fleet The fleet of a survey or catch event.
#' @param boundary TRUE for an event at the year boundary.
#' @param flows The printed flows of a transition, such as "west -> east".
#' @param fishing For a rates event, the length of the fishing window of
#'   each fleet that fishes until the next rates event, named by fleet. For a
#'   pulse, 0 for each fleet that takes its catch.
#' @param read For a survey event, the label of its read
#'   (survey_read_label()).
#' @param survival_deviations For ageing, TRUE to apply the survival
#'   deviations of the year the fish age into.
#' @param from_curve For recruitment, TRUE when the event computes the
#'   year's recruits from the stock-recruit curve and records them for every
#'   category, FALSE when it reads the recruits recorded for its year
#'   (event_recruitment()).
#' @noRd
schedule_event <- function(fraction, kind, name, run, phase, categories,
                           needs = character(0), makes = character(0),
                           fleet = NA_character_, boundary = FALSE,
                           flows = character(0), fishing = numeric(0),
                           read = NA_character_, survival_deviations = FALSE,
                           from_curve = FALSE) {
  list(
    fraction = fraction, order = NA_integer_, kind = kind, name = name,
    run = run, phase = phase, categories = categories, needs = needs,
    makes = makes, fleet = fleet, boundary = boundary, flows = flows,
    fishing = fishing, read = read,
    survival_deviations = survival_deviations, from_curve = from_curve
  )
}

#' Sort a year's events and number them
#'
#' By fraction, then events at the year boundary last, then phase
#' (`event_phase_order`), then the order the build made them in. Events still
#' tied after these keys give the same result in any order, such as 2
#' observations or 2 transitions on separate categories.
#' @noRd
sort_events <- function(events) {
  fraction <- vapply(events, `[[`, numeric(1), "fraction")
  boundary <- vapply(events, `[[`, logical(1), "boundary")
  phase <- match(vapply(events, `[[`, character(1), "phase"), event_phase_order)
  events <- events[order(fraction, boundary, phase, seq_along(events))]
  for (i in seq_along(events)) {
    events[[i]][["order"]] <- i
  }
  events
}

#' The name a survey read or a fleet's catch makes in 1 year
#' @noRd
survey_read_name <- function(read, year) {
  paste0("survey:", read, "[", year, "]")
}
#' @rdname survey_read_name
#' @noRd
catch_name <- function(fleet, year) {
  paste0("catch:", fleet, "[", year, "]")
}

#' The survey reads of each fleet: 1 per set of times its data need
#'
#' A read has 1 time in each model year. Every fleet has a primary read, as
#' the model predicts an index for every fleet. It is at the times of the
#' first of these the fleet has: its index with no axis levels, its other
#' data sets with no levels, its index by level, or its other data sets. A
#' fleet with no survey data is read at 0 in every year. Each fleet has 1
#' more read for each other set of times its survey data have.
#'
#' @param components The data components (observation_components()).
#' @param fleet_names The fleets of the model.
#' @param n_years The number of model years.
#' @return A tibble with 1 row per read: `fleet`, its label `read`
#'   (survey_read_label()), `fractions` (a list column with its time in each
#'   model year) and whether it is the fleet's `primary` read, which its
#'   reported index uses.
#' @noRd
survey_reads <- function(components, fleet_names, n_years) {
  reads <- purrr::map(fleet_names, function(fleet) {
    fleet_components <- Filter(function(component) {
      component[["fleet"]] == fleet && component[["source"]] == "survey"
    }, components)
    times <- lapply(fleet_components, `[[`, "fractions")
    types <- vapply(fleet_components, `[[`, character(1), "data_type")
    has_levels <- vapply(fleet_components, function(component) {
      any(!is.na(unlist(component[["key"]])))
    }, logical(1))
    # Data with no levels are the fleet's own, so they set the fleet's
    # primary read even when its index is given only by axis level, such as
    # sex (time_years_without_rows()).
    primary <- c(
      times[types == "index" & !has_levels], times[!has_levels],
      times[types == "index"], times, list(rep(0, n_years))
    )[[1]]
    times <- unique(c(list(primary), unname(times)))
    tibble::tibble(
      fleet = fleet,
      read = vapply(times, function(fractions) {
        survey_read_label(fleet, fractions)
      }, character(1)),
      fractions = times,
      primary = seq_along(times) == 1
    )
  })
  dplyr::bind_rows(reads)
}

#' The time of year at which each event reads weight, length, and maturity
#' at age
#'
#' Spawning reads them at the spawning fraction, and a survey at the time of
#' its read. A fleet's catch is taken through its fishing window, so the catch
#' reads them at the window's midpoint, 0.5 for a fleet that fishes the whole
#' year. A pulse reads them at its time. Each time has 1 fraction in each
#' model year and in the year after the last, which repeats the last year's
#' fraction.
#'
#' @param spawning_fraction The spawning fraction in each model year.
#' @param reads The survey reads (survey_reads()).
#' @param windows The fishing windows of the fleets with catch data
#'   (catch_windows()), with `year` from 1 to `n_years`. A year with no row
#'   is the whole year, as in build_schedule().
#' @param n_years The number of model years.
#' @return A named list of fractions: `spawning`, each survey read by its
#'   label (survey_read_label()), and each fleet with catch data by its
#'   catch time name (catch_time_name()).
#' @noRd
event_times <- function(spawning_fraction, reads, windows, n_years) {
  catch_fleets <- unique(windows[["fleet"]])
  catch <- lapply(catch_fleets, function(fleet) {
    fleet_windows <- windows[windows[["fleet"]] == fleet, ]
    row <- match(seq_len(n_years), fleet_windows[["year"]])
    (dplyr::coalesce(fleet_windows[["start"]][row], 0) +
      dplyr::coalesce(fleet_windows[["end"]][row], 1)) / 2
  })
  times <- c(
    list(spawning = spawning_fraction),
    stats::setNames(reads[["fractions"]], reads[["read"]]),
    stats::setNames(catch, catch_time_name(catch_fleets))
  )
  lapply(times, function(fractions) c(fractions, fractions[n_years]))
}

#' The name of a fleet's catch time in event_times()
#'
#' @param fleet Fleet names.
#' @return The name of each fleet's catch time, such as "catch:fleet1".
#' @noRd
catch_time_name <- function(fleet) {
  # recycle0 gives no names for no fleets, rather than "catch:".
  paste0("catch:", fleet, recycle0 = TRUE)
}

#' The categories each fleet fishes
#'
#' A fleet fishes the categories that its catch rows with a value, 0
#' included, cover in some year, and of those the ones whose Fmort_multiplier
#' is not 0. A missing catch (-999) says nothing about where a fleet fishes,
#' as in other models, where the user names a fleet's area or categories.
#' Fleets without catch, such as surveys, fish no category. Categories a
#' fleet does not fish are left out of the model, so no F or catch is
#' computed for them on the tape or in the report. With no Fmort_multiplier
#' rows, a fleet fishes every category its catch rows cover.
#'
#' @param parameters The parameter tibble.
#' @param components The data components (observation_components()).
#' @param categories The category table.
#' @param fleet_names The fleets of the model.
#' @return A named list of category rows by fleet.
#' @noRd
fleet_reach <- function(parameters, components, categories, fleet_names) {
  lapply(stats::setNames(fleet_names, fleet_names), function(fleet) {
    covered <- sort(unique(as.integer(unlist(lapply(
      catch_components(components, fleet), `[[`, "categories"
    )))))
    multipliers <- fmort_multipliers(parameters, fleet, categories)
    covered[multipliers[covered] != 0]
  })
}

#' A fleet's catch components with at least 1 catch that is not missing
#'
#' Catch of any disposition, all of it, retained or discarded
#' (`catch_amount_types`), says where and when the fleet fishes.
#' @noRd
catch_components <- function(components, fleet) {
  Filter(function(component) {
    component[["fleet"]] == fleet &&
      component[["data_type"]] %in% catch_amount_types &&
      any(component[["rows"]][["observed"]] != -999)
  }, components)
}

#' A fleet's Fmort_multiplier in each category
#'
#' Each category reads its most specific row (category_rows()). A category
#' with no row reads 1, so a fleet with no rows fishes at its full F
#' everywhere.
#' @noRd
fmort_multipliers <- function(parameters, fleet, categories) {
  rows <- dplyr::filter(
    parameters,
    .data[["fleet"]] %in% .env[["fleet"]],
    .data[["label"]] == "Fmort_multiplier"
  )
  read <- category_rows(rows, categories)[["rows"]]
  vapply(read, function(category_rows) {
    if (length(category_rows) == 0) 1 else rows[["value"]][category_rows[1]]
  }, numeric(1))
}

#' Problems with a model's F rows
#'
#' F follows the catch rows (setup_default_Fleet()), and Fmort_multiplier is
#' a fixed number from 0 to 1 that scales F in a category. Each value of
#' Fmort needs a multiplier of 1 in at least 1 category that reads it, so
#' Fmort is always F where the fleet fishes hardest. An estimated ratio
#' between levels goes in Fmort instead, where an estimated multiplier
#' would be a 2nd parameter for the same ratio. A fleet without catch fishes
#' no category, so its Fmort rows must be constant. A composition of a
#' fleet's catch needs a category the fleet fishes. A fleet whose catch is
#' -999 in every year would fish no category, so it stops the build at once.
#'
#' @param parameters The parameter tibble, without Partition rows.
#' @param components The data components.
#' @param categories The category table.
#' @param reach The categories each fleet fishes (fleet_reach()).
#' @param years The model years.
#' @param data_columns The columns of the data.
#' @return A character vector with 1 message per problem.
#' @noRd
check_fishing_rows <- function(parameters, components, categories, reach,
                               years, data_columns) {
  labels <- category_labels(categories)
  problems <- character(0)
  multiplier_rows <- dplyr::filter(
    parameters, .data[["label"]] %in% "Fmort_multiplier"
  )
  fishing_fleets <- unique(vapply(Filter(function(component) {
    component[["data_type"]] %in% catch_amount_types
  }, components), `[[`, character(1), "fleet"))
  # A fleet whose catch is all -999 fishes no category (fleet_reach()), so
  # nothing reads its F, catch or compositions. Without catch rows, its
  # compositions would be read as a survey's, which is another model.
  missing_catch <- Filter(function(fleet) {
    length(catch_components(components, fleet)) == 0
  }, fishing_fleets)
  if (length(missing_catch) > 0) {
    cli::cli_abort(c(
      "x" = "Every catch value of {cli::qty(length(missing_catch))}fleet{?s}
      {.val {missing_catch}} is -999, so the schedule core fishes no category
      for {?it/them}.",
      "i" = "A fleet fishes the categories its catch rows cover with a value
      other than -999. For a fishery, give known catch, or 0, in at least 1
      year. If the fleet does not fish, such as a survey, remove its catch
      rows and rerun {.fn setup_default_parameters}.",
      "i" = "Count the missing catch values of each fleet with
      {.code dplyr::count(dplyr::filter(get_data(data), type == \"catch\"),
      fleet, observed == -999)}."
    ))
  }
  no_catch <- setdiff(multiplier_rows[["fleet"]], fishing_fleets)
  if (length(no_catch) > 0) {
    problems <- c(problems, cli::format_inline(
      "{.val Fmort_multiplier} rows were given for {.val {no_catch}}, which
      {?has/have} no catch data. A fleet without catch fishes no category."
    ))
  }
  # Nothing reads the F of a fleet without catch, so an estimated Fmort
  # would have a gradient of 0 and make the Hessian singular. The loop below
  # checks the fleets with catch. A row with no estimation_type is constant.
  unused_f_rows <- dplyr::filter(
    parameters,
    .data[["label"]] %in% "Fmort",
    !.data[["fleet"]] %in% fishing_fleets,
    !.data[["estimation_type"]] %in% c("constant", NA)
  )
  if (nrow(unused_f_rows) > 0) {
    unused_f_fleets <- unique(unused_f_rows[["fleet"]])
    problems <- c(problems, cli::format_inline(
      "{.val Fmort} is estimated for {.val {unused_f_fleets}}, which
      {?has/have} no catch data. A fleet without catch data takes no fish, so
      nothing reads its F. Keep
      {cli::qty(length(unused_f_fleets))}{?its/their} {.val Fmort} rows
      constant, as {.fn setup_default_parameters} writes them."
    ))
  }
  # setup_default_parameters() writes exp(-200), which takes no fish. Any
  # other constant F of a fleet without catch would be left out of Z with no
  # message. The value is compared relative to exp(-200), as the tolerance
  # of near() is absolute.
  ignored_f_rows <- dplyr::filter(
    parameters,
    .data[["label"]] %in% "Fmort",
    !.data[["fleet"]] %in% fishing_fleets,
    .data[["estimation_type"]] %in% c("constant", NA),
    !dplyr::near(.data[["value"]] / exp(-200), 1)
  )
  if (nrow(ignored_f_rows) > 0) {
    ignored_f_fleets <- unique(ignored_f_rows[["fleet"]])
    problems <- c(problems, cli::format_inline(
      "{.val Fmort} of {.val {ignored_f_fleets}} is not the exp(-200) that
      {.fn setup_default_parameters} writes, but
      {cli::qty(length(ignored_f_fleets))}{?it has/they have} no catch data. A
      fleet without catch data takes no fish, so nothing reads its F. To fish
      with {?this fleet/these fleets}, give {?it/them} catch data."
    ))
  }
  # A prior on the F of a fleet without catch would add to the objective,
  # though nothing reads that F. A table with no priors has no target_label
  # column.
  f_prior_rows <- if (utils::hasName(parameters, "target_label")) {
    dplyr::filter(
      parameters,
      .data[["distribution_type"]] %in% "prior",
      .data[["target_label"]] %in% c("Fmort", "log_Fmort"),
      !.data[["fleet"]] %in% fishing_fleets
    )
  }
  f_prior_fleets <- unique(f_prior_rows[["fleet"]])
  if (length(f_prior_fleets) > 0) {
    problems <- c(problems, cli::format_inline(
      "A prior is given on {.val Fmort} of {.val {f_prior_fleets}}, which
      {?has/have} no catch data. A fleet without catch data takes no fish, so
      nothing reads its F. Remove the prior."
    ))
  }
  # A row with no estimation_type is constant (initialize_parameters()).
  is_estimated <- !multiplier_rows[["estimation_type"]] %in% c("constant", NA)
  if (any(is_estimated)) {
    problems <- c(problems, cli::format_inline(
      "{.val Fmort_multiplier} is estimated for
      {.val {unique(multiplier_rows[['fleet']][is_estimated])}}. It is a fixed
      number. For F that differs by level, give {.val Fmort} rows by
      level, such as with {.code add_process(log(Fmort) ~ factor(year):area,
      module_name = \"Fleet\", fleet = ...)}."
    ))
  }
  has_timing <- !is.na(multiplier_rows[["timing"]])
  if (any(has_timing)) {
    problems <- c(problems, cli::format_inline(
      "{.val Fmort_multiplier} rows of
      {.val {unique(multiplier_rows[['fleet']][has_timing])}} have a timing.
      A multiplier is the same in every year."
    ))
  }
  is_in_range <- multiplier_rows[["value"]] >= 0 &
    multiplier_rows[["value"]] <= 1
  if (!all(is_in_range %in% TRUE)) {
    problems <- c(problems, cli::format_inline(
      "{.val Fmort_multiplier} values must be from 0 to 1, not
      {.val {multiplier_rows[['value']][!is_in_range %in% TRUE]}}."
    ))
  }
  for (fleet in intersect(names(reach), fishing_fleets)) {
    fished <- reach[[fleet]]
    # A catch of 0 where the fleet does not fish agrees with the model.
    for (component in catch_components(components, fleet)) {
      if (any(component[["rows"]][["observed"]] > 0) &&
        length(intersect(component[["categories"]], fished)) == 0) {
        problems <- c(problems, cli::format_inline(
          "Fleet {.val {fleet}} has catch for {.val
          {labels[component[['categories']]]}}, but its
          {.val Fmort_multiplier} is 0 there, so it catches nothing."
        ))
      }
    }
    # A composition of a fleet with catch comes from its catch in the
    # composition's categories, which is 0 where the fleet does not fish, so
    # the expected proportions would be 0 / 0. So would a share of the catch
    # retained or discarded. An index reads the fleet's survey numbers,
    # which every category has. A composition with only missing values
    # (-999) adds nothing to the likelihood, as for catch
    # (catch_components()). Data types with the source "catch" that are
    # neither catch nor a composition, such as parent_offspring in the
    # vignette on adding a module, are not checked. Their expected values
    # need not be shares of the fleet's catch, so they need not be 0 / 0
    # where it does not fish.
    for (component in components) {
      data_type <- component[["data_type"]]
      is_share_of_catch <- component[["fleet"]] == fleet &&
        component[["source"]] == "catch" &&
        (observation_types()[[data_type]][["composition"]] ||
          data_type %in% catch_share_types)
      has_values <- any(component[["rows"]][["observed"]] != -999)
      if (is_share_of_catch && has_values &&
        length(intersect(component[["categories"]], fished)) == 0) {
        problems <- c(problems, cli::format_inline(
          "Fleet {.val {fleet}} has the data set {.val {component[['name']]}}
          for {.val {labels[component[['categories']]]}}, where it does not
          fish. The data set's expected proportions come from the fleet's
          catch there, which is 0, so they are 0 / 0. Remove the data set, or
          give the fleet catch other than -999 there and a
          {.val Fmort_multiplier} above 0."
        ))
      }
    }
    rows <- dplyr::filter(
      parameters,
      .data[["fleet"]] %in% .env[["fleet"]],
      .data[["label"]] == "Fmort"
    )
    found <- category_rows(rows, categories, value_keys(rows))
    # 2 Fmort rows for 1 category and year, neither more specific, often
    # come from a data column that splits the catch. The fleet's other
    # checks would read only 1 of them, so they are skipped.
    if (length(found[["ties"]]) > 0) {
      problems <- c(problems, tied_fishing_rows(
        rows, found[["ties"]], categories, fleet, data_columns
      ))
      next
    }
    read <- found[["rows"]]
    for (category in fished) {
      missing_years <- setdiff(years, rows[["timing"]][read[[category]]])
      if (length(missing_years) > 0) {
        problems <- c(problems, cli::format_inline(
          "Fleet {.val {fleet}} has no {.val Fmort} row for
          {.val {labels[category]}} in {year_ranges(missing_years)}, where it
          fishes. Add a row, or a catch row for it (-999 if missing) and
          rerun {.fn setup_default_parameters}."
        ))
      }
    }
    multipliers <- fmort_multipliers(parameters, fleet, categories)
    for (row in seq_len(nrow(rows))) {
      covers <- Filter(
        function(category) row %in% read[[category]], seq_along(read)
      )
      readers <- intersect(covers, fished)
      is_estimated <- !rows[["estimation_type"]][row] %in% c("constant", NA)
      if (length(readers) == 0 && is_estimated) {
        problems <- c(problems, cli::format_inline(
          "Fleet {.val {fleet}} has an estimated {.val Fmort} value in
          {.val {rows[['timing']][row]}} for {.val {labels[covers]}}, where it
          does not fish. A fleet fishes only where its catch rows have a
          value other than -999 and its {.val Fmort_multiplier} is above 0.
          Remove the row if the fleet does not fish there."
        ))
        break
      }
      if (length(readers) > 0 && max(multipliers[readers]) != 1) {
        problems <- c(problems, cli::format_inline(
          "Fleet {.val {fleet}} has a {.val Fmort} value in
          {.val {rows[['timing']][row]}} with no category at a
          {.val Fmort_multiplier} of 1. Set the largest multiplier of the
          categories it covers to 1."
        ))
        break
      }
    }
  }
  unique(problems)
}

#' The problem of Fmort rows that tie for a category
#'
#' For each fleet and year, setup_default_parameters() writes 1 Fmort row
#' per set of axis levels in that year's catch rows. In a year with a total
#' and rows by level, it writes the rows by level only. It treats every data
#' column FIMS does not use as an axis, so a column such as the source of the
#' catch gives 2 rows in a year for the same categories.
#'
#' @param rows The fleet's Fmort rows.
#' @param ties The `ties` of category_rows() for the rows.
#' @param categories The category table.
#' @param fleet The fleet.
#' @param data_columns The columns of the data.
#' @return 1 message.
#' @noRd
tied_fishing_rows <- function(rows, ties, categories, fleet, data_columns) {
  category <- ties[[1]][["category"]]
  of_category <- Filter(function(tie) tie[["category"]] == category, ties)
  tied <- rows[ties[[1]][["rows"]], ]
  years <- sort(unique(unlist(lapply(of_category, function(tie) {
    rows[["timing"]][tie[["rows"]]]
  }))))
  for_category <- if (ncol(categories) > 0) {
    cli::format_inline(
      " for {.val {category_labels(categories)[category]}}"
    )
  } else {
    ""
  }
  # The columns whose values differ among the tied rows, as in
  # check_data_axes().
  columns <- Filter(function(column) {
    dplyr::n_distinct(tied[[column]]) > 1
  }, setdiff(names(tied), c(partition_reserved_names, names(categories))))
  in_data <- intersect(columns, data_columns)
  in_parameters <- setdiff(columns, data_columns)
  sentences <- c(
    "Fleet {.val {fleet}} has {nrow(tied)} {.val Fmort} rows a
    year{for_category} in {cli::qty(length(years))}year{?s}
    {year_ranges(years)}, and none is more specific than the others.",
    if (length(columns) > 0) "They differ in {.val {columns}}.",
    # The sentences are pasted together and dedented as 1 string, so these
    # lines keep 2 more spaces than the first sentence's. A line that ends a
    # sentence would show 2 spaces before the next one.
    if (length(in_data) > 0) {
      "For each fleet and year, {.fn setup_default_parameters} writes 1
      {.val Fmort} row per set of axis levels in that year's catch
      rows. In a year with a total and rows by level, it writes the rows by
      level only. It treats every data column FIMS does not use as an
      axis. Remove the {cli::qty(length(in_data))}column{?s}
      {.val {in_data}} from the data and rerun
      {.fn setup_default_parameters}."
    },
    if (length(in_parameters) > 0) {
      "Remove the {cli::qty(length(in_parameters))}column{?s}
      {.val {in_parameters}} from the parameters, and keep 1 of the tied
      rows."
    },
    # With no axes, the rows have no levels to give.
    if (length(columns) == 0) {
      if (ncol(categories) > 0) {
        "Remove a row, or give each row its own levels."
      } else {
        "Remove a row."
      }
    }
  )
  cli::format_inline(paste(sentences, collapse = " "))
}

#' Warn when a fleet's F is finer than its catch
#'
#' An estimated Fmort row needs a catch row, in some year, for its
#' categories alone. F by area with catch only as a total, for example, rests
#' on compositions or indices by area.
#' @noRd
check_f_finer_than_catch <- function(parameters, components, categories,
                                     reach) {
  for (fleet in names(Filter(length, reach))) {
    fished <- reach[[fleet]]
    catch_sets <- lapply(catch_components(components, fleet), function(component) {
      intersect(component[["categories"]], fished)
    })
    rows <- dplyr::filter(
      parameters,
      .data[["fleet"]] %in% .env[["fleet"]],
      .data[["label"]] == "Fmort",
      .data[["estimation_type"]] != "constant"
    )
    coverage <- lapply(row_coverage(rows, categories), intersect, fished)
    is_finer <- vapply(coverage, function(f_categories) {
      length(f_categories) > 0 && !any(vapply(catch_sets, function(catch_set) {
        length(catch_set) > 0 && all(catch_set %in% f_categories)
      }, logical(1)))
    }, logical(1))
    if (any(is_finer)) {
      finer <- unique(category_labels(categories)[unlist(coverage[is_finer])])
      cli::cli_warn(c(
        "!" = "Fleet {.val {fleet}} has {.val Fmort} values for
        {.val {finer}} that no catch row gives on their own.",
        "i" = "Those F values rest on other data, such as compositions or
        indices, for those categories.",
        "i" = "Compare the catch rows, {.code dplyr::filter(get_data(data),
        type == \"catch\", fleet == \"{fleet}\")}, with the fleet's
        {.val Fmort} rows."
      ))
    }
  }
  invisible(TRUE)
}

#' The categories recruits enter: those with a share not fixed at 0
#' @noRd
recruitment_categories <- function(parameters, categories) {
  rows <- dplyr::filter(parameters, .data[["label"]] == "recruitment_proportion")
  if (nrow(rows) == 0) {
    return(seq_len(nrow(categories)))
  }
  is_zero <- rows[["value"]] == 0
  read <- category_rows(rows, categories, value_keys(rows))[["rows"]]
  which(vapply(read, function(category_rows) {
    any(!is_zero[category_rows])
  }, logical(1)))
}

#' The fraction of the year at which recruits enter each category
#'
#' Each set of axis levels of the `recruitment_fraction` rows, such as
#' `settlement = "fall"`, has 1 row with a `timing` of `NA` or 1 row per
#' model year (fraction_by_year()). `NA` on an axis covers every level of it.
#' With no rows, recruits enter every category at 0, the year boundary.
#' Otherwise each category that recruits enter is covered by exactly 1 set of
#' levels, and each set covers at least 1 such category, as a row that covers
#' none is read by nothing.
#'
#' @param rows The `recruitment_fraction` rows (read_schedule_inputs()).
#' @param categories The category table.
#' @param recruits_enter The categories recruits enter.
#' @param years The model years.
#' @return A [category, year] matrix of fractions of the year, 0 in the
#'   categories recruits do not enter.
#' @noRd
recruitment_fractions <- function(rows, categories, recruits_enter, years) {
  fractions <- matrix(0, nrow(categories), length(years))
  if (nrow(rows) == 0) {
    return(fractions)
  }
  axes <- names(categories)
  row_keys <- axis_key(rows, axes)
  labels <- category_labels(categories)
  find_rows <- "Find the rows with {.code dplyr::filter(parameters, label ==
  \"recruitment_fraction\")}."
  covered_by <- vector("list", nrow(categories))
  for (key in unique(row_keys)) {
    key_rows <- rows[row_keys %in% key, ]
    levels <- stats::na.omit(unlist(key_rows[1, axes]))
    name <- if (length(levels) > 0) {
      cli::format_inline("{.val recruitment_fraction} for {.val {levels}}")
    } else if (length(axes) > 0) {
      cli::format_inline(
        "{.val recruitment_fraction} with {.code NA} on every axis"
      )
    } else {
      cli::format_inline("{.val recruitment_fraction}")
    }
    covered <- intersect(
      categories_covered(categories, key_rows[1, axes]), recruits_enter
    )
    if (length(covered) == 0) {
      cli::cli_abort(c(
        "x" = "{name} covers no category that recruits enter.",
        "i" = "Recruits enter {.val {labels[recruits_enter]}}.",
        "i" = find_rows
      ))
    }
    for (category in covered) {
      covered_by[[category]] <- c(covered_by[[category]], name)
    }
    fractions[covered, ] <- matrix(
      fraction_by_year(key_rows, name, years), length(covered), length(years),
      byrow = TRUE
    )
  }
  hint <- "Give 1 time to each category that recruits enter: 1 row, or 1 row
  per year, with its levels. A row with {.code NA} on an axis covers every
  level of that axis."
  n_times <- lengths(covered_by)
  if (any(n_times[recruits_enter] == 0)) {
    category <- recruits_enter[n_times[recruits_enter] == 0][1]
    cli::cli_abort(c(
      "x" = "Recruits enter {.val {labels[category]}}, and no
      {.val recruitment_fraction} row covers it.",
      "i" = hint,
      "i" = find_rows
    ))
  }
  if (any(n_times[recruits_enter] > 1)) {
    category <- recruits_enter[n_times[recruits_enter] > 1][1]
    cli::cli_abort(c(
      "x" = "{.val {labels[category]}} has {n_times[category]} recruitment
      times, from {covered_by[[category]]}.",
      "i" = hint,
      "i" = find_rows
    ))
  }
  # The recruits of the year after the last enter with the last year's
  # events, and in a 1-year model those read the initial numbers, not the
  # stock-recruit curve.
  if (length(years) == 1 && any(fractions > 0)) {
    cli::cli_abort(c(
      "x" = "Recruits enter within the year in a model with 1 year.",
      "i" = "A model with 1 year takes its recruits at the year boundary, a
      {.val recruitment_fraction} of 0.",
      "i" = find_rows
    ))
  }
  fractions
}

#' Build the schedule: 1 list of events per model year
#'
#' @param n_years The number of model years.
#' @param inputs The output of read_schedule_inputs().
#' @param components The data components.
#' @param fleet_names The fleets of the model.
#' @param reach The categories each fleet fishes (fleet_reach()).
#' @param recruits_enter The categories recruits enter.
#' @param n_categories The number of categories.
#' @param windows The fishing window of each fleet and model year: a tibble
#'   with `fleet`, `year` (1 to `n_years`), and `start` and `end` as
#'   fractions of the year (catch_windows()). A fishing fleet with no row in
#'   a year fishes the whole year.
#' @param transitions The transitions (transition_flows()).
#' @param has_states TRUE when the model has states of numbers at age.
#' @param boundary_event The event that moves fish between bins at the year
#'   boundary: "ageing", or "growth" in a length-structured model
#'   (model_bins).
#' @return A list with 1 sorted list of events per model year.
#' @noRd
build_schedule <- function(n_years, inputs, components, fleet_names, reach,
                           recruits_enter, n_categories, windows,
                           transitions = list(), has_states = FALSE,
                           boundary_event = "ageing") {
  all_categories <- seq_len(n_categories)
  reads <- survey_reads(components, fleet_names, n_years)
  # Every fleet that fishes a category takes catch. A fleet without catch
  # data fishes none (fleet_reach()), so its catch is 0.
  fishing_fleets <- names(Filter(length, reach))
  lag <- inputs[["recruitment_lag"]]
  recruitment_fraction <- inputs[["recruitment_fraction"]]
  lapply(seq_len(n_years), function(year) {
    rates <- paste0("rates[", year, "]")
    in_year <- windows[windows[["year"]] == year, ]
    row <- match(fishing_fleets, in_year[["fleet"]])
    window <- tibble::tibble(
      fleet = fishing_fleets,
      start = dplyr::coalesce(in_year[["start"]][row], 0),
      end = dplyr::coalesce(in_year[["end"]][row], 1)
    )
    is_pulse <- window[["start"]] == window[["end"]]
    fished <- window[!is_pulse, ]
    # Rates change at each edge of a window. Between 2 edges, each fleet
    # whose window covers the interval fishes at its F divided by the window
    # length (event_mortality()).
    edges <- sort(unique(c(
      0, fished[["start"]], fished[["end"]][fished[["end"]] < 1]
    )))
    events <- lapply(edges, function(edge) {
      active <- fished[fished[["start"]] <= edge & fished[["end"]] > edge, ]
      name <- if (nrow(active) == length(fishing_fleets)) {
        "mortality"
      } else if (nrow(active) == 0) {
        "mortality (no fishing)"
      } else {
        paste0(
          "mortality (", paste(active[["fleet"]], collapse = ", "),
          " fishing)"
        )
      }
      schedule_event(edge, "rates", name, "mortality", "rates",
        all_categories,
        needs = c("M", "F", "numbers"), makes = rates,
        fishing = stats::setNames(
          active[["end"]] - active[["start"]], active[["fleet"]]
        )
      )
    })
    events[[length(events) + 1]] <- schedule_event(
      inputs[["spawning_fraction"]][year], "observe",
      "spawning_output", "spawning_output", "observe", all_categories,
      needs = c("numbers", rates),
      makes = paste0("spawning_output[", year, "]")
    )
    for (read in seq_len(nrow(reads))) {
      fleet <- reads[["fleet"]][read]
      events[[length(events) + 1]] <- schedule_event(
        reads[["fractions"]][[read]][year], "observe", fleet, "survey",
        "observe", all_categories,
        needs = c("numbers", rates),
        makes = survey_read_name(reads[["read"]][read], year),
        fleet = fleet, read = reads[["read"]][read]
      )
    }
    # Fleets with a pulse at the same time take their catch in 1 event, so
    # they share the fish as 2 short windows would.
    pulses <- window[is_pulse, ]
    for (time in unique(pulses[["start"]])) {
      fleets <- pulses[["fleet"]][pulses[["start"]] == time]
      events[[length(events) + 1]] <- schedule_event(
        time, "change", paste0("pulse (", paste(fleets, collapse = ", "), ")"),
        "pulse", "pulse", sort(unique(unlist(reach[fleets]))),
        needs = c("numbers", rates), makes = "numbers",
        fishing = stats::setNames(rep(0, length(fleets)), fleets)
      )
    }
    for (row in seq_len(nrow(window))) {
      fleet <- window[["fleet"]][row]
      events[[length(events) + 1]] <- schedule_event(
        window[["end"]][row], "observe", fleet, "catch", "catch",
        reach[[fleet]],
        needs = rates, makes = catch_name(fleet, year), fleet = fleet
      )
    }
    # Events at the year boundary are those of time 0 of the next year. The
    # year after the last model year has the times of the last.
    next_year <- min(year + 1, n_years)
    # Each transition is 1 event, at its time in the year or at the year
    # boundary. transition_flows() refuses 2 on a shared category at the
    # same time, so the order of 2 transitions at 1 time does not change the
    # result.
    for (transition in transitions) {
      flows <- transition[["flows"]]
      transition_event <- function(fraction, boundary) {
        schedule_event(
          fraction, "change", transition[["name"]], "transition",
          "transition", sort(unique(c(flows[["from"]], flows[["to"]]))),
          needs = "numbers", makes = "numbers", boundary = boundary,
          flows = unique(flows[["label"]])
        )
      }
      if (transition[["fraction"]][year] > 0) {
        events[[length(events) + 1]] <- transition_event(
          transition[["fraction"]][year], FALSE
        )
      }
      if (transition[["fraction"]][next_year] == 0) {
        events[[length(events) + 1]] <- transition_event(1, TRUE)
      }
    }
    # Survival deviations are by age, so only ageing applies them.
    events[[length(events) + 1]] <- schedule_event(
      1, "change", boundary_event, boundary_event, boundary_event,
      all_categories,
      needs = "numbers", makes = "numbers", boundary = TRUE,
      survival_deviations = boundary_event == "ageing"
    )
    events <- c(events, recruitment_events(
      year, recruitment_fraction[recruits_enter, , drop = FALSE],
      recruits_enter, lag
    ))
    # The year after the last model year has no states.
    if (has_states && year < n_years) {
      events[[length(events) + 1]] <- schedule_event(
        1, "change", "states", "states", "states", all_categories,
        needs = "numbers", makes = "numbers", boundary = TRUE
      )
    }
    sort_events(events)
  })
}

#' The recruitment events of 1 year
#'
#' Recruits are labeled by the year they enter. Those of year y + 1 that enter
#' at time 0 enter at the end of year y, at the year boundary. Those of year
#' y that enter within the year enter at their time in year y, 1 event per
#' time. The first event of a year's recruits computes them from the
#' stock-recruit curve, at the spawning output `lag` years before that year,
#' and records each category's share. A later event reads the record. The
#' first year's recruits come from the initial numbers: those that enter at
#' time 0 are in them, and the others are recorded from their youngest age
#' and enter at their time (new_state() in R/core_schedule_step_year.R).
#'
#' @param year The model year.
#' @param fractions The [category, year] fractions of the categories
#'   recruits enter (recruitment_fractions()).
#' @param recruits_enter The categories recruits enter.
#' @param lag The recruitment lag in years.
#' @return A list of events.
#' @noRd
recruitment_events <- function(year, fractions, recruits_enter, lag) {
  n_years <- ncol(fractions)
  next_year <- min(year + 1, n_years)
  name <- paste0("recruitment (spawning y - ", lag, ")")
  recruits <- function(year) paste0("recruits[", year, "]")
  events <- list()
  # Recruits of this year that entered at its start were computed at the
  # end of the year before.
  is_computed <- year == 1 || any(fractions[, year] == 0)
  for (time in sort(unique(fractions[fractions[, year] > 0, year]))) {
    events[[length(events) + 1]] <- schedule_event(
      time, "change",
      if (year == 1) "recruitment (initial numbers)" else name,
      "recruitment", "recruitment", recruits_enter[fractions[, year] == time],
      needs = if (is_computed) {
        recruits(year)
      } else {
        paste0("spawning_output[", year - lag, "]")
      },
      makes = c("numbers", recruits(year)), from_curve = !is_computed
    )
    is_computed <- TRUE
  }
  at_boundary <- recruits_enter[fractions[, next_year] == 0]
  if (length(at_boundary) > 0) {
    events[[length(events) + 1]] <- schedule_event(
      1, "change", name, "recruitment", "recruitment", at_boundary,
      needs = paste0("spawning_output[", year + 1 - lag, "]"),
      makes = c("numbers", recruits(year + 1)), boundary = TRUE,
      from_curve = TRUE
    )
  }
  events
}

#' The unfished schedule: the years of the schedule with no fishing
#'
#' M is the only mortality, so the year has 1 rates event, at 0. Spawning,
#' transitions, ageing, and recruitment keep their times. Ageing has no
#' survival deviations, and recruitment reads the recruits recorded for each
#' year, which the unfished history sets to R0 times each category's share
#' (run_history() in R/core_schedule_step_year.R). The schedule has no
#' surveys, catch, or states.
#'
#' @param schedule The output of build_schedule().
#' @return A list with 1 sorted list of events per model year.
#' @noRd
unfished_schedule <- function(schedule) {
  lapply(schedule, function(events) {
    kept <- Filter(function(event) {
      event[["run"]] %in% c(
        "spawning_output", "transition", "ageing", "growth", "recruitment"
      ) ||
        (event[["run"]] == "mortality" && event[["fraction"]] == 0)
    }, events)
    kept <- lapply(kept, function(event) {
      if (event[["run"]] == "mortality") {
        event[["name"]] <- "mortality (no fishing)"
        event[["fishing"]] <- numeric(0)
      } else if (event[["run"]] == "ageing") {
        event[["survival_deviations"]] <- FALSE
      } else if (event[["run"]] == "recruitment") {
        event[["name"]] <- "recruitment (R0)"
        event[["from_curve"]] <- FALSE
      }
      event
    })
    sort_events(kept)
  })
}

#' The check pass: every input comes from a module or an earlier event
#'
#' Walks the schedule year by year in order. It confirms that each event's
#' inputs exist when it runs, and that each data component's expected
#' values have the event they read in every year. It checks an order and
#' does not choose one.
#'
#' @param schedule The output of build_schedule().
#' @param components The data components.
#' @return TRUE, invisibly, or an error listing every missing input.
#' @noRd
check_schedule <- function(schedule, components) {
  # The initial numbers hold the first year's recruits.
  made <- c("M", "F", "numbers", "recruits[1]")
  problems <- character(0)
  for (year in seq_along(schedule)) {
    for (event in schedule[[year]]) {
      missing <- setdiff(event[["needs"]], made)
      if (length(missing) > 0) {
        problems <- c(problems, cli::format_inline(
          "{.val {event[['name']]}} at fraction {event[['fraction']]} of year
          {year} needs {.val {missing}}, which no module or earlier event
          makes."
        ))
      }
      made <- union(made, event[["makes"]])
    }
  }
  for (component in components) {
    needs <- vapply(seq_along(schedule), function(year) {
      if (component[["source"]] == "catch") {
        catch_name(component[["fleet"]], year)
      } else {
        survey_read_name(component[["read"]], year)
      }
    }, character(1))
    missing <- setdiff(needs, made)
    if (length(missing) > 0) {
      problems <- c(problems, cli::format_inline(
        "The data set {.val {component[['name']]}} has no event to read its
        expected values from: {.val {missing[1]}}."
      ))
    }
  }
  if (length(problems) > 0) {
    cli::cli_abort(c(
      stats::setNames(problems, rep("x", length(problems))),
      "i" = "With a lag of 0, spawning must come at or before every
      recruitment time, as recruits read the spawning output of the year
      they enter. A lag longer than 1 year reads spawning before the first
      model year, which the model does not have.",
      "i" = "Print the schedule with {.fn get_schedule}."
    ))
  }
  invisible(TRUE)
}

# Printing --------------------------------------------------------------------

#' Print the categories and the order of events within the year
#'
#' Ageing, recruitment and the states of numbers at age at the year boundary
#' are printed at fraction 0, at the start of the year they begin. The code
#' runs them as the last events of the year before. Years with the same
#' schedule are printed once, with the time points of their events. The
#' model steps from each time point to the next, so more time points take
#' longer to run.
#'
#' @param x A parameter tibble, with `data`, or the output of
#'   [initialize_fims()].
#' @param data A FIMSFrame or a data frame that FIMSFrame() accepts, when `x`
#'   is a parameter tibble.
#' @return The schedule as a tibble with 1 row per event and year, invisibly.
#' @keywords fit_fims
#' @export
#' @examples
#' \dontrun{
#' data <- FIMSFrame(data_big)
#' parameters <- setup_default_parameters(data)
#' get_schedule(parameters, data)
#' }
get_schedule <- function(x, data = NULL) {
  build <- if (tibble::is_tibble(x)) {
    if (!methods::is(data, "FIMSFrame")) {
      data <- FIMSFrame(data)
    }
    # Before the build, whose F checks read the estimation types, as in
    # initialize_fims().
    check_estimation_types(x)
    schedule_build(dplyr::ungroup(x), data)
  } else if (utils::hasName(x, "model_data") &&
    utils::hasName(x[["model_data"]], "schedule")) {
    x[["model_data"]][["schedule"]]
  }
  if (is.null(build)) {
    cli::cli_abort(c(
      "x" = "{.arg x} has no schedule.",
      "i" = "Give the parameter tibble and the data, or the output of
      {.fn initialize_fims} for a model built with the schedule."
    ))
  }
  categories <- build[["categories"]]
  table <- schedule_table(build[["events"]], categories, build[["years"]])
  cat("Categories\n")
  category_print <- if (ncol(categories) == 0) {
    data.frame(row = 1, "(no axes)" = "all", check.names = FALSE)
  } else {
    data.frame(row = seq_len(nrow(categories)), categories, check.names = FALSE)
  }
  print(category_print, row.names = FALSE)
  # Years with the same events are printed once, with their years.
  by_year <- split(table[setdiff(names(table), "year")], table[["year"]])
  signatures <- vapply(by_year, function(rows) {
    paste(do.call(paste, rows), collapse = "\n")
  }, character(1))
  for (signature in unique(signatures)) {
    years <- as.integer(names(signatures)[signatures == signature])
    rows <- by_year[[which(signatures == signature)[1]]]
    cat("Schedule, years ", year_ranges(years), "\n", sep = "")
    print(as.data.frame(rows), row.names = FALSE)
    # The year runs to 1, where the events at the year boundary run.
    times <- sort(unique(c(rows[["fraction"]], 1)))
    cat(length(times), " time points in the year: ",
      paste(times, collapse = ", "), "\n",
      sep = ""
    )
  }
  invisible(table)
}

#' The schedule as a table, with the year boundary at fraction 0
#' @noRd
schedule_table <- function(schedule, categories, years) {
  labels <- category_labels(categories)
  rows <- lapply(seq_along(schedule), function(year) {
    events <- schedule[[year]]
    boundary <- vapply(events, `[[`, logical(1), "boundary")
    # The boundary events of the year before start this year. The first
    # year starts from the initial numbers, so it has none.
    shown <- c(
      if (year > 1) schedule[[year - 1]][vapply(schedule[[year - 1]], `[[`, logical(1), "boundary")],
      events[!boundary]
    )
    tibble::tibble(
      year = years[year],
      order = seq_along(shown),
      fraction = vapply(shown, function(event) {
        if (event[["boundary"]]) 0 else event[["fraction"]]
      }, numeric(1)),
      kind = vapply(shown, `[[`, character(1), "kind"),
      name = vapply(shown, `[[`, character(1), "name"),
      categories = vapply(shown, function(event) {
        if (length(event[["flows"]]) > 0) {
          paste(event[["flows"]], collapse = ", ")
        } else if (length(event[["categories"]]) == length(labels)) {
          "all"
        } else {
          paste(labels[event[["categories"]]], collapse = ", ")
        }
      }, character(1)),
      run = vapply(shown, `[[`, character(1), "run")
    )
  })
  dplyr::bind_rows(rows)
}

#' Whole numbers, such as years or ages, as ranges, such as "2-29, 31"
#' @noRd
year_ranges <- function(years) {
  breaks <- c(0, which(diff(years) != 1), length(years))
  ranges <- vapply(seq_len(length(breaks) - 1), function(i) {
    first <- years[breaks[i] + 1]
    last <- years[breaks[i + 1]]
    if (first == last) as.character(first) else paste0(first, "-", last)
  }, character(1))
  paste(ranges, collapse = ", ")
}

#' The partition, data components and schedule of a model
#'
#' The part of the build that get_schedule() prints, also used by
#' initialize_fims() for the schedule core.
#'
#' @param parameters The parameter tibble.
#' @param data A FIMSFrame.
#' @return A list with the `categories`, `axes`, `years`, schedule `inputs`
#'   (with the recruitment fraction by category, recruitment_fractions()),
#'   data `components`, `reach` by fleet, the categories recruits enter, the
#'   `transitions`, the `events` of each year and those of the unfished
#'   schedule (unfished_schedule()), the fishing `windows`
#'   (catch_windows()), and the `parameters` without Partition and
#'   schedule-input rows.
#' @noRd
schedule_build <- function(parameters, data) {
  years <- get_start_year(data):get_end_year(data)
  # Schedule inputs first, as the partition checks expect only parameters.
  inputs <- read_schedule_inputs(parameters, years)
  partition <- initialize_partition(inputs[["parameters"]], data)
  parameters <- partition[["parameters"]]
  categories <- partition[["categories"]]
  fleet_names <- as.character(stats::na.omit(unique(parameters[["fleet"]])))
  components <- observation_components(data, categories, fleet_names)
  reach <- fleet_reach(parameters, components, categories, fleet_names)
  problems <- check_fishing_rows(
    parameters, components, categories, reach, years, names(get_data(data))
  )
  if (length(problems) > 0) {
    cli::cli_abort(c(
      stats::setNames(problems, rep("x", length(problems))),
      "i" = "F follows the catch rows, and {.val Fmort_multiplier} scales it
      by category with a fixed number from 0 to 1.",
      "i" = "Check the rows with {.code dplyr::filter(parameters, label %in%
      c(\"Fmort\", \"Fmort_multiplier\"))}."
    ))
  }
  check_f_finer_than_catch(parameters, components, categories, reach)
  recruits_enter <- recruitment_categories(parameters, categories)
  inputs[["recruitment_fraction"]] <- recruitment_fractions(
    inputs[["recruitment_fraction"]], categories, recruits_enter, years
  )
  model_type <- get_model_type(data)
  # Recruits within the year would need their own sizes and a growth matrix
  # for part of a year, so a length-structured model takes them at the year
  # boundary.
  if (model_type == "LengthStructured" &&
    any(inputs[["recruitment_fraction"]] > 0)) {
    cli::cli_abort(c(
      "x" = "Recruits enter within the year in a length-structured model.",
      "i" = "A length-structured model takes its recruits at the year
      boundary, a {.val recruitment_fraction} of 0.",
      "i" = "Find the rows with {.code dplyr::filter(parameters, label ==
      \"recruitment_fraction\")}."
    ))
  }
  transitions <- transition_flows(
    parameters, categories, inputs[["transition_fraction"]], years
  )
  has_states <- any(parameters[["module_name"]] %in% "Population" &
    parameters[["label"]] %in% "log_numbers_at_age")
  windows <- catch_windows(get_data(data)) |>
    dplyr::mutate(year = .data[["year"]] - years[1] + 1)
  events <- build_schedule(
    length(years), inputs, components, fleet_names, reach, recruits_enter,
    nrow(categories), windows, transitions, has_states,
    model_bins[[model_type]][["boundary_event"]]
  )
  check_schedule(events, components)
  list(
    categories = categories, axes = partition[["axes"]], years = years,
    inputs = inputs[c(
      "spawning_fraction", "recruitment_lag", "recruitment_fraction"
    )],
    components = components, reach = reach, recruits_enter = recruits_enter,
    transitions = transitions, events = events,
    unfished_events = unfished_schedule(events), windows = windows,
    parameters = parameters
  )
}

#' The model data of the schedule core
#'
#' Each fleet's observations are read from its rows with no axis levels,
#' for the fleet-level quantities in the report, and its settings from all
#' its rows (initialize_model_data()). The likelihoods are those of the data
#' components, each read from its own rows.
#'
#' @param build The output of schedule_build().
#' @param parameters The parameter tibble without Partition and schedule
#'   input rows.
#' @param parameter_table The parameter table from initialize_parameters().
#' @param data A FIMSFrame.
#' @noRd
schedule_model_data <- function(build, parameters, parameter_table, data) {
  model_data <- initialize_model_data(parameters, data, build[["axes"]])
  build[["components"]] <- read_components(
    build[["components"]], data, parameters, model_data[["fleets"]]
  )
  model_data[["likelihoods"]] <- lapply(build[["components"]], `[[`, "likelihood")
  model_data[["model_type"]] <- get_model_type(data)
  model_data[["schedule"]] <- schedule_model_inputs(build, parameter_table, data)
  # Inputs by length, by category. Only a model that reads them has them, so
  # the model data of other models, such as the packaged fits, do not change.
  by_length <- inputs_by_length_read(data, parameters)
  for (type in by_length) {
    model_data[["schedule"]][[type]] <- read_category_input(
      data, build[["categories"]], type,
      every_category = type == "maturity_at_length"
    )
  }
  if (length(by_length) > 0) {
    model_data[["schedule"]][["population_length_bins"]] <-
      population_length_bins(get_data(data))
  }
  model_data
}

#' What the schedule core reads besides parameters
#'
#' @param build The output of schedule_build().
#' @param parameter_table The parameter table from initialize_parameters().
#' @param data A FIMSFrame.
#' @return The `schedule` element of the model data: the categories, the
#'   events of each year in the schedule and the unfished schedule, the
#'   schedule inputs, each fleet's reach, the
#'   categories recruits enter, the survey reads, the time each event reads
#'   biology at (event_times()), the transitions with the
#'   positions of their values (transition_positions()), the parameter sets
#'   (parameter_sets()), fecundity at age by category and the data
#'   components. schedule_model_data() adds the inputs by length.
#' @noRd
schedule_model_inputs <- function(build, parameter_table, data) {
  categories <- build[["categories"]]
  recruitment_rows <- parameter_table[
    parameter_table[["module_name"]] %in% "Recruitment",
    build[["axes"]]
  ]
  if (any(!is.na(as.matrix(recruitment_rows)))) {
    cli::cli_abort(c(
      "x" = "Recruitment rows have axis levels.",
      "i" = "All categories share 1 stock-recruit curve. Separate curves, such
      as 1 per stock, are not supported. Split its recruits among categories
      with {.fn add_recruitment_split}."
    ))
  }
  fleet_names <- names(build[["reach"]])
  reads <- survey_reads(
    build[["components"]], fleet_names, length(build[["years"]])
  )
  components <- lapply(build[["components"]], function(component) {
    primary <- reads[reads[["fleet"]] == component[["fleet"]] &
      reads[["primary"]], ]
    has_levels <- any(!is.na(unlist(component[["key"]])))
    component[["is_fleet_level"]] <- !has_levels &&
      (component[["source"]] == "catch" ||
        identical(component[["read"]], primary[["read"]]))
    if (!has_levels && !component[["is_fleet_level"]]) {
      fleet_fractions <- primary[["fractions"]][[1]]
      first <- which(component[["fractions"]] != fleet_fractions)[1]
      fleet_set <- Filter(function(other) {
        other[["fleet"]] == component[["fleet"]] &&
          all(is.na(unlist(other[["key"]]))) &&
          identical(other[["read"]], primary[["read"]])
      }, build[["components"]])[[1]][["name"]]
      cli::cli_abort(c(
        "x" = "The data set {.val {component[['name']]}} has no axis levels
        and is read at {component[['fractions']][first]} of the year in
        {build[['years']][first]}, while the fleet's time that year is
        {fleet_fractions[first]}.",
        "i" = "A survey's data not split by sex, area, or another axis must
        share 1 time each year, here the time of {.val {fleet_set}} in a year
        it has data. Give them 1 {.var timing} in each year."
      ))
    }
    component
  })
  # The groups of the report's fleet quantities: each fleet, summed over
  # categories, then each data component with axis levels.
  own_groups <- Filter(function(component) {
    !component[["is_fleet_level"]]
  }, components)
  fleet_groups <- dplyr::bind_rows(c(
    list(tibble::tibble(fleet = fleet_names, component = NA_character_)),
    unname(lapply(own_groups, function(component) {
      dplyr::bind_cols(
        tibble::tibble(
          fleet = component[["fleet"]], component = component[["name"]]
        ),
        component[["key"]]
      )
    }))
  ))
  transition_names <- unlist(lapply(build[["transitions"]], function(transition) {
    transition_parameter_name(
      transition[["name"]], transition_forms[[transition[["form"]]]]
    )
  }))
  list(
    categories = categories,
    n_categories = nrow(categories),
    # The output's population column. The model has 1 population, named as
    # in the model data's `populations`.
    population = "population",
    years = build[["years"]],
    events = build[["events"]],
    unfished_events = build[["unfished_events"]],
    spawning_fraction = build[["inputs"]][["spawning_fraction"]],
    recruitment_lag = build[["inputs"]][["recruitment_lag"]],
    recruitment_fraction = build[["inputs"]][["recruitment_fraction"]],
    reach = build[["reach"]],
    recruits_enter = build[["recruits_enter"]],
    survey_reads = reads,
    event_times = event_times(
      build[["inputs"]][["spawning_fraction"]], reads, build[["windows"]],
      length(build[["years"]])
    ),
    transitions = transition_positions(
      build[["transitions"]], parameter_table, build[["axes"]]
    ),
    # Transition rows are flows, read by transition_positions().
    sets = parameter_sets(
      parameter_table[!parameter_table[["name"]] %in% transition_names, ],
      categories
    ),
    fecundity_at_age = read_category_input(
      data, categories, "fecundity_at_age"
    ),
    components = components,
    fleet_groups = fleet_groups
  )
}

#' The inputs by length that a model reads
#'
#' Fecundity at length is read whenever the data have it. Maturity at length
#' is read by the `EmpiricalAtLength` Maturity form.
#'
#' @param data A FIMSFrame.
#' @param parameters The parameter tibble.
#' @return The types read, a subset of "fecundity_at_length" and
#'   "maturity_at_length".
#' @noRd
inputs_by_length_read <- function(data, parameters) {
  types <- unique(get_data(data)[["type"]])
  maturity_type <- module_type(parameters, "Maturity")
  reads_maturity <- length(maturity_type) == 1 &&
    "maturity_at_length" %in% maturity_forms[[maturity_type]][["inputs"]]
  c(
    if ("fecundity_at_length" %in% types) "fecundity_at_length",
    if (reads_maturity) "maturity_at_length"
  )
}

#' An input by category, from the data
#'
#' Reads `fecundity_at_age`, `fecundity_at_length`, or `maturity_at_length`.
#' A category's rows with `timing = NA` are its values in every year, and
#' rows with a timing replace them in that year, as for weight and maturity
#' at age. Each timing given needs 1 row for each bin: each model age, or each
#' population length bin, named by its lower edge in `length`. Without
#' `timing = NA` rows, every model year and the year after the last need
#' rows. Values are read by their timing and bin, not by the order of the
#' rows. So a repeated or missing row stops the build. A row with `NA` on an
#' axis covers every level of it, and each category reads 1 row per timing
#' and bin. FIMSFrame() checked the values, timings, bins, and fleets of the
#' rows (validate_input_by_category()).
#'
#' @param data A FIMSFrame.
#' @param categories The category table.
#' @param type The data type.
#' @param every_category TRUE when every category needs rows. Otherwise a
#'   category with no fecundity rows gets NULL, and its spawning output is its
#'   spawning biomass.
#' @return A list by category of matrices, years (the model years and the
#'   year after the last) by bins, or NULL for a category with no rows.
#' @noRd
read_category_input <- function(data, categories, type,
                                every_category = FALSE) {
  # The errors below are raised inside lapply(), so they name this function.
  read_input_env <- environment()
  rows <- dplyr::filter(get_data(data), .data[["type"]] == .env[["type"]])
  by_length <- endsWith(type, "_at_length")
  bin_word <- if (by_length) "length bin" else "age"
  a_bin <- if (by_length) "a length bin" else "an age"
  # The model years and the year after the last, whose spawning output is
  # reported at the start of that year.
  years <- get_start_year(data):(get_end_year(data) + 1)
  bins <- if (by_length) {
    population_length_bins(get_data(data))
  } else {
    get_ages(data)
  }
  # The bin of each row. FIMSFrame() checked that each length is a lower
  # edge, so near() finds it when the 2 differ by rounding.
  row_bins <- if (by_length) {
    vapply(rows[["length"]], function(edge) {
      which(dplyr::near(edge, bins))[1]
    }, integer(1))
  } else {
    match(rows[["age"]], bins)
  }
  coverage <- row_coverage(rows, categories)
  # Years as ranges, such as "2-29, 31", and the default rows.
  in_years <- function(timing) {
    given <- sort(unique(stats::na.omit(timing)))
    paste(
      c(
        if (length(given) > 0) year_ranges(given),
        if (anyNA(timing)) "NA (the default rows)"
      ),
      collapse = ", "
    )
  }
  # A model with no axes has 1 category, which needs no name.
  of_category <- function(category) {
    if (ncol(categories) > 0) {
      cli::format_inline(
        " for {.val {category_labels(categories)[category]}}"
      )
    } else {
      ""
    }
  }
  count_columns <- paste(c(names(categories), "timing"), collapse = ", ")
  values <- lapply(seq_len(nrow(categories)), function(category) {
    is_read <- vapply(coverage, function(covered) {
      category %in% covered
    }, logical(1))
    category_rows <- rows[is_read, ]
    category_bins <- row_bins[is_read]
    if (nrow(category_rows) == 0) {
      if (every_category) {
        cli::cli_abort(c(
          "x" = "{.var {type}}{of_category(category)} has no rows.",
          "i" = "Every category needs {.val {type}} rows, or rows with
          {.code NA} on an axis, which cover every level of it.",
          "i" = "Count the rows with
          {.code dplyr::count(dplyr::filter(get_data(data), type ==
          \"{type}\"), {count_columns})}."
        ), call = read_input_env)
      }
      return(NULL)
    }
    # The timing and bin of each row the model reads: every bin in each
    # timing given, NA included.
    timings <- unique(category_rows[["timing"]])
    expected_timings <- rep(timings, each = length(bins))
    keys <- paste(
      expected_timings, rep(seq_along(bins), times = length(timings))
    )
    row_keys <- paste(category_rows[["timing"]], category_bins)
    repeated <- category_rows[["timing"]][duplicated(row_keys)]
    missing <- expected_timings[!keys %in% row_keys]
    # Without a default, a year with no rows has no value to read. The last
    # model year is not repeated, as the year after comes from the user.
    missing_years <- if (!anyNA(timings)) setdiff(years, timings)
    if (length(c(repeated, missing, missing_years)) > 0) {
      cli::cli_abort(c(
        "x" = if (length(repeated) > 0) {
          "{.var {type}}{of_category(category)} has more than 1 row for
          {a_bin} in {cli::qty(length(unique(repeated)))}year{?s}
          {in_years(repeated)}."
        },
        "x" = if (length(missing) > 0) {
          "{.var {type}}{of_category(category)} has no row for some
          {bin_word}s in {cli::qty(length(unique(missing)))}year{?s}
          {in_years(missing)}."
        },
        "x" = if (length(missing_years) > 0) {
          "{.var {type}}{of_category(category)} is missing
          {cli::qty(length(missing_years))}year{?s}
          {year_ranges(missing_years)}."
        },
        "i" = if (length(c(repeated, missing)) > 0) {
          if (by_length) {
            "Each {.var timing} that is used needs 1 row for each of the
            {.val {length(bins)}} population length bins."
          } else {
            "Each {.var timing} that is used needs 1 row for each of the
            {.val {length(bins)}} model ages."
          }
        },
        "i" = if (length(missing_years) > 0) {
          "{.var {type}} is needed for every model year and the year after
          the last one. A {.var timing} applies to that year only. Add rows for
          the missing years, or set {.code timing = NA} for 1 set of values
          that is used for every year without its own rows."
        },
        "i" = "Count the rows with
        {.code dplyr::count(dplyr::filter(get_data(data), type ==
        \"{type}\"), {count_columns})}."
      ), call = read_input_env)
    }
    # Each year reads its own row in each bin, or the default.
    year_keys <- paste(rep(years, each = length(bins)), seq_along(bins))
    default_keys <- paste(NA, rep(seq_along(bins), times = length(years)))
    values <- category_rows[["observed"]][dplyr::coalesce(
      match(year_keys, row_keys), match(default_keys, row_keys)
    )]
    matrix(values, length(years), length(bins), byrow = TRUE)
  })
  # Spawning output is 0 in a year with values of 0 in every bin of every
  # category, and then recruitment and the objective function are undefined
  # (NaN). A category at 0, such as males that do not spawn, is valid.
  # FIMSFrame() checked that no value is below 0, so a sum of 0 means every
  # value is 0.
  given <- Filter(Negate(is.null), values)
  zero_years <- if (length(given) > 0) {
    years[rowSums(Reduce(`+`, given)) == 0]
  }
  if (length(zero_years) > 0) {
    in_every_category <- if (ncol(categories) > 0) " in every category" else ""
    every_bin <- if (by_length) "in every length bin" else "at every age"
    cli::cli_abort(c(
      "x" = "{.var {type}} is 0 {every_bin}{in_every_category} in
      {cli::qty(length(zero_years))}year{?s} {year_ranges(zero_years)}.",
      "i" = "Spawning output would be 0, which makes recruitment and the
      objective function undefined.",
      "i" = "Use {.code dplyr::filter(get_data(data), type ==
      \"{type}\", observed == 0)} to find the rows."
    ))
  }
  values
}
