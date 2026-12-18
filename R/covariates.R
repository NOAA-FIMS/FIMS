# Covariates: time series by year that are nodes of the structural equation
# model (SEM) built with add_sem()
#
# add_covariate() writes a covariate's rows into the parameter tibble: its
# values by year (module_name "Covariate", the covariate's name as the
# label), the mean and log_sd of its own variation, and 2 settings that
# initialize_fims() reads with the data: the years to standardize over
# (`standardize` rows) and the SD of a measurement (an `observation_log_sd`
# row, written only by gaussian_fixed_sd(sd = )). read_covariates() reads
# the data when the model is built and standardizes them. With fixed() the
# years with data become constants. With gaussian_fixed_sd() the data are
# compared with the values, using 1 SD or each year's SD from the data's
# uncertainty column. It writes the center and scale of the standardization
# as constant rows and removes the settings, which are not parameters.

#' Add an environmental covariate
#'
#' A covariate is a time series by year, such as sea surface temperature. It
#' is a node, or variable, of the structural equation model (SEM) built with
#' [add_sem()], where paths link it to other covariates and to processes by
#' year. Its values are rows of the parameter tibble, 1 per model year, with
#' `module_name` "Covariate" and the covariate's name as the `label`, so
#' [get_estimates()] reports them.
#'
#' The data are FIMSFrame rows with `type = "covariate"`, the covariate's
#' name in `fleet`, the year in `timing` and the value in `observed`. Its
#' years must be within the years of the other data. A covariate is not a
#' fleet, so it has no fleet module, selectivity or fishing mortality. A year
#' with `observed = -999`, or with no row, is missing. Its value is a random
#' effect, so the SEM estimates it.
#'
#' Rules:
#' 1. The left side of the formula is the covariate's name in the data. It
#'    starts with a letter and has only letters, numbers and `_`. It cannot
#'    be a label or fleet already in the parameter tibble, a partition axis,
#'    or a name FIMS reserves, such as `year` or `scale`. It also cannot be
#'    another covariate's name followed by `_expected_mean`, `_log_sd`,
#'    `_center` or `_scale`, so `SST` and `SST_log_sd` cannot both be
#'    covariates.
#' 2. The right side is 1 random term by year, the covariate's own
#'    variation: `(1 | year)` for independent (iid) values around a mean,
#'    `ar1(1 | year)` for an AR1 process around a mean, or `rw(1 | year)` for
#'    a random walk. Effects of other covariates go in [add_sem()].
#' 3. An AR1 covariate has a path to itself with a lag of 1, the AR1 path of
#'    [add_sem()]. Its row has `module_name` "SEM" and is labeled
#'    `logit_rho`, with the covariate's name in `target_label`, as for an
#'    AR1 process from [add_process()]. So rho is estimated on the logit
#'    scale, and rho = `inv_logit(-1, 1, logit_rho)` is between -1 and 1. It
#'    starts at rho = 0 and is reported as `<name>_logit_rho` by
#'    [get_estimates()]. A prior on it is on the logit scale, such as
#'    `add_priors(parameters, SST_logit_rho ~ normal(0, 1),
#'    module_name = "SEM")`. Its first year has the stationary SD of an AR1
#'    process, given its other parents (the nodes with a path into it). A
#'    random walk has the path fixed at
#'    1, named `<name>_rho`, and its first year is a fixed effect with no
#'    density, as in [add_process()].
#' 4. Its mean is its `expected_mean` row (none for a random walk), and the
#'    log of its SD given its parents is its `log_sd` row. Each has the
#'    covariate's name in `target_label`. The mean starts at 0 and the SD at
#'    1 (log SD 0), the scale of standardized data. Both are estimated.
#' 5. Add each covariate once.
#'
#' Standardization: `standardize = TRUE` subtracts the mean and divides by
#' the SD of the years with data, so the data have mean 0 and SD 1, and path
#' coefficients are on the same scale for every covariate. A vector of years,
#' such as a reference period, uses the mean and SD of the years with data
#' among them. `FALSE` uses the data as they are. [get_estimates()] reports
#' `<name>_center` and `<name>_scale`, the mean and SD used (0 and 1 for
#' `FALSE`), so a value in the units of the data is
#' `center + scale * value`. In a retrospective, each peel standardizes its
#' own data, so path coefficients are on slightly different scales between
#' peels. A `standardize` period that ends before the peeled years keeps the
#' same scale. A peel with fewer than 2 years of data in the period stops.
#'
#' @param parameters The parameter tibble.
#' @param formula `name ~ random term`, such as `SST ~ ar1(1 | year)`.
#' @param family How the data relate to the values, written as 1 of 2
#'   calls, as in dsem:
#'   - `fixed()`: the data are the exact values. Each year with data is a
#'     constant, and only the missing years are estimated.
#'   - `gaussian_fixed_sd()`: each value is measured with normal error of a
#'     known SD, in the units of the data. Every year is estimated, and the
#'     years with data add a normal likelihood, labeled `<name>_covariate`
#'     in the likelihood components. `gaussian_fixed_sd(sd = 0.3)` gives 1
#'     SD for every year: 1 number > 0, or a variable that holds it. With no
#'     `sd`, each year's SD is read from the `uncertainty` column of its
#'     data row, written as `"~dnorm(mean = SST, sd = 0.3)"` with the
#'     covariate's name as the mean. Each year with data then needs its SD.
#'
#'   The SD is given once. [initialize_fims()] stops when the data have SDs
#'   in `uncertainty` and the family is `fixed()` or
#'   `gaussian_fixed_sd(sd = )`.
#'
#'   The family is read as written, so it cannot be a variable that holds
#'   the call. `gaussian_fixed_sd()` takes dsem's arguments in dsem's order,
#'   `link` then `sd`. So `gaussian_fixed_sd(0.02)` gives the link, not the
#'   SD, and is refused. The only link is "identity", the default.
#' @param standardize `TRUE`, `FALSE`, or the years to standardize over.
#' @return The parameter tibble with the covariate's rows added.
#' @references
#' Thorson, J.T., Andrews, A.G., Essington, T.E., and Large, S.I. 2024.
#' Dynamic structural equation models synthesize ecosystem dynamics
#' constrained by ecological mechanisms. Methods in Ecology and Evolution
#' 15(4): 744-755. https://doi.org/10.1111/2041-210X.14289.
#'
#' Thorson, J.T. dsem: Dynamic structural equation models. R package version
#' 3.0.0. https://github.com/James-Thorson-NOAA/dsem.
#' @seealso [add_sem()], [get_sem()]
#' @keywords setup_default_parameters
#' @export
#' @examples
#' \dontrun{
#' # data_big, years 1 to 30, with 2 covariates
#' years <- 1:30
#' data <- data_big |>
#'   dplyr::bind_rows(tibble::tibble(
#'     type = "covariate", fleet = rep(c("SST", "NGAO"), each = 30),
#'     timing = rep(years, 2), observed = c(10 + sin(years / 3), cos(years / 2)),
#'     unit = "index"
#'   )) |>
#'   FIMSFrame()
#' # A covariate with AR1 variation, observed with no error
#' parameters <- setup_default_parameters(data) |>
#'   add_covariate(SST ~ ar1(1 | year), family = fixed())
#' # A covariate measured with an SD of 0.02, standardized over years 1 to 10
#' parameters <- parameters |>
#'   add_covariate(NGAO ~ (1 | year),
#'     family = gaussian_fixed_sd(sd = 0.02), standardize = 1:10
#'   )
#' }
add_covariate <- function(parameters, formula, family = fixed(),
                          standardize = TRUE) {
  # The family is read from its call, as add_priors() reads normal(), so
  # FIMS has no functions named fixed() or gaussian_fixed_sd() that would
  # mask those of other packages, such as stringr::fixed(). The quosure
  # keeps the environment the call was written in, as a formula does, so
  # its sd is found there, even through a function that passes `...` on.
  family_quosure <- rlang::enquo(family)
  parameters <- add_sem_columns(add_process_columns(parameters))
  covariate <- check_covariate(parameters, formula, standardize)
  family <- covariate_family(family_quosure, covariate[["name"]])
  write_covariate(parameters, covariate, family, standardize)
}

