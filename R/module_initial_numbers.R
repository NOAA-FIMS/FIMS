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
#' The unfished numbers at age, from R0 and first-year M, scaled by the
#' recruitment of each age's cohort relative to R0:
#' `N_a = N_unfished_a R_a / R0`. `R_a` is the recruitment of the year the
#' cohort of age `a` recruited, `a - a_1` years before the first year, where
#' `a_1` is the youngest age. The plus group holds many cohorts, so its
#' recruitment is the equilibrium's, `R0 exp(log_init_rzero_offset)`, as is
#' that of an age with no cohort value.
#'
#' @param unfished_numbers_at_age Unfished numbers at age in the first year.
#' @param log_rzero log R0.
#' @param initial_log_recruitment The log recruitment of each cohort, in
#'   timing order: from the oldest cohort to the first year's recruits.
#'   initialize_fims() checks there are fewer than ages, so the plus group
#'   has none.
#' @param log_init_rzero_offset The offset on log R0, on the natural log
#'   scale.
#' @return Numbers at age.
#' @noRd
equilibrium_initial_numbers <- function(unfished_numbers_at_age, log_rzero,
                                        initial_log_recruitment,
                                        log_init_rzero_offset) {
  # RTMB: lets `x[i] <- value` keep AD values when `x` starts as numbers.
  "[<-" <- RTMB::ADoverload("[<-")
  log_recruitment <- rep(
    log_rzero + log_init_rzero_offset, length(unfished_numbers_at_age)
  )
  n_initial <- length(initial_log_recruitment)
  # The youngest age is the first year's cohort, the last value.
  log_recruitment[seq_len(n_initial)] <- rev(initial_log_recruitment)
  unfished_numbers_at_age * exp(log_recruitment - log_rzero)
}

# Forms, by the `module_type` in the parameter tibble: each form's function,
# its default parameter rows and their rules (see R/core_forms.R). The model
# reads the initial numbers once, so no parameter varies by year.
initial_numbers_forms <- list(
  # The unfished numbers at age, with no offset. The cohort recruitment comes
  # from the log_devs or log_r rows of the recruitment module, up to the first
  # year
  # (setup_default_Recruitment(), add_log_r_rows()), as planned in
  # https://github.com/NOAA-FIMS/FIMS/issues/1784. Initial F and other ways
  # to set the initial recruitment are still open there. The offset
  # is read as 1 value, for every category.
  Equilibrium = fims_form(
    evaluate = equilibrium_initial_numbers,
    parameters = function(data) {
      tibble::tibble(
        label = "log_init_rzero_offset",
        value = 0,
        estimation_type = "constant"
      )
    },
    inputs = c(
      "unfished_numbers_at_age", "log_rzero", "initial_log_recruitment"
    ),
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "log_init_rzero_offset", NA, "no", FALSE, "identity", -Inf, Inf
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

#' Does an initial numbers form read the recruitment up to the first year?
#'
#' @param module_type The InitialNumbers form.
#' @noRd
initial_numbers_reads_recruitment <- function(module_type) {
  inputs <- initial_numbers_forms[[module_type]][["inputs"]]
  "initial_log_recruitment" %in% inputs
}

#' Numbers at age in the first model year
#'
#' @param module_type The InitialNumbers form.
#' @param parameters The InitialNumbers parameters by label, or 1 set of
#'   them with axes.
#' @param inputs The inputs a form can read, by name: `age`, the ages in
#'   years, `unfished_numbers_at_age`, `log_rzero` and
#'   `initial_log_recruitment`. Each form reads
#'   the ones it names.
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

#' Check the rows that Equilibrium initial numbers read
#'
#' Equilibrium initial numbers read the recruitment of the cohorts in the
#' first-year numbers at age, so they need log_devs or log_r rows. With 1
#' age, the only age is the plus group, which has no cohort value. The
#' offset is read as 1 value, so a 2nd row would be recycled against ages.
#'
#' @param parameters The parameter tibble.
#' @param ages The model ages.
#' @noRd
check_initial_numbers_rows <- function(parameters, ages) {
  form <- Filter(
    initial_numbers_reads_recruitment,
    module_type(parameters, "InitialNumbers")
  )
  if (length(form) == 0) {
    return(invisible(TRUE))
  }
  check_rows <- "Use {.code setup_default_parameters(data, initial_numbers =
    \"Free\")} for initial numbers from {.val init_naa} instead."
  recruitment_labels <- parameters[["label"]][
    parameters[["module_name"]] %in% "Recruitment"
  ]
  if (!any(c("log_devs", "log_r") %in% recruitment_labels)) {
    cli::cli_abort(c(
      "x" = "{form[1]} initial numbers need {.val log_devs} or {.val log_r}
      recruitment rows, but the Recruitment rows have neither.",
      "i" = "{.fn setup_default_parameters} writes {.val log_devs} rows, the
      recruitment deviations. {.code add_process(log_r ~ 0 + (1 | year),
      module_name = \"Recruitment\", data = data)} writes {.val log_r}
      rows.",
      "i" = check_rows
    ))
  }
  if (length(ages) < 2) {
    cli::cli_abort(c(
      "x" = "{form[1]} initial numbers need at least 2 ages, but the data
      have {.val {length(ages)}}.",
      "i" = "With 1 age, the only age is the plus group, which has no
      recruitment deviation.",
      "i" = check_rows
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
