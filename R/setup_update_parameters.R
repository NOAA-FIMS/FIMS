#' Start a parameter tibble from the estimates of a fit
#'
#' Writes the estimates of a fit into the `value` column of a parameter
#' tibble, so a new model starts from them. Use it to fit a simpler model
#' first, then add a process with [add_process()] and start the larger model
#' from the first fit. A model with many random effects can reach a worse
#' optimum from the default start values.
#'
#' @details
#' A row of `parameters` takes the estimate of the fitted row with the same
#' module, form (`module_type`), fleet or transition, label, target label,
#' levels on each axis, year (`timing`) and age. The form is part of the
#' match because a label can mean different things in 2 forms. For example,
#' `steepness` of BevertonHolt is at most 1, and that of Ricker can be up to
#' `steep_max`. Estimates are on the scale of the tibble, as in the
#' `estimated` column of [get_estimates()]. A random effect takes its
#' estimate at the fitted fixed effects.
#'
#' Only estimated rows change, those with an `estimation_type` of
#' `"fixed_effects"` or `"random_effects"`. A constant row is an input of the
#' model, so it keeps its value even when the fit estimated it. An estimated
#' row that the fit held constant or derived takes the value the fit used.
#' A row the fit does not have, such as a row of a process added after the
#' fit, keeps its value.
#'
#' Rows match by the axes of both models. An axis one of them does not have
#' is `NA` there, the level that covers every category. So a fit with 1 sex
#' starts the rows of a 2-sex model that have `NA` in `sex`, and the rows by
#' sex keep their values. A 1-sex model takes only the rows of a 2-sex fit
#' that have `NA` in `sex`. A message gives how many rows changed, and a
#' warning says when none did.
#'
#' To keep the recruitment sd of a fit with `log_devs`, call
#' `update_parameters()` before switching to `log_r` with [add_process()].
#' The switch keeps the sd but drops the deviations, so the `log_r` rows start
#' at the stock-recruit curve. To start `log_r` from a fit, fit with `log_r`
#' first.
#'
#' @param parameters A tibble of parameters, as from
#'   [setup_default_parameters()].
#' @param fit A `FIMSFit` object, as from [fit_fims()].
#' @return `parameters`, with the fit's estimates in `value`.
#' @keywords fit_fims
#' @export
#' @examples
#' \dontrun{
#' data <- FIMSFrame(data_big)
#' parameters <- setup_default_parameters(data) |>
#'   add_process(
#'     log_r ~ 0 + (1 | year),
#'     module_name = "Recruitment", data = data
#'   )
#' # Fit without survival process error
#' fit <- parameters |>
#'   initialize_fims(data) |>
#'   fit_fims()
#' # Add the states of numbers at age, and start from the first fit.
#' # data_big has almost no survival process error, so the sd is held.
#' parameters |>
#'   add_process(log_numbers_at_age ~ (1 | age:year),
#'     module_name = "Population", data = data,
#'     sd = list(value = 0.1, estimation_type = "constant")
#'   ) |>
#'   update_parameters(fit) |>
#'   initialize_fims(data) |>
#'   fit_fims()
#' }
update_parameters <- function(parameters, fit) {
  if (!is.FIMSFit(fit)) {
    cli::cli_abort(c(
      "x" = "{.arg fit} must be a {.cls FIMSFit} object, not
      {.obj_type_friendly {fit}}.",
      "i" = "Fit the model with {.fn fit_fims} and give its output as
      {.arg fit}."
    ))
  }
  fitted <- get_input(fit)[["parameter_table"]]
  # The parameter table has the working-scale label of a transformed
  # parameter, such as log_M or log_mean_length_old, and get_estimates() its
  # value on the scale of the tibble label.
  fitted[["label"]] <- fitted[["original_label"]]
  estimates <- get_estimates(fit)
  is_parameter <- !is.na(estimates[["parameter_id"]])
  fitted[["estimated"]] <- estimates[["estimated"]][is_parameter][match(
    fitted[["parameter_id"]], estimates[["parameter_id"]][is_parameter]
  )]
  # Rows are keyed by the axes of both models, so a fit with 1 sex can start
  # a model with 2. An axis a table does not have is NA there, the level
  # that covers every category. A transition's rows are keyed by their to
  # level too, as in initialize_parameters().
  axes <- unique(c(
    partition_axes(parameters), partition_axes(get_input(fit)[["tibble"]]),
    "to"
  ))
  row_key <- function(rows) {
    rows <- add_process_columns(rows)
    for (axis in setdiff(axes, names(rows))) {
      rows[[axis]] <- NA_character_
    }
    paste(
      rows[["module_name"]], rows[["module_type"]], parameter_owner(rows),
      flat_label(rows), axis_key(rows, axes), rows[["timing"]], rows[["age"]]
    )
  }
  # Each row of the fit is 1 value (check_unique_rows()), so each key is
  # unique and match() finds the only fitted row of each key.
  fitted <- fitted[!is.na(fitted[["estimated"]]), ]
  estimated <- fitted[["estimated"]][
    match(row_key(parameters), row_key(fitted))
  ]
  is_estimated <- parameters[["estimation_type"]] %in%
    c("fixed_effects", "random_effects")
  is_updated <- is_estimated & !is.na(estimated)
  if (!any(is_updated)) {
    cli::cli_warn(c(
      "!" = "No estimated row of {.arg parameters} matches a row of the fit,
      so no value changed.",
      "i" = "Rows match by module, form, fleet, label, axis levels, year and
      age."
    ))
  } else {
    cli::cli_inform(c(
      "i" = "Updated {sum(is_updated)} of {sum(is_estimated)} estimated
      row{?s} from the fit."
    ))
  }
  parameters[["value"]][is_updated] <- estimated[is_updated]
  parameters
}
