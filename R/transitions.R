# Transitions: fish that move between categories at the year boundary
#
# A transition is a set of flows. A flow moves a proportion of the fish in 1
# category to the category that differs from it on 1 axis, such as females in
# the west to females in the east.
# add_transition() writes 1 parameter row per flow and label, with
# module_name "Transition" and the user's name for the transition in
# `transition_name`, as `fleet` names a fleet's selectivity. The from level
# is in the axis column and the to level in the `to` column. NA on another
# axis applies the flow to every level of that axis.
#
# A form gives each flow 1 proportion by age from its parameters. It never
# reads the numbers, so the build knows every flow, and get_schedule() prints
# them. The transition runs after ageing and before recruitment, so a flow
# reads the fish at their new age, and new recruits do not move in their
# first year. All flows of 1 transition are computed from the numbers before
# any fish move.
#
# P[to, from] is the same transition as a matrix: each column sums to 1, and
# the fish that stay are on the diagonal. The model applies the flows, not P,
# so the tape grows with the number of flows, not with the square of the
# number of categories.

#' Logistic transition: the proportion of 1 category that moves, by age
#'
#' p(a) = 1 / (1 + exp(-slope (a - inflection_point))). A category can have
#' only 1 Logistic flow out, so the fish that stay, 1 - p(a), are never
#' fewer than 0.
#'
#' @param age Ages in years.
#' @param inflection_point The age at which half the fish move.
#' @param slope The slope, positive when older fish move more.
#' @return The proportion that moves at each age.
#' @noRd
logistic_transition <- function(age, inflection_point, slope) {
  logistic(inflection_point, slope, age)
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

#' Starting values of a form's parameters when the user gives none
#'
#' A Logistic flow starts with half the fish moving at the middle age of the
#' model and a slope of 1. An AdditiveLogistic flow starts at
#' log(0.1 / 0.9), so with 1 flow out of a level, 1 fish in 10 moves.
#'
#' @param module_type The form.
#' @param ages The ages of the model.
#' @noRd
transition_starting_values <- function(module_type, ages) {
  switch(module_type,
    Logistic = list(inflection_point = stats::median(ages), slope = 1),
    AdditiveLogistic = list(logit_probability = log(0.1 / 0.9))
  )
}

#' Add a transition between levels of 1 axis
#'
#' Fish move from each `from` level to the `to` level at the same position,
#' once a year after ageing and before recruitment. Each pair is 1 flow, and
#' it applies to every category with the `from` level, such as both sexes in
#' the west. All flows of 1 transition act at once, on the numbers before any
#' fish move. 2 transitions cannot act on the same category, as the result
#' would depend on which runs first.
#'
#' The forms:
#' * `"Logistic"`, a flow form: each flow moves p(a) = 1 / (1 + exp(-slope
#'   (a - inflection_point))) of the fish at age a. Give the flows in `from`
#'   and `to`, with 1 flow at most out of each level. Its parameters are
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
                           data = NULL) {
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
    values <- transition_starting_values(module_type, ages)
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
  rows <- purrr::map(labels, function(label) {
    tibble::tibble(
      module_name = "Transition", transition_name = transition_name,
      module_type = module_type, label = label,
      value = rep(values[[label]], length.out = length(from)),
      estimation_type = estimation_type, "{axis}" := from, to = to
    )
  }) |>
    dplyr::bind_rows()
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
#' @return A list by transition name, in the order of their first rows. Each
#'   has its `name`, `form`, `keys` (1 row per flow key, the levels and `to`)
#'   and `flows` (1 row per flow: the `from` and `to` category, the `key` and
#'   a printed `label`).
#' @noRd
transition_flows <- function(parameters, categories) {
  if (!"to" %in% names(parameters)) {
    return(list())
  }
  parameters <- add_process_columns(parameters)
  # The flows are the transition's own rows. A process's rows on them, such
  # as its mean and deviations, name the transition's label in target_label.
  # SEM paths (add_sem()) name a node in `to`, not a level.
  rows <- parameters[!is.na(parameters[["to"]]) &
    is.na(parameters[["target_label"]]) &
    !parameters[["module_name"]] %in% "SEM", ]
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
    list(name = name, form = form, keys = keys, flows = flows)
  })
  # Every transition runs at the year boundary. 2 that act on a shared
  # category give a different result in each order, and the order must not
  # come from the order of the rows. 2 on separate categories give the same
  # result in either order.
  acted_on <- lapply(transitions, function(transition) {
    unique(c(transition[["flows"]][["from"]], transition[["flows"]][["to"]]))
  })
  for (second in seq_along(acted_on)) {
    for (first in seq_len(second - 1)) {
      shared <- intersect(acted_on[[first]], acted_on[[second]])
      if (length(shared) > 0) {
        flow_columns <- paste(c("transition_name", axes, "to"), collapse = ", ")
        cli::cli_abort(c(
          "x" = "The transitions {.val {names[c(first, second)]}} both act on
          {.val {category_labels(categories)[shared]}}.",
          "i" = "Both run at the year boundary, and FIMS does not order 2
          transitions on the same category, as the result depends on the
          order. Give each transition its own categories, or keep 1 of
          them.",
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
#' @param ages The ages.
#' @param year The row of the transition's positions: the year, or 1 when
#'   its values are constant over years.
#' @return A matrix of proportions, `[flow, age]`, with 1 row per flow in the
#'   order of the transition's flows.
#' @noRd
transition_proportions <- function(transition, values, ages, year = 1) {
  flows <- transition[["flows"]]
  value_of <- function(label, keys) {
    positions <- transition[["positions"]][[label]]
    values[[label]][positions[min(year, nrow(positions)), keys]]
  }
  if (transition[["form"]] == "Logistic") {
    by_key <- lapply(seq_len(nrow(transition[["keys"]])), function(key) {
      logistic_transition(
        ages, value_of("inflection_point", key), value_of("slope", key)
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
      by_set[[set]][match(flows[["key"]][flow], keys)] * rep(1, length(ages))
    })
  }
  do.call(rbind, by_flow)
}

#' Unfished numbers at age per recruit by category, with the transitions
#'
#' Recruits enter by their share. Each year the fish survive natural
#' mortality, age, then take the transitions' flows at their new age, in
#' schedule order. The transitions at age a form the matrix P_a[to, from], so
#' with survival S_a = exp(-M_a) by category, numbers per recruit are
#' n_1 = shares, n_a = P_a S_(a-1) n_(a-1), and in the plus group
#' n_A = P_A (S_(A-1) n_(A-1) + S_A n_A), which is solved for n_A. With no
#' transitions, P is the identity, and each category is numbers_per_recruit()
#' times its share.
#'
#' @param mortality_M Natural mortality, `[category, age]`.
#' @param shares A list with the share of recruits of each category, 0
#'   where recruits do not enter.
#' @param transitions A list of transitions, each with its `flows` and the
#'   `proportions` of each flow by age, `[flow, age]`, in the year the
#'   equilibrium is for.
#' @return Numbers per recruit, `[category, age]`, with the dimnames of
#'   `mortality_M`.
#' @noRd
numbers_per_recruit_by_category <- function(mortality_M, shares,
                                            transitions) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  n_categories <- nrow(mortality_M)
  n_ages <- ncol(mortality_M)
  # Survival over 1 year, [category, age].
  survival <- exp(-mortality_M)
  transition_matrix <- function(age) {
    product <- diag(n_categories)
    for (transition in transitions) {
      step <- diag(n_categories)
      flows <- transition[["flows"]]
      for (flow in seq_len(nrow(flows))) {
        from <- flows[["from"]][flow]
        to <- flows[["to"]][flow]
        proportion <- transition[["proportions"]][flow, age]
        step[from, from] <- step[from, from] - proportion
        step[to, from] <- step[to, from] + proportion
      }
      product <- step %*% product
    }
    product
  }
  # Numbers per recruit by age, each a vector by category.
  numbers <- vector("list", n_ages)
  numbers[[1]] <- numeric(n_categories)
  for (category in seq_len(n_categories)) {
    numbers[[1]][category] <- shares[[category]]
  }
  for (age in seq_len(n_ages)[-1]) {
    survivors <- survival[, age - 1, drop = FALSE] * numbers[[age - 1]]
    moved <- transition_matrix(age)
    if (age < n_ages) {
      numbers[[age]] <- moved %*% survivors
    } else {
      # P_A S_A: column j of P_A times the survival of category j.
      moved_and_survived <- moved
      for (category in seq_len(n_categories)) {
        moved_and_survived[, category] <- moved[, category] *
          survival[category, age]
      }
      # RTMB::solve() records the solve on the tape. base::solve() would
      # not.
      numbers[[age]] <- RTMB::solve(
        diag(n_categories) - moved_and_survived, moved %*% survivors
      )
    }
  }
  # 1 column per age.
  per_recruit <- do.call(cbind, numbers)
  dimnames(per_recruit) <- dimnames(mortality_M)
  per_recruit
}
