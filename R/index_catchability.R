# Catchability modules
#
# Catchability (q) scales the expected index of a fleet. Let E be the
# expected index without q, in the units of the fleet's index data: the sum
# over ages of selectivity * numbers at age, times weight at age for an index
# in weight. Each form returns the q that multiplies E in each year, so the
# expected index is q * E. Every fleet has 1 Catchability module. A fleet
# with no index data keeps its log_q constant.
#
# This file is named index_catchability.R, not catchability.R, so that R
# reads it after R/forms.R, which defines fims_form().

#' Linear catchability
#'
#' q = exp(log_q), so the expected index is proportional to E. log_q can
#' vary by year.
#'
#' @param log_q Catchability on the log scale.
#' @return q.
#' @noRd
linear_catchability <- function(log_q) {
  exp(log_q)
}

#' Power catchability
#'
#' The expected index is exp(log_q) * E^(1 + power), as for the power link of
#' Stock Synthesis (Q * x^(1 + c)) and StateSpaceSIR (q * N^(1 + beta)). With
#' power < 0 the index changes more slowly than the population
#' (hyperstability), and with power > 0 it changes faster (hyperdepletion).
#' This returns the q that multiplies E, exp(log_q) * E^power, so power = 0
#' is linear catchability.
#'
#' @param index_without_q The expected index without q, E, 1 value per year.
#' @param log_q Catchability on the log scale.
#' @param power The exponent of E minus 1, so 0 is linear.
#' @return q in each year.
#' @noRd
power_catchability <- function(index_without_q, log_q, power) {
  exp(log_q) * index_without_q^power
}

# Forms, by the `module_type` in the parameter tibble: each form's function
# and its default parameter rows. setup_default_Catchability() makes every
# row constant for a fleet with no index data.
catchability_forms <- list(
  Linear = fims_form(
    evaluate = linear_catchability,
    parameters = function(data) {
      tibble::tibble(
        label = "log_q", value = 0, estimation_type = "fixed_effects"
      )
    },
    inputs = character(0)
  ),
  # power starts at 0, the linear form, and is constant unless the user
  # estimates it.
  Power = fims_form(
    evaluate = power_catchability,
    parameters = function(data) {
      tibble::tibble(
        label = c("log_q", "power"),
        value = 0,
        estimation_type = c("fixed_effects", "constant")
      )
    },
    inputs = "index_without_q"
  )
)

# The rules of the Catchability labels. No label has a rule of its own. See
# "Module declarations" in R/modules.R.
catchability_declaration <- list(
  forms = "catchability_forms",
  owner = "fleet",
  by_year = TRUE,
  labels = NULL
)

#' Does a fleet's catchability form read its expected index without q?
#'
#' @param module_type The fleet's Catchability form.
#' @noRd
catchability_reads_index <- function(module_type) {
  "index_without_q" %in% catchability_forms[[module_type]][["inputs"]]
}

#' q of 1 fleet in each year
#'
#' @param fleet_data The fleet's element of `model_data[["fleets"]]`.
#' @param parameters The fleet's Catchability parameters by label, or 1 set
#'   of them with axes.
#' @param n_years The number of model years.
#' @param index_without_q E, 1 value per year, or NULL when the form does not
#'   read it.
#' @return q, 1 value per year.
#' @noRd
fleet_catchability <- function(fleet_data, parameters, n_years,
                               index_without_q = NULL) {
  module_type <- fleet_data[["module_types"]][["catchability"]]
  inputs <- if (catchability_reads_index(module_type)) {
    list(index_without_q = index_without_q)
  }
  functions <- lapply(catchability_forms, `[[`, "evaluate")
  q <- do.call(
    call_module,
    c(list(functions, module_type), inputs, list(parameters = parameters))
  )
  per_year(q, n_years)
}

# Checks ----------------------------------------------------------------------

