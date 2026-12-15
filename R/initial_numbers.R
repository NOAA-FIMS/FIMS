# Initial numbers modules
#
# The initial numbers (InitialNumbers) are a module of the population. Each
# form returns the numbers at age in the first model year, including that
# year's recruits. The model calls the form once, or once for each category
# with axes (initial_numbers_at_age()).

#' Free initial numbers at age
#'
#' 1 value of log numbers for each age, as given.
#'
#' @param age Ages in years.
#' @param log_init_naa Numbers at age in the first year, on the log scale.
#' @return Numbers at age.
#' @noRd
free_initial_numbers <- function(age, log_init_naa) {
  exp(log_init_naa)
}

# Forms, by the `module_type` in the parameter tibble: each form's function
# and its default parameter rows.
initial_numbers_forms <- list(
  # The unfished numbers at age of the default R0 and first-year M,
  # estimated.
  Free = fims_form(
    evaluate = free_initial_numbers,
    parameters = function(data) {
      log_rzero <- setup_default_Recruitment(data) |>
        dplyr::filter(.data[["label"]] == "log_rzero") |>
        dplyr::pull(.data[["value"]])
      log_M <- setup_default_NaturalMortality(data) |>
        dplyr::filter(
          .data[["label"]] == "log_M",
          .data[["timing"]] == get_start_year(data)
        ) |>
        dplyr::pull(.data[["value"]])
      tibble::tibble(
        label = "log_init_naa",
        age = get_ages(data),
        value = setup_default_log_init_naa(
          n_ages = get_n_ages(data),
          log_rzero = log_rzero,
          log_M = log_M
        ),
        estimation_type = "fixed_effects"
      )
    }
  )
)

# The rules of the InitialNumbers labels. The columns are described in
# "Module declarations" in R/modules.R.
# - log_init_naa: read by age only. With axes, each row covers 1 category,
#   since a shared row would give every category all the initial numbers.
initial_numbers_declaration <- list(
  forms = "initial_numbers_forms",
  owner = "population",
  by_year = FALSE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~schedule_only, ~is_input,
    "log_init_naa", "each", "no", TRUE, FALSE, FALSE
  )
)

#' Numbers at age in the first model year
#'
#' @param module_type The InitialNumbers form.
#' @param parameters The InitialNumbers parameters by label, or 1 set of
#'   them with axes.
#' @param ages Ages in years.
#' @return Numbers at age.
#' @noRd
initial_numbers_at_age <- function(module_type, parameters, ages) {
  call_module(
    lapply(initial_numbers_forms, `[[`, "evaluate"), module_type,
    age = ages, parameters = parameters
  )
}
