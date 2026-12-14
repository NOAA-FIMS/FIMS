# Parameters with each form of a module type ----
# Used by test-integration-retape.R, test-integration-tape-vs-r.R and
# core_configurations() (helper-core-configurations.R). They loop over the
# tables of forms that the module declarations name (declared_forms()), so a
# new form, or a new module type with a table of forms, is checked with no
# edit to them.

#' The parameter tibble with 1 form for every module of 1 module type
#'
#' The rows come from the module type's setup function,
#' setup_default_<module_name>(), for each fleet when the module type's owner
#' is a fleet and for the population otherwise. They replace the module
#' type's rows in `parameters`. Each row of the form takes the estimation type
#' the form gives it, so the parameters of a module type that its setup
#' function makes constant, such as Maturity, are on the tape.
#'
#' @param parameters A parameter tibble.
#' @param data A FIMSFrame.
#' @param module_name The module type, such as "Selectivity".
#' @param module_type The form, such as "Logistic".
#' @return The parameter tibble.
with_form <- function(parameters, data, module_name, module_type) {
  setup <- utils::getFromNamespace(
    paste0("setup_default_", module_name), "FIMS"
  )
  owner <- FIMS:::module_declarations()[[module_name]][["owner"]]
  rows <- if (owner == "fleet") {
    get_fleets(data) |>
      purrr::map(\(fleet) setup(data, fleet, module_type)) |>
      dplyr::bind_rows()
  } else {
    setup(data, module_type)
  }
  form_estimation_types <- FIMS:::form_rows(
    FIMS:::declared_forms()[[module_name]], module_type, data
  ) |>
    dplyr::select("label", "age", form_estimation_type = "estimation_type")
  rows <- rows |>
    dplyr::left_join(form_estimation_types, by = c("label", "age")) |>
    dplyr::mutate(
      estimation_type = dplyr::coalesce(form_estimation_type, estimation_type)
    ) |>
    dplyr::select(-"form_estimation_type")
  parameters |>
    dplyr::filter(module_name != .env$module_name) |>
    dplyr::bind_rows(rows)
}
