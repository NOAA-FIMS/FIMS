# Calling modules
#
# Each module type keeps a lookup table at the bottom of its own file
# (recruitment_process_functions in R/recruitment.R, and so on). A table maps
# a name in the parameter tibble to the R function for it. Module types with
# forms keep a table of forms instead (selectivity_forms in R/selectivity.R),
# whose entries hold the function and its default rows (fims_form() in
# R/forms.R). The function's arguments are named after the parameter labels,
# so the model can call it with that module's parameters.
# The helpers here call a module, and evaluate an at-age form in every year.

#' Call a module function with its parameters
#'
#' @param functions A module lookup table, such as the `evaluate` functions
#'   of `selectivity_forms`.
#' @param module_type The form, such as "Logistic".
#' @param ... Inputs that are not parameters, e.g., `age`.
#' @param parameters Named list of the module's parameters.
#' @return What the module function returns: 1 value per element of its
#'   first input in `...`.
#' @noRd
call_module <- function(functions, module_type, ..., parameters = list()) {
  module_function <- functions[[module_type]]
  if (is.null(module_function)) {
    cli::cli_abort(c(
      "x" = "There is no form {.val {module_type}}.",
      "i" = "The available forms are {.val {names(functions)}}.",
      "i" = "Check the forms, in the {.var module_type} column, with
      {.code dplyr::distinct(parameters, module_name, fleet, module_type)}."
    ))
  }
  # List the expected and given labels, where R would say only "argument is
  # missing" or "unused argument".
  parameter_names <- setdiff(names(formals(module_function)), ...names())
  if (!setequal(parameter_names, names(parameters))) {
    given <- if (length(parameters) == 0) {
      "no labels"
    } else {
      cli::format_inline("{.val {names(parameters)}}")
    }
    cli::cli_abort(c(
      "x" = "The form {.val {module_type}} has the parameters
      {.val {parameter_names}}, but the parameter tibble gives {given}.",
      "i" = "Give rows for each of these labels and no others.",
      "i" = "Check the rows with {.code dplyr::filter(parameters,
      module_type == \"{module_type}\")}."
    ))
  }
  inputs <- list(...)
  output <- do.call(module_function, c(inputs, parameters))
  # A module returns 1 value per element of its first input: 1 per age for
  # an at-age module, and 1 for a module whose first input is a single
  # number, such as recruitment. R would recycle a wrong number of values
  # into the model without an error.
  if (length(inputs) > 0 && length(output) != length(inputs[[1]])) {
    n_output <- length(output)
    n_needed <- length(inputs[[1]])
    first_input <- names(inputs)[1]
    cli::cli_abort(c(
      "x" = "The form {.val {module_type}} returned {.val {n_output}}
      value{?s}.",
      "i" = "It needs 1 value per element of {.arg {first_input}}
      ({.val {n_needed}}).",
      "i" = "Check what its function returns in its module type's table of
      forms, such as {.code selectivity_forms} in {.file R/selectivity.R}."
    ))
  }
  output
}

#' Evaluate an at-age form in every year
#'
#' Parameters and inputs that vary by year are matrices with 1 row per year
#' (initialize_fims() stores parameters that way). Others have the same value
#' in every year. If nothing varies by year, the form is evaluated once.
#'
#' @inheritParams call_module
#' @param forms A module type's table of forms, e.g., `selectivity_forms`.
#' @param ages Ages in years.
#' @param n_years Number of model years.
#' @param inputs The form's inputs after `age`, by name, such as weight at
#'   age for weight-based natural mortality.
#' @return Matrix, years by ages.
#' @noRd
evaluate_by_year <- function(forms, module_type, ages, parameters, n_years,
                             inputs = list()) {
  # RTMB: lets `x[i, ] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  functions <- lapply(forms, function(form) form[["evaluate"]])
  is_by_year <- vapply(c(parameters, inputs), is.matrix, logical(1))
  in_year <- function(values, year) {
    lapply(values, function(value) {
      if (is.matrix(value)) value[year, ] else value
    })
  }
  call_in_year <- function(year) {
    do.call(call_module, c(
      list(functions, module_type, age = ages),
      in_year(inputs, year),
      list(parameters = in_year(parameters, year))
    ))
  }
  if (!any(is_by_year)) {
    return(RTMB::matrix(call_in_year(1), n_years, length(ages), byrow = TRUE))
  }
  by_year <- matrix(0, n_years, length(ages))
  for (year in seq_len(n_years)) {
    by_year[year, ] <- call_in_year(year)
  }
  by_year
}

