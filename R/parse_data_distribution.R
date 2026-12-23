#' Parse a distribution formula into structured components
#'
#' Parse one-sided formula-like distribution specifications and return their
#' distribution families and parameter expressions as an aligned list.
#'
#' @param expr One or more distribution specifications provided as a character
#'   vector (for example, `"~ gaussian(mean = x, sd = 0.1)"`), an expression
#'   (for example,
#'   `expression(~ gaussian(mean = x, sd = 0.1))`), a language call produced
#'   by `quote()`, or an R formula object.
#'
#' @details
#' The parser accepts inputs that represent a formula containing a distribution
#' call on the right-hand side, such as `~ gaussian(mean = x, sd = 0.1)`.
#'
#' Input handling and validation proceed in stages:
#'
#' * Character input is converted with [base::str2lang()].
#' * Elements of `expression()` input are extracted and parsed as language
#'   objects.
#' * A language call or formula object is treated as a scalar input.
#' * Any other input type throws an error.
#'
#' After conversion, the object must be a call whose head is `~`.
#' Only one-sided formulas (`~ dist(...)`) are supported. Each argument must
#' be one the family takes, by name, as [fims_distributions] lists them. So
#' `shape1`, an argument of [stats::dbeta()], stops for `dbeta`, which takes
#' `mean` and `precision`.
#'
#' The distribution call is decomposed into:
#'
#' * `family`: the function name used for the distribution, as a character
#'   scalar (for example, `"gaussian"`, `"multinomial"`).
#' * `parameters`: a list of unevaluated parameter expressions from the
#'   distribution call. Named arguments preserve their names, while positional
#'   arguments remain unnamed.
#'
#' Parameter values are returned as language objects rather than evaluated
#' numeric vectors. This preserves references to symbols in the calling
#' environment (for example, `catch_expected`) so evaluation can occur later
#' in a context where those objects exist.
#'
#' @return A column-oriented list. Every component has the same length as
#'   `expr`, and every parameter of the families FIMS can fit to data is
#'   present. This includes:
#'
#' * `family`: a character vector containing the distribution family names.
#' * `link`: a character vector containing the central parameter field names.
#' * One list component for each supported distribution parameter.
#'
#' Parameters that do not apply to a non-missing specification are represented
#' by `NA`. Missing specifications use `NA_character_` for the family and link,
#' `NA` for central parameters, and `1` for ancillary parameters. These neutral
#' ancillary values prevent missing observations from introducing `NA` into
#' vectorized likelihood calculations.
#'
#' @keywords internal
#' @examples
#' FIMS:::parse_data_distribution(
#'   "~ dmultinom(prob = age_comp_expected, size = 300)"
#' )
#' FIMS:::parse_data_distribution(
#'   quote(~ dnorm(mean = 0, sd = 1))
#' )
#' FIMS:::parse_data_distribution(
#'   expression(~ dlnorm(meanlog = mu, sdlog = 0.1))
#' )
parse_data_distribution <- function(expr) {
  if (is.character(expr)) {
    # A data set repeats a few uncertainty strings across thousands of rows,
    # so each distinct string is parsed once and copied to its rows.
    unique_expr <- unique(expr)
    row_index <- match(expr, unique_expr)
    expr <- as.list(unique_expr)
  } else if (is.expression(expr)) {
    # Expressions are parsed element by element because match() compares calls
    # by their deparsed text, which rounds numbers to 15 significant digits.
    row_index <- seq_along(expr)
    expr <- as.list(expr)
  } else if (is.call(expr) || inherits(expr, "formula")) {
    row_index <- 1L
    expr <- list(expr)
  } else {
    cli::cli_abort(
      ".arg{expr} must be a character vector, expression, call, or formula."
    )
  }

  # The families and their parameters come from the density registry, so a
  # density added to it can be named in the uncertainty column.
  formulas <- lapply(unname(data_families()), `[[`, "formula")
  ancillary_parameter_names <- unique(unlist(
    lapply(formulas, `[[`, "parameters")
  ))
  all_parameter_names <- unique(c(
    unlist(lapply(formulas, `[[`, "expected")),
    ancillary_parameter_names
  ))
  output <- c(
    list(family = rep(NA_character_, length(expr))),
    list(link = rep(NA_character_, length(expr))),
    stats::setNames(
      rep(list(rep(list(NA), length(expr))), length(all_parameter_names)),
      all_parameter_names
    )
  )

  for (i in seq_along(expr)) {
    if (length(expr[[i]]) == 1L && is.atomic(expr[[i]]) && is.na(expr[[i]])) {
      for (parameter in ancillary_parameter_names) {
        output[[parameter]][[i]] <- 1
      }
      next
    }
    parsed <- parse_one_data_distribution(expr[[i]])
    output$family[[i]] <- parsed$family
    output$link[[i]] <- rlang::as_label(parsed$link)
    for (parameter in names(parsed$parameters)) {
      output[[parameter]][[i]] <- parsed$parameters[[parameter]]
    }
  }
  purrr::map(output, \(component) component[row_index])
}

