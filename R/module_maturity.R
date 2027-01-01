# Maturity modules
#
# Each function returns the proportion mature at each bin. Its 1st input is
# the value of each bin, the age or the midpoint of a length bin, not an
# index (bin_inputs in R/core_forms.R).

#' Logistic maturity
#'
#' m(x) = 1 / (1 + exp(-slope * (x - inflection_point)))
#'
#' @param x The value of each bin: the age, or the midpoint of a length
#'   bin.
#' @param inflection_point The x at 50% maturity.
#' @param slope Steepness of the curve at the inflection point.
#' @noRd
logistic_maturity <- function(x, inflection_point, slope) {
  logistic(inflection_point, slope, x)
}

#' Empirical maturity
#'
#' The proportion mature at age is data, so this module only returns it.
#'
#' @param age Ages in years.
#' @param maturity_at_age Proportion mature at each age in the year, from the
#'   `maturity_at_age` rows of the data (maturity_inputs()).
#' @noRd
empirical_maturity <- function(age, maturity_at_age) {
  maturity_at_age
}

#' Empirical maturity by length
#'
#' The proportion mature in each population length bin is data, by category,
#' so this module only returns it. An age-structured model reads its mean at
#' age (mean_at_age_of_bins()).
#'
#' @param x The value of each bin: the age, or the midpoint of a length bin.
#' @param maturity_at_length Proportion mature in each bin in the year, from
#'   the `maturity_at_length` rows of the data (read_category_input()).
#' @noRd
empirical_maturity_at_length <- function(x, maturity_at_length) {
  maturity_at_length
}

#' Proportion mature at age at spawning, in every model year and the year
#' after the last
#'
#' Spawning output reads maturity at the spawning fraction f of the year, when
#' the fish of age a are a + f years old. So a form with parameters, such as
#' Logistic, is evaluated at a + f. It gives the model years, and the year
#' after the last repeats the last year, because parameters are given for the
#' model years only. Empirical maturity is data by age, the same at any time
#' of the year, with its own row for the year after the last, as weight at
#' age is (maturity_inputs()). EmpiricalAtLength maturity is data too, given
#' by category in `inputs` (schedule_biology()).
#'
#' @param module_type The Maturity form.
#' @param parameters The Maturity parameters by label, or 1 set of them with
#'   axes. An empty list for Empirical and EmpiricalAtLength maturity, which
#'   have none.
#' @param bins The value of each bin: the age, or the midpoint of a length
#'   bin.
#' @param n_years Number of model years.
#' @param inputs The inputs read when the model is built (maturity_inputs()).
#' @param fractions The spawning fraction in each model year, or 1 value for
#'   every year.
#' @return Matrix, years (n_years + 1) by bins.
#' @noRd
maturity_by_year <- function(module_type, parameters, bins, n_years, inputs,
                             fractions = 0) {
  # RTMB: lets `x[i, ] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  if (length(inputs) > 0) {
    return(evaluate_by_year(
      maturity_forms, module_type, bins, parameters, n_years + 1,
      inputs = inputs
    ))
  }
  at_fraction <- function(fraction) {
    evaluate_by_year(
      maturity_forms, module_type, bins + fraction, parameters, n_years
    )
  }
  each_fraction <- unique(fractions)
  maturity <- if (length(each_fraction) == 1) {
    at_fraction(each_fraction)
  } else {
    # The spawning fraction changes by year, so each year takes its row of
    # the evaluation at its own fraction.
    by_fraction <- lapply(each_fraction, at_fraction)
    which_fraction <- match(fractions, each_fraction)
    by_year <- matrix(0, n_years, length(bins))
    for (year in seq_len(n_years)) {
      by_year[year, ] <- by_fraction[[which_fraction[year]]][year, ]
    }
    by_year
  }
  rbind(maturity, maturity[n_years, ])
}