#' A value that is either the same in every year or 1 per year, as a vector
#' with 1 value per year
#'
#' initialize_fims() checks the number of values, with
#' check_fleet_parameter_sizes().
#'
#' @param value The parameter values.
#' @param n_years Number of model years.
#' @noRd
per_year <- function(value, n_years) {
  rep_len(as.vector(value), n_years)
}

#' Can the model take 1 value of this parameter per year?
#'
#' Module parameters evaluated with evaluate_by_year() or per_year() can.
#' A module type declared with `by_year = FALSE`, such as InitialNumbers,
#' and a label declared with `by_year = "no"`, such as log_rzero, cannot,
#' because the model reads them as 1 value or by age only.
#'
#' @param label The parameter labels.
#' @param module_name The modules they belong to.
#' @return TRUE or FALSE for each label.
#' @noRd
can_vary_by_year <- function(label, module_name) {
  declarations <- module_declarations()
  is_fixed <- !vapply(declarations, `[[`, logical(1), "by_year")
  !module_name %in% names(declarations)[is_fixed] &
    !label %in% labels_with("by_year", "no")
}

# Module declarations ---------------------------------------------------------
#
# Each module type declares its rules in 1 list at the bottom of its own
# file, such as selectivity_declaration in R/selectivity.R. Code that checks
# parameters reads the rules through the functions below, rather than naming
# labels. A declaration has:
# - forms: the name of the module type's table of forms, such as
#   "selectivity_forms", or NULL when its forms are not fims_form() entries.
# - owner: "fleet" when each fleet has 1 module of the module type, as for
#   Selectivity, and "population" when the population has 1, as for
#   Maturity. Its rows come from setup_default_<module_name>(data, fleet,
#   module_type) or setup_default_<module_name>(data, module_type). NULL for
#   Population and Fleet, whose rows are parameters of the population and
#   the fleets, not modules.
# - required: TRUE when every fleet, or the population, needs rows of the
#   module type, as for Selectivity. FALSE when they may have none, so
#   initialize_fims() does not stop for missing rows. The module type's code
#   then says what no rows mean, such as no discards. TRUE for Population
#   and Fleet, where it is not read.
# - by_year: FALSE when the model reads every parameter of the module type as
#   1 value for all years, as for InitialNumbers. TRUE otherwise.
# - labels: 1 row for each label of the module type, or of its forms, that
#   has a rule, or NULL. A label with no row follows the defaults (NA or
#   FALSE).
#   - by_age: "each" when the model reads 1 value per age, so each age needs
#     a row. "each_or_all" when it takes 1 row per age or 1 row with no age
#     for every age. "each_after_first" when it reads 1 value per age above
#     the youngest, such as survival deviations. NA otherwise: the label is 1
#     value for every age, and initialize_fims() stops on its rows with an
#     age.
#   - by_year: "no" when the model reads 1 value for all years.
#     "after_first" when it reads 1 value per model year from the 2nd, such
#     as survival deviations. NA when the label may vary by year.
#   - per_category: TRUE when each row must cover exactly 1 category in a
#     model with axes. A shared row would give every category the whole
#     value, such as all the initial numbers.
#   - schedule_only: TRUE when only the schedule core reads the label.
#   - is_input: TRUE when the schedule reads the label when the model is
#     built, to place events in the year. It is then an input, not an RTMB
#     parameter.

#' The module declarations, by module type
#'
#' @return A list named by `module_name`.
#' @noRd
module_declarations <- function() {
  list(
    Population = population_declaration,
    Fleet = fleet_declaration,
    Selectivity = selectivity_declaration,
    Catchability = catchability_declaration,
    Retention = retention_declaration,
    NaturalMortality = natural_mortality_declaration,
    InitialNumbers = initial_numbers_declaration,
    Maturity = maturity_declaration,
    Growth = growth_declaration,
    Recruitment = recruitment_declaration
  )
}