parse_one_data_distribution <- function(expr) {
  # Convert string to a language object if it isn't already
  if (is.character(expr)) {
    lang <- str2lang(expr)
  } else if (is.expression(expr) && length(expr) == 1) {
    lang <- expr[[1]]
  } else if (is.call(expr) || inherits(expr, "formula")) {
    lang <- expr
  } else {
    cli::cli_abort(".arg{expr} must be a string, expression, call, or formula.")
  }
  if (!is.call(lang)) {
    cli::cli_abort("You must pass a string call.")
  }
  if (lang[[1]] != quote(`~`)) {
    cli::cli_abort(c(
      "Expression must be a distribution call",
      "i" = "(e.g., ~dnorm(mean = catch_expected, sd = 1))"
    ))
  }
  if (length(lang) == 3) {
    cli::cli_abort(c(
      "Two-sided formulas are not allowed in the data specifications",
      "i" = "You passed {.code {lang}}"
    ))
  }
  right_hand <- lang[[2]]

  # Extract the distribution family name
  dist_name <- as.character(right_hand[[1]])
  args_list <- as.list(right_hand[-1])
  families <- data_families()

  # Checks
  if (!dist_name %in% names(families)) {
    cli::cli_abort(c(
      x = "The distribution you specified, {.code {dist_name}} is not available
      in FIMS",
      i = "Available distributions include
      {.code {names(families)}}."
    ))
  }
  family_formula <- families[[dist_name]][["formula"]]
  link_name <- family_formula[["expected"]]
  # Only the family's own names, not those of the R function of the same
  # name. stats::dbeta() takes shape1 and shape2, which FIMS does not read,
  # so accepting them would leave the precision missing with no error.
  argument_names <- c(link_name, family_formula[["parameters"]])
  if (length(args_list[[link_name]]) != 1) {
    cli::cli_abort(c(
      "The central parameter does not exist for {dist_name} in your formula",
      "You passed {expr}",
      "The {dist_name} expects {.code {link_name}} as a parameter"
    ))
  }
  unknown <- setdiff(names(args_list), argument_names)
  if (length(unknown) > 0) {
    cli::cli_abort(c(
      x = "The distribution {.code {deparse1(lang)}} gives {.arg {unknown}},
      which {.code {dist_name}} does not take.",
      i = "{.code {dist_name}} takes {.arg {argument_names}}, each named.",
      i = "{.code FIMS::fims_distributions} lists the arguments of each
      distribution.",
      i = "Find the formulas in the data given to {.fn FIMSFrame} with
      {.code dplyr::distinct(data, fleet, type, uncertainty)}."
    ))
  }
  # The density's own check of its parameters, such as a positive sd. There
  # are no observations yet, so they are NA.
  check <- families[[dist_name]][["check"]]
  if (!is.null(check)) {
    given <- intersect(names(args_list), family_formula[["parameters"]])
    problems <- stats::na.omit(
      check(NA_real_, lapply(args_list[given], eval))
    )
    if (length(problems) > 0) {
      cli::cli_abort(c(
        x = "The distribution has {problems[[1]]}.",
        i = "Your distribution is {.code {deparse1(lang)}}."
      ))
    }
  }

  list(
    family = dist_name,
    link = args_list[[link_name]],
    parameters = args_list
  )
}

validate_distribution_families <- function(data) {
  unique_family <- unique(stats::na.omit(data[["family"]]))
  if (length(unique_family) > 1L) {
    cli::cli_abort(c(
      "!" = "Cannot accommodate more than one family per data type right now.",
      x = "You passed the following types: {unique_family}"
    ))
  }

  data
}
