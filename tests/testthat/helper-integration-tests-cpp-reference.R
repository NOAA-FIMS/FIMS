# Helpers for test-integration-cpp-reference.R and test-integration-retape.R,
# which compare the RTMB model with values from the C++ build of FIMS
# (tests/testthat/fixtures/integration_cpp_reference.RDS, made by
# data-raw/integration_cpp_reference.R).

#' The C++ reference with q, M and the initial numbers as module types, and
#' natural labels
#'
#' C++ FIMS gives q as the Fleet parameter log_q, and M and the initial
#' numbers as the Population parameters log_M and log_init_naa. Here q is the
#' Linear form of each fleet's Catchability module, M the AgeSpecific form of
#' the NaturalMortality module and the initial numbers the Free form of the
#' InitialNumbers module, with the same rows. C++ FIMS also names and gives
#' each parameter on the scale it is estimated on, such as log_q. Here each
#' `parameters` row has its natural label and value, such as q = exp(log_q),
#' so the RTMB model reads the same values, and each Selectivity row reads
#' its curve by age (`dimension`). Each `values` row has its natural
#' label, as rtmb_parameter_keys() keys the RTMB values, and keeps its value
#' and gradient, as both models estimate on the same scale. The fixture
#' itself keeps what C++ FIMS was given.
#'
#' @param cpp_reference The C++ reference fixture.
#' @return The fixture, with its `parameters` and `values` converted.
with_module_types <- function(cpp_reference) {
  moves <- list(
    list(
      from = "Fleet", label = "log_q", to = "Catchability", form = "Linear"
    ),
    list(
      from = "Population", label = "log_M", to = "NaturalMortality",
      form = "AgeSpecific"
    ),
    list(
      from = "Population", label = "log_init_naa", to = "InitialNumbers",
      form = "Free"
    )
  )
  # Each C++ label, its natural label, and the function that turns a C++
  # value into a natural value. The recruitment log_sd is the log of the sd.
  # Steepness is Beverton-Holt steepness, between 0.2 and 1, the only
  # stock-recruit form in the fixture. Selectivity at age is between 0 and 1.
  renamed <- list(
    log_q = list(label = "q", natural = exp),
    log_M = list(label = "M", natural = exp),
    log_init_naa = list(label = "init_naa", natural = exp),
    log_Fmort = list(label = "Fmort", natural = exp),
    log_rzero = list(label = "R0", natural = exp),
    logit_steep = list(
      label = "steepness",
      natural = function(value) FIMS::inv_logit(0.2, 1, value)
    ),
    logit_sel_at_age = list(
      label = "sel_at_age",
      natural = function(value) FIMS::inv_logit(0, 1, value)
    ),
    log_sd = list(label = "sd", natural = exp)
  )
  convert <- function(table, is_parameters) {
    for (move in moves) {
      is_moved <- table[["module_name"]] %in% move[["from"]] &
        table[["label"]] %in% move[["label"]]
      table[["module_name"]][is_moved] <- move[["to"]]
      if (is_parameters) {
        table[["module_type"]][is_moved] <- move[["form"]]
      }
    }
    for (old_label in names(renamed)) {
      is_renamed <- table[["label"]] %in% old_label
      table[["label"]][is_renamed] <- renamed[[old_label]][["label"]]
      if (is_parameters) {
        table[["value"]][is_renamed] <- renamed[[old_label]][["natural"]](
          table[["value"]][is_renamed]
        )
      }
    }
    # C++ FIMS reads every curve by age, so it has no dimension column.
    if (is_parameters) {
      table <- dplyr::mutate(
        table,
        dimension = dplyr::if_else(
          module_name %in% c("Selectivity", "Retention"), "age", NA_character_
        ),
        .after = "module_type"
      )
    }
    table
  }
  lapply(cpp_reference, function(configuration) {
    if (!is.list(configuration) || !utils::hasName(configuration, "values")) {
      return(configuration)
    }
    configuration[["parameters"]] <- convert(configuration[["parameters"]], TRUE)
    configuration[["values"]] <- convert(configuration[["values"]], FALSE)
    configuration
  })
}

#' Build the RTMB objective for a parameter tibble
#'
#' Uses fit_fims(optimize = FALSE), so the objective is the one fit_fims()
#' optimizes.
#'
#' @param parameters A parameter tibble.
#' @param data A FIMSFrame.
#' @param laplace If `FALSE`, every parameter is treated as fixed, so the
#'   gradient covers the random effects too. If `TRUE`, random effects are
#'   integrated out with the Laplace approximation.
#' @param get_sd Whether the objective reports derived quantities for
#'   RTMB::sdreport().
#' @param biology_at_start_of_year If `TRUE`, every event reads weight,
#'   length, and maturity at age at the start of the year, as C++ FIMS does,
#'   in place of its own time (event_times()).
#' @return A list with the objective (`obj`) and the inputs from
#'   initialize_fims() (`input`).
rtmb_objective <- function(parameters, data, laplace = FALSE, get_sd = FALSE,
                           biology_at_start_of_year = FALSE) {
  input <- initialize_fims(parameters = parameters, data = data)
  if (!laplace) {
    input[["random"]] <- character(0)
  }
  if (biology_at_start_of_year) {
    schedule <- input[["model_data"]][["schedule"]]
    schedule[["event_times"]] <- lapply(
      schedule[["event_times"]], function(fractions) 0 * fractions
    )
    input[["model_data"]][["schedule"]] <- schedule
  }
  fit <- fit_fims(input, optimize = FALSE, get_sd = get_sd)
  list(obj = get_obj(fit), input = input)
}