#' The tables of forms of the module types that declare one
#'
#' Each table is read by its name when this is called, so a table replaced
#' in a test is found.
#'
#' @return A list of tables of forms, named by module type.
#' @noRd
declared_forms <- function() {
  declarations <- Filter(
    function(declaration) !is.null(declaration[["forms"]]),
    module_declarations()
  )
  lapply(declarations, function(declaration) {
    get(declaration[["forms"]], envir = asNamespace("FIMS"))
  })
}

#' The rules of every label that has one
#'
#' @return A tibble with `module_name` and the columns of the declarations'
#'   `labels`, 1 row per label.
#' @noRd
label_rules <- function() {
  # bind_rows() leaves out a module type with no label rules (NULL).
  dplyr::bind_rows(
    lapply(module_declarations(), `[[`, "labels"),
    .id = "module_name"
  )
}

#' The labels whose rule in `column` is in `values`
#'
#' @param column A column of the declarations' `labels`, such as "by_age".
#' @param values The values of the rule, such as "each".
#' @noRd
labels_with <- function(column, values = TRUE) {
  rules <- label_rules()
  rules[["label"]][rules[[column]] %in% values]
}

#' The rule of each label in `column`, NA for a label with no rule
#'
#' @param label The parameter labels.
#' @inheritParams labels_with
#' @noRd
label_rule <- function(label, column) {
  rules <- label_rules()
  rules[[column]][match(label, rules[["label"]])]
}

#' The module types that each fleet, or the population, has
#'
#' @param owner "fleet" or "population".
#' @return The `module_name` of each module type with that owner.
#' @noRd
module_names_owned_by <- function(owner) {
  declarations <- module_declarations()
  is_owned <- vapply(declarations, function(declaration) {
    identical(declaration[["owner"]], owner)
  }, logical(1))
  names(declarations)[is_owned]
}

