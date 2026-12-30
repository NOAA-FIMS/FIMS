# Initial numbers modules
#
# The initial numbers (InitialNumbers) are a module of the population. Each
# form returns the numbers at age in the first model year, including that
# year's recruits. The model calls the form once, or once for each category
# with axes (initial_numbers_at_age()).

#' Free initial numbers at age
#'
#' 1 value of numbers for each age, as given, estimated on the log scale.
#'
#' @param age Ages in years.
#' @param init_naa Numbers at age in the first year.
#' @return Numbers at age.
#' @noRd
free_initial_numbers <- function(age, init_naa) {
  init_naa
}

#' Equilibrium initial numbers at age
#'
#' The unfished numbers at age, from R0 and first-year M, scaled by an offset
#' on log R0 and by the recruitment deviation of each cohort:
#' `N_a = N_unfished_a exp(log_init_rzero_offset + log_cohort_devs_a)`. The
#' cohort of age `a` recruited `a - a_1` years before the first year, where
#' `a_1` is the youngest age, so the youngest age is the first year's
#' recruits. The plus group has no deviation, since it holds many cohorts.
#'
#' @param unfished_numbers_at_age Unfished numbers at age in the first year.
#' @param log_cohort_devs The recruitment deviation of each age's cohort, 1
#'   per age below the plus group.
#' @param log_init_rzero_offset The offset on log R0, on the natural log
#'   scale.
#' @return Numbers at age.
#' @noRd
equilibrium_initial_numbers <- function(unfished_numbers_at_age,
                                        log_cohort_devs,
                                        log_init_rzero_offset) {
  # RTMB: lets `x[i] <- value` keep AD values when `x` starts as zeros.
  "[<-" <- RTMB::ADoverload("[<-")
  deviation_at_age <- numeric(length(unfished_numbers_at_age))
  deviation_at_age[seq_along(log_cohort_devs)] <- log_cohort_devs
  unfished_numbers_at_age * exp(log_init_rzero_offset + deviation_at_age)
}

# Forms, by the `module_type` in the parameter tibble: each form's function,
# its default parameter rows and their rules (see R/core_forms.R). The model
# reads the initial numbers once, so no parameter varies by year.
initial_numbers_forms <- list(
  # The unfished numbers at age, with no offset, and the recruitment
  # deviation of each cohort below the plus group as random effects. The
  # deviations are scored with the recruitment sd (process_densities()), as
  # they are the recruitment deviations of the years before the 2nd model
  # year. The offset is read as 1 value, and each deviation as 1 value for
  # every category.
  Equilibrium = fims_form(
    evaluate = equilibrium_initial_numbers,
    parameters = function(data) {
      ages <- get_ages(data)
      dplyr::bind_rows(
        tibble::tibble(
          label = "log_init_rzero_offset",
          value = 0,
          estimation_type = "constant"
        ),
        tibble::tibble(
          label = "log_cohort_devs",
          age = ages[-length(ages)],
          value = 0,
          estimation_type = "random_effects",
          distribution_type = "process",
          distribution = "Dnorm"
        )
      )
    },
    inputs = "unfished_numbers_at_age",
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "log_init_rzero_offset", NA, "no", FALSE, "identity", -Inf, Inf,
      "log_cohort_devs", "each_before_last", "no", FALSE, "identity", -Inf,
      Inf
    )
  ),
  # The unfished numbers at age of the default R0 and M, estimated. They are
  # read by age only. With axes, each row covers 1 category, since a shared
  # row would give every category all the initial numbers.
  Free = fims_form(
    evaluate = free_initial_numbers,
    parameters = function(data) {
      rzero <- setup_default_Recruitment(data) |>
        dplyr::filter(.data[["label"]] == "R0") |>
        dplyr::pull(.data[["value"]])
      # The default M is 1 row for every age and year.
      natural_mortality <- setup_default_NaturalMortality(data) |>
        dplyr::filter(.data[["label"]] == "M") |>
        dplyr::pull(.data[["value"]])
      tibble::tibble(
        label = "init_naa",
        age = get_ages(data),
        value = exp(setup_default_log_init_naa(
          n_ages = get_n_ages(data),
          log_rzero = log(rzero),
          log_M = log(natural_mortality)
        )),
        estimation_type = "fixed_effects"
      )
    },
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "init_naa", "each", "no", TRUE, "log", 0, Inf
    )
  )
)

# The InitialNumbers module type. Its labels are those of its forms, whose
# rules sit with each form. See "Module declarations" in R/module_registry.R.
initial_numbers_declaration <- list(
  forms = "initial_numbers_forms",
  owner = "population",
  required = TRUE,
  labels = NULL
)

#' Numbers at age in the first model year
#'
#' @param module_type The InitialNumbers form.
#' @param parameters The InitialNumbers parameters by label, or 1 set of
#'   them with axes.
#' @param inputs The inputs a form can read, by name: `age`, the ages in
#'   years, and `unfished_numbers_at_age`. Each form reads the ones it names.
#' @return Numbers at age.
#' @noRd
initial_numbers_at_age <- function(module_type, parameters, inputs) {
  form_inputs <- initial_numbers_forms[[module_type]][["inputs"]]
  do.call(call_module, c(
    list(lapply(initial_numbers_forms, `[[`, "evaluate"), module_type),
    inputs[form_inputs],
    list(parameters = parameters)
  ))
}

#' Check the ages and the offset row of Equilibrium initial numbers
#'
#' With 1 age, the only age is the plus group, which has no cohort
#' deviation. The offset is read as 1 value, so a 2nd row would be recycled
#' against ages, and with no row the form would have no offset.
#'
#' @param parameters The parameter tibble.
#' @param ages The model ages.
#' @noRd
check_initial_numbers_rows <- function(parameters, ages) {
  form <- Filter(
    function(type) {
      "log_init_rzero_offset" %in%
        initial_numbers_forms[[type]][["rules"]][["label"]]
    },
    module_type(parameters, "InitialNumbers")
  )
  if (length(form) == 0) {
    return(invisible(TRUE))
  }
  if (length(ages) < 2) {
    cli::cli_abort(c(
      "x" = "{form[1]} initial numbers need at least 2 ages, but the data
      have {.val {length(ages)}}.",
      "i" = "With 1 age, the only age is the plus group, which has no
      cohort deviation.",
      "i" = "Replace the InitialNumbers rows with
      {.code setup_default_InitialNumbers(data, \"Free\")} for initial
      numbers from {.val init_naa} instead."
    ))
  }
  n_offsets <- sum(
    parameters[["module_name"]] %in% "InitialNumbers" &
      parameters[["label"]] %in% "log_init_rzero_offset"
  )
  if (n_offsets != 1) {
    cli::cli_abort(c(
      "x" = "{form[1]} initial numbers need 1 {.val log_init_rzero_offset}
      row, but the InitialNumbers rows have {.val {n_offsets}}.",
      "i" = "The offset on log R0 is 1 value for every age and category.
      {.code setup_default_InitialNumbers(data)} gives its row.",
      "i" = "Find the rows with {.code dplyr::filter(parameters, module_name
      == \"InitialNumbers\")}."
    ))
  }
  invisible(TRUE)
}
