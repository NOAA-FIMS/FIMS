# Forms
#
# A module type, such as Selectivity, has forms, such as Logistic, named in
# the `module_type` column of the parameter tibble. A form is a function, the
# default parameter rows setup_default_parameters() writes for it, and the
# rules of those rows. The forms of a module type are in a table at the bottom
# of its file, such as selectivity_forms in R/module_selectivity.R, and each
# entry is made by fims_form(). fims_form() checks the function's arguments and
# the rules when the package is built, so an entry with the wrong arguments, or
# a parameter with no rule, stops the build.
#
# The rules say how the model reads the rows of each label, and
# initialize_fims() checks the rows against them (parameter_rules() in
# R/module_registry.R). A rules tibble has 1 row per label and these columns:
# - label: a parameter of the form, or an input written as a row, such as the
#   reference age of WeightBased natural mortality.
# - by_age: "each" when the model reads 1 value per age, so each age needs a
#   row. "each_or_all" when it takes 1 row per age or 1 row with no age for
#   every age. "each_after_first" when it reads 1 value per age above the
#   youngest, such as survival deviations. NA otherwise: the label is 1 value
#   for every age, and initialize_fims() stops on its rows with an age.
# - by_year: "no" when the model reads 1 value for all years. "after_first"
#   when it reads 1 value per model year from the 2nd, such as survival
#   deviations. NA when the label may vary by year.
# - per_category: TRUE when each row must cover exactly 1 category in a model
#   with axes. A shared row would give every category the whole value, such
#   as all the initial numbers.
# - transformation: the scale the model estimates the label on. The rows
#   hold natural values, such as M = 0.2, and initialize_fims() turns each
#   into its working value once: "identity" keeps it, "log" takes log(x),
#   and "logit" takes logit(lower, upper, x) =
#   log((x - lower) / (upper - x)). The model turns the working values back
#   before the forms run (natural_parameters()), so a form reads natural
#   values. A process on the label runs on the working scale.
# - lower, upper: the bounds of the natural value. initialize_fims() stops on
#   a value outside them: a log value must be above 0, and a logit value
#   between its bounds. They are -Inf and Inf for "identity" and 0 and Inf
#   for "log". A bound of a logit can be the label of another row of the
#   form, written as `list("steep_max")`, whose value is the bound, such as
#   the upper bound of Ricker steepness.
#
# R reads a package's files in alphabetical order when DESCRIPTION has no
# Collate field. This file's name sorts before every R/module_<type>.R, so
# fims_form() exists when a module type's table of forms calls it as the
# package loads.

# The names a form's 1st input can take to read the value of each bin of the
# population: `x` for a form that works on any bin, such as a logistic
# curve, and `age` for a form that reads only ages, such as von Bertalanffy
# growth. The model passes the bin values under the name the form gives.
bin_inputs <- c("x", "age")

# The values each rule column can take. The bounds are checked with the
# transformation (labels_with_wrong_bounds()).
rule_values <- list(
  by_age = c("each", "each_or_all", "each_after_first", NA),
  by_year = c("no", "after_first", NA),
  per_category = c(TRUE, FALSE),
  transformation = c("identity", "log", "logit")
)

# The columns of a rules tibble, in order.
rule_columns <- c("label", names(rule_values), "lower", "upper")

#' Make a form of a module type
#'
#' @param evaluate The form's function. Its first arguments are its
#'   `inputs`, and its other arguments are named after the labels of its
#'   parameter rows. It returns 1 value per element of its first input, such
#'   as 1 value per bin, or, with no inputs, 1 value per value of its
#'   parameters. It has no default values and no `...`, so a label with no
#'   rows stops the model rather than taking a value the user cannot see.
#' @param parameters A function of `data`, a FIMSFrame, that returns the
#'   form's default parameter rows: `label`, `value` and `estimation_type`,
#'   and `age` or `length` (form_bins()) for a label with 1 value per bin. A
#'   form whose rows depend on the bins it reads, such as a selectivity curve
#'   read by age or by length, takes them as a 2nd argument, `bins`
#'   (form_bins()).
#' @param inputs The names of the arguments that are not parameters, in
#'   order. A form with 1 value per bin, such as a selectivity curve, reads
#'   the bins first, as `x` or `age` (`bin_inputs`). The model passes these
#'   by name.
#' @param rules A tibble with the columns `label`, `by_age`, `by_year`,
#'   `per_category`, `transformation`, `lower` and `upper`, described above,
#'   with 1 row for each label of the default rows. Each parameter of
#'   `evaluate` needs a row, so the form states how the model reads each of
#'   its parameters.
#' @return A list with `evaluate`, `parameters`, `inputs` and `rules`.
#' @noRd
fims_form <- function(evaluate, parameters, inputs = "x", rules) {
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
  parameter_arguments <- names(formals(parameters))
  if (!identical(parameter_arguments, "data") &&
    !identical(parameter_arguments, c("data", "bins"))) {
    cli::cli_abort(c(
      "x" = "The default rows of the form {.code {function_name}} are not a
      function of {.arg data}.",
      "i" = "Give {.arg parameters} as {.code function(data)} that returns
      the rows, even if the rows do not depend on the data, or as
      {.code function(data, bins)} for rows that depend on the bins the form
      reads."
    ))
  }
  check_form_rules(rules, arguments, inputs, function_name)
  list(
    evaluate = evaluate, parameters = parameters, inputs = inputs,
    rules = rules
  )
}

