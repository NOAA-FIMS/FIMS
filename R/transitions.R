# Transitions: fish that move between categories at the year boundary
#
# A transition is a set of flows (rule 7 of the backend scope). A flow moves
# a proportion of the fish in 1 category to the category that differs from
# it on 1 axis, such as females in the west to females in the east.
# add_transition() writes 1 parameter row per flow and label: the from level
# in the axis column and the to level in the `to` column. NA on another axis
# applies the flow to every level of that axis.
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
#' p_k = exp(x_k) / (1 + sum_j exp(x_j)), where x_k is the log of the ratio
#' of the fish that take flow k to the fish that stay. The fish that stay are
#' 1 / (1 + sum_j exp(x_j)). The proportions and the fish that stay sum to 1
#' and are never below 0, at any value of x. The proportions are the same at
#' every age.
#'
#' @param log_ratio The log ratio of each flow out of 1 category.
#' @return The proportion that takes each flow.
#' @noRd
additive_logistic_transition <- function(log_ratio) {
  exp(log_ratio) / (1 + sum(exp(log_ratio)))
}

# The transition forms, by module_type: the labels of their parameter rows,
# 1 row per flow and label.
transition_forms <- list(
  Logistic = c("inflection_point", "slope"),
  AdditiveLogistic = "log_ratio"
)

