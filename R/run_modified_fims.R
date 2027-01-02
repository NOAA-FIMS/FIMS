#' @title Modify Parameters of a FIMS Model
#'
#' @description
#' Modify a parameter input and run a FIMS model.
#' This function is called by run_fims_likelihood()
#'
#' @param new_value The new value to be changed in the FIMS model.
#' @param parameter_name A string specifying the parameter name to modify.
#' This should match a label shown by [get_estimates()].
#' @param module_name The name of module associated with the parameter to be changed. Default is NULL.
#' @param parameters The tibble of input parameters for a FIMS model
#' @param data A data frame of input data for FIMS model, or a FIMSFrame.
#'
#' @return FIMS model fitted to the new parameter input value
#' @export
#' @keywords diagnostics
#'
#' @examples
#' \dontrun{
#' library(FIMS)
#' # Use built-in dataset from FIMS
#' data("data_big")
#' data_4_model <- FIMSFrame(data_big)
#' # Create a parameters object
#' parameters <- setup_default_parameters(data = data_4_model)
#' # Fit a FIMS model with 1 year of data removed
#' fit <- run_modified_pars_fims(
#'   new_value = exp(12.9),
#'   parameter_name = "R0",
#'   parameters = parameters, data = data_big
#' )
#' }
run_modified_pars_fims <- function(
  new_value,
  parameter_name,
  module_name = NULL,
  parameters,
  data
) {
  # Need to load packages for each worker for furrr functions
  # suppressWarnings({
  #   suppressPackageStartupMessages({
  #     require(FIMS, quietly = TRUE)
  #     require(dplyr, quietly = TRUE)
  #     require(tidyr, quietly = TRUE)
  #     require(cli, quietly = TRUE)
  #   })
  # })

  # if parameters is nested, then unnest
  if ("data" %in% names(parameters)) {
    parameters_to_use <- parameters |> tidyr::unnest(cols = data)
  } else {
    parameters_to_use <- parameters
  }
  parameters_to_use <- dplyr::ungroup(parameters_to_use)

  # Find the parameter by the label get_estimates() shows, so a prior's own
  # rows are not matched. `module_name == NULL` has length 0, which mutate()
  # rejects. `%in%` gives FALSE for each row, so `is.null(module_name) |`
  # keeps every module.
  parameters_to_use <- parameters_to_use |>
    dplyr::mutate(
      is_profiled = flat_label(add_process_columns(parameters_to_use)) %in%
        .env[["parameter_name"]] &
        (is.null(.env[["module_name"]]) |
          .data[["module_name"]] %in% .env[["module_name"]])
    )
  parameter_row <- dplyr::filter(parameters_to_use, .data[["is_profiled"]])
  if (nrow(parameter_row) == 0) {
    cli::cli_abort(c(
      "Parameter with label {.val {parameter_name}}
      not found in parameters object.",
      "i" = if (!is.null(module_name)) "Searched module {.val {module_name}}."
    ))
  }
  if (nrow(parameter_row) > 1) {
    cli::cli_abort(c(
      "{nrow(parameter_row)} parameters have label {.val {parameter_name}};
      select a single parameter.",
      "i" = if (is.null(module_name)) {
        "Specify {.arg module_name} if the label is in more than 1 module."
      } else {
        "Module {.val {module_name}} has more than 1 row with this label (for
        example, 1 per fleet or year)."
      }
    ))
  }

  # Update the value of the matched row only
  parameters_mod <- parameters_to_use |>
    dplyr::mutate(
      value = dplyr::if_else(
        .data[["is_profiled"]], new_value, .data[["value"]]
      ),
      estimation_type = dplyr::if_else(
        .data[["is_profiled"]], "constant", .data[["estimation_type"]]
      )
    ) |>
    dplyr::select(-"is_profiled")

  # initialize_fims() takes a data frame or a FIMSFrame.
  new_fit <- parameters_mod |>
    FIMS::initialize_fims(data = data) |>
    FIMS::fit_fims(optimize = TRUE)

  return(new_fit)
}

