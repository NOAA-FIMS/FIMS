# Forms
#
# A module type, such as Selectivity, has forms, such as Logistic, named in
# the `module_type` column of the parameter tibble. A form is a function and
# the default parameter rows setup_default_parameters() writes for it. The
# forms of a module type are in a table at the bottom of its file, such as
# selectivity_forms in R/selectivity.R, and each entry is made by fims_form().
# fims_form() checks the function's arguments when the package is built, so
# an entry with the wrong arguments stops the build.
#
# R reads a package's files in alphabetical order when DESCRIPTION has no
# Collate field, so this file is read before the files whose tables call
# fims_form().

#' Make a form of a module type
#'
#' @param evaluate The form's function. Its first arguments are its
#'   `inputs`, and its other arguments are named after the labels of its
#'   parameter rows. It returns 1 value per element of its first input, such
#'   as 1 value per age, or, with no inputs, 1 value per value of its
#'   parameters. It has no default values and no `...`, so a label with no
#'   rows stops the model rather than taking a value the user cannot see.
#' @param parameters A function of `data`, a FIMSFrame, that returns the
#'   form's default parameter rows: `label`, `value` and `estimation_type`,
#'   and `age` for a label with 1 value per age.
#' @param inputs The names of the arguments that are not parameters, in
#'   order: `age`, the ages in years, for an at-age form such as a
#'   selectivity curve. The model passes these by name.
#' @return A list with `evaluate`, `parameters` and `inputs`.
#' @noRd
fims_form <- function(evaluate, parameters, inputs = "age") {
  # A short name for the function, such as logistic_selectivity, so an error
  # when the package is built says which form it is about.
  function_name <- rlang::as_label(rlang::enexpr(evaluate))
  arguments <- names(formals(evaluate))
  # An argument with no default value is "" here.
  has_default <- nzchar(as.character(formals(evaluate)))
  if (!identical(arguments[seq_along(inputs)], inputs) ||
    "..." %in% arguments || any(has_default)) {
    needs <- if (length(inputs) > 0) {
      cli::format_inline(
        "Its first {cli::qty(length(inputs))}argument{?s} need{?s/} to be
        {.arg {inputs}}, and the others need"
      )
    } else {
      "Its arguments need"
    }
    cli::cli_abort(c(
      "x" = "The form function {.code {function_name}} has the arguments
      {.val {arguments}}.",
      "i" = "{needs} to be the labels of its parameter rows, with no default
      values and no {.code ...}."
    ))
  }
  if (!identical(names(formals(parameters)), "data")) {
    cli::cli_abort(c(
      "x" = "The default rows of the form {.code {function_name}} are not a
      function of {.arg data}.",
      "i" = "Give {.arg parameters} as {.code function(data)} that returns
      the rows, even if the rows do not depend on the data."
    ))
  }
  list(evaluate = evaluate, parameters = parameters, inputs = inputs)
}

#' The default parameter rows of a form
#'
#' @param forms A module type's table of forms, such as `selectivity_forms`.
#' @param module_type The form, such as "Logistic".
#' @param data A FIMSFrame.
#' @return The form's rows, with every column of the parameter tibble.
#' @noRd
form_rows <- function(forms, module_type, data) {
  dplyr::bind_rows(
    setup_default_parameters_template(n_parameters = 0),
    forms[[module_type]][["parameters"]](data)
  ) |>
    dplyr::mutate(module_type = .env$module_type)
}

#' Check that each row of a module type with a table of forms names a form
#'
#' Without this check, a model with a misspelled form builds, and stops only
#' when fit_fims() calls the form.
#'
#' @param parameters The parameter tibble.
#' @noRd
check_form_names <- function(parameters) {
  forms <- declared_forms()
  for (module_name in names(forms)) {
    rows <- parameters[parameters[["module_name"]] %in% module_name, ]
    form_names <- names(forms[[module_name]])
    unknown <- setdiff(stats::na.omit(rows[["module_type"]]), form_names)
    if (length(unknown) > 0) {
      cli::cli_abort(c(
        "x" = "{.val {unknown}} {?is not a form/are not forms} of
        {module_name}.",
        "i" = "The {module_name} forms are {.val {form_names}}.",
        "i" = "Check the forms with {.code dplyr::distinct(parameters,
        module_name, fleet, module_type)}."
      ))
    }
  }
}