#' The Maturity inputs read when the model is built
#'
#' Empirical maturity reads the `maturity_at_age` rows of the data. Rows with
#' `timing = NA` apply to every year, and rows with a timing replace them in
#' that year. FIMSFrame() checked that each timing has 1 row for each model
#' age, and that every year has rows when no row has `timing = NA`
#' (validate_at_age_input()).
#'
#' @param data A FIMSFrame.
#' @param module_type The Maturity form.
#' @return A list with `maturity_at_age`, years (n_years + 1) by ages, or an
#'   empty list when the form reads no data.
#' @noRd
maturity_inputs <- function(data, module_type) {
  if (!"maturity_at_age" %in% maturity_forms[[module_type]][["inputs"]]) {
    return(list())
  }
  rows <- dplyr::filter(get_data(data), .data[["type"]] == "maturity_at_age")
  if (nrow(rows) == 0) {
    cli::cli_abort(c(
      "x" = "The data have no {.code type = \"maturity_at_age\"} rows.",
      "i" = "{.val Empirical} maturity needs these rows. Add them, or use
      {.code setup_default_Maturity(data, module_type = \"Logistic\")}.",
      "i" = "Use {.code dplyr::count(get_data(data), type)} to see the types
      in the data."
    ))
  }
  ages <- get_ages(data)
  # The model years and the year after the last model year, which spawning
  # biomass at the start of that year reads.
  years <- get_start_year(data):(get_end_year(data) + 1)
  timing <- rep(years, each = length(ages))
  age <- rep(ages, times = length(years))
  year_rows <- dplyr::filter(rows, !is.na(.data[["timing"]]))
  default_rows <- dplyr::filter(rows, is.na(.data[["timing"]]))
  values <- dplyr::coalesce(
    year_rows[["observed"]][match(
      paste(timing, age), paste(year_rows[["timing"]], year_rows[["age"]])
    )],
    default_rows[["observed"]][match(age, default_rows[["age"]])]
  )
  list(maturity_at_age = matrix(
    values, length(years), length(ages),
    byrow = TRUE
  ))
}

#' Check the Maturity rows
#'
#' The model reads 1 Maturity form. Empirical maturity reads the
#' `maturity_at_age` rows of the data (maturity_inputs()), and
#' EmpiricalAtLength the `maturity_at_length` rows (read_category_input()), so
#' the 1 row of each only names the form. Rows of a 2nd form, a value or an
#' estimation type on the placeholder row, or another row, would be ignored
#' or would stop the model later with an error that does not name the rows.
#'
#' @param parameters The parameter tibble.
#' @noRd
check_maturity_rows <- function(parameters) {
  rows <- dplyr::filter(parameters, .data[["module_name"]] %in% "Maturity")
  forms <- unique(stats::na.omit(rows[["module_type"]]))
  if (length(forms) > 1) {
    cli::cli_abort(c(
      "x" = "The Maturity rows have {length(forms)} forms: {.val {forms}}.",
      "i" = "The model uses 1 Maturity form. Keep the rows of 1 of them.",
      "i" = "For Logistic maturity, replace the Maturity rows:
      {.code dplyr::filter(parameters, module_name != \"Maturity\") |>
      dplyr::bind_rows(setup_default_Maturity(data, \"Logistic\"))}."
    ))
  }
  data_type <- if (length(forms) == 1) {
    intersect(maturity_data_types, maturity_forms[[forms]][["inputs"]])
  }
  if (length(data_type) == 0) {
    return(invisible(TRUE))
  }
  # A row with no estimation type is a constant (initialize_parameters()).
  is_placeholder <- NROW(rows) == 1 &&
    rows[["label"]] %in% data_type &&
    is.na(rows[["value"]]) &&
    rows[["estimation_type"]] %in% c(NA, "constant")
  if (!is_placeholder) {
    cli::cli_abort(c(
      "x" = "{.val {forms}} maturity has {NROW(rows)} Maturity
      row{?s}, but it needs 1 placeholder row with
      {.code label = \"{data_type}\"}, {.code value = NA}, and
      {.code estimation_type = \"constant\"}.",
      "i" = "{.val {forms}} maturity reads the proportion mature from the
      {.code {data_type}} data rows, so it has no values to set or estimate.
      Change maturity in the data instead.",
      "i" = "Find the rows with {.code dplyr::filter(parameters, module_name
      == \"Maturity\")}, and replace them with
      {.code setup_default_Maturity(data, \"{forms}\")}."
    ))
  }
  invisible(TRUE)
}

# The data types the Empirical forms read. Each form's 1 row is a
# placeholder labeled with its type.
maturity_data_types <- c("maturity_at_age", "maturity_at_length")

# Forms, by the `module_type` in the parameter tibble: each form's function,
# its default parameter rows and their rules (see R/core_forms.R).
# setup_default_Maturity() makes every maturity parameter constant.
maturity_forms <- list(
  Logistic = fims_form(
    evaluate = logistic_maturity,
    parameters = function(data, bins) {
      tibble::tibble(
        label = c("inflection_point", "slope"),
        value = length_curve_start(bins) %||% c(2, 1),
        estimation_type = "fixed_effects"
      )
    },
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "inflection_point", NA, NA, FALSE, "identity", -Inf, Inf,
      "slope", NA, NA, FALSE, "identity", -Inf, Inf
    )
  ),
  # The proportion mature at age from the data. Its 1 row names the form and
  # is a placeholder, as the EWAA growth row is: initialize_parameters()
  # leaves it out, and maturity_inputs() reads the data.
  Empirical = fims_form(
    evaluate = empirical_maturity,
    parameters = function(data) {
      tibble::tibble(
        label = "maturity_at_age",
        value = NA_real_,
        estimation_type = "constant"
      )
    },
    inputs = c("age", "maturity_at_age"),
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "maturity_at_age", NA, NA, FALSE, "identity", -Inf, Inf
    )
  ),
  # The proportion mature in each population length bin from the data, by
  # category, so a mature category can have maturity 1. It reads the bins as
  # `x`, not `age`, as it runs in both model types. Its 1 row is a
  # placeholder, as Empirical's is.
  EmpiricalAtLength = fims_form(
    evaluate = empirical_maturity_at_length,
    parameters = function(data) {
      tibble::tibble(
        label = "maturity_at_length",
        value = NA_real_,
        estimation_type = "constant"
      )
    },
    inputs = c("x", "maturity_at_length"),
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "maturity_at_length", NA, NA, FALSE, "identity", -Inf, Inf
    )
  )
)

# The Maturity module type. Its labels are those of its forms, whose rules sit
# with each form. See "Module declarations" in R/module_registry.R.
maturity_declaration <- list(
  forms = "maturity_forms",
  owner = "population",
  required = TRUE,
  labels = NULL
)