#' @title Modify data for a FIMS Model
#'
#' @description
#' Function to remove a given number of years of data and run FIMS model.
#' This function is called by run_fims_retrospective()
#'
#' The new end year is the last year with data minus `years_to_remove`. A
#' year with data has at least 1 catch, index or composition observation that
#' is not -999, and a catch of 0 does not count. All data after the new end
#' year, including catch, are removed. So with `years_to_remove = 0`, the run
#' ends in the last year with data and leaves out years added with the
#' `years` argument of [FIMSFrame()] to project. Weight at age for the year
#' after the new end year is kept, because biomass is also calculated at the
#' start of that year. Fecundity at age for that year is kept the same way. A
#' data stream that started after the new end year is removed.
#'
#' @param years_to_remove number of years to remove
#' @param data full dataset used in base model run
#' @param parameters input parameters used in base FIMS model. Rows with a
#'   `timing` after the new end year, such as `Fmort`, `log_devs`, and
#'   `M`, are removed. It stops if the reference points of
#'   [add_reference_points()] use a year after the new end year. The rows of
#'   [add_projection()] are removed with a message, so each peel is fitted
#'   without the projection.
#' @return FIMS model fitted with years of data removed
#' @export
#' @keywords diagnostics
#'
#' @examples
#' \dontrun{
#' library(FIMS)
#' # Use built-in dataset from FIMS
#' data("data_big")
#' data_4_model <- FIMSFrame(data_big)
#' # Create a parameters object
#' parameters <- setup_default_parameters(data = data_4_model)
#' # Fit a FIMS model with 1 year of data removed
#' fit <- run_modified_data_fims(
#'   years_to_remove = 1,
#'   data = data_big,
#'   parameters = parameters
#' )
#' }
run_modified_data_fims <- function(years_to_remove = 0, data, parameters) {
  # The data of a FIMSFrame have -999 rows for years without data, so the last
  # year of the peel has rows even if nothing was observed in it.
  data_to_use <- FIMS::get_data(data)

  # Peels count back from the last year with data, so peel 1 removes
  # observations even when years added to project follow the data.
  last_year <- max(years_with_data(data_to_use)) - years_to_remove
  # Remove all data after the last year of the peel, including catch, so the
  # peel is not fit to data from the years it removes. FIMSFrame() sets the
  # model years from the data, so the peel also ends in that year.
  if (last_year == FIMS::get_end_year(data)) {
    data_mod <- data_to_use
    parameters_mod <- parameters
  } else {
    # Rows without a timing, e.g., length_bin rows, apply to every year.
    # Biomass is also calculated at the start of the year after the last year,
    # which needs the weight at age in that year. Maturity and fecundity at
    # age can have rows for that year too, so they are kept the same way.
    # A survey within the last year, such as at timing 2020.5 in 2020, is
    # kept, so rows are read by their year.
    data_mod <- data_to_use |>
      dplyr::filter(
        is.na(.data[["year"]]) |
          .data[["year"]] <= last_year |
          (.data[["type"]] %in%
            c("weight_at_age", "maturity_at_age", "fecundity_at_age") &
            .data[["year"]] == last_year + 1)
      )
    # A data set of a fleet with only -999 rows left, e.g., age compositions
    # that started after the last year, is removed as if it were never
    # collected. Each disposition of catch is its own data set, and so is a
    # share of it, which has its own unit. The likelihood is set up from the
    # observed rows, so it cannot be set up from -999 rows alone. Only
    # observations have a likelihood, so other rows, such as length_bin
    # rows, are kept whatever their observed value.
    data_mod <- data_mod |>
      dplyr::filter(
        !(.data[["type"]] %in% names(observation_types()) &
          all(.data[["observed"]] %in% -999)),
        .by = dplyr::any_of(c("fleet", "type", "disposition", "unit"))
      )
    check_reference_years_in_peel(parameters, last_year, years_to_remove)
    # A peel ends at its last year with data, so it has no years to project.
    if (any(parameters[["module_name"]] %in% "Projection")) {
      cli::cli_inform(c(
        "i" = "The peel with {years_to_remove} year{?s} removed ends at its
        last year with data, so it is fit without the projection."
      ))
      parameters <- dplyr::filter(
        parameters, !.data[["module_name"]] %in% "Projection"
      )
    }
    # Parameters with a timing, e.g., Fmort, log_devs, and M, keep
    # only their values for the years of the peel
    parameters_mod <- parameters |>
      dplyr::filter(
        is.na(.data[["timing"]]) | .data[["timing"]] <= last_year
      )
  }
  # convert to FIMSFrame format, with the ages and model type of the base
  # model
  data_model <- FIMS::FIMSFrame(
    data_mod,
    ages = given_ages(data), model_type = get_model_type(data)
  )

  # report the year removed being run
  cli::cli_alert_info(
    "running model with {years_to_remove} years of data removed"
  )

  fit <- parameters_mod |>
    FIMS::initialize_fims(data = data_model) |>
    FIMS::fit_fims(optimize = TRUE)

  return(fit)
}

#' Stop if a peel would drop a year of the reference points
#'
#' The reference points keep the user's years, so a peel that ends before
#' them stops rather than changing the reference period.
#'
#' @param parameters The parameter tibble.
#' @param last_year The last year of the peel.
#' @param years_to_remove The number of years the peel removes.
#' @return NULL, invisibly.
#' @noRd
check_reference_years_in_peel <- function(parameters, last_year,
                                          years_to_remove) {
  reference_years <- parameters[["timing"]][
    parameters[["module_name"]] %in% "ReferencePoints"
  ]
  if (any(reference_years > last_year, na.rm = TRUE)) {
    cli::cli_abort(c(
      "x" = "The reference points use years after {last_year}, the last year
      of the model with {years_to_remove} year{?s} removed.",
      "i" = "Remove them before a retrospective, with
      {.code dplyr::filter(parameters, module_name != \"ReferencePoints\")},
      or choose years that every peel has in {.fn add_reference_points}."
    ))
  }
  invisible(NULL)
}
