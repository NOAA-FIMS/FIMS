# Calling modules
#
# Each module type keeps a lookup table at the bottom of its own file
# (recruitment_process_functions in R/module_recruitment.R, and so on). A table
# maps a name in the parameter tibble to the R function for it. Module types
# with forms keep a table of forms instead (selectivity_forms in
# R/module_selectivity.R), whose entries hold the function and its default rows
# (fims_form() in R/core_forms.R). The function's arguments are named after the
# parameter labels, so the model can call it with that module's parameters.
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
      forms, such as {.code selectivity_forms} in
      {.file R/module_selectivity.R}."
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

# Module declarations ---------------------------------------------------------
#
# Each module type declares itself in 1 list at the bottom of its own file,
# such as selectivity_declaration in R/module_selectivity.R. The rules of a
# form's labels sit with the form (fims_form() in R/core_forms.R), and the
# declaration holds the rules of the labels that belong to the module type and
# no form. Code that checks parameters reads the rules of each row with
# parameter_rules(), rather than naming labels. A declaration has:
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
# - labels: 1 row for each label of the module type that is not a label of a
#   form, such as Recruitment's recruitment_lag, or NULL. Growth, whose forms
#   are not fims_form() entries, lists its labels here too. The columns are
#   those of a form's rules (R/core_forms.R) and 4 more:
#   - schedule_only: TRUE when only the schedule core reads the label.
#   - is_input: TRUE when the schedule reads the label when the model is
#     built, to place events in the year. It is then an input, not an RTMB
#     parameter.
#   - process_mean: the mean of a process on the label
#     (process_densities()). NA: the expected_mean rows add_process()
#     writes, or 0 without them, as for log_devs. "zero": 0, with no
#     expected_mean row, as for log_survival_devs. The name of a population
#     quantity, such as "log_expected_recruitment" for log_r: that quantity,
#     and add_process() writes no expected_mean row.
#   - process_structures: the process structures (re_structure values) that
#     add_process() writes on the label, such as c("iid", "ar1"), or NA for
#     any.
# - process_names: a tibble of the names shared by a process's own rows
#   whatever their target, or NULL. Each row has `target_label`, a list of
#   the labels the rows may target, `label`, such as "sd", and `name`, the
#   flat label the rows take (flat_label()). Recruitment's sd is
#   recruitment_sd for log_devs and for log_r, as the 2 forms are 1 model
#   with 1 sd.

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

#' The names shared by a process's own rows, from every declaration
#'
#' @return A tibble with 1 row per shared name: `module_name`,
#'   `target_label` (a list column), `label` and `name`. See
#'   `process_names` in "Module declarations".
#' @noRd
declared_process_names <- function() {
  names <- lapply(module_declarations(), function(declaration) {
    declaration[["process_names"]]
  })
  dplyr::bind_rows(
    tibble::tibble(
      target_label = list(), label = character(), name = character()
    ),
    dplyr::bind_rows(names, .id = "module_name")
  )
}

#' The rules of every label of every module type and form
#'
#' A bound is a number, or the label of the row whose value is the bound
#' (R/core_forms.R), so `lower` and `upper` are list columns.
#'
#' @return A tibble with 1 row per rule: `module_name`, `module_type` (the
#'   form, or NA for a label of the module type itself), `label`, `by_age`,
#'   `by_year`, `per_category`, `transformation`, `lower`, `upper`,
#'   `schedule_only`, `is_input`, `process_mean` and `process_structures`. A
#'   module type's own labels come before its forms' labels.
#' @noRd
declared_rules <- function() {
  declarations <- module_declarations()
  forms <- declared_forms()
  as_bound_list <- function(rules) {
    if (is.null(rules)) {
      return(NULL)
    }
    dplyr::mutate(
      rules,
      dplyr::across(c("lower", "upper"), function(bound) {
        lapply(as.list(bound), unlist)
      })
    )
  }
  rules <- lapply(names(declarations), function(module_name) {
    form_rules <- lapply(forms[[module_name]], function(form) {
      as_bound_list(form[["rules"]])
    })
    # bind_rows() leaves out a module type with no rules of its own (NULL).
    dplyr::bind_rows(
      as_bound_list(declarations[[module_name]][["labels"]]),
      dplyr::bind_rows(form_rules, .id = "module_type")
    )
  })
  names(rules) <- names(declarations)
  dplyr::bind_rows(rules, .id = "module_name") |>
    dplyr::mutate(
      # No form label is read only by the schedule core, or as its input.
      schedule_only = dplyr::coalesce(.data[["schedule_only"]], FALSE),
      is_input = dplyr::coalesce(.data[["is_input"]], FALSE)
    )
}

