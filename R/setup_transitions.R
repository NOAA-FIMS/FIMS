# Transitions: fish that move between categories once a year
#
# A transition is a set of flows. A flow moves a proportion of the fish in 1
# category to the category that differs from it on 1 axis, such as females in
# the west to females in the east.
# add_transition() writes 1 parameter row per flow and label, with
# module_name "Transition" and the user's name for the transition in
# `transition_name`, as `fleet` names a fleet's selectivity. The from level
# is in the axis column and the to level in the `to` column. NA on another
# axis applies the flow to every level of that axis. A transition within the
# year also has a `transition_fraction` row, its time, which the build reads
# (read_schedule_inputs() in R/build_schedule.R).
#
# A form gives each flow 1 proportion by age from its parameters. It never
# reads the numbers, so the build knows every flow, and get_schedule() prints
# them. By default the transition runs at the year boundary, after ageing and
# before recruitment, so a flow reads the fish at their new age, and new
# recruits do not move in their first year. A transition at a fraction t of
# the year reads age a + t. All flows of 1 transition are computed from the
# numbers before any fish move.
#
# P[to, from] is the same transition as a matrix: each column sums to 1, and
# the fish that stay are on the diagonal. The model applies the flows, not P,
# so the tape grows with the number of flows, not with the square of the
# number of categories.

#' Logistic transition: the proportion of 1 category that moves, by bin
#'
#' p(x) = 1 / (1 + exp(-slope (x - inflection_point))). A category can have
#' only 1 Logistic flow out, so the fish that stay, 1 - p(x), are never
#' fewer than 0.
#'
#' @param x The value of each bin: the age, or the midpoint of a length
#'   bin.
#' @param inflection_point The x at which half the fish move.
#' @param slope The slope, positive when older fish move more.
#' @return The proportion that moves at each bin.
#' @noRd
logistic_transition <- function(x, inflection_point, slope) {
  logistic(inflection_point, slope, x)
}

#' Additive logistic transition: the proportion that takes each flow out of
#' 1 category
#'
#' p_k = exp(x_k) / (1 + sum_j exp(x_j)), a multinomial logit. x_k is the log
#' of the ratio of the fish that take flow k to the fish that stay, so with 1
#' flow out of a category it is the logit of the proportion that moves. The
#' fish that stay are 1 / (1 + sum_j exp(x_j)). The proportions and the fish
#' that stay sum to 1 and are never below 0, at any value of x. The
#' proportions are the same at every age.
#'
#' @param logit_probability x_k for each flow out of 1 category.
#' @return The proportion that takes each flow.
#' @noRd
additive_logistic_transition <- function(logit_probability) {
  exp(logit_probability) / (1 + sum(exp(logit_probability)))
}

# The transition forms, by module_type: the labels of their parameter rows,
# 1 row per flow and label.
transition_forms <- list(
  Logistic = c("inflection_point", "slope"),
  AdditiveLogistic = "logit_probability"
)

