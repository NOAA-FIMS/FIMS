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
#' @param x The value of each bin: the age, or the midpoint of a length
#'   bin.
#' @param init_naa Numbers at age in the first year.
#' @return Numbers at age.
#' @noRd
free_initial_numbers <- function(x, init_naa) {
  init_naa
}

#' Equilibrium initial numbers at age
#'
#' The unfished numbers at age, R0 times 1 recruit stepped through the first
#' year (per_recruit() in R/core_per_recruit.R), scaled by an offset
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
# its default parameter rows and their rules (see R/core_forms.R). The model
# reads the initial numbers once, so no parameter varies by year.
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
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "log_init_rzero_offset", NA, "no", FALSE, "identity", -Inf, Inf
    )
  ),
  # The unfished numbers at age of the default R0 and M, estimated. In a
  # length-structured model each bin starts as if it were 1 age older than
  # the one below it. They are read by bin only. With axes, each row covers 1
  # category, since a shared row would give every category all the initial
  # numbers.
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
      bins <- form_bins(data)
      dplyr::bind_cols(
        tibble::tibble(label = "init_naa"),
        bins[["rows"]],
        tibble::tibble(
          value = exp(setup_default_log_init_naa(
            n_ages = nrow(bins[["rows"]]),
            log_rzero = log(rzero),
            log_M = log(natural_mortality)
          )),
          estimation_type = "fixed_effects"
        )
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

#' Does an initial numbers form read the recruitment deviations of its
#' cohorts?
#'
#' A length bin holds fish of many ages, so a length-structured model has
#' no cohorts in its first-year numbers, and its cohort deviations are 0.
#'
#' @param module_type The InitialNumbers form.
#' @param model_type The model type (FIMSFrame()).
#' @noRd
initial_numbers_reads_cohort_devs <- function(module_type,
                                              model_type = "AgeStructured") {
  model_type == "AgeStructured" &&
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
#' The offset on log R0 is 1 value for every age and category in both model
#' types, so a 2nd row would be recycled against ages, and in a
#' length-structured model the first year's recruits read 1 value
#' (schedule_biology()). Equilibrium initial numbers read the log_devs of the
#' cohorts in the first-year numbers at age, so they need log_devs or log_r
#' rows. With log_r, every cohort deviation is 0, since its mean is the
#' stock-recruit curve at the spawning biomass of the year before, and the
#' model has no spawning biomass before the first year (add_log_r_rows()).
#' With 1 age, the only age is the plus group, which has no deviation.
#'
#' @param parameters The parameter tibble.
#' @param ages The model ages.
#' @param model_type The model type (FIMSFrame()). A length-structured model
#'   reads no cohort deviations.
#' @noRd
check_initial_numbers_rows <- function(parameters, ages,
                                       model_type = "AgeStructured") {
  forms <- module_type(parameters, "InitialNumbers")
  offset_form <- Filter(function(form) {
    "log_init_rzero_offset" %in%
      initial_numbers_forms[[form]][["rules"]][["label"]]
  }, forms)
  n_offsets <- sum(
    parameters[["module_name"]] %in% "InitialNumbers" &
      parameters[["label"]] %in% "log_init_rzero_offset"
  )
  if (length(offset_form) > 0 && n_offsets != 1) {
    cli::cli_abort(c(
      "x" = "{offset_form[1]} initial numbers need 1
      {.val log_init_rzero_offset} row, but the InitialNumbers rows have
      {.val {n_offsets}}.",
      "i" = "The offset on log R0 is 1 value for every age and category.
      {.code setup_default_InitialNumbers(data)} gives its row.",
      "i" = "Find the rows with {.code dplyr::filter(parameters, module_name
      == \"InitialNumbers\")}."
    ))
  }
  form <- Filter(
    function(form) initial_numbers_reads_cohort_devs(form, model_type),
    forms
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
      recruitment deviations. {.code add_process(log_r ~ (1 | year),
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
  invisible(TRUE)
}