#' Check the rules of a form
#'
#' @inheritParams fims_form
#' @param arguments The names of the arguments of the form's function.
#' @param function_name The name of the form's function, for the messages.
#' @noRd
check_form_rules <- function(rules, arguments, inputs, function_name) {
  see_rules <- "The rules are described at the top of {.file R/core_forms.R}."
  columns <- rule_columns
  if (!is.data.frame(rules) || !identical(names(rules), columns)) {
    cli::cli_abort(c(
      "x" = "The rules of the form {.code {function_name}} have the columns
      {.val {names(rules)}}.",
      "i" = "Give {.arg rules} as a tibble with the columns {.val {columns}}
      and 1 row per label.",
      "i" = see_rules
    ))
  }
  labels <- rules[["label"]]
  no_rule <- setdiff(setdiff(arguments, inputs), labels)
  if (length(no_rule) > 0) {
    cli::cli_abort(c(
      "x" = "The form {.code {function_name}} has no rules for
      {.val {no_rule}}.",
      "i" = "Each parameter of the form needs 1 row in {.arg rules}.",
      "i" = see_rules
    ))
  }
  unknown <- setdiff(labels, arguments)
  if (length(unknown) > 0) {
    cli::cli_abort(c(
      "x" = "The rules of the form {.code {function_name}} name
      {.val {unknown}}, which {?is not an argument/are not arguments} of its
      function.",
      "i" = "Each row names a parameter of the form, or an input written as
      a row, from {.val {arguments}}.",
      "i" = see_rules
    ))
  }
  repeated <- unique(labels[duplicated(labels)])
  if (length(repeated) > 0) {
    cli::cli_abort(c(
      "x" = "The rules of the form {.code {function_name}} have more than 1
      row for {.val {repeated}}.",
      "i" = "Give each label 1 row.",
      "i" = see_rules
    ))
  }
  for (column in names(rule_values)) {
    wrong <- labels[!rules[[column]] %in% rule_values[[column]]]
    if (length(wrong) > 0) {
      cli::cli_abort(c(
        "x" = "In the rules of the form {.code {function_name}},
        {.val {wrong}} {?has/have} a {.var {column}} that is not
        {.or {.val {rule_values[[column]]}}}.",
        "i" = see_rules
      ))
    }
  }
  wrong_bounds <- labels_with_wrong_bounds(rules, labels)
  if (length(wrong_bounds) > 0) {
    cli::cli_abort(c(
      "x" = "In the rules of the form {.code {function_name}},
      {.val {wrong_bounds}} {?has/have} bounds that do not fit
      {?its/their} {.var transformation}.",
      "i" = "Bounds are -Inf and Inf for {.val identity} and 0 and Inf for
      {.val log}. A {.val logit} has a lower bound below its upper bound,
      each a number or the label of another row of the form.",
      "i" = see_rules
    ))
  }
  invisible(TRUE)
}

#' The labels whose bounds do not fit their transformation
#'
#' Each bound is 1 number, or, for a logit, the label of another row whose
#' value is the bound (R/core_forms.R).
#'
#' @param rules A rules tibble, of a form or of a module type's declaration.
#' @param labels The labels a bound can name.
#' @return The labels with bounds that do not fit, or character(0).
#' @noRd
labels_with_wrong_bounds <- function(rules, labels) {
  lower <- lapply(as.list(rules[["lower"]]), unlist)
  upper <- lapply(as.list(rules[["upper"]]), unlist)
  fits <- vapply(seq_len(nrow(rules)), function(row) {
    bounds <- list(lower[[row]], upper[[row]])
    is_bound <- vapply(bounds, function(bound) {
      length(bound) == 1 && (is.numeric(bound) || bound %in% labels)
    }, logical(1))
    if (!all(is_bound)) {
      return(FALSE)
    }
    is_number <- vapply(bounds, is.numeric, logical(1))
    switch(rules[["transformation"]][row],
      identity = identical(unlist(bounds), c(-Inf, Inf)),
      log = identical(unlist(bounds), c(0, Inf)),
      logit = !all(is_number) || (all(is.finite(unlist(bounds))) &&
        bounds[[1]] < bounds[[2]]),
      FALSE
    )
  }, logical(1))
  rules[["label"]][!fits]
}

