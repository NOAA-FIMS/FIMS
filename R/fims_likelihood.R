#' Run Likelihood Profile for a FIMS Model
#'
#' @title Run Likelihood Profile
#'
#' @description
#' Conducts likelihood profile analysis for a FIMS model by fixing a specified
#' parameter at a range of values and re-optimizing all other parameters. This
#' diagnostic tool helps assess parameter uncertainty, identifiability, and
#' potential local minima in the likelihood surface.
#'
#' @details
#' Likelihood profiling involves systematically varying a parameter of interest
#' across a range of values while optimizing all other parameters. At each fixed
#' value, the negative log-likelihood is recorded, creating a profile of the
#' likelihood surface. This reveals whether the parameter is well-estimated
#' (sharp, parabolic profile) or poorly identified (flat profile), and can
#' identify multiple modes or asymmetric confidence regions.
#'
#' The function profiles over values specified relative to the estimated value
#' from the base model. For example, with `min = -2` and `max = 2`, the profile
#' spans from 2 units below to 2 units above the estimated value. The profiled
#' values are evenly spaced on the parameter scale (not log scale).
#'
#' Models are run in parallel for computational efficiency. Use `module_name`
#' when the same parameter label exists in more than 1 module. Parameters with
#' more than 1 row in a module can be selected with `at`.
#'
#' @param model A FIMSFit object returned by [FIMS::fit_fims()]. Used to extract
#'   the estimated value of the parameter being profiled.
#' @param parameters A FIMS parameters object created by
#'   [setup_default_parameters()], containing the model configuration
#'   and initial parameter values,
#' @param data A data frame, tibble, or FIMSFrame object containing the model
#'   data. This should include all data types required by FIMS.
#' @param module_name A character string specifying the module containing the
#'   parameter to profile, as in the `module_name` column of `parameters`.
#'   Default is `NULL`. Required when the parameter label exists in more than 1
#'   module, e.g., `"Maturity"` or `"Selectivity"` for `inflection_point`.
#' @param parameter_name A character string specifying the parameter to profile.
#'   Default is `"R0"`. Must match a label shown by [get_estimates()],
#'   e.g., `"log_q_sd"` for the sd of a process on `log(q)`.
#'   Common options include `"R0"`, `"sd"`, `"steepness"`,
#'   or selectivity parameters.
#' @param n_cores An integer specifying the number of CPU cores to use for
#'   parallel processing. If `NULL` (default), uses `parallel::detectCores() - 1`.
#'   Set to 1 for sequential processing. Must be a positive integer
#' @param min A numeric value specifying the minimum offset from the estimated
#'   parameter value. Default is `-2`. The profile range starts at
#'   `estimated_value + min`, on the scale the model estimates the parameter,
#'   such as log R0 for `"R0"`. So the profile of R0 runs from
#'   `exp(log(R0) - 2)` to `exp(log(R0) + 2)` by default.
#' @param max A numeric value specifying the maximum offset from the estimated
#'   parameter value. Default is `2`. The profile range ends at
#'   `estimated_value + max`. Must be greater than `min`
#' @param length An integer specifying the number of points in the likelihood
#'   profile. Default is `5`. Use an odd number to include the estimated value.
#'   Must be a positive integer. Values above 50 will generate a warning
#'
#' @param at A named list of single index values from the parameters table,
#'   for example `list(fleet = "survey1")` or `list(timing = 5, age = 2)`.
#'   Use fleet, timing, age, length or a partition axis. The selected
#'   label, module and indices must identify one row.
#'
#' @return
#' A list with two named elements:
#' * `vec` - Numeric vector of parameter values used in the profile
#' * `estimates` - Data frame containing model estimates for each profiled value,
#'   with the following key columns:
#'   * `label` - Type of estimate (e.g., "spawning_biomass", "recruitment")
#'   * `year` - Calendar year for the estimate
#'   * `age` - Age from the data (if applicable)
#'   * `estimated` - Point estimate value
#'   * `uncertainty` - Standard error of the estimate
#'   * `lpdf` - Log probability density (negative log-likelihood component)
#'   * `value_{parameter_name}` - The fixed parameter value for this profile point
#'
#' @references
#' Venzon, D.J. and Moolgavkar, S.H. 1988. A method for computing
#' profile-likelihood-based confidence intervals. Applied Statistics 37: 87-94.
#'
#' Maunder, M.N. and Punt, A.E. 2013. A review of integrated analysis in
#' fisheries stock assessment. Fisheries Research 142: 61-74.
#'
#' @seealso
#' * [plot_likelihood()] for visualizing likelihood profiles
#' * [fit_fims()] for fitting FIMS models
#' * [setup_default_parameters()] for creating parameter objects
#'
#' @family diagnostic_functions
#'
#' @export
#'
#' @keywords diagnostics
#'
#' @examples
#' \dontrun{
#' library(FIMS)
#'
#' # Use built-in dataset from FIMS
#' data("data_big")
#' data_4_model <- FIMSFrame(data_big)
#'
#' # Create a parameters object
#' parameters <- setup_default_parameters(data = data_4_model)
#'
#' # Run the base model with optimization
#' base_model <- parameters |>
#'   initialize_fims(data = data_4_model) |>
#'   fit_fims(optimize = TRUE)
#'
#' # Run likelihood profile for R0
#' like_fit <- run_fims_likelihood(
#'   model = base_model,
#'   parameters = parameters,
#'   data = data_big,
#'   parameter_name = "R0",
#'   n_cores = 3,
#'   min = -1,
#'   max = 1,
#'   length = 21
#' )
#'
#' # View the profiled parameter values
#' like_fit$vec
#'
#' # View structure of estimates
#' head(like_fit$estimates)
#' }
#'
run_fims_likelihood <- function(
  model,
  parameters,
  data,
  module_name = NULL,
  parameter_name = "R0",
  n_cores = NULL,
  min = -2,
  max = 2,
  length = 5,
  at = list()
  # TODO: check inputs to make sure they make sense
) {
  # checking inputs
  if (length < 1 | as.integer(length) != length) {
    cli::cli_abort("Input length should be a positive integer ")
  }

  if (length > 50) {
    cli::cli_warn("Input length is {length}, are you sure you want it so large?")
  }

  if (min >= max) {
    cli::cli_abort("Input min should be less than max.")
  }

  if (!inherits(model, "FIMSFit")) {
    cli::cli_abort("Input model needs to be a FIMSFit object.")
  }
  # calculate vector
  values <- seq(min, max, length = length)

  if (!0 %in% values) {
    cli::cli_warn("Inputs min and max don't span 0. Are you sure this is right?")
  }

  if (!is.null(module_name)) {
    module_names <- parameters |>
      dplyr::pull(.data[["module_name"]]) |>
      unique()
    if (!module_name %in% module_names) {
      cli::cli_abort(c(
        "x" = "{.arg module_name} {.val {module_name}} not found in
        {.arg parameters}.",
        "i" = "Module names in {.arg parameters}: {.val {module_names}}."
      ))
    }
  }

  # Match the label get_estimates() shows, so the sd of a process on log(q)
  # is "log_q_sd" and a prior's own rows are not matched.
  # `module_name == NULL` has length 0, which filter() rejects. `%in%` gives
  # FALSE for each row, so `is.null(module_name) |` keeps every module.
  labels <- flat_label(add_process_columns(parameters))
  in_module <- is.null(module_name) | parameters[["module_name"]] %in% module_name
  row <- which(
    labels %in% parameter_name & in_module & profile_indices(parameters, at)
  )

  if (length(row) == 0) {
    available_labels <- unique(labels[in_module])
    where <- if (is.null(module_name)) "" else paste0(" in ", module_name)
    cli::cli_abort(c(
      "x" = "{.arg parameter_name} {.val {parameter_name}} did not match any
      rows in {.arg parameters}.",
      "i" = "Labels{where}: {.val {available_labels}}."
    ))
  }

  if (length(row) > 1) {
    if (is.null(module_name)) {
      cli::cli_abort("Input parameter_name matched too many rows in parameter tibble: {length(row)}. Try adding a module_name.")
    }
    cli::cli_abort(
      "{length(row)} parameters in module {.val {module_name}} have
      label {.val {parameter_name}} (for example, 1 per fleet or year);
      use {.arg at} to select one of them."
    )
  }

  # NOTE: input and estimated value are slightly different (even though its
  # fixed) input = 13.8155, estimated = 13.857
  estimates <- FIMS::get_estimates(model) |>
    dplyr::rename(timing = "year")
  selected <- profile_indices(estimates, at, axes = partition_axes(parameters))
  init <- estimates[selected, , drop = FALSE] |>
    dplyr::filter(
      .data[["label"]] == .env$parameter_name,
      is.null(.env$module_name) |
        .data[["module_name"]] %in% .env$module_name
    ) |>
    dplyr::pull(.data[["estimated"]])
  if (length(init) != 1) {
    cli::cli_abort(
      "Found {length(init)} estimates of {.val {parameter_name}} in the model;
      expected 1."
    )
  }

  # The offsets are on the scale the model estimates the parameter, so a
  # profile of a value above 0, such as R0, stays above 0. The rules are read
  # from the row's own label, because a process's sd row is labeled "sd"
  # there, not "log_q_sd".
  rules <- parameter_rules(parameters[row, , drop = FALSE])
  lower <- bound_value(parameters, row, rules[["lower"]][[1]])
  upper <- bound_value(parameters, row, rules[["upper"]][[1]])
  transformation <- rules[["transformation"]]
  vec <- to_natural_scale(
    to_working_scale(init, transformation, lower, upper) + values,
    transformation, lower, upper
  )
  # report the values
  cli::cli_alert_info(
    "parameter values being profiles over: {paste(vec, collapse = ', ')}"
  )

  # Set number of cores to use
  if (is.null(n_cores)) {
    n_cores_to_use <- parallel::detectCores() - 1
  } else {
    # Validate n_cores before conversion
    if (!is.numeric(n_cores) || n_cores %% 1 != 0 || n_cores <= 0) {
      cli::cli_abort("n_cores must be a positive integer. Input was {n_cores}")
    }
    n_cores_to_use <- as.integer(n_cores)
  }
  # Not dplyr::case_when(), which evaluates every right-hand side and so
  # would call all 3 future::plan() lines.
  if (n_cores_to_use == 1) {
    future::plan(future::sequential)
  } else if (Sys.info()[["sysname"]] == "Windows") {
    future::plan(future::multisession, workers = n_cores_to_use)
  } else {
    future::plan(future::multicore, workers = n_cores_to_use)
  }

  if (n_cores_to_use == 1) {
    cli::cli_alert_info("...Running sequentially on a single core")
  } else {
    cli::cli_alert_info("...Running in parallel on {n_cores_to_use} cores")
  }

  # Ensure cleanup happens
  on.exit(future::plan(future::sequential), add = TRUE)

  # run FIMS in parallel for each of the likelihood profile values
  estimates_list <- furrr::future_map(
    .x = vec,
    .f = function(value, parameter_name, module_name, parameters, data, at) {
      # Run the model
      fit <- run_modified_pars_fims(
        new_value = value,
        parameter_name = parameter_name,
        module_name = module_name,
        parameters = parameters,
        data = data,
        at = at
      )
      # Extract estimates immediately while still in worker
      FIMS::get_estimates(fit)
    },
    parameter_name = parameter_name,
    module_name = module_name,
    parameters = parameters,
    data = data,
    at = at,
    .options = furrr::furrr_options(seed = TRUE, globals = TRUE)
  )

  # adding the fixed parameter value to the estimates tibble for each of the models
  for (i in seq_along(estimates_list)) {
    # create a new column name based on the profile parameter
    # this could be extended to profile over multiple dimensions parameters
    column_name <- paste0("value_", parameter_name)
    estimates_list[[i]][[column_name]] <- vec[i]
  }
  # combine the separate tibbles in the list into one longer tibble
  estimates_df <- do.call(rbind, estimates_list)

  return(list("vec" = vec, "estimates" = estimates_df))
}

# Match index values on both the input parameters and the fitted estimates.
profile_indices <- function(data, at, axes = partition_axes(data)) {
  indices <- c("fleet", "timing", "age", "length", axes)
  if (!is.list(at) || (length(at) > 0 && !rlang::is_named(at)) ||
    anyDuplicated(names(at)) || !all(names(at) %in% indices)) {
    cli::cli_abort("{.arg at} must be a named list with distinct indices from {.val {indices}}.")
  }
  matches <- rep(TRUE, nrow(data))
  for (index in names(at)) {
    value <- at[[index]]
    if (!is.atomic(value) || length(value) != 1L || !is.null(dim(value))) {
      cli::cli_abort("Give one value for {.val {index}} in {.arg at}.")
    }
    if (!index %in% names(data)) {
      cli::cli_abort("The table has no index named {.val {index}}.")
    }
    matches <- matches & data[[index]] %in% value
  }
  matches
}
