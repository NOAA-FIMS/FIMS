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

#' Equilibrium initial numbers at age
#'
#' The unfished numbers at age, from R0 and first-year M, scaled by an offset
#' on log R0 and by the recruitment deviation of each cohort:
#' `N_a = N_unfished_a exp(log_init_rzero_offset + dev_a)`. `dev_a` is the
#' log_devs value of the year the cohort of age `a` recruited, `a - a_1`
#' years before the first year, where `a_1` is the youngest age. The plus
#' group has no deviation, since it holds many cohorts.
#'
#' @param unfished_numbers_at_age Unfished numbers at age in the first year.
#' @param cohort_log_devs The recruitment deviation of each age's cohort, 0
#'   for an age with none (cohort_log_devs()).
#' @param log_init_rzero_offset The offset on log R0, on the natural log
#'   scale.
#' @return Numbers at age.
#' @noRd
equilibrium_initial_numbers <- function(unfished_numbers_at_age,
                                        cohort_log_devs,
                                        log_init_rzero_offset) {
  unfished_numbers_at_age * exp(log_init_rzero_offset + cohort_log_devs)
}

#' The recruitment deviation of each age's cohort in the first year
#'
#' The parameter table orders log_devs by timing, so the deviations up to the
#' first year run from the oldest cohort to the first year's recruits. The
#' youngest age is the cohort of the first year, and each older age the
#' cohort of 1 year earlier.
#'
#' @param initial_devs The log_devs with a timing up to the first model year.
#' @param n_ages The number of ages. initialize_fims() checks that
#'   `initial_devs` has fewer values, so the plus group has 0.
#' @return 1 value per age, 0 for an age with no deviation.
#' @noRd
cohort_log_devs <- function(initial_devs, n_ages) {
  # RTMB: lets `x[i] <- value` keep AD values when `x` starts as zeros.
  "[<-" <- RTMB::ADoverload("[<-")
  by_age <- numeric(n_ages)
  n_devs <- length(initial_devs)
  by_age[seq_len(n_devs)] <- initial_devs[rev(seq_len(n_devs))]
  by_age
}

# Forms, by the `module_type` in the parameter tibble: each form's function,
# its default parameter rows and their rules (see R/forms.R). The model reads
# the initial numbers once, so no parameter varies by year.
initial_numbers_forms <- list(
  # The unfished numbers at age, with no offset. The deviations are log_devs
  # rows of the recruitment module (setup_default_Recruitment()). The offset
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
    inputs = c("unfished_numbers_at_age", "cohort_log_devs"),
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category,
      "log_init_rzero_offset", NA, "no", FALSE
    )
  ),
  # The unfished numbers at age of the default R0 and M, estimated. They are
  # read by age only. With axes, each row covers 1 category, since a shared
  # row would give every category all the initial numbers.
  Free = fims_form(
    evaluate = free_initial_numbers,
    parameters = function(data) {
      log_rzero <- setup_default_Recruitment(data) |>
        dplyr::filter(.data[["label"]] == "log_rzero") |>
        dplyr::pull(.data[["value"]])
      # The default log_M is 1 row for every age and year.
      log_M <- setup_default_NaturalMortality(data) |>
        dplyr::filter(.data[["label"]] == "log_M") |>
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
    },
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category,
      "log_init_naa", "each", "no", TRUE
    )
  )
)

# The rules of the InitialNumbers labels. The columns are described in
# "Module declarations" in R/modules.R.
# - log_init_naa: read by age only. With axes, each row covers 1 category,
#   since a shared row would give every category all the initial numbers.
# - log_init_rzero_offset: read as 1 value, for every category.
initial_numbers_declaration <- list(
  forms = "initial_numbers_forms",
  owner = "population",
  required = TRUE,
  by_year = FALSE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~schedule_only, ~is_input,
    "log_init_naa", "each", "no", TRUE, FALSE, FALSE,
    "log_init_rzero_offset", NA, "no", FALSE, FALSE, FALSE
  )
)

#' Does an initial numbers form read the recruitment deviations of its
#' cohorts?
#'
#' @param module_type The InitialNumbers form.
#' @noRd
initial_numbers_reads_cohort_devs <- function(module_type) {
  "cohort_log_devs" %in% initial_numbers_forms[[module_type]][["inputs"]]
}

#' Numbers at age in the first model year
#'
#' @param module_type The InitialNumbers form.
#' @param parameters The InitialNumbers parameters by label, or 1 set of
#'   them with axes.
#' @param inputs The inputs a form can read, by name: `age`, the ages in
#'   years, `unfished_numbers_at_age` and `cohort_log_devs`. Each form reads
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
#' Equilibrium initial numbers read the log_devs of the cohorts in the
#' first-year numbers at age. log_r cannot give them, because its mean is the
#' stock-recruit curve at the spawning biomass of the year before, and the
#' model has no spawning biomass before the first year. With 1 age, the only
#' age is the plus group, which has no deviation. The offset is read as 1
#' value, so a 2nd row would be recycled against ages.
#'
#' @param parameters The parameter tibble.
#' @param ages The model ages.
#' @noRd
check_initial_numbers_rows <- function(parameters, ages) {
  form <- Filter(
    initial_numbers_reads_cohort_devs,
    module_type(parameters, "InitialNumbers")
  )
  if (length(form) == 0) {
    return(invisible(TRUE))
  }
  check_rows <- "Use {.code setup_default_parameters(data, initial_numbers =
    \"Free\")} for initial numbers from {.val log_init_naa} instead."
  recruitment_labels <- parameters[["label"]][
    parameters[["module_name"]] %in% "Recruitment"
  ]
  if (!"log_devs" %in% recruitment_labels) {
    cli::cli_abort(c(
      "x" = "{form[1]} initial numbers need {.val log_devs} recruitment
      deviations, but the Recruitment rows have none.",
      "i" = "The deviations of the cohorts in the first-year numbers at age
      are {.val log_devs} rows. {.val log_r} cannot give them, because its
      mean is the stock-recruit curve at the spawning biomass of the year
      before, and the model has no spawning biomass before the first year.",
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