#' Stop when the parameter tibble gives log_q as a Fleet parameter
#'
#' q is a Catchability module of each fleet. A Fleet log_q row, or a process
#' or prior on one, would otherwise be read as an unknown Fleet parameter.
#'
#' @param parameters The parameter tibble.
#' @noRd
check_fleet_log_q_rows <- function(parameters) {
  parameters <- add_process_columns(parameters)
  is_fleet_log_q <- parameters[["module_name"]] %in% "Fleet" &
    (parameters[["label"]] %in% "log_q" |
      parameters[["target_label"]] %in% "log_q")
  if (!any(is_fleet_log_q)) {
    return(invisible(TRUE))
  }
  fleets <- unique(parameters[["fleet"]][is_fleet_log_q])
  cli::cli_abort(c(
    "x" = "{.var parameters} has {.val log_q} rows with {.var module_name}
    {.val Fleet}, for {cli::qty(length(fleets))}fleet{?s} {.val {fleets}}.",
    "i" = "Catchability is a module of each fleet, with {.var module_name}
    {.val Catchability} and a form in {.var module_type}, such as
    {.val Linear}. Replace the Fleet {.val log_q} rows with the rows from
    {.code setup_default_Catchability(data, fleet)}, and give a process or
    prior on {.val log_q} {.code module_name = \"Catchability\"}.",
    "i" = "Find the rows with {.code dplyr::filter(parameters, module_name
    == \"Fleet\", label == \"log_q\")}."
  ))
}

#' Stop when a form that reads the expected index has rows by axis level
#'
#' In the schedule core, a form that reads E, such as Power, is applied after
#' the year loop (apply_index_catchability()), to E summed over every
#' category. So its rows cannot have axis levels.
#'
#' @param parameters The parameter tibble.
#' @param axes The axes of the partition.
#' @noRd
check_catchability_rows <- function(parameters, axes = character(0)) {
  if (length(axes) == 0) {
    return(invisible(TRUE))
  }
  is_catchability <- parameters[["module_name"]] %in% "Catchability"
  fleets <- stats::na.omit(unique(parameters[["fleet"]][is_catchability]))
  for (fleet in fleets) {
    rows <- parameters[is_catchability & parameters[["fleet"]] %in% fleet, ]
    module_type <- unique(stats::na.omit(rows[["module_type"]]))
    if (length(module_type) != 1 || !catchability_reads_index(module_type)) {
      next
    }
    if (any(!is.na(as.matrix(rows[intersect(axes, names(rows))])))) {
      cli::cli_abort(c(
        "x" = "Fleet {.val {fleet}} has {module_type} catchability and
        Catchability rows with axis levels.",
        "i" = "{module_type} catchability reads the fleet's expected index
        summed over every category, so it has 1 set of rows with no axis
        levels. Use {.val Linear} catchability for a q by level.",
        "i" = "Find the rows with {.code dplyr::filter(parameters,
        module_name == \"Catchability\", fleet == \"{fleet}\")}."
      ))
    }
  }
  invisible(TRUE)
}

#' Stop when the index data of a fleet whose q reads its index have axis
#' levels
#'
#' In the schedule core, such a q is applied after the year loop
#' (apply_index_catchability()), to the index summed over every category. So
#' the fleet's index data cannot have axis levels. Its other data can: q is
#' the same in every age and category of a year, so it cancels in a
#' composition, and catch is not scaled by q.
#'
#' @param model_data The model data of the schedule core.
#' @noRd
check_index_catchability_components <- function(model_data) {
  for (component in model_data[["schedule"]][["components"]]) {
    fleet <- component[["fleet"]]
    fleet_data <- model_data[["fleets"]][[fleet]]
    module_type <- fleet_data[["module_types"]][["catchability"]]
    if (component[["data_type"]] != "index" ||
      component[["is_fleet_level"]] ||
      !catchability_reads_index(module_type)) {
      next
    }
    cli::cli_abort(c(
      "x" = "Fleet {.val {fleet}} has {module_type} catchability and the
      index data set {.val {component[['name']]}} with axis levels.",
      "i" = "{module_type} catchability reads the fleet's expected index
      summed over every category, so its index data cannot have axis levels.
      Use {.val Linear} catchability for an index by level.",
      "i" = "Check the levels of the fleet's data with {.code
      dplyr::filter(get_data(data), fleet == \"{fleet}\")}."
    ))
  }
  invisible(TRUE)
}