#' Key each value of an RTMB objective by the columns of the parameter tibble
#'
#' Gives the keys of cpp_parameter_keys() in
#' data-raw/integration_cpp_reference.R, with the natural labels of
#' with_module_types(): `module_name`, `fleet`, the natural tibble `label`,
#' such as q (growth parameters keep their natural-scale label, as in C++),
#' and the position among the estimated values of that parameter in tibble
#' row order.
#'
#' @param par_names Names of the estimated values, e.g., `names(obj[["par"]])`.
#' @param parameter_table The `parameter_table` from initialize_fims().
#' @return A tibble with 1 row per value.
rtmb_parameter_keys <- function(par_names, parameter_table) {
  # RTMB repeats a parameter's name for each estimated value, so the position
  # within the name is the map level stored in rtmb_level (as in
  # parameter_labels()).
  level <- stats::ave(seq_along(par_names), par_names, FUN = seq_along)
  row <- match(
    paste(par_names, level),
    paste(parameter_table[["rtmb_name"]], parameter_table[["rtmb_level"]])
  )
  tibble::tibble(
    module_name = parameter_table[["module_name"]][row],
    fleet = parameter_table[["fleet"]][row],
    label = parameter_table[["original_label"]][row],
    parameter_id = parameter_table[["parameter_id"]][row]
  ) |>
    dplyr::mutate(
      position = rank(parameter_id),
      .by = c("module_name", "fleet", "label")
    )
}

#' Index that puts RTMB values in the order of the C++ values
#'
#' @param rtmb_keys Keys from rtmb_parameter_keys().
#' @param cpp_values A `values` tibble from the C++ reference fixture.
#' @return An integer vector, `NA` where a C++ value has no RTMB value.
order_like_cpp <- function(rtmb_keys, cpp_values) {
  key <- function(x) {
    paste(x[["module_name"]], x[["fleet"]], x[["label"]], x[["position"]])
  }
  match(key(cpp_values), key(rtmb_keys))
}

#' Largest relative difference between 2 numeric vectors
#'
#' Each difference is relative to the larger of `abs(expected)` and `floor`.
#' Where that is 0, the difference is absolute. 2 values of `-Inf`, the log of
#' a catch of 0, differ by 0. Any other value that is not finite gives `Inf` or
#' `NaN`. Vectors of different lengths differ by `Inf`. This is the largest
#' difference, so it is stricter than `all.equal()`, which checks the mean
#' relative difference.
#'
#' @param object,expected Numeric vectors.
#' @param floor The smallest scale a difference is relative to.
#' @return A number.
max_relative_difference <- function(object, expected, floor = 0) {
  object <- as.numeric(object)
  expected <- as.numeric(expected)
  if (length(object) != length(expected)) {
    return(Inf)
  }
  if (length(expected) == 0) {
    return(0)
  }
  scale <- pmax(abs(expected), floor)
  scale[scale == 0] <- 1
  difference <- abs(object - expected)
  difference[which(object == -Inf & expected == -Inf)] <- 0
  max(difference / scale)
}

#' The C++ reference with no catch for fleets without catch data
#'
#' C++ FIMS gives a fleet without catch data, such as a survey, an F of
#' exp(-200). Its catch is then below 1e-80 and the log of its expected catch
#' below -180. The schedule core gives such a fleet no F (build_schedule()),
#' so its catch is 0 and the log `-Inf`. This sets those C++ values to 0 and
#' `-Inf`, so the schedule core can be compared with C++ FIMS report by
#' report. Every catch of a fleet that fishes is above 1e-12 in the fixture,
#' so a cutoff of 1e-50, a log of about -115, separates the 2.
#'
#' @param cpp A configuration from the C++ reference fixture.
#' @return The configuration, with the catch reports at `start` and
#'   `perturbed` changed.
with_no_survey_catch <- function(cpp) {
  cutoff <- 1e-50
  for (point in c("start", "perturbed")) {
    reports <- cpp[[point]][["reports"]]
    for (name in grep("catch", names(reports), value = TRUE)) {
      if (startsWith(name, "log_")) {
        reports[[name]][reports[[name]] < log(cutoff)] <- -Inf
      } else {
        reports[[name]][abs(reports[[name]]) < cutoff] <- 0
      }
    }
    cpp[[point]][["reports"]] <- reports
  }
  cpp
}