# fixed() in the default of add_covariate() is read as a call and never run.
utils::globalVariables("fixed")

#' Read the family of a covariate from its call
#'
#' @param family_quosure The `family` argument of add_covariate() as a
#'   quosure: its call, not evaluated, and the environment it was written
#'   in, where the `sd` of gaussian_fixed_sd() is evaluated.
#' @param name The covariate's name.
#' @return A list with the `family`, "Fixed" or "GaussianFixedSD", and the
#'   `sd` of gaussian_fixed_sd(), NULL when each year's SD is read from the
#'   data.
#' @noRd
covariate_family <- function(family_quosure, name) {
  family_call <- rlang::quo_get_expr(family_quosure)
  family_name <- if (rlang::is_call(family_call)) rlang::call_name(family_call)
  # The arguments of each family in dsem 3.0.0, so code written for dsem
  # carries over unchanged.
  family_functions <- list(
    fixed = function() NULL,
    gaussian_fixed_sd = function(link, sd) NULL
  )
  if (!isTRUE(family_name %in% names(family_functions))) {
    cli::cli_abort(c(
      "x" = "The family of {.val {name}} is {.code {deparse(family_call)}}.",
      "i" = "Write 1 of the 2 families in the call to {.fn add_covariate}:
      {.code family = fixed()} or
      {.code family = gaussian_fixed_sd(sd = 0.02)}, with the SD of a
      measurement in the units of the data. Or use
      {.code gaussian_fixed_sd()} to read each year's SD from
      {.var uncertainty}."
    ))
  }
  # Match the arguments as R would, so gaussian_fixed_sd("identity", 0.1)
  # works as in dsem. The family is read, not run, so a package name, as in
  # dsem::fixed(), changes nothing.
  family_arguments <- as.list(
    match.call(family_functions[[family_name]], family_call)
  )[-1]
  if (family_name == "fixed") {
    return(list(family = "Fixed"))
  }
  link <- family_arguments[["link"]]
  if (is.numeric(link)) {
    # As in dsem, the first argument is the link, so gaussian_fixed_sd(0.02)
    # gives a link, not an SD.
    cli::cli_abort(c(
      "x" = "{.code {deparse(family_call)}}, the family of {.val {name}},
      gives {.val {link}} as its link.",
      "i" = "As in dsem, the first argument of {.fn gaussian_fixed_sd} is
      {.arg link}. Give the SD by name, in the units of the data, as
      {.code gaussian_fixed_sd(sd = 0.02)}, or leave {.arg sd} out to read
      the SD of each year from the {.var uncertainty} column of the data."
    ))
  }
  # As in dsem, a link that is not text is read by the name it is written
  # with, so identity and "identity" are the same link.
  link_name <- if (is.character(link)) link else deparse(link)
  if (!is.null(link) && !identical(link_name, "identity")) {
    cli::cli_abort(c(
      "x" = "The family of {.val {name}} has the link {.val {link_name}}.",
      "i" = "FIMS has only the identity link, the default. Leave {.arg link}
      out, as in {.code gaussian_fixed_sd(sd = 0.02)}."
    ))
  }
  # With no sd, each year's SD is read from the uncertainty column of its
  # data row when the model is built (read_covariate()).
  if (!"sd" %in% names(family_arguments)) {
    return(list(family = "GaussianFixedSD", sd = NULL))
  }
  # The sd may name a variable from where the call was written.
  sd <- eval(family_arguments[["sd"]], rlang::quo_get_env(family_quosure))
  # The SD is written as its log, which is finite only above 0.
  if (!is_single_number(sd) || sd <= 0) {
    cli::cli_abort(c(
      "x" = "The measurement SD of {.val {name}} is
      {.code {deparse(family_arguments[['sd']])}}.",
      "i" = "The SD must be 1 number > 0, in the units of the data.",
      "i" = "Give it as {.code gaussian_fixed_sd(sd = 0.02)}."
    ))
  }
  list(family = "GaussianFixedSD", sd = sd)
}