#' The default parameter rows of a form
#'
#' @param forms A module type's table of forms, such as `selectivity_forms`.
#' @param module_type The form, such as "Logistic".
#' @param data A FIMSFrame.
#' @param bins The bins the form reads (form_bins()), for a form whose rows
#'   take them.
#' @return The form's rows, with every column of the parameter tibble.
#' @noRd
form_rows <- function(forms, module_type, data, bins = form_bins(data)) {
  parameters <- forms[[module_type]][["parameters"]]
  rows <- if (identical(names(formals(parameters)), c("data", "bins"))) {
    parameters(data, bins)
  } else {
    parameters(data)
  }
  dplyr::bind_rows(
    setup_default_parameters_template(n_parameters = 0),
    rows
  ) |>
    dplyr::mutate(module_type = .env$module_type)
}

#' Where a logistic curve starts on length bins
#'
#' The age defaults, an inflection at age 2 and a slope of 1, would make a
#' curve that is flat over length bins of a few mm. A curve on length bins
#' starts at the midpoint of the bin `position` of the way up the bins, with
#' a slope of 1 over the median bin width, as 1 per year is for ages.
#'
#' @param bins The bins the curve reads (form_bins()).
#' @param position Where the inflection point is, as a share of the bins.
#' @return The inflection point and the slope, unnamed, or NULL when the
#'   bins are ages.
#' @noRd
length_curve_start <- function(bins, position = 0.5) {
  lower_edges <- bins[["rows"]][["length"]]
  if (is.null(lower_edges)) {
    return(NULL)
  }
  midpoints <- bins[["x"]]
  c(
    midpoints[ceiling(position * length(midpoints))],
    1 / stats::median(diff(lower_edges))
  )
}

#' The bins a form reads
#'
#' A curve by length reads the population length bins in a
#' length-structured model, and the fleet's own length bins in an
#' age-structured model, which has no population length bins.
#'
#' @param data A FIMSFrame.
#' @param dimension The bins: "age" or "length". NULL gives the model's own
#'   bins.
#' @param fleet The fleet whose curve reads length bins in an
#'   age-structured model.
#' @return A list with `rows`, a tibble with the column that names each
#'   bin in a parameter row (`age`, or `length` with the bins' lower
#'   edges), and `x`, the value the form reads at each bin: the age, or the
#'   midpoint of the length bin.
#' @noRd
form_bins <- function(data, dimension = NULL, fleet = NULL) {
  model_type <- get_model_type(data)
  dimension <- dimension %||% model_bins[[model_type]][["column"]]
  if (dimension == "age") {
    ages <- get_ages(data)
    return(list(rows = tibble::tibble(age = ages), x = ages))
  }
  if (model_type == "LengthStructured") {
    lower_edges <- population_length_bins(get_data(data))
    return(list(
      rows = tibble::tibble(length = lower_edges),
      x = length_bin_midpoints(lower_edges)
    ))
  }
  lower_edges <- resolve_fleet_length_bins(get_data(data))[[fleet]]
  if (length(lower_edges) == 0) {
    cli::cli_abort(c(
      "x" = "Fleet {.val {fleet}} has no length bins, so its curve by
      length has no default starting values.",
      "i" = "The defaults of a curve by length start from the fleet's
      length bins, which its length data or {.var length_bin} rows give.",
      "i" = "Give the fleet {.var length_bin} rows, or set up the curve by
      age and change its {.var dimension} to {.val length} and its values
      yourself.",
      "i" = "Use {.code dplyr::count(get_data(data), fleet, type)} to see
      the fleet's data."
    ))
  }
  list(
    rows = tibble::tibble(length = lower_edges),
    x = length_bin_midpoints(lower_edges, fleet)
  )
}

#' Check that each row of a module type with a table of forms names a form
#'
#' Without this check, a model with a misspelled form builds, and stops only
#' when fit_fims() calls the form. A row of a form's label with no form would
#' take the default rules (parameter_rules()), not those of its form. A
#' module type's own labels, such as recruitment_lag, have no form. A
#' process's or prior's own rows are read with their target, so they are not
#' checked.
#'
#' @param parameters The parameter tibble.
#' @noRd
check_form_names <- function(parameters) {
  forms <- declared_forms()
  declarations <- module_declarations()
  parameters <- add_process_columns(parameters)
  for (module_name in names(forms)) {
    rows <- parameters[parameters[["module_name"]] %in% module_name, ]
    form_names <- names(forms[[module_name]])
    own_labels <- declarations[[module_name]][["labels"]][["label"]]
    no_form <- unique(rows[["label"]][
      is.na(rows[["module_type"]]) & is.na(rows[["target_label"]]) &
        !rows[["label"]] %in% own_labels
    ])
    if (length(no_form) > 0) {
      cli::cli_abort(c(
        "x" = "{module_name} {.val {no_form}} {?has/have} rows with no form
        in {.var module_type}.",
        "i" = "The rules of a form's labels are in the form, so each of
        these rows names 1 of the forms {.val {form_names}}.",
        "i" = "Find the rows with {.code dplyr::filter(parameters,
        module_name == \"{module_name}\", is.na(module_type))}."
      ))
    }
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
