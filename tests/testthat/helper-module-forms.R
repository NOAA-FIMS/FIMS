# Parameters with each form of a module type ----
# Used by test-integration-retape.R, test-integration-tape-vs-r.R and
# core_configurations() (helper-core-configurations.R). They loop over the
# tables of forms that the module declarations name (declared_forms()), so a
# new form, or a new module type with a table of forms, is checked with no
# edit to them. with_form() has a branch for Recruitment and 1 for
# InitialNumbers, because the InitialNumbers form sets the years of the
# recruitment deviations. It has 1 for Retention, whose discards must die
# only in part for its form to change the population, and 1 for
# EmpiricalAtLength maturity, which reads the length at age of growth.
# with_form_data() gives the data a form reads, such as the maturity_at_age
# rows of Empirical maturity.

#' The parameter tibble with 1 form for every module of 1 module type
#'
#' The rows come from the module type's setup function,
#' setup_default_<module_name>(), for the population, or, when the module
#' type's owner is a fleet, for each fleet whose module has an estimated value
#' in `parameters`. The module of another fleet, such as the catchability of
#' a fleet with no index data, does not affect the data, so an estimated
#' value there would have a gradient of 0. A module type that is not required
#' and has no rows in `parameters`, such as Retention, is given to each fleet
#' with an estimated F. Its discard mortality is 0.5, so the retention form
#' changes Z. The rows replace the module type's rows in `parameters` for
#' those fleets. Each row of the form takes the estimation type the form
#' gives it, so the parameters of a module type that its setup function makes
#' constant, such as Maturity, are on the tape.
#' The InitialNumbers form sets the years of the recruitment deviations. So
#' a new Recruitment form keeps the log_devs years of the tibble's
#' InitialNumbers form, and a new InitialNumbers form rewrites the log_devs
#' for itself.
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
  declaration <- FIMS:::module_declarations()[[module_name]]
  owner <- declaration[["owner"]]
  is_module <- parameters[["module_name"]] == module_name
  if (owner == "fleet") {
    fleets <- parameters |>
      dplyr::filter(is_module, estimation_type != "constant") |>
      dplyr::pull("fleet") |>
      unique()
    if (!declaration[["required"]] && !any(is_module)) {
      fleets <- parameters |>
        dplyr::filter(
          module_name == "Fleet", label == "Fmort",
          estimation_type != "constant"
        ) |>
        dplyr::pull("fleet") |>
        unique()
    }
    is_module <- is_module & parameters[["fleet"]] %in% fleets
    rows <- fleets |>
      purrr::map(\(fleet) setup(data, fleet, module_type)) |>
      dplyr::bind_rows()
  } else if (module_name == "Recruitment") {
    rows <- setup(
      data, module_type,
      initial_numbers = initial_numbers_form(parameters)
    )
  } else {
    rows <- setup(data, module_type)
  }
  if (module_name == "Retention") {
    rows <- dplyr::mutate(rows, value = dplyr::if_else(
      label == "discard_mortality", 0.5, value
    ))
  }
  # EmpiricalAtLength maturity reaches each age through the length at age of
  # growth, so the model gets the default von Bertalanffy growth.
  if (module_name == "Maturity" && module_type == "EmpiricalAtLength") {
    is_module <- is_module | parameters[["module_name"]] %in% "Growth"
    rows <- dplyr::bind_rows(
      rows, setup_default_Growth(data, "VonBertalanffySchnute")
    )
  }
  if (module_name == "InitialNumbers") {
    is_log_devs <- parameters[["label"]] %in% "log_devs"
    is_module <- is_module | is_log_devs
    rows <- dplyr::bind_rows(
      rows,
      setup_default_Recruitment(
        data, unique(parameters[["module_type"]][is_log_devs]),
        initial_numbers = module_type
      ) |>
        dplyr::filter(label == "log_devs")
    )
  }
  form_estimation_types <- FIMS:::form_rows(
    FIMS:::declared_forms()[[module_name]], module_type, data
  ) |>
    dplyr::select(
      "label", "age", "timing",
      form_estimation_type = "estimation_type"
    )
  rows <- rows |>
    dplyr::left_join(form_estimation_types, by = c("label", "age", "timing")) |>
    dplyr::mutate(
      estimation_type = dplyr::coalesce(form_estimation_type, estimation_type)
    ) |>
    dplyr::select(-"form_estimation_type")
  parameters |>
    dplyr::filter(!is_module) |>
    dplyr::bind_rows(rows)
}

#' The data of a model with 1 form
#'
#' Empirical maturity reads maturity_at_age rows, so its data have the
#' default Logistic curve (inflection point 2, slope 1) as those rows.
#' EmpiricalAtLength maturity reads maturity_at_length rows, so its data have
#' a logistic curve in length, half mature at 450 mm, in 50 mm population
#' bins from 0, without the rows that von Bertalanffy growth does not read.
#' Every other form reads `data` as it is.
#'
#' @param data A data frame for FIMSFrame(), such as data_big.
#' @param module_name The module type, such as "Maturity".
#' @param module_type The form, such as "Empirical".
#' @return A data frame for FIMSFrame().
with_form_data <- function(data, module_name, module_type) {
  if (module_name == "Maturity" && module_type == "EmpiricalAtLength") {
    lower_edges <- seq(0, 1100, by = 50)
    return(dplyr::bind_rows(
      without_growth_rows(data),
      population_length_bin_rows(lower_edges),
      tibble::tibble(
        type = "maturity_at_length", fleet = NA_character_, age = NA_real_,
        length = lower_edges, timing = NA_real_,
        observed = stats::plogis(lower_edges + 25, location = 450, scale = 50),
        unit = "proportion", uncertainty = NA_character_
      )
    ))
  }
  if (module_name != "Maturity" || module_type != "Empirical") {
    return(data)
  }
  ages <- get_ages(FIMSFrame(data))
  dplyr::bind_rows(
    data,
    tibble::tibble(
      type = "maturity_at_age", fleet = NA_character_, age = ages,
      length = NA_real_, timing = NA_real_,
      observed = stats::plogis(ages, location = 2, scale = 1),
      unit = "proportion", uncertainty = NA_character_
    )
  )
}

#' The InitialNumbers form of a parameter tibble
#'
#' @param parameters A parameter tibble.
#' @return The form, such as "Equilibrium".
initial_numbers_form <- function(parameters) {
  unique(parameters[["module_type"]][
    parameters[["module_name"]] %in% "InitialNumbers"
  ])
}