#' Add a transition between levels of 1 axis
#'
#' Fish move from each `from` level to the `to` level at the same position,
#' once a year after ageing and before recruitment. Each pair is 1 flow, and
#' it applies to every category with the `from` level, such as both sexes in
#' the west. All flows of 1 transition act at once, on the numbers before any
#' fish move.
#'
#' The forms:
#' * `"Logistic"`: each flow moves p(a) = 1 / (1 + exp(-slope (a -
#'   inflection_point))) of the fish at age a. 1 Logistic flow at most can
#'   leave a level. Give `inflection_point` and `slope`.
#' * `"AdditiveLogistic"`: the flows out of 1 level take p_k = exp(x_k) / (1
#'   + sum_j exp(x_j)) at every age, where x_k is the log of the ratio of the
#'   fish that take flow k to the fish that stay. Give `log_ratio`.
#'
#' The parameter tibble gains 1 row per flow and parameter, with the from
#' level in the axis column and the to level in the `to` column. The rows are
#' constant unless `estimation_type` says otherwise, and can be edited like
#' any other row.
#'
#' @param parameters The parameter tibble, after [add_partition()].
#' @param module_name The name of the transition, such as `"Movement"`.
#' @param axis The axis the fish move along, such as `"area"`.
#' @param from,to The levels fish move from and to, 1 flow per position.
#' @param module_type The form: `"Logistic"` or `"AdditiveLogistic"`.
#' @param ... The form's parameters, named, each with 1 value or 1 per flow.
#' @param estimation_type The estimation type of the new rows.
#' @return The parameter tibble with the transition's rows.
#' @keywords setup_default_parameters
#' @export
#' @examples
#' \dontrun{
#' # A protogynous species: females change to males as they grow older.
#' parameters <- setup_default_parameters(FIMSFrame(data_big)) |>
#'   add_partition(sex = c("female", "male")) |>
#'   add_transition(
#'     module_name = "SexChange", axis = "sex", from = "female", to = "male",
#'     module_type = "Logistic", inflection_point = 6, slope = 1
#'   )
#' }
add_transition <- function(parameters, module_name, axis, from, to,
                           module_type = c("Logistic", "AdditiveLogistic"),
                           ..., estimation_type = "constant") {
  module_type <- rlang::arg_match(module_type)
  values <- rlang::list2(...)
  categories <- category_table(parameters)
  if (!axis %in% names(categories)) {
    cli::cli_abort(c(
      "x" = "{.val {axis}} is not an axis of the partition.",
      "i" = "The axes are {.val {names(categories)}}. Call
      {.fn add_partition} first."
    ))
  }
  levels <- unique(categories[[axis]])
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
  if (!setequal(names(values), labels) ||
    !all(lengths(values) %in% c(1, length(from)))) {
    cli::cli_abort(c(
      "x" = "The {.val {module_type}} form was given
      {.val {names(values)}}.",
      "i" = "Give {.val {labels}}, each with 1 value or 1 per flow."
    ))
  }
  if (any(parameters[["module_name"]] %in% module_name)) {
    cli::cli_abort(c(
      "x" = "The parameter tibble already has {.val {module_name}} rows.",
      "i" = "Give each transition its own {.arg module_name}."
    ))
  }
  rows <- purrr::map(labels, function(label) {
    tibble::tibble(
      module_name = module_name, module_type = module_type, label = label,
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
  rows <- parameters[!is.na(parameters[["to"]]), ]
  axes <- names(categories)
  if (nrow(rows) > 0 && length(axes) == 0) {
    cli::cli_abort(c(
      "x" = "The parameter tibble has transition rows but no partition.",
      "i" = "Call {.fn add_partition} before {.fn add_transition}."
    ))
  }
  names <- unique(rows[["module_name"]])
  lapply(stats::setNames(names, names), function(name) {
    module_rows <- rows[rows[["module_name"]] == name, ]
    form <- unique(module_rows[["module_type"]])
    if (length(form) != 1 || !form %in% names(transition_forms)) {
      cli::cli_abort(c(
        "x" = "The transition {.val {name}} has the module types
        {.val {form}}.",
        "i" = "Give it 1 of {.val {names(transition_forms)}}."
      ))
    }
    keys <- dplyr::distinct(module_rows[c(axes, "to")])
    flows <- purrr::map(seq_len(nrow(keys)), function(key) {
      transition_key_flows(keys[key, ], key, categories, name)
    }) |>
      dplyr::bind_rows()
    # A row with NA on another axis covers every level of it, so 2 rows can
    # give the same flow, and the fish would move twice.
    repeated <- duplicated(flows[c("from", "to")])
    if (any(repeated)) {
      labels <- category_labels(categories)
      cli::cli_abort(c(
        "x" = "The transition {.val {name}} has more than 1 row for the flow
        {.val {paste(labels[flows[['from']][repeated]], '->', labels[flows[['to']][repeated]])}}.",
        "i" = "Rows that overlap are not allowed."
      ))
    }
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
#' @param transitions The output of transition_flows().
#' @param parameter_table The parameter table from initialize_parameters().
#' @param axes The axes.
#' @return The transitions, each with `positions`: by label, the position of
#'   each flow key's value in the parameter.
#' @noRd
transition_positions <- function(transitions, parameter_table, axes) {
  lapply(transitions, function(transition) {
    key_names <- axis_key(transition[["keys"]], c(axes, "to"))
    transition[["positions"]] <- lapply(
      stats::setNames(transition_forms[[transition[["form"]]]], transition_forms[[transition[["form"]]]]),
      function(label) {
        rows <- parameter_table[parameter_table[["name"]] ==
          paste(transition[["name"]], label, sep = "."), ]
        match(key_names, rows[["axis_key"]])
      }
    )
    transition
  })
}

# The model -------------------------------------------------------------------

#' The proportion that takes each flow, by age
#'
#' @param transition 1 element of the schedule's transitions.
#' @param values The transition's parameters by label, from
#'   group_parameters().
#' @param ages The ages.
#' @return A list with 1 vector of proportions by age per flow.
#' @noRd
transition_proportions <- function(transition, values, ages) {
  flows <- transition[["flows"]]
  value_of <- function(label, keys) {
    values[[label]][transition[["positions"]][[label]][keys]]
  }
  if (transition[["form"]] == "Logistic") {
    by_key <- lapply(seq_len(nrow(transition[["keys"]])), function(key) {
      logistic_transition(
        ages, value_of("inflection_point", key), value_of("slope", key)
      )
    })
    return(by_key[flows[["key"]]])
  }
  # The flows out of 1 category share 1 call, and categories with the same
  # flow keys share it too.
  out_keys <- lapply(split(flows[["key"]], flows[["from"]]), sort)
  key_sets <- unique(out_keys)
  by_set <- lapply(key_sets, function(keys) {
    additive_logistic_transition(value_of("log_ratio", keys))
  })
  lapply(seq_len(nrow(flows)), function(flow) {
    keys <- out_keys[[as.character(flows[["from"]][flow])]]
    set <- match(list(keys), key_sets)
    by_set[[set]][match(flows[["key"]][flow], keys)] * rep(1, length(ages))
  })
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
#' @param mortality_M A list by category of natural mortality at age.
#' @param shares A list with the share of recruits of each category, 0
#'   where recruits do not enter.
#' @param transitions A list of transitions, each with its `flows` and the
#'   `proportions` of each flow by age.
#' @return A list by category of numbers at age per recruit.
#' @noRd
numbers_per_recruit_by_category <- function(mortality_M, shares,
                                            transitions) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  n_categories <- length(mortality_M)
  n_ages <- length(mortality_M[[1]])
  survival_at <- function(age) {
    survival <- numeric(n_categories)
    for (category in seq_len(n_categories)) {
      survival[category] <- exp(-mortality_M[[category]][age])
    }
    survival
  }
  transition_matrix <- function(age) {
    product <- diag(n_categories)
    for (transition in transitions) {
      step <- diag(n_categories)
      flows <- transition[["flows"]]
      for (flow in seq_len(nrow(flows))) {
        from <- flows[["from"]][flow]
        to <- flows[["to"]][flow]
        proportion <- transition[["proportions"]][[flow]][age]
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
    survivors <- survival_at(age - 1) * numbers[[age - 1]]
    moved <- transition_matrix(age)
    if (age < n_ages) {
      numbers[[age]] <- moved %*% survivors
    } else {
      # P_A S_A: column j of P_A times the survival of category j.
      survival <- survival_at(age)
      moved_and_survived <- moved
      for (category in seq_len(n_categories)) {
        moved_and_survived[, category] <- moved[, category] * survival[category]
      }
      # RTMB::solve() records the solve on the tape. base::solve() would
      # not.
      numbers[[age]] <- RTMB::solve(
        diag(n_categories) - moved_and_survived, moved %*% survivors
      )
    }
  }
  lapply(seq_len(n_categories), function(category) {
    at_age <- numeric(n_ages)
    for (age in seq_len(n_ages)) {
      at_age[age] <- numbers[[age]][category]
    }
    at_age
  })
}