#' Check a covariate request
#'
#' @inheritParams add_covariate
#' @return A list with the covariate's `name` and the `structure` of its
#'   random term ("iid", "ar1" or "rw").
#' @noRd
check_covariate <- function(parameters, formula, standardize) {
  if (!inherits(formula, "formula") || length(formula) != 3 ||
    !is.name(formula[[2]])) {
    cli::cli_abort(c(
      "x" = "{.arg formula} is {.code {deparse(formula)}}, not
      {.code name ~ random term}.",
      "i" = "Write it as {.code SST ~ ar1(1 | year)}, with the covariate's
      name on the left."
    ))
  }
  name <- as.character(formula[[2]])
  if (!is_random_term(formula[[3]])) {
    cli::cli_abort(c(
      "x" = "The right side of the formula for {.val {name}},
      {.code {deparse(formula[[3]])}}, is not 1 random term by year.",
      "i" = "Use {.code (1 | year)}, {.code ar1(1 | year)} or
      {.code rw(1 | year)}.",
      "i" = "Effects of other covariates or processes are paths, added with
      {.fn add_sem}."
    ))
  }
  random <- parse_random_term(formula[[3]])
  if (random[["grouping"]] != "year") {
    cli::cli_abort(c(
      "x" = "The random term of {.val {name}} groups by
      {.val {random[['grouping']]}}.",
      "i" = "A covariate has 1 value per year, so its random term groups by
      {.val year}."
    ))
  }
  check_covariate_name(parameters, name, random[["structure"]])
  years <- all_years(parameters)
  is_flag <- isTRUE(standardize) || isFALSE(standardize)
  is_years <- is.numeric(standardize) && length(standardize) > 0 &&
    all(standardize %in% years)
  if (!is_flag && !is_years) {
    cli::cli_abort(c(
      "x" = "{.arg standardize} for {.val {name}} is
      {.val {standardize}}.",
      "i" = "Use {.val {TRUE}}, {.val {FALSE}}, or model years to
      standardize over, from {.val {min(years)}} to {.val {max(years)}}."
    ))
  }
  list(name = name, structure = random[["structure"]])
}