#' Add a transition between levels of 1 axis
#'
#' Fish move from each `from` level to the `to` level at the same position,
#' once a year. By default they move at the year boundary, after ageing and
#' before recruitment, and with `transition_fraction` they move at that time
#' of the year. Each pair is 1 flow, and it applies to every category with the
#' `from` level, such as both sexes in the west. All flows of 1 transition
#' act at once, on the numbers before any fish move. 2 transitions on the
#' same category must move fish at different times, as at 1 time the result
#' would depend on which runs first.
#'
#' The forms:
#' * `"Logistic"`, a flow form: each flow moves p(a) = 1 / (1 + exp(-slope
#'   (a - inflection_point))) of the fish at age a, and at a fraction t of
#'   the year, p(a + t) of the fish of age a. Give the flows in `from` and
#'   `to`, with 1 flow at most out of each level. Its parameters are
#'   `inflection_point` and `slope`.
#' * `"AdditiveLogistic"`, a matrix form: it has a flow between every pair of
#'   levels of the axis, so it takes no `from` and `to`. The flows out of 1
#'   level take p_k = exp(x_k) / (1 + sum_j exp(x_j)) at every age, where x_k
#'   is the log of the ratio of the fish that take flow k to the fish that
#'   stay. Its parameter is `logit_probability`. Several flows out of 1 level,
#'   such as movement among 3 areas, need this form. The flows are from the
#'   first level to each other level in turn, then from the second level, and
#'   so on, which is the order of values given in `...`.
#'
#' The parameter tibble gains 1 row per flow and parameter, with
#' `module_name` "Transition", the name in `transition_name`, the from level
#' in the axis column and the to level in the `to` column. The rows can be
#' edited like any other row. [add_process()] finds them by
#' `transition_name`, and its formulas can use `from` and `to`, such as
#' `logit_probability ~ from + (1 | from:year)`.
#'
#' @param parameters The parameter tibble, after [add_partition()].
#' @param transition_name The name of the transition, such as `"Movement"`.
#' @param axis The axis the fish move along, such as `"area"`.
#' @param from,to The levels fish move from and to, 1 flow per position, for
#'   a flow form such as Logistic. A matrix form such as AdditiveLogistic
#'   takes neither.
#' @param module_type The form: `"Logistic"` or `"AdditiveLogistic"`.
#' @param ... The form's parameters, named, each with 1 value or 1 per flow.
#'   With none, each starts from a default: half the fish move at the middle
#'   age of the model with a slope of 1 (Logistic), or 1 fish in 10 takes a
#'   flow (AdditiveLogistic, logit_probability = log(0.1 / 0.9)).
#' @param estimation_type The estimation type of the new rows. They are
#'   estimated by default. Use `"constant"` to fix them at the values given.
#' @param data A FIMSFrame or a data frame that FIMSFrame() accepts, read
#'   for the model's middle age, the starting inflection point of a Logistic
#'   transition given no values. Without it, the ages come from the rows of
#'   `parameters`. With Equilibrium initial numbers no row may have an age,
#'   and `add_transition()` stops.
#' @param transition_fraction The time of year the fish move, from 0 up to
#'   but not including 1: 1 value, or 1 per model year named by year, such as
#'   `c("2001" = 0.25, "2002" = 0.3)`. `NULL`, the default, and 0 are the
#'   year boundary. It is written as 1 constant Transition row with the label
#'   `transition_fraction`, or 1 per year. Each model year runs the
#'   transition once, at that year's time, so when the time changes between
#'   years, 1 cohort moves twice within a year or misses a move.
#' @return The parameter tibble with the transition's rows.
#' @keywords setup_default_parameters
#' @export
#' @examples
#' \dontrun{
#' # A protogynous species: females change to males as they grow older.
#' parameters <- setup_default_parameters(FIMSFrame(data_big)) |>
#'   add_partition(sex = c("female", "male")) |>
#'   add_transition(
#'     transition_name = "SexChange", axis = "sex", from = "female",
#'     to = "male", module_type = "Logistic", inflection_point = 6, slope = 1,
#'     estimation_type = "constant"
#'   )
#' # Fish mature after the spring spawning season, a quarter of the way
#' # through the year.
#' parameters <- setup_default_parameters(FIMSFrame(data_big)) |>
#'   add_partition(maturity = c("immature", "mature")) |>
#'   add_recruitment_split(maturity = c(immature = 1, mature = 0)) |>
#'   add_transition(
#'     transition_name = "Maturing", axis = "maturity", from = "immature",
#'     to = "mature", module_type = "Logistic", inflection_point = 4,
#'     slope = 1.5, estimation_type = "constant",
#'     transition_fraction = 0.25
#'   )
#' # Movement between every pair of areas, by from area and year
#' parameters <- setup_default_parameters(FIMSFrame(data_big)) |>
#'   add_partition(area = c("west", "east")) |>
#'   add_transition(
#'     transition_name = "Movement", axis = "area",
#'     module_type = "AdditiveLogistic"
#'   ) |>
#'   add_process(
#'     logit_probability ~ from + (1 | from:year),
#'     module_name = "Transition", transition_name = "Movement"
#'   )
#' }
add_transition <- function(parameters, transition_name, axis, from = NULL,
                           to = NULL,
                           module_type = c("Logistic", "AdditiveLogistic"),
                           ..., estimation_type = "fixed_effects",
                           data = NULL, transition_fraction = NULL) {
  module_type <- rlang::arg_match(module_type)
  estimation_type <- standard_estimation_type(estimation_type)
  values <- rlang::list2(...)
  categories <- category_table(parameters)
  if (length(axis) != 1 || !axis %in% names(categories)) {
    cli::cli_abort(c(
      "x" = "{.val {axis}} is not 1 axis of the partition.",
      "i" = "The axes are {.val {names(categories)}}. Call
      {.fn add_partition} first."
    ))
  }
  levels <- unique(categories[[axis]])
  is_matrix_form <- module_type == "AdditiveLogistic"
  if (is_matrix_form && !(is.null(from) && is.null(to))) {
    cli::cli_abort(c(
      "x" = "The AdditiveLogistic transition {.val {transition_name}} was
      given {.arg from} or {.arg to}.",
      "i" = "AdditiveLogistic has a flow between every pair of levels, so
      leave out {.arg from} and {.arg to}. A flow form such as Logistic takes
      them."
    ))
  }
  if (!is_matrix_form && (is.null(from) || is.null(to))) {
    cli::cli_abort(c(
      "x" = "The Logistic transition {.val {transition_name}} has no
      {.arg from} or no {.arg to}.",
      "i" = "Give its flows. 1 Logistic flow at most can leave a level. Use
      the {.val AdditiveLogistic} form for several flows out of 1 level."
    ))
  }
  if (is_matrix_form) {
    pairs <- tidyr::expand_grid(from = levels, to = levels)
    pairs <- pairs[pairs[["from"]] != pairs[["to"]], ]
    from <- pairs[["from"]]
    to <- pairs[["to"]]
  }
  if (length(from) != length(to) || length(from) == 0 ||
    !all(c(from, to) %in% levels) || any(from == to)) {
    cli::cli_abort(c(
      "x" = "The flows are {.val {paste(from, to, sep = ' -> ')}}.",
      "i" = "Give {.arg from} and {.arg to} of the same length, with levels
      of {.val {axis}} ({.val {levels}}), and a different level at each
      position."
    ))
  }
  labels <- transition_forms[[module_type]]
  if (length(values) == 0) {
    if (!is.null(data) && !methods::is(data, "FIMSFrame")) {
      data <- FIMSFrame(data)
    }
    ages <- if (is.null(data)) all_ages(parameters) else get_ages(data)
    if (module_type == "Logistic" && length(ages) == 0) {
      cli::cli_abort(c(
        "x" = "The default inflection point of the Logistic transition
        {.val {transition_name}} is the middle age of the model, but no row
        of the tibble has an age.",
        "i" = "Give the FIMSFrame as {.arg data}, or give
        {.arg inflection_point} and {.arg slope}."
      ))
    }
    # A Logistic flow starts with half the fish moving at the middle age of
    # the model and a slope of 1. An AdditiveLogistic flow starts at
    # log(0.1 / 0.9), so with 1 flow out of a level, 1 fish in 10 moves.
    values <- switch(module_type,
      Logistic = list(inflection_point = stats::median(ages), slope = 1),
      AdditiveLogistic = list(logit_probability = log(0.1 / 0.9))
    )
  }
  if (!setequal(names(values), labels) ||
    !all(lengths(values) %in% c(1, length(from)))) {
    cli::cli_abort(c(
      "x" = "The {.val {module_type}} form was given
      {.val {names(values)}}.",
      "i" = "Give {.val {labels}}, each with 1 value or 1 per flow, or none
      for the starting values."
    ))
  }
  if (any(parameters[["transition_name"]] %in% transition_name)) {
    cli::cli_abort(c(
      "x" = "The parameter tibble already has a transition named
      {.val {transition_name}}.",
      "i" = "Give each transition its own {.arg transition_name}."
    ))
  }
  # 1 time for every year, or 1 per year named by the year.
  fraction <- transition_fraction
  fraction_years <- NA
  if (length(fraction) > 1) {
    fraction_years <- suppressWarnings(as.numeric(names(fraction)))
  }
  is_fraction <- is.numeric(fraction) && length(fraction) > 0 &&
    !anyNA(fraction) && all(fraction >= 0 & fraction < 1)
  is_named <- length(fraction) == 1 ||
    (length(fraction_years) == length(fraction) && !anyNA(fraction_years))
  if (!is.null(fraction) && !(is_fraction && is_named)) {
    cli::cli_abort(c(
      "x" = "{.arg transition_fraction} is {.val {fraction}}.",
      "i" = "Give 1 fraction of the year, from 0 up to but not including 1,
      or 1 per model year named by year, such as {.code c(\"2001\" = 0.25,
      \"2002\" = 0.3)}."
    ))
  }
  rows <- purrr::map(labels, function(label) {
    tibble::tibble(
      module_name = "Transition", transition_name = transition_name,
      module_type = module_type, label = label,
      value = rep(values[[label]], length.out = length(from)),
      estimation_type = estimation_type, "{axis}" := from, to = to
    )
  }) |>
    dplyr::bind_rows()
  # The time is read when the model is built, so it is constant.
  if (!is.null(fraction)) {
    rows <- dplyr::bind_rows(rows, tibble::tibble(
      module_name = "Transition", transition_name = transition_name,
      label = "transition_fraction", timing = fraction_years,
      value = unname(fraction), estimation_type = "constant"
    ))
  }
  dplyr::bind_rows(parameters, rows)
}

# The build -------------------------------------------------------------------

#' The flows of each transition, from its parameter rows
#'
#' A row's levels on the axes and its `to` level are 1 flow key. A key
#' covers every category with its levels, and each covered category flows
#' to the category with the same levels except the `to` level on the axis
#' that holds it.
#'
#' @param parameters The parameter tibble, without Partition rows.
#' @param categories The category table.
#' @param fractions The time of each transition with a `transition_fraction`
#'   row, by transition name, 1 value per model year
#'   (read_schedule_inputs()).
#' @param years The model years.
#' @return A list by transition name, in the order of their first rows. Each
#'   has its `name`, `form`, `keys` (1 row per flow key, the levels and `to`),
#'   `flows` (1 row per flow: the `from` and `to` category, the `key` and a
#'   printed `label`), and `fraction`, its time in each model year, 0 at the
#'   year boundary.
#' @noRd
transition_flows <- function(parameters, categories, fractions, years) {
  unknown <- setdiff(names(fractions), parameters[["transition_name"]])
  if (length(unknown) > 0) {
    cli::cli_abort(c(
      "x" = "{.val transition_fraction} rows name the transition{?s}
      {.val {unknown}},
      which {?has/have} no flows.",
      "i" = "{.fn add_transition} writes a transition's flows and its
      {.val transition_fraction} row together.",
      "i" = "Find the rows with {.code dplyr::filter(parameters, module_name
      == \"Transition\", label == \"transition_fraction\")}."
    ))
  }
  if (!"to" %in% names(parameters)) {
    return(list())
  }
  parameters <- add_process_columns(parameters)
  # The flows are the transition's own rows. A process's rows on them, such
  # as its mean and deviations, name the transition's label in target_label.
  rows <- parameters[!is.na(parameters[["to"]]) &
    is.na(parameters[["target_label"]]), ]
  axes <- names(categories)
  if (nrow(rows) > 0 && length(axes) == 0) {
    cli::cli_abort(c(
      "x" = "The parameter tibble has transition rows but no partition.",
      "i" = "Call {.fn add_partition} before {.fn add_transition}."
    ))
  }
  if (nrow(rows) > 0 && (!"transition_name" %in% names(rows) ||
    anyNA(rows[["transition_name"]]) ||
    any(rows[["module_name"]] != "Transition"))) {
    cli::cli_abort(c(
      "x" = "Some rows with a {.var to} level are not transition rows.",
      "i" = "A transition's rows have {.var module_name} {.val Transition}
      and a {.var transition_name}. {.fn add_transition} writes them."
    ))
  }
  names <- unique(rows[["transition_name"]])
  transitions <- lapply(stats::setNames(names, names), function(name) {
    module_rows <- rows[rows[["transition_name"]] == name, ]
    form <- unique(module_rows[["module_type"]])
    if (length(form) != 1 || !form %in% names(transition_forms)) {
      cli::cli_abort(c(
        "x" = "The transition {.val {name}} has the forms {.val {form}}.",
        "i" = "Give it 1 of {.val {names(transition_forms)}}."
      ))
    }
    keys <- dplyr::distinct(module_rows[c(axes, "to")])
    flows <- purrr::map(seq_len(nrow(keys)), function(key) {
      transition_key_flows(keys[key, ], key, categories, name)
    }) |>
      dplyr::bind_rows()
    # A row with NA on another axis covers every level of it, so 2 rows can
    # give the same flow. As for other parameters, the more specific row
    # gives it (category_rows()), so the fish never move twice.
    key_coverage <- lapply(seq_len(nrow(keys)), function(key) {
      categories_covered(categories, keys[key, axes])
    })
    pair <- paste(flows[["from"]], flows[["to"]])
    is_kept <- vapply(seq_len(nrow(flows)), function(flow) {
      all(vapply(which(pair == pair[flow]), function(other) {
        all(key_coverage[[flows[["key"]][flow]]] %in%
          key_coverage[[flows[["key"]][other]]])
      }, logical(1)))
    }, logical(1))
    n_kept <- tapply(is_kept, pair, sum)
    if (any(n_kept != 1)) {
      labels <- category_labels(categories)
      unclear <- match(names(n_kept)[n_kept != 1][1], pair)
      cli::cli_abort(c(
        "x" = "The transition {.val {name}} has more than 1 row for the flow
        {.val {paste(labels[flows[['from']][unclear]], '->', labels[flows[['to']][unclear]])}},
        and none is more specific than the others.",
        "i" = "Give the flow its own row, or remove a row."
      ))
    }
    flows <- flows[is_kept, ]
    if (form == "Logistic" && anyDuplicated(flows[["from"]]) > 0) {
      cli::cli_abort(c(
        "x" = "The Logistic transition {.val {name}} has more than 1 flow
        out of {.val {category_labels(categories)[flows[['from']][duplicated(flows[['from']])]]}}.",
        "i" = "2 logistic proportions out of 1 category can sum to more than
        1. Use the {.val AdditiveLogistic} form for several flows out of 1
        level."
      ))
    }
    fraction <- fractions[[name]]
    if (is.null(fraction)) {
      fraction <- rep(0, length(years))
    }
    list(
      name = name, form = form, keys = keys, flows = flows,
      fraction = fraction
    )
  })
  # 2 transitions that act on a shared category at the same time give a
  # different result in each order, and the order must not come from the
  # order of the rows. 2 on separate categories, or at different times, give
  # 1 result.
  acted_on <- lapply(transitions, function(transition) {
    unique(c(transition[["flows"]][["from"]], transition[["flows"]][["to"]]))
  })
  for (second in seq_along(acted_on)) {
    for (first in seq_len(second - 1)) {
      shared <- intersect(acted_on[[first]], acted_on[[second]])
      same_time <- transitions[[first]][["fraction"]] ==
        transitions[[second]][["fraction"]]
      if (length(shared) > 0 && any(same_time)) {
        flow_columns <- paste(c("transition_name", axes, "to"), collapse = ", ")
        time <- transitions[[first]][["fraction"]][same_time][1]
        year <- years[same_time][1]
        cli::cli_abort(c(
          "x" = "The transitions {.val {names[c(first, second)]}} both act on
          {.val {category_labels(categories)[shared]}} at fraction
          {.val {time}} of year {year}.",
          "i" = "FIMS does not order 2 transitions on the same category at 1
          time, as the result depends on the order. Give them different times
          with the {.arg fraction} argument of {.fn add_transition}, give each
          its own categories, or keep 1 of them. A fraction of 0 is the year
          boundary.",
          "i" = "Check the flows with {.code dplyr::filter(parameters,
          module_name == \"Transition\") |> dplyr::count({flow_columns})}."
        ))
      }
    }
  }
  transitions
}

#' The flows of 1 flow key
#' @noRd
transition_key_flows <- function(key, key_index, categories, name) {
  axes <- names(categories)
  levels <- unlist(key[1, axes])
  # The axis that changes is the one with a level on the row and the `to`
  # level among its levels.
  axis <- axes[!is.na(levels) & vapply(axes, function(axis) {
    key[["to"]] %in% categories[[axis]]
  }, logical(1))]
  if (length(axis) != 1) {
    cli::cli_abort(c(
      "x" = "The transition {.val {name}} has a row to {.val {key[['to']]}}
      that matches {length(axis)} axes with a level on the row.",
      "i" = "Each row needs its from level in the axis column of the axis
      it moves along, and a {.var to} level of that axis."
    ))
  }
  from <- categories_covered(categories, key[axes])
  target <- categories[from, , drop = FALSE]
  target[[axis]] <- key[["to"]]
  to <- vapply(seq_len(nrow(target)), function(row) {
    match(TRUE, vapply(seq_len(nrow(categories)), function(category) {
      all(categories[category, ] == target[row, ])
    }, logical(1)))
  }, integer(1))
  if (anyNA(to)) {
    cli::cli_abort(c(
      "x" = "The transition {.val {name}} moves fish from
      {.val {category_labels(categories)[from[is.na(to)]]}} to a category
      that is not in the partition.",
      "i" = "Every flow must end in a category of the partition."
    ))
  }
  to_levels <- levels
  to_levels[axis] <- key[["to"]]
  tibble::tibble(
    from = from, to = to, key = key_index,
    label = paste(
      paste(stats::na.omit(levels), collapse = " "), "->",
      paste(stats::na.omit(to_levels), collapse = " ")
    )
  )
}

#' Where each flow key's values are in each parameter of its transition
#'
#' A transition's values are constant over years, or have 1 row per year
#' when a process or formula varies them by year (add_process()).
#'
#' @param transitions The output of transition_flows().
#' @param parameter_table The parameter table from initialize_parameters().
#' @param axes The axes.
#' @return The transitions, each with `positions`: by label, a matrix with
#'   the position of each flow key's value (columns) in the parameter, with
#'   1 row, or 1 row per year.
#' @noRd
transition_positions <- function(transitions, parameter_table, axes) {
  lapply(transitions, function(transition) {
    key_names <- axis_key(transition[["keys"]], c(axes, "to"))
    labels <- transition_forms[[transition[["form"]]]]
    transition[["positions"]] <- lapply(
      stats::setNames(labels, labels),
      function(label) {
        rows <- parameter_table[parameter_table[["name"]] ==
          transition_parameter_name(transition[["name"]], label), ]
        position <- value_position(rows, shape_parameter(rows))
        years <- sort(unique(rows[["timing"]]), na.last = TRUE)
        positions <- matrix(NA_integer_, length(years), length(key_names))
        for (year in seq_along(years)) {
          in_year <- rows[["timing"]] %in% years[year]
          positions[year, ] <- position[in_year][
            match(key_names, rows[["axis_key"]][in_year])
          ]
        }
        positions
      }
    )
    transition
  })
}

#' The flat name of a transition parameter, as initialize_parameters() names
#' it: "Transition.Movement.logit_probability"
#' @noRd
transition_parameter_name <- function(transition_name, label) {
  paste("Transition", transition_name, label, sep = ".")
}

# The model -------------------------------------------------------------------

#' The proportion that takes each flow, by age, in 1 year
#'
#' @param transition 1 element of the schedule's transitions.
#' @param values The transition's parameters by label, from
#'   group_parameters().
#' @param bins The value of each bin: the age, or the midpoint of a length
#'   bin.
#' @param year The row of the transition's positions: the year, or 1 when
#'   its values are constant over years.
#' @return A matrix of proportions, `[flow, bin]`, with 1 row per flow in the
#'   order of the transition's flows.
#' @noRd
transition_proportions <- function(transition, values, bins, year = 1) {
  flows <- transition[["flows"]]
  value_of <- function(label, keys) {
    positions <- transition[["positions"]][[label]]
    values[[label]][positions[min(year, nrow(positions)), keys]]
  }
  if (transition[["form"]] == "Logistic") {
    by_key <- lapply(seq_len(nrow(transition[["keys"]])), function(key) {
      logistic_transition(
        bins, value_of("inflection_point", key), value_of("slope", key)
      )
    })
    by_flow <- by_key[flows[["key"]]]
  } else {
    # The flows out of 1 category share 1 call, and categories with the same
    # flow keys share it too.
    out_keys <- lapply(split(flows[["key"]], flows[["from"]]), sort)
    key_sets <- unique(out_keys)
    by_set <- lapply(key_sets, function(keys) {
      additive_logistic_transition(value_of("logit_probability", keys))
    })
    by_flow <- lapply(seq_len(nrow(flows)), function(flow) {
      keys <- out_keys[[as.character(flows[["from"]][flow])]]
      set <- match(list(keys), key_sets)
      by_set[[set]][match(flows[["key"]][flow], keys)] * rep(1, length(bins))
    })
  }
  do.call(rbind, by_flow)
}