#' The rules of each row of the parameter tibble
#'
#' A row of a form takes the rule of its label in that form's rules, matched
#' on `module_name`, `module_type` and `label`. Any other row takes the rule
#' of its label in its module type's declaration, matched on `module_name`
#' and `label`. So 2 module types, or 2 forms, can give 1 label different
#' rules. A process's or prior's own row (with a `target_label`) is not a
#' value of the module: a process's sd and rho take their rules in
#' `process_rules` (R/setup_processes.R). A row with no rule, such as a prior's
#' own row or a Transition value, takes the defaults: 1 value for every age,
#' may vary by year, not per category, estimated as given (identity, with no
#' bounds), read by both cores, not an input, and NA for the process mean
#' and structures.
#'
#' @param parameters Rows of the parameter tibble.
#' @return A tibble with 1 row per row of `parameters`: `by_age`, `by_year`,
#'   `per_category`, `transformation`, `lower`, `upper` (list columns, see
#'   declared_rules()), `schedule_only`, `is_input`, `process_mean` and
#'   `process_structures`.
#' @noRd
parameter_rules <- function(parameters) {
  rules <- declared_rules()
  key <- function(module_type, rows) {
    paste(rows[["module_name"]], module_type, rows[["label"]],
      sep = "|", recycle0 = TRUE
    )
  }
  rule_keys <- key(rules[["module_type"]], rules)
  # A module type's own labels have NA in module_type.
  index <- dplyr::coalesce(
    match(key(parameters[["module_type"]], parameters), rule_keys),
    match(key(NA_character_, parameters), rule_keys)
  )
  defaults <- tibble::tibble(
    by_age = NA_character_, by_year = NA_character_, per_category = FALSE,
    transformation = "identity", lower = list(-Inf), upper = list(Inf),
    schedule_only = FALSE, is_input = FALSE, process_mean = NA_character_,
    process_structures = NA
  )
  is_own_row <- !is.na(add_process_columns(parameters)[["target_label"]])
  own_index <- match(parameters[["label"]], process_rules[["label"]])
  index[is_own_row] <- nrow(rules) + own_index[is_own_row]
  rules <- dplyr::bind_rows(
    rules[names(defaults)],
    dplyr::mutate(
      process_rules,
      lower = as.list(.data[["lower"]]), upper = as.list(.data[["upper"]]),
      schedule_only = FALSE, is_input = FALSE, process_mean = NA_character_,
      process_structures = NA
    )[names(defaults)],
    defaults
  )
  index[is.na(index)] <- nrow(rules)
  rules[index, ]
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
#' Each declaration needs `forms`, `owner`, `required` and `labels`, and each
#' label's rules need the columns and values described in "Module
#' declarations" above, with bounds that fit the transformation
#' (labels_with_wrong_bounds()). A module type with an owner needs a setup
#' function with the arguments described there. A label has 1 rule in its
#' module type, and is not also a label of 1 of its forms, whose rule would
#' be read instead (parameter_rules()).
#'
#' @param declarations A list of declarations named by module type.
#' @noRd
check_module_declarations <- function(declarations = module_declarations()) {
  # A process mean must be a quantity of both cores, so a model gives the
  # same mean whichever core builds it.
  population_quantities <- Reduce(intersect, lapply(
    model_quantities, function(quantities) quantities[["population"]]
  ))
  allowed <- c(
    rule_values,
    list(
      schedule_only = c(TRUE, FALSE), is_input = c(TRUE, FALSE),
      process_mean = c(NA, "zero", population_quantities)
    )
  )
  columns <- c(
    rule_columns, "schedule_only", "is_input", "process_mean",
    "process_structures"
  )
  # The re_structure values that process_densities() reads: iid and each
  # density with no formula, except dmvnorm, which no re_structure names.
  structures <- c("iid", setdiff(names(Filter(
    function(entry) is.null(entry[["formula"]]), density_functions
  )), "dmvnorm"))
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
    wrong_bounds <- labels_with_wrong_bounds(labels, labels[["label"]])
    if (length(wrong_bounds) > 0) {
      problems <- c(problems, cli::format_inline(
        "{module_name}: {.val {wrong_bounds}} {?has/have} bounds that do not
        fit {?its/their} {.var transformation}."
      ))
    }
    is_wrong_structure <- vapply(
      as.list(labels[["process_structures"]]),
      function(value) !all(is.na(value)) && !all(value %in% structures),
      logical(1)
    )
    if (any(is_wrong_structure)) {
      problems <- c(problems, cli::format_inline(
        "{module_name}: {.val {labels[['label']][is_wrong_structure]}}
        {?has/have} {.var process_structures} that are not NA or among
        {.val {structures}}."
      ))
    }
    is_input_only <- labels[["is_input"]] & !labels[["schedule_only"]]
    if (any(is_input_only)) {
      problems <- c(problems, cli::format_inline(
        "{module_name}: {.val {labels[['label']][is_input_only]}} {?is an
        input/are inputs} but not {.var schedule_only}."
      ))
    }
    form_labels <- if (rlang::is_string(forms) &&
      exists(forms, envir = asNamespace("FIMS"))) {
      unlist(lapply(get(forms, envir = asNamespace("FIMS")), function(form) {
        form[["rules"]][["label"]]
      }))
    }
    repeated <- unique(c(
      labels[["label"]][duplicated(labels[["label"]])],
      intersect(labels[["label"]], form_labels)
    ))
    if (length(repeated) > 0) {
      problems <- c(problems, cli::format_inline(
        "{module_name}: {.val {repeated}} {?has/have} more than 1 rule, in
        {.var labels} or in the rules of its forms."
      ))
    }
  }
  if (length(problems) > 0) {
    cli::cli_abort(c(
      stats::setNames(problems, rep("x", length(problems))),
      "i" = "See \"Module declarations\" in {.file R/module_registry.R}."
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