#' Check the module declarations
#'
#' Each declaration needs `forms`, `owner`, `required`, `by_year` and
#' `labels`, and each label's rules need the columns and values described in
#' "Module declarations" above. A module type with an owner needs a setup
#' function with the arguments described there. A label has rules in 1 module
#' type only, because the checks read the rules by label.
#'
#' @param declarations A list of declarations named by module type.
#' @noRd
check_module_declarations <- function(declarations = module_declarations()) {
  columns <- c(
    "label", "by_age", "by_year", "per_category", "schedule_only", "is_input"
  )
  allowed <- list(
    by_age = c("each", "each_or_all", "each_after_first", NA),
    by_year = c("no", "after_first", NA),
    per_category = c(TRUE, FALSE),
    schedule_only = c(TRUE, FALSE),
    is_input = c(TRUE, FALSE)
  )
  problems <- character(0)
  for (module_name in names(declarations)) {
    declaration <- declarations[[module_name]]
    forms <- declaration[["forms"]]
    if (!utils::hasName(declaration, "forms") ||
      !(is.null(forms) || rlang::is_string(forms))) {
      problems <- c(problems, cli::format_inline(
        "{module_name}: {.var forms} is not the name of a table of forms or
        NULL."
      ))
    }
    owner <- declaration[["owner"]]
    if (!utils::hasName(declaration, "owner") ||
      !(is.null(owner) || rlang::is_string(owner, c("fleet", "population")))) {
      problems <- c(problems, cli::format_inline(
        "{module_name}: {.var owner} is not {.val fleet}, {.val population} or
        NULL."
      ))
    } else if (!is.null(owner)) {
      setup <- paste0("setup_default_", module_name)
      arguments <- c("data", if (owner == "fleet") "fleet", "module_type")
      setup_arguments <- if (exists(setup, envir = asNamespace("FIMS"))) {
        names(formals(get(setup, envir = asNamespace("FIMS"))))
      }
      if (!identical(setup_arguments[seq_along(arguments)], arguments)) {
        problems <- c(problems, cli::format_inline(
          "{module_name}: there is no {.fn {setup}} with the first arguments
          {.arg {arguments}}."
        ))
      }
    }
    if (!rlang::is_bool(declaration[["required"]])) {
      problems <- c(problems, cli::format_inline(
        "{module_name}: {.var required} is not TRUE or FALSE."
      ))
    }
    if (!rlang::is_bool(declaration[["by_year"]])) {
      problems <- c(problems, cli::format_inline(
        "{module_name}: {.var by_year} is not TRUE or FALSE."
      ))
    }
    labels <- declaration[["labels"]]
    if (is.null(labels)) {
      next
    }
    if (!identical(names(labels), columns)) {
      problems <- c(problems, cli::format_inline(
        "{module_name}: {.var labels} has the columns {.val {names(labels)}},
        not {.val {columns}}."
      ))
      next
    }
    for (column in names(allowed)) {
      wrong <- labels[["label"]][!labels[[column]] %in% allowed[[column]]]
      if (length(wrong) > 0) {
        problems <- c(problems, cli::format_inline(
          "{module_name}: {.val {wrong}} {?has/have} a {.var {column}} that is
          not {.val {allowed[[column]]}}."
        ))
      }
    }
    is_input_only <- labels[["is_input"]] & !labels[["schedule_only"]]
    if (any(is_input_only)) {
      problems <- c(problems, cli::format_inline(
        "{module_name}: {.val {labels[['label']][is_input_only]}} {?is an
        input/are inputs} but not {.var schedule_only}."
      ))
    }
  }
  all_labels <- unlist(lapply(declarations, function(declaration) {
    declaration[["labels"]][["label"]]
  }))
  repeated <- unique(all_labels[duplicated(all_labels)])
  if (length(repeated) > 0) {
    problems <- c(problems, cli::format_inline(
      "{.val {repeated}} {?has/have} rules in more than 1 module type."
    ))
  }
  if (length(problems) > 0) {
    cli::cli_abort(c(
      stats::setNames(problems, rep("x", length(problems))),
      "i" = "See \"Module declarations\" in {.file R/modules.R}."
    ))
  }
  invisible(TRUE)
}

#' Check that each fleet, and the population, has rows for its required
#' module types
#'
#' The model reads each module of a fleet or of the population by name.
#' Without this check, a model with a fleet that has no Selectivity rows, or
#' with no Maturity rows, stops later with an error that names neither the
#' module type nor the fleet. A module type that is not required may have
#' no rows.
#'
#' @param parameters The parameter tibble.
#' @noRd
check_module_rows <- function(parameters) {
  check_rows <- "Check the module types with {.code dplyr::distinct(parameters,
    module_name, fleet)}."
  declarations <- module_declarations()
  # Only FALSE makes a module type optional, so a missing or NA `required`
  # still has its rows checked.
  is_optional <- vapply(declarations, function(declaration) {
    isFALSE(declaration[["required"]])
  }, logical(1))
  required_names <- names(declarations)[!is_optional]
  population_modules <- intersect(
    module_names_owned_by("population"), required_names
  )
  fleet_modules <- intersect(module_names_owned_by("fleet"), required_names)
  for (module_name in population_modules) {
    if (!module_name %in% parameters[["module_name"]]) {
      cli::cli_abort(c(
        "x" = "{.var parameters} has no {module_name} rows.",
        "i" = "Every model needs them. Add the default rows with
        {.code setup_default_{module_name}(data)}.",
        "i" = check_rows
      ))
    }
  }
  fleets <- stats::na.omit(unique(parameters[["fleet"]]))
  for (module_name in fleet_modules) {
    rows <- parameters[parameters[["module_name"]] %in% module_name, ]
    missing_fleets <- setdiff(fleets, rows[["fleet"]])
    if (length(missing_fleets) > 0) {
      cli::cli_abort(c(
        "x" = "{cli::qty(missing_fleets)}Fleet{?s} {.val {missing_fleets}}
        {?has/have} no {module_name} rows.",
        "i" = "Each fleet needs them. Add the default rows with
        {.code setup_default_{module_name}(data, fleet)}.",
        "i" = check_rows
      ))
    }
  }
}