#' Stop for a covariate name that is not valid or is already used
#'
#' The name is a label in the tibble and a node of the SEM, so it cannot be
#' a label or fleet already in the model. It is also a variable that a
#' formula could name, so it cannot be a name FIMS reserves, such as `year`,
#' or a partition axis.
#'
#' @param structure The structure of the covariate's random term ("iid",
#'   "ar1" or "rw").
#' @noRd
check_covariate_name <- function(parameters, name, structure) {
  if (!grepl("^[A-Za-z][A-Za-z0-9_]*$", name)) {
    cli::cli_abort(c(
      "x" = "The covariate name {.val {name}} is not valid.",
      "i" = "A covariate name starts with a letter and has only letters,
      numbers and {.val _}, as it is a label and a node of the SEM."
    ))
  }
  # Labels the code finds rows by: a covariate's own rows and settings
  # (read_covariates()) and a process's rows (sem_node_table()).
  row_labels <- c(
    "expected_mean", "standardize", "observation_log_sd", "center", "scale",
    "logit_rho", "deviation"
  )
  if (name %in% c(
    partition_reserved_names, partition_axes(parameters), row_labels
  )) {
    cli::cli_abort(c(
      "x" = "The covariate name {.val {name}} is a name FIMS reserves or a
      partition axis.",
      "i" = "Give the covariate another name, in the data and in
      {.fn add_covariate}."
    ))
  }
  # A covariate's own rows have flat names such as SST_log_sd, which another
  # covariate's values cannot share.
  own_names <- function(names) {
    suffixes <- c("_expected_mean", "_log_sd", "_center", "_scale")
    as.vector(outer(names, suffixes, paste0))
  }
  covariates <- covariate_names(parameters)
  if (name %in% own_names(covariates) || any(covariates %in% own_names(name))) {
    cli::cli_abort(c(
      "x" = "The covariate name {.val {name}} and another covariate's name
      differ only by an ending {.val _expected_mean}, {.val _log_sd},
      {.val _center} or {.val _scale}, as {.val SST} and {.val SST_log_sd}
      do.",
      "i" = "These endings name a covariate's own rows. Give the covariate
      another name, in the data and in {.fn add_covariate}."
    ))
  }
  # The covariate's path to itself (write_covariate()) cannot share the name
  # of another path, which would be read as the same parameter.
  path_name <- switch(structure,
    ar1 = paste0(name, "_logit_rho"),
    rw = paste0(name, "_rho")
  )
  if (!is.null(path_name) &&
    path_name %in% sem_path_name(parameters[is_sem_path(parameters), ])) {
    cli::cli_abort(c(
      "x" = "{.val {path_name}} is already the name of an SEM path.",
      "i" = "The path of the covariate {.val {name}} to itself would have this
      name. Give the covariate another name, in the data and in
      {.fn add_covariate}.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  if (name %in% c(parameters[["label"]], parameters[["fleet"]])) {
    cli::cli_abort(c(
      "x" = "{.val {name}} is already a covariate, label or fleet in the
      parameter tibble.",
      "i" = "Add each covariate once. A covariate needs its own name, as it
      is a label and a node of the SEM.",
      "i" = "List the names with {.code dplyr::distinct(parameters, fleet,
      label)}."
    ))
  }
  invisible(name)
}

#' Write a checked covariate's rows
#' @noRd
write_covariate <- function(parameters, covariate, family, standardize) {
  name <- covariate[["name"]]
  is_random_walk <- covariate[["structure"]] == "rw"
  years <- all_years(parameters)
  values <- tibble::tibble(
    module_name = "Covariate", module_type = family[["family"]],
    label = name, timing = years, value = 0,
    estimation_type = "random_effects", distribution_type = "sem",
    distribution = "Dnorm",
    re_structure = if (is_random_walk) "rw" else NA_character_
  )
  # A random walk's first year is a fixed effect with no density, as for a
  # process (add_process()).
  if (is_random_walk) {
    values[["estimation_type"]][1] <- "fixed_effects"
  }
  own <- tibble::tibble(
    module_name = "Covariate", module_type = family[["family"]],
    label = c(if (!is_random_walk) "expected_mean", "log_sd"),
    target_label = name, value = 0, estimation_type = "fixed_effects",
    distribution_type = "sem", distribution = "Dnorm"
  )
  window <- if (isTRUE(standardize)) {
    years
  } else if (isFALSE(standardize)) {
    numeric(0)
  } else {
    sort(unique(standardize))
  }
  # Settings for read_covariates(), which are not parameters.
  settings <- tibble::tibble(
    module_name = "Covariate", module_type = family[["family"]],
    label = "standardize", target_label = name, timing = window, value = 1,
    estimation_type = "constant"
  )
  if (!is.null(family[["sd"]])) {
    settings <- dplyr::bind_rows(settings, tibble::tibble(
      module_name = "Covariate", module_type = family[["family"]],
      label = "observation_log_sd", target_label = name,
      value = log(family[["sd"]]), estimation_type = "constant"
    ))
  }
  # rho is estimated as logit_rho, as in an AR1 process (add_process()), so
  # it stays between -1 and 1. It starts at rho = 0. A random walk's rho of
  # 1 is on the bound, so its path is fixed at 1 on the scale of P.
  paths <- switch(covariate[["structure"]],
    ar1 = sem_path_rows(
      name, name, 1, "logit_rho", logit(-1, 1, 0), "fixed_effects"
    ) |>
      dplyr::mutate(target_label = name),
    rw = sem_path_rows(name, name, 1, paste0(name, "_rho"), 1, "constant"),
    NULL
  )
  dplyr::bind_rows(parameters, values, own, settings, paths)
}

#' The names of the covariates in a parameter tibble
#' @noRd
covariate_names <- function(parameters) {
  parameters <- add_process_columns(parameters)
  unique(parameters[["label"]][
    parameters[["module_name"]] %in% "Covariate" &
      is.na(parameters[["target_label"]])
  ])
}

#' Read the covariates' data into the parameter tibble
#'
#' Run by initialize_fims() before the model is built. Each covariate's data
#' are standardized over its `standardize` years. With fixed(), the years
#' with data become constants at the data. With gaussian_fixed_sd(), they
#' start at the data, and the data are a data set with a normal density.
#' The setting rows are removed.
#'
#' @inheritParams initialize_fims
#' @return A list with the `parameters` and the covariates' data sets
#'   (`likelihoods`), in the form of initialize_likelihoods(), each with
#'   the `center` and `scale` of its standardization too.
#' @noRd
read_covariates <- function(parameters, data) {
  data_rows <- dplyr::filter(get_data(data), .data[["type"]] == "covariate")
  names <- covariate_names(parameters)
  if (length(names) == 0 && nrow(data_rows) == 0) {
    return(list(parameters = parameters, likelihoods = list()))
  }
  parameters <- add_process_columns(parameters)
  # Stop for data of any other covariate, which would otherwise be dropped
  # with no message.
  unused <- setdiff(unique(data_rows[["fleet"]]), names)
  if (length(unused) > 0) {
    cli::cli_abort(c(
      "x" = "The data have covariate{?s} {.val {unused}}, which
      {?is/are} not in {.var parameters}.",
      "i" = "Add each with {.fn add_covariate}, or remove its rows from the
      data.",
      "i" = "List the covariates in the data with
      {.code dplyr::distinct(dplyr::filter(get_data(data), type ==
      \"covariate\"), fleet)}."
    ))
  }
  years <- get_start_year(data):get_end_year(data)
  likelihoods <- list()
  for (name in names) {
    covariate <- read_covariate(parameters, data_rows, name, years)
    parameters <- covariate[["parameters"]]
    likelihoods[[paste0(name, "_covariate")]] <- covariate[["likelihood"]]
  }
  is_setting <- parameters[["module_name"]] %in% "Covariate" &
    parameters[["label"]] %in% c("standardize", "observation_log_sd")
  list(
    parameters = dplyr::filter(parameters, !is_setting),
    likelihoods = likelihoods
  )
}

#' Read 1 covariate's data
#'
#' @param data_rows The covariate rows of the data.
#' @param name The covariate's name.
#' @param years The model years.
#' @return A list with the `parameters` and the covariate's data set
#'   (`likelihood`), NULL for fixed().
#' @noRd
read_covariate <- function(parameters, data_rows, name, years) {
  rows <- dplyr::filter(data_rows, .data[["fleet"]] == name)
  if (nrow(rows) == 0) {
    cli::cli_abort(c(
      "x" = "The covariate {.val {name}} has no data.",
      "i" = "Give its values as data rows with {.code type = \"covariate\"},
      {.code fleet = \"{name}\"}, the year in {.var timing} and the value in
      {.var observed}, with {.val {-999}} for a missing year."
    ))
  }
  observed <- rows[["observed"]][match(years, rows[["timing"]])]
  observed[observed %in% -999] <- NA
  is_own <- parameters[["module_name"]] %in% "Covariate" &
    parameters[["target_label"]] %in% name
  window <- parameters[["timing"]][is_own & parameters[["label"]] == "standardize"]
  center <- 0
  scale <- 1
  if (length(window) > 0) {
    window_values <- observed[years %in% window & !is.na(observed)]
    if (length(window_values) < 2) {
      cli::cli_abort(c(
        "x" = "The covariate {.val {name}} has
        {.val {length(window_values)}} year{?s} with data in its
        standardization years.",
        "i" = "Standardizing needs at least 2 years with data.",
        "i" = "Give other years in {.arg standardize}, or
        {.code standardize = FALSE}, in {.fn add_covariate}."
      ))
    }
    if (stats::sd(window_values) == 0) {
      cli::cli_abort(c(
        "x" = "The covariate {.val {name}} has the same value in every
        standardization year with data.",
        "i" = "Standardizing divides by their SD, so it needs an SD > 0.",
        "i" = "Give other years in {.arg standardize}, or
        {.code standardize = FALSE}, in {.fn add_covariate}."
      ))
    }
    center <- mean(window_values)
    scale <- stats::sd(window_values)
  }
  standardized <- (observed - center) / scale
  is_value <- parameters[["module_name"]] %in% "Covariate" &
    parameters[["label"]] %in% name & is.na(parameters[["target_label"]])
  value_rows <- which(is_value)
  data_value <- standardized[match(parameters[["timing"]][value_rows], years)]
  has_data <- !is.na(data_value)
  parameters[["value"]][value_rows[has_data]] <- data_value[has_data]
  family <- unique(parameters[["module_type"]][value_rows])
  # gaussian_fixed_sd(sd = ) writes an observation_log_sd row. With no sd,
  # each year's SD comes from the uncertainty column of its data row.
  observation_log_sd <- parameters[["value"]][
    is_own & parameters[["label"]] == "observation_log_sd"
  ]
  given_sd <- covariate_uncertainty_sd(rows)[match(years, rows[["timing"]])]
  check_covariate_sd(name, family, observation_log_sd, given_sd, observed, years)
  likelihood <- NULL
  if (family == "Fixed") {
    parameters[["estimation_type"]][value_rows[has_data]] <- "constant"
  } else {
    # Years with no data are not scored or drawn, so 1 is a placeholder for
    # their SD.
    log_sd <- if (length(observation_log_sd) == 1) {
      observation_log_sd
    } else {
      log(dplyr::coalesce(given_sd, 1))
    }
    # The measurement SD is in the units of the data, so standardizing
    # divides it by the scale too.
    likelihood <- list(
      name = paste0(name, "_covariate"), fleet = name,
      data_type = "covariate", family = "dnorm",
      link = paste("Covariate", name, sep = "."), observed = standardized,
      parameters = list(log_sd = log_sd - log(scale)),
      nll_label = paste0(name, "_covariate"), center = center, scale = scale
    )
  }
  # The center and scale are reported with the estimates, so the values can
  # be put back in the units of the data.
  parameters <- dplyr::bind_rows(parameters, tibble::tibble(
    module_name = "Covariate", module_type = family,
    label = c("center", "scale"), target_label = name,
    value = c(center, scale), estimation_type = "constant"
  ))
  list(parameters = parameters, likelihood = likelihood)
}

#' The SD of each covariate data row from its uncertainty column
#'
#' FIMSFrame() has checked each formula (validate_covariate_uncertainty()).
#'
#' @param rows The data rows of 1 covariate.
#' @return 1 SD per row in the units of the data, NA for a row with no
#'   uncertainty.
#' @noRd
covariate_uncertainty_sd <- function(rows) {
  sd <- rep(NA_real_, nrow(rows))
  if (!"uncertainty" %in% names(rows)) {
    return(sd)
  }
  has_sd <- !is.na(rows[["uncertainty"]])
  if (any(has_sd)) {
    sd[has_sd] <- unlist(
      parse_data_distribution(rows[["uncertainty"]][has_sd])[["sd"]]
    )
  }
  sd
}

#' Stop when a covariate's family and the SDs in its data disagree
#'
#' The SD of a measurement is given once: by the family, or by the
#' uncertainty column of the data, read only with gaussian_fixed_sd() and no
#' sd. fixed() takes the data as exact, so it reads no SD.
#'
#' @param name The covariate's name.
#' @param family "Fixed" or "GaussianFixedSD".
#' @param observation_log_sd The log SD from gaussian_fixed_sd(sd = ), or
#'   none.
#' @param given_sd The SD from the uncertainty column in each model year, NA
#'   where none is given.
#' @param observed The data in each model year, NA where missing.
#' @param years The model years.
#' @noRd
check_covariate_sd <- function(name, family, observation_log_sd, given_sd,
                               observed, years) {
  has_given_sd <- any(!is.na(given_sd))
  if (family == "Fixed" && has_given_sd) {
    cli::cli_abort(c(
      "x" = "The data of {.val {name}} have SDs in {.var uncertainty}, but
      its family, {.code fixed()}, takes the data as exact.",
      "i" = "To use the SDs, give {.code family = gaussian_fixed_sd()},
      with no {.arg sd}, in {.fn add_covariate}.",
      "i" = "To take the data as exact, set {.var uncertainty} to
      {.val {NA}} in the rows of {.val {name}}."
    ))
  }
  if (family != "GaussianFixedSD") {
    return(invisible(TRUE))
  }
  if (length(observation_log_sd) == 1 && has_given_sd) {
    cli::cli_abort(c(
      "x" = "{.val {name}} has an SD in {.code gaussian_fixed_sd(sd = )} and
      SDs in {.var uncertainty} in its data.",
      "i" = "Give the SD once. Leave {.arg sd} out to use the SD of each
      year, or set {.var uncertainty} to {.val {NA}} in the rows of
      {.val {name}} to use 1 SD for every year."
    ))
  }
  no_sd_years <- years[!is.na(observed) & is.na(given_sd)]
  if (length(observation_log_sd) == 0 && length(no_sd_years) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {name}} has data but no SD in {.var uncertainty} in
      {cli::qty(length(no_sd_years))}year{?s} {.val {no_sd_years}}.",
      "i" = "With {.code gaussian_fixed_sd()} and no {.arg sd}, each year
      with data needs its SD, such as
      {.code \"~dnorm(mean = {name}, sd = 0.3)\"} in {.var uncertainty}.",
      "i" = "Or give 1 SD for every year, as
      {.code gaussian_fixed_sd(sd = 0.3)}."
    ))
  }
  invisible(TRUE)
}

#' Stop for covariate data the model cannot read
#'
#' FIMSFrame() takes the model years from the other data, so a covariate
#' year outside them would be dropped with no message.
#'
#' @param data The data given to FIMSFrame().
#' @param fleets The fleet names.
#' @param years The model years.
#' @noRd
validate_covariate_data <- function(data, fleets, years) {
  rows <- dplyr::filter(data, .data[["type"]] %in% "covariate")
  if (nrow(rows) == 0) {
    return(invisible(TRUE))
  }
  shared <- intersect(unique(rows[["fleet"]]), fleets)
  if (length(shared) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {shared}} {?is/are} both a fleet and a covariate.",
      "i" = "Give the covariate a name no fleet has.",
      "i" = "Count the rows with {.code dplyr::count(data, fleet, type)}."
    ))
  }
  is_outside <- is.na(rows[["timing"]]) | !rows[["timing"]] %in% years
  if (any(is_outside)) {
    outside_names <- unique(rows[["fleet"]][is_outside])
    cli::cli_abort(c(
      "x" = "{cli::qty(length(outside_names))}Covariate{?s}
      {.val {outside_names}} {?has/have} rows with
      {.var timing} {.val {unique(rows[['timing']][is_outside])}}, outside
      the model years.",
      "i" = "Covariate rows need a year in {.var timing} from
      {.val {min(years)}} to {.val {max(years)}}, the years of the other
      data.",
      "i" = "Find the rows with {.code dplyr::filter(data, type ==
      \"covariate\")}."
    ))
  }
  repeated <- rows[duplicated(rows[c("fleet", "timing")]), ]
  if (nrow(repeated) > 0) {
    repeated_names <- unique(repeated[["fleet"]])
    repeated_years <- unique(repeated[["timing"]])
    cli::cli_abort(c(
      "x" = "{cli::qty(length(repeated_names))}Covariate{?s}
      {.val {repeated_names}} {?has/have} more than 1
      row in {cli::qty(length(repeated_years))}year{?s} {.val {repeated_years}}.",
      "i" = "Give each covariate 1 row per year.",
      "i" = "Count the rows with {.code dplyr::count(dplyr::filter(data,
      type == \"covariate\"), fleet, timing)}."
    ))
  }
  validate_covariate_uncertainty(rows)
  invisible(TRUE)
}