#' Differences between the RTMB model and C++ FIMS at the C++ parameter values
#'
#' Builds the RTMB objective from the data and parameter tibble that C++ FIMS
#' was given, with every parameter treated as fixed, and evaluates it at the
#' starting values and at the perturbed point of the C++ reference.
#'
#' @param cpp A configuration from the C++ reference fixture, with `data`,
#'   `parameters`, `values`, `start` and `perturbed`.
#' @param relative_to_largest Names of the reports whose differences are
#'   relative to the largest value of the report, not to each value.
#' @inheritParams rtmb_objective
#' @return A list with the number of C++ values that have no RTMB value
#'   (`n_unmatched`), the largest relative difference in the starting values
#'   (`starting_values`), and for `start` and `perturbed` the largest relative
#'   difference in `jnll`, `nll_components`, `gradient` and each C++ report
#'   quantity (`reports`, named). A report C++ gives as empty and RTMB does not
#'   give has a difference of 0.
compare_with_cpp <- function(cpp, relative_to_largest = character(),
                             biology_at_start_of_year = FALSE) {
  rtmb <- rtmb_objective(
    cpp[["parameters"]], FIMSFrame(cpp[["data"]]),
    biology_at_start_of_year = biology_at_start_of_year
  )
  obj <- rtmb[["obj"]]
  rtmb_keys <- rtmb_parameter_keys(
    names(obj[["par"]]), rtmb[["input"]][["parameter_table"]]
  )
  cpp_order <- order_like_cpp(rtmb_keys, cpp[["values"]])
  n_unmatched <- sum(is.na(cpp_order)) +
    abs(length(obj[["par"]]) - length(cpp_order))
  if (n_unmatched > 0) {
    return(list(n_unmatched = n_unmatched))
  }
  differences_at <- function(point) {
    parameter_values <- numeric(length(cpp_order))
    parameter_values[cpp_order] <- cpp[["values"]][[point]]
    expected <- cpp[[point]]
    report <- obj[["report"]](parameter_values)
    list(
      jnll = max_relative_difference(
        obj[["fn"]](parameter_values), expected[["jnll"]]
      ),
      nll_components = max_relative_difference(
        report[["nll_components"]], expected[["nll_components"]]
      ),
      gradient = max_relative_difference(
        as.vector(obj[["gr"]](parameter_values))[cpp_order],
        expected[["gradient"]]
      ),
      reports = purrr::map_dbl(
        purrr::set_names(names(expected[["reports"]])),
        \(name) {
          cpp_report <- expected[["reports"]][[name]]
          max_relative_difference(
            unlist(report[[name]], use.names = FALSE),
            cpp_report,
            floor = if (name %in% relative_to_largest &&
              length(cpp_report) > 0) {
              max(abs(cpp_report[is.finite(cpp_report)]), 0)
            } else {
              0
            }
          )
        }
      )
    )
  }
  list(
    n_unmatched = n_unmatched,
    starting_values = max_relative_difference(
      obj[["par"]][cpp_order], cpp[["values"]][["start"]]
    ),
    start = differences_at("start"),
    perturbed = differences_at("perturbed")
  )
}

#' Differences between the RTMB and C++ FIMS Laplace approximations
#'
#' Builds the RTMB objective with the random effects integrated out and
#' evaluates it at the fixed effects of the starting values and of the
#' perturbed point of the C++ reference.
#'
#' @param cpp A configuration from the C++ reference fixture, with `laplace`.
#' @return A list with the number of C++ fixed effects that have no RTMB fixed
#'   effect (`n_unmatched`), and for `start` and `perturbed` the largest
#'   relative difference in the `objective` and its `gradient`.
compare_laplace_with_cpp <- function(cpp) {
  rtmb <- rtmb_objective(
    cpp[["parameters"]], FIMSFrame(cpp[["data"]]),
    laplace = TRUE
  )
  obj <- rtmb[["obj"]]
  fixed_values <- dplyr::filter(cpp[["values"]], estimation == "fixed_effects")
  cpp_order <- order_like_cpp(
    rtmb_parameter_keys(
      names(obj[["par"]]), rtmb[["input"]][["parameter_table"]]
    ),
    fixed_values
  )
  n_unmatched <- sum(is.na(cpp_order)) +
    abs(length(obj[["par"]]) - length(cpp_order))
  if (n_unmatched > 0) {
    return(list(n_unmatched = n_unmatched))
  }
  differences_at <- function(point) {
    fixed_effects <- numeric(length(cpp_order))
    fixed_effects[cpp_order] <- fixed_values[[point]]
    expected <- cpp[["laplace"]][[point]]
    list(
      objective = max_relative_difference(
        obj[["fn"]](fixed_effects), expected[["objective"]]
      ),
      gradient = max_relative_difference(
        as.vector(obj[["gr"]](fixed_effects))[cpp_order],
        expected[["gradient"]]
      )
    )
  }
  list(
    n_unmatched = n_unmatched,
    start = differences_at("start"),
    perturbed = differences_at("perturbed")
  )
}