#' Stop for a covariate SD in the uncertainty column the model cannot read
#'
#' A covariate row's uncertainty, when given, is the normal density of its
#' measurement, with the covariate's name as the mean and the SD in the units
#' of the data, such as "~dnorm(mean = SST, sd = 0.3)".
#' add_covariate(family = gaussian_fixed_sd()) reads it (read_covariate()).
#'
#' @param rows The covariate rows of the data.
#' @noRd
validate_covariate_uncertainty <- function(rows) {
  if (!"uncertainty" %in% names(rows)) {
    return(invisible(TRUE))
  }
  rows <- rows[!is.na(rows[["uncertainty"]]), ]
  if (nrow(rows) == 0) {
    return(invisible(TRUE))
  }
  example <- paste0("\"~dnorm(mean = ", rows[["fleet"]][1], ", sd = 0.3)\"")
  # Each row is parsed on its own, so 1 formula the parser cannot read does
  # not mark the other rows as invalid. An SD that is not a number, such as
  # 1/3, also gives FALSE rather than an R error.
  is_valid <- is.character(rows[["uncertainty"]]) & vapply(
    seq_len(nrow(rows)),
    function(row) {
      tryCatch(
        {
          uncertainty <- parse_data_distribution(rows[["uncertainty"]][row])
          sd <- as.numeric(unlist(uncertainty[["sd"]]))
          isTRUE(uncertainty[["family"]] == "dnorm") &&
            isTRUE(uncertainty[["link"]] == rows[["fleet"]][row]) &&
            length(sd) == 1 && is.finite(sd) && sd > 0
        },
        error = function(e) FALSE,
        warning = function(w) FALSE
      )
    },
    logical(1)
  )
  if (!all(is_valid)) {
    invalid <- rows[!is_valid, ]
    cli::cli_abort(c(
      "x" = "{nrow(invalid)} covariate row{?s} {?has/have} an
      {.var uncertainty} FIMS cannot read, such as
      {.val {as.character(invalid[['uncertainty']][1])}} for
      {.val {invalid[['fleet']][1]}} in year {.val {invalid[['timing']][1]}}.",
      "i" = "The uncertainty of a covariate is the normal density of its
      measurement, with the covariate's name as the mean and an SD > 0 in
      the units of the data, such as {.code {example}}.",
      "i" = "Use {.val {NA}} for a covariate row with no SD.",
      "i" = "Find the rows with {.code dplyr::filter(data, type ==
      \"covariate\", !is.na(uncertainty))}."
    ))
  }
  invisible(TRUE)
}
