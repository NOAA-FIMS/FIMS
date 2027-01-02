# The get_estimates() table
#
# The 25-column table is built from the parameter tibble, obj$report() and
# the sdreport. It has 1 row per parameter value (including constants) and 1
# per derived quantity value. Each data set's observations, expected values
# and likelihood values are added to the derived-quantity rows of its
# expected values. parameter_id numbers the parameter values. Modules have no
# object id of their own, so type_id is NA on every row.

estimate_columns <- c(
  "module_name", "module_id", "module_type", "label", "type", "type_id",
  "parameter_id", "fleet", "year", "age", "length", "input", "estimated",
  "expected", "observed", "estimation_type", "uncertainty", "distribution",
  "fitted_uncertainty", "input_type", "lpdf", "likelihood", "log_sd",
  "log_like_cv", "gradient"
)

#' Build the get_estimates() table
#'
#' @param input The list returned by initialize_fims().
#' @param obj The object from RTMB::MakeADFun().
#' @param report The model report at the best parameters.
#' @param gradient The gradient of the fixed effects at the optimum, or NA
#'   values if the model was not optimized.
#' @param sdreport The sdreport, or an empty list.
#' @return A tibble with the 25 columns of get_estimates().
#' @noRd
estimates_table <- function(input, obj, report, gradient, sdreport) {
  parameter_list <- obj[["env"]][["parList"]](
    par = obj[["env"]][["last.par.best"]]
  )
  values <- assemble_split_parameters(
    parameter_list, input[["model_data"]][["split_parameters"]]
  ) |>
    derive_parameters(input[["model_data"]]) |>
    natural_parameters(input[["model_data"]])
  model_data <- input[["model_data"]]
  # The reference points and the projection are solved after a fit that
  # succeeds, so a report without them, such as that of a failed fit, is not
  # solved here.
  for (name in c("reference_points", "projection")) {
    if (!utils::hasName(report, name)) {
      model_data[[name]] <- NULL
    }
  }
  model <- model_predictions(parameter_list, model_data)
  fleets <- names(input[["model_data"]][["fleets"]])
  dplyr::bind_rows(
    parameter_rows(input, obj, gradient, sdreport, values),
    derived_quantity_rows(
      input, report, sdreport, names(population_quantities(model))
    ),
    reference_point_rows(input, report, sdreport, model),
    projection_rows(input, report, sdreport, model),
    weight_at_age_rows(input),
    maturity_at_age_rows(input)
  ) |>
    with_projected_years(input, model) |>
    fill_data_columns(input, report, values, model) |>
    fill_process_columns(input, values, model) |>
    fill_quantity_prior_columns(input, values, model) |>
    dplyr::mutate(
      # Fleet rows, and the rows of each fleet's selectivity and data
      # modules, are numbered by fleet order. The model has 1 population, so
      # each other population module is 1. The Population module's own rows
      # have no id.
      module_id = dplyr::case_when(
        .data[["module_name"]] == "Population" ~ NA_integer_,
        is.na(.data[["fleet"]]) ~ 1L,
        .default = match(.data[["fleet"]], fleets)
      ),
      type_id = NA_integer_,
      # Years are whole numbers. Some rows get them as doubles, from the
      # data's `year`, which is floor() of `timing`, or from a parameter
      # tibble built by hand.
      year = as.integer(.data[["year"]])
    ) |>
    schedule_columns(input[["model_data"]])
}

#' The columns of the get_estimates() table
#'
#' Adds a `population` column, for the model's 1 population, and 1 column
#' per axis after `fleet`. A row with `NA` on an axis
#' is summed over its levels. With transitions, `transition_name` and `to`
#' follow the axes, so each flow's rows say which transition and flow they
#' belong to, with the from level in the axis column.
#' @noRd
schedule_columns <- function(estimates, model_data) {
  schedule <- model_data[["schedule"]]
  axes <- names(schedule[["categories"]])
  flow_columns <- if (length(schedule[["transitions"]]) > 0) {
    c("transition_name", "to")
  }
  estimates[["population"]] <- schedule[["population"]]
  for (column in setdiff(c(axes, flow_columns), names(estimates))) {
    estimates[[column]] <- NA_character_
  }
  columns <- append(
    estimate_columns, c("population", axes, flow_columns),
    after = match("fleet", estimate_columns)
  )
  dplyr::select(estimates, dplyr::all_of(columns))
}

#' 1 row per parameter value, with its estimate, standard error and gradient
#' @noRd
parameter_rows <- function(input, obj, gradient, sdreport, values) {
  parameter_table <- input[["parameter_table"]]
  # Each parameter's values in the order of its rows in the table.
  parameter_table[["estimated"]] <- unlist(lapply(
    unique(parameter_table[["name"]]),
    function(name) flatten_by_year(values[[name]])
  ))
  parameter_table[["uncertainty"]] <- NA_real_
  parameter_table[["gradient"]] <- NA_real_
  if (length(sdreport) > 0) {
    # Each row's estimate is element `rtmb_level` of RTMB parameter
    # `rtmb_name` (rows that share a map_group share an element).
    by_name <- function(x, parameter_names) split(unname(x), parameter_names)
    fixed_standard_errors <- by_name(
      sqrt(diag(sdreport[["cov.fixed"]])), names(sdreport[["par.fixed"]])
    )
    gradient <- by_name(gradient, names(obj[["par"]]))
    random_standard_errors <- by_name(
      sqrt(as.numeric(sdreport[["diag.cov.random"]])),
      names(sdreport[["par.random"]])
    )
    # Rows that share 1 estimate get its standard error. Its gradient goes on
    # the first of them only, so gradients are not counted more than once.
    is_first_of_level <- !duplicated(paste(
      parameter_table[["rtmb_name"]], parameter_table[["rtmb_level"]]
    ))
    for (table_row in which(!is.na(parameter_table[["rtmb_level"]]))) {
      name <- parameter_table[["rtmb_name"]][table_row]
      level <- parameter_table[["rtmb_level"]][table_row]
      if (name %in% names(fixed_standard_errors)) {
        parameter_table[["uncertainty"]][table_row] <- fixed_standard_errors[[name]][level]
        if (is_first_of_level[table_row]) {
          parameter_table[["gradient"]][table_row] <- gradient[[name]][level]
        }
      } else if (name %in% names(random_standard_errors)) {
        parameter_table[["uncertainty"]][table_row] <- random_standard_errors[[name]][level]
      }
    }
  }
  # Parameters estimated on a log, logit or log-difference scale are shown on
  # the natural scale under their tibble labels. A logit has the bounds of its
  # rules (rules_to_working_scale()). The growth logit for L1 is bounded by 0
  # and L2 (mean_length_old), in length units. An estimated L2 is L1 +
  # exp(x), and L1 is then on the log scale. By year, each row reads the
  # other length of its own year, or its only value
  # (validate_von_bertalanffy_schnute_growth_inputs()). Rows are in year
  # order, as the values are.
  estimated <- parameter_table[["estimated"]]
  is_log <- parameter_table[["working_scale"]] %in% "log"
  estimated[is_log] <- exp(estimated[is_log])
  is_logit <- parameter_table[["working_scale"]] %in% "logit"
  is_growth_logit <- is_logit & parameter_table[["module_name"]] %in% "Growth"
  lower <- parameter_table[["lower"]]
  upper <- parameter_table[["upper"]]
  if (any(is_growth_logit)) {
    lower[is_growth_logit] <- 0
    upper[is_growth_logit] <- exp(
      as.vector(values[["Growth.log_mean_length_old"]])
    )
  }
  estimated[is_logit] <- inv_logit(
    lower[is_logit], upper[is_logit], estimated[is_logit]
  )
  is_log_difference <- parameter_table[["working_scale"]] %in% "log_difference"
  if (any(is_log_difference)) {
    mean_length_young <- exp(as.vector(
      values[["Growth.log_mean_length_young"]]
    ))
    length_difference <- exp(estimated[is_log_difference])
    estimated[is_log_difference] <- mean_length_young + length_difference
  }
  parameter_table[["estimated"]] <- estimated
  # Their standard errors go on the same scale, by the delta method. For
  # x = log(theta), se(theta) = theta * se(x). For a logit with bounds a and
  # b, theta = a + (b - a) / (1 + exp(-x)), se(theta) = (theta - a) *
  # (b - theta) / (b - a) * se(x). The growth logit for L1 is used only when
  # L2 is constant. For a transform of 1 parameter this is what an sdreport
  # of the natural-scale value gives.
  uncertainty <- parameter_table[["uncertainty"]]
  uncertainty[is_log] <- estimated[is_log] * uncertainty[is_log]
  uncertainty[is_logit] <- (estimated[is_logit] - lower[is_logit]) *
    (upper[is_logit] - estimated[is_logit]) /
    (upper[is_logit] - lower[is_logit]) * uncertainty[is_logit]
  if (any(is_log_difference)) {
    # L2 = L1 + exp(x). With L1 constant, se(L2) = (L2 - L1) se(x). With L1
    # estimated too, L2 depends on 2 estimates: se(L2) = sqrt(g' S g), with
    # g = (L2 - L1, L1) the gradient of L2 with respect to (x, log L1) and S
    # their covariance. The sdreport has no covariance of a random effect
    # with another parameter, so then se(L2) is NA. With L1 estimated, it is
    # NA too when L1 or L2 has more than 1 value, as by year.
    is_young <- parameter_table[["module_name"]] %in% "Growth" &
      parameter_table[["original_label"]] %in% "mean_length_young"
    covariance_names <- c(
      parameter_table[["rtmb_name"]][is_log_difference],
      parameter_table[["rtmb_name"]][is_young]
    )
    if (!any(parameter_table[["estimation_type"]][is_young] %in%
      c("fixed_effects", "random_effects"))) {
      uncertainty[is_log_difference] <- length_difference *
        uncertainty[is_log_difference]
    } else if (sum(is_log_difference) == 1 && sum(is_young) == 1 &&
      all(covariance_names %in% names(sdreport[["par.fixed"]]))) {
      index <- match(covariance_names, names(sdreport[["par.fixed"]]))
      gradient_old <- c(length_difference, mean_length_young)
      uncertainty[is_log_difference] <- sqrt(drop(
        gradient_old %*% sdreport[["cov.fixed"]][index, index] %*% gradient_old
      ))
    } else {
      uncertainty[is_log_difference] <- NA_real_
    }
  }
  parameter_table[["uncertainty"]] <- uncertainty
  # A process's own parameter (expected_mean, sd or rho) that no density
  # uses, such as the default recruitment sd in a model without a
  # recruitment process, is not part of the model, so it is not listed.
  # initialize_fims() holds it constant (hold_unused_process_parameters()).
  # Its label in the table is on the working scale, such as log_sd.
  is_unused_hyperparameter <- parameter_table[["label"]] %in%
    c(
      "expected_mean", "log_sd", "logit_rho", "logit_rho_age",
      "logit_rho_year"
    ) &
    !parameter_table[["distribution_type"]] %in% "prior" &
    !parameter_table[["name"]] %in%
      input[["model_data"]][["used_parameter_names"]]
  # A prior's or process's own parameters are named after their target
  # (log_q_prior_log_sd, log_q_sd), so each row says what it belongs to.
  # Values are natural, so a process's sd is labeled sd.
  parameter_table[["label"]] <- dplyr::if_else(
    is.na(parameter_table[["target_label"]]),
    parameter_table[["original_label"]],
    flat_label(dplyr::mutate(
      parameter_table,
      label = .data[["original_label"]]
    ))
  )
  parameter_table[["value"]] <- parameter_table[["original_value"]]
  parameter_table <- dplyr::filter(parameter_table, !is_unused_hyperparameter)
  # Each process's log_sd row takes its density's `distribution`, "normal"
  # for every process structure.
  log_sd_distribution <- character(0)
  for (density in input[["model_data"]][["densities"]]) {
    if (density[["distribution_type"]] != "process") {
      next
    }
    for (log_sd_source in density[["hyperparameters"]][["log_sd"]]) {
      log_sd_distribution[[log_sd_source[["name"]]]] <-
        density_functions[[density[["family"]]]][["distribution"]]
    }
  }
  # Reference ages are data in the model. They are listed as constants, with
  # the other growth inputs.
  reference_ages <- input[["tibble"]] |>
    dplyr::filter(
      .data[["module_name"]] == "Growth",
      grepl("^reference_age", .data[["label"]])
    ) |>
    dplyr::mutate(estimated = .data[["value"]], estimation_type = "constant")
  dplyr::bind_rows(parameter_table, reference_ages) |>
    dplyr::mutate(
      type = "vector",
      year = .data[["timing"]],
      input = .data[["value"]],
      distribution = unname(log_sd_distribution[.data[["name"]]])
    ) |>
    dplyr::bind_rows(correlation_rows(
      parameter_table, input[["model_data"]][["densities"]], sdreport
    ))
}

#' 1 row per pair of targets of a correlated process or multivariate normal
#' prior, with their correlation
#'
#' A cholesky_correlation row is a free value of RTMB::unstructured(), not a
#' correlation. With 3 or more targets, the correlation of each pair depends
#' on every free value of the process. So each pair's correlation is added
#' as a derived quantity, labeled "<first>:<second>_correlation", or
#' "<first>:<second>_prior_correlation" for a prior. Its
#' standard error is by the delta method: with J the Jacobian of the
#' correlations with respect to the free values and S the free values'
#' covariance, the standard errors are sqrt(diag(J S J')). A constant free
#' value adds no variance. A free value that is a random effect has no
#' covariance with the others in the sdreport, so the standard errors are
#' then NA.
#'
#' @param parameter_table The parameter rows of the table, with their
#'   estimates.
#' @param densities The densities of the model data.
#' @param sdreport The sdreport, or an empty list.
#' @noRd
correlation_rows <- function(parameter_table, densities, sdreport) {
  rows <- list()
  for (density in densities) {
    if (density[["family"]] != "dmvnorm") {
      next
    }
    free_names <- vapply(
      density[["hyperparameters"]][["cholesky_correlation"]], `[[`,
      character(1), "name"
    )
    free_rows <- parameter_table[match(free_names, parameter_table[["name"]]), ]
    free_values <- free_rows[["estimated"]]
    n_targets <- length(density[["hyperparameters"]][["log_sd"]])
    # The lower triangle by column is the order of the free values and of
    # their rows, 1 per pair.
    pair_correlations <- function(free_values) {
      correlation <- RTMB::unstructured(n_targets)$corr(free_values)
      correlation[lower.tri(correlation)]
    }
    standard_errors <- rep(NA_real_, length(free_values))
    if (length(sdreport) > 0) {
      fixed_names <- names(sdreport[["par.fixed"]])
      fixed_levels <- stats::ave(
        seq_along(fixed_names), fixed_names,
        FUN = seq_along
      )
      index <- match(
        paste(free_rows[["rtmb_name"]], free_rows[["rtmb_level"]]),
        paste(fixed_names, fixed_levels)
      )
      is_fixed <- !is.na(index)
      is_constant <- free_rows[["estimation_type"]] == "constant"
      if (any(is_fixed) && all(is_fixed | is_constant)) {
        covariance <- matrix(0, length(free_values), length(free_values))
        covariance[is_fixed, is_fixed] <-
          sdreport[["cov.fixed"]][index[is_fixed], index[is_fixed]]
        jacobian <- RTMB::MakeTape(pair_correlations, free_values)$jacobian(
          free_values
        )
        standard_errors <- sqrt(diag(jacobian %*% covariance %*% t(jacobian)))
      }
    }
    rows[[length(rows) + 1]] <- free_rows |>
      dplyr::select(dplyr::any_of(c(
        "module_name", "module_type", "fleet", "transition_name", "label"
      ))) |>
      dplyr::mutate(
        label = sub("cholesky_correlation$", "correlation", .data[["label"]]),
        estimated = pair_correlations(free_values),
        uncertainty = standard_errors,
        estimation_type = "derived_quantity"
      )
  }
  dplyr::bind_rows(rows)
}

#' Add each iid process value's expected value, log_sd and log density
#'
#' `likelihood` is each value's log density and `lpdf` the process total.
#' Only random effects get them. A fixed-effect (penalized) process is in the
#' objective, but its rows are left NA. An AR1 process, a random walk or a
#' process correlated across targets has no density for 1 value on its own
#' (its log density is 1 total), so its rows are left NA too. Constant rows
#' are not part of the process (process_densities()), so they are left NA.
#' @noRd
fill_process_columns <- function(estimates, input, values, model) {
  for (density in input[["model_data"]][["densities"]]) {
    target_name <- density_targets(density)
    target <- which(estimates[["name"]] %in% target_name)
    estimation_type <- estimates[["estimation_type"]][target]
    is_random <- all(
      estimation_type[estimation_type != "constant"] == "random_effects"
    )
    if (density[["distribution_type"]] != "process" || !is_random) {
      next
    }
    inputs <- density_inputs(density, values, model, input[["model_data"]])
    # Each value's log density, from the same function the model uses.
    log_density <- evaluate_density(density, inputs)
    process_values <- as.vector(inputs[["observed"]])
    if (length(log_density) != length(process_values)) {
      next
    }
    log_density <- as.vector(log_density)
    process_mean <- rep_len(
      as.vector(inputs[["expected"]]), length(process_values)
    )
    log_sd <- rep_len(
      inputs[["hyperparameters"]][["log_sd"]], length(process_values)
    )
    # Each row's position in the parameter's own order (by column), then its
    # place among the scored values. A constant row has none, so it gets NA.
    position <- value_position(estimates[target, ], values[[target_name]])
    positions <- density[["observed"]][[1]][["positions"]]
    scored <- if (is.null(positions)) position else match(position, positions)
    estimates[["expected"]][target] <- process_mean[scored]
    estimates[["log_sd"]][target] <- log_sd[scored]
    estimates[["likelihood"]][target] <- log_density[scored]
    # lpdf is the process total, on every scored row of the process.
    estimates[["lpdf"]][target] <- dplyr::if_else(
      is.na(scored), NA_real_, sum(log_density)
    )
  }
  estimates
}

#' Add each value's log density to the rows of a penalty on a model quantity
#'
#' A penalty on a model quantity, such as spawning biomass in 1 year, has 1
#' expected_mean row per value it scores (quantity_prior_density()). Each
#' gets that value's log density in `likelihood`, and the penalty's total in
#' `lpdf`. The quantity's own rows keep their estimate and standard error,
#' and the `observed` and `likelihood` of any data fit to the quantity.
#' @noRd
fill_quantity_prior_columns <- function(estimates, input, values, model) {
  for (density in input[["model_data"]][["densities"]]) {
    is_quantity_prior <- density[["distribution_type"]] == "prior" &&
      density[["observed"]][[1]][["kind"]] == "population"
    if (!is_quantity_prior) {
      next
    }
    inputs <- density_inputs(density, values, model, input[["model_data"]])
    log_density <- as.vector(evaluate_density(density, inputs))
    mean_name <- density[["expected"]][[1]][["name"]]
    rows <- which(estimates[["name"]] %in% mean_name)
    # The rows are in timing and age order, and the log densities in the
    # order of the mean's values (by column).
    position <- value_position(estimates[rows, ], values[[mean_name]])
    estimates[["likelihood"]][rows] <- log_density[position]
    estimates[["lpdf"]][rows] <- sum(log_density)
  }
  estimates
}

#' 1 row per derived quantity value, with its standard error
#'
#' Each reported quantity is a list with 1 element per population or fleet
#' (report_model()).
#'
#' @param population_names The names of the population quantities, from
#'   population_quantities(). Every other reported quantity is by fleet.
#' @noRd
derived_quantity_rows <- function(input, report, sdreport, population_names) {
  model_data <- input[["model_data"]]
  groups <- report_groups(model_data)
  has_se <- length(sdreport) > 0
  # Not derived quantities, or the growth and age-to-length diagnostics,
  # which are in the report but not in the table.
  # Reference points and the projection have their own rows
  # (reference_point_rows() and projection_rows()).
  skip <- c(
    "jnll", "nll_components", "observation_lpdf", "log_expected_recruitment",
    "age_to_length_conversion", "age_to_length_conversion_derived",
    "age_to_length_conversion_derived_used", "growth_mean_WAA",
    "growth_mean_LAA", "growth_sd_LAA", "reference_points",
    "reference_point_residuals", "projection", "projection_residuals"
  )
  rows <- list()
  # A length-structured model names its quantities by length bin.
  report_dimensions <- if (identical(
    model_data[["model_type"]], "LengthStructured"
  )) {
    by_length_bin(quantity_dimensions)
  } else {
    quantity_dimensions
  }
  dimensions_by_name <- c(report_dimensions, data_type_quantities())
  for (name in setdiff(names(report), skip)) {
    dimension <- dimensions_by_name[name]
    if (is.na(dimension)) {
      cli::cli_abort(c(
        "x" = "The reported quantity {.val {name}} has no dimensions.",
        "i" = "Every quantity in the get_estimates() table needs its
        dimensions in {.var quantity_dimensions} (R/output_report.R), or in the
        {.var quantities} of its data type (R/data_types.R). A quantity
        that is not in the table is listed in {.var skip} in
        derived_quantity_rows() (R/output_estimates.R).",
        "i" = "List the quantities that have dimensions with
        {.code names(FIMS:::quantity_dimensions)}."
      ))
    }
    is_fleet <- !name %in% population_names
    quantity_groups <- if (is_fleet) groups[["fleet"]] else groups[["population"]]
    standard_errors <- if (has_se && name %in% names(sdreport[["value"]])) {
      sdreport[["sd"]][names(sdreport[["value"]]) == name]
    }
    n_earlier_values <- 0
    for (i in seq_len(min(length(report[[name]]), nrow(quantity_groups)))) {
      value <- report[[name]][[i]]
      if (length(value) == 0) {
        next
      }
      group <- quantity_groups[i, ]
      dimensions <- value_dimensions(
        name, dimension, length(value), model_data, group[["fleet"]],
        fleet_data = group_fleet_data(model_data, group),
        component = if (utils::hasName(group, "component")) {
          group[["component"]]
        } else {
          NA
        }
      )
      # Only the first group, the pooled values, has standard errors.
      index <- n_earlier_values + seq_along(value)
      n_earlier_values <- n_earlier_values + length(value)
      rows[[length(rows) + 1]] <- dplyr::bind_cols(
        tibble::tibble(
          module_name = if (is_fleet) "Fleet" else "Population",
          label = name, fleet = group[["fleet"]],
          year = dimensions[["year"]], age = dimensions[["age"]],
          length = dimensions[["length"]],
          # A value that is not finite (for example the log of a catch of 0)
          # is shown as -999, the code for a missing value.
          estimated = dplyr::if_else(is.finite(value), value, -999),
          uncertainty = if (is.null(standard_errors) ||
            max(index) > length(standard_errors)) {
            NA_real_
          } else {
            standard_errors[index]
          },
          estimation_type = "derived_quantity",
          report_group = group[["report_group"]]
        ),
        group[setdiff(names(group), c("fleet", "component", "report_group"))]
      )
    }
  }
  dplyr::bind_rows(rows)
}

#' 1 row per reference point value, with its standard error
#'
#' Rows have module_name "ReferencePoints", the reference point, such as
#' "spr_0.4", in `module_type`, as a form is named there, and the quantity,
#' such as "F_apical", in `label`. `type` is NA, as on the other derived
#' quantities.
#' The labels come from the plain run of the model at the estimates, whose
#' values are those of the report.
#'
#' @param model Output of model_predictions() at the estimates.
#' @return A tibble, with no rows for a model without reference points.
#' @noRd
reference_point_rows <- function(input, report, sdreport, model) {
  if (!utils::hasName(report, "reference_points")) {
    return(NULL)
  }
  labels <- model[["reference_points"]][["labels"]]
  categories <- input[["model_data"]][["schedule"]][["categories"]]
  uncertainty <- NA_real_
  if (length(sdreport) > 0) {
    uncertainty <- sdreport[["sd"]][
      names(sdreport[["value"]]) == "reference_points"
    ]
    # A target that no F reaches is a constant NA on the tape, whose standard
    # error of 0 would read as known exactly.
    uncertainty[is.na(report[["reference_points"]])] <- NA_real_
  }
  rows <- tibble::tibble(
    module_name = "ReferencePoints",
    module_type = labels[["reference_point"]], label = labels[["quantity"]],
    fleet = labels[["fleet"]],
    estimated = report[["reference_points"]], uncertainty = uncertainty,
    estimation_type = "derived_quantity"
  )
  # The axis levels of each category, NA where pooled.
  dplyr::bind_cols(rows, categories[labels[["category"]], , drop = FALSE])
}

#' 1 row per projection value, with its standard error
#'
#' Rows have module_name "Projection", the rule, such as "catch", in
#' `module_type`, and the quantity, "Fmort" or "catch", in `label`, by year,
#' fleet, and category. The labels come from the plain run of the model at
#' the estimates, whose values are those of the report.
#'
#' @param model Output of model_predictions() at the estimates.
#' @return A tibble, with no rows for a model without a projection.
#' @noRd
projection_rows <- function(input, report, sdreport, model) {
  if (!utils::hasName(report, "projection")) {
    return(NULL)
  }
  labels <- model[["projection"]][["labels"]]
  categories <- input[["model_data"]][["schedule"]][["categories"]]
  uncertainty <- NA_real_
  if (length(sdreport) > 0) {
    uncertainty <- sdreport[["sd"]][names(sdreport[["value"]]) == "projection"]
    # A year whose catch no F reaches is a constant NA on the tape, whose
    # standard error of 0 would read as known exactly.
    uncertainty[is.na(report[["projection"]])] <- NA_real_
  }
  rows <- tibble::tibble(
    module_name = "Projection", module_type = labels[["rule"]],
    label = labels[["quantity"]], fleet = labels[["fleet"]],
    year = labels[["year"]], estimated = report[["projection"]],
    uncertainty = uncertainty, estimation_type = "derived_quantity"
  )
  # The axis levels of each category, NA where pooled.
  dplyr::bind_cols(rows, categories[labels[["category"]], , drop = FALSE])
}

#' The rows of the projection years
#'
#' The Fmort rows of the projection years are not read, as the projection's
#' rules give F there, so they are left out, and the Projection rows give
#' the F found. From a year whose catch no F reaches, the derived quantities
#' and random effects are NA, as the projection stops in that year. So are the reference points
#' that average F or recruitment over such a year, as they would read the F
#' of 0 the model takes there.
#'
#' @param estimates The rows of the get_estimates() table.
#' @param input The output of initialize_fims().
#' @param model Output of model_predictions() at the estimates.
#' @return `estimates`.
#' @noRd
with_projected_years <- function(estimates, input, model) {
  projection <- model[["projection"]]
  if (is.null(projection)) {
    return(estimates)
  }
  years <- unique(projection[["labels"]][["year"]])
  is_unread <- estimates[["module_name"]] %in% "Fleet" &
    estimates[["label"]] %in% "Fmort" &
    estimates[["year"]] %in% years
  estimates <- estimates[!is_unread, ]
  labels <- projection[["labels"]]
  not_reached <- labels[["year"]][labels[["status"]] == "not reached"]
  if (length(not_reached) > 0) {
    # Random effects of those years are found again at the F of 0 that the
    # model takes there, as are the derived quantities.
    is_masked <- estimates[["estimation_type"]] %in%
      c("derived_quantity", "random_effects") &
      (estimates[["year"]] >= min(not_reached)) %in% TRUE
    if (reference_points_read_not_reached(input[["model_data"]], labels)) {
      is_masked <- is_masked |
        estimates[["module_name"]] %in% "ReferencePoints"
    }
    estimates[["estimated"]][is_masked] <- NA_real_
    estimates[["uncertainty"]][is_masked] <- NA_real_
  }
  estimates
}

#' Whether the reference points average over a year the projection stops in
#'
#' From a year whose catch no F reaches, every fleet has an F of 0, so
#' reference points that average F or recruitment over such a year read that
#' F of 0.
#'
#' @param model_data The model data.
#' @param labels The labels of the projection at the estimates, with their
#'   `year` and `status`.
#' @return TRUE or FALSE.
#' @noRd
reference_points_read_not_reached <- function(model_data, labels) {
  if (!utils::hasName(model_data, "reference_points") ||
    !utils::hasName(model_data, "projection")) {
    return(FALSE)
  }
  not_reached <- labels[["year"]][labels[["status"]] == "not reached"]
  if (length(not_reached) == 0) {
    return(FALSE)
  }
  # The reference point years are positions in the model years.
  projection <- model_data[["projection"]]
  first <- projection[["years"]][
    match(min(not_reached), projection[["model_years"]])
  ]
  settings <- model_data[["reference_points"]]
  any(c(settings[["fishing_years"]], settings[["recruitment_years"]]) >= first)
}

#' The groups of the report's population and fleet quantities
#'
#' The population quantities are pooled, then by category, and the fleet
#' quantities are by fleet, then by data component with axis levels. Each
#' group has its `report_group` id, its `fleet` and its axis levels (`NA`
#' where summed).
#' @return A list with the `population` and `fleet` groups, 1 row per
#'   element of a reported quantity, in order.
#' @noRd
report_groups <- function(model_data) {
  schedule <- model_data[["schedule"]]
  categories <- schedule[["categories"]]
  population <- tibble::tibble(fleet = NA_character_, report_group = "population")
  if (nrow(categories) > 1) {
    population <- dplyr::bind_rows(
      population,
      dplyr::bind_cols(
        tibble::tibble(
          fleet = NA_character_,
          report_group = paste0("category:", category_labels(categories))
        ),
        categories
      )
    )
  }
  fleet <- schedule[["fleet_groups"]]
  fleet[["report_group"]] <- dplyr::if_else(
    is.na(fleet[["component"]]),
    paste0("fleet:", fleet[["fleet"]]),
    paste0("component:", fleet[["component"]])
  )
  list(population = population, fleet = fleet)
}

#' The fleet data of a fleet group: its fleet's, or its data component's
#' @noRd
group_fleet_data <- function(model_data, group) {
  if (!utils::hasName(group, "component") || is.na(group[["component"]])) {
    return(NULL)
  }
  model_data[["schedule"]][["components"]][[group[["component"]]]][["fleet_data"]]
}

#' 1 row per empirical weight at age
#'
#' With EWAA growth, the weights from the data are listed as constant Growth
#' rows, by year (including the year after the last model year) and age.
#' @noRd
weight_at_age_rows <- function(input) {
  model_data <- input[["model_data"]]
  # The model has 1 population.
  population <- model_data[["populations"]][[1]]
  if (population[["module_types"]][["growth"]] != "EWAA") {
    return(NULL)
  }
  weight_at_age <- population[["growth_inputs"]][["weight_at_age"]]
  dimensions <- value_dimensions(
    "weight_at_age", "year_age", length(weight_at_age), model_data
  )
  weights <- flatten_by_year(weight_at_age)
  tibble::tibble(
    module_name = "Growth", module_type = "EWAA", label = "weight_at_age",
    type = "vector", year = dimensions[["year"]], age = dimensions[["age"]],
    input = weights,
    estimated = weights,
    estimation_type = "constant"
  )
}

#' 1 row per empirical proportion mature at age
#'
#' With Empirical maturity, the proportions from the data are listed as
#' constant Maturity rows, by year (including the year after the last model
#' year) and age, as the weights of EWAA growth are.
#' @noRd
maturity_at_age_rows <- function(input) {
  model_data <- input[["model_data"]]
  # The model has 1 population.
  population <- model_data[["populations"]][[1]]
  if (length(population[["maturity_inputs"]]) == 0) {
    return(NULL)
  }
  maturity_at_age <- population[["maturity_inputs"]][["maturity_at_age"]]
  dimensions <- value_dimensions(
    "maturity_at_age", "year_age", length(maturity_at_age), model_data
  )
  proportions <- flatten_by_year(maturity_at_age)
  tibble::tibble(
    module_name = "Maturity", module_type = "Empirical",
    label = "maturity_at_age", type = "vector", year = dimensions[["year"]],
    age = dimensions[["age"]],
    input = proportions,
    estimated = proportions,
    estimation_type = "constant"
  )
}

#' Year, age and length bin of each value of a reported quantity
#'
#' The dimension says how the values are laid out (see `quantity_dimensions`
#' in R/output_report.R). Only the number of years comes from the number of
#' values, and it must be the model years or 1 more.
#'
#' @param name The quantity's name, for the error message.
#' @param dimension The quantity's dimension: "year", "year_bin",
#'   "year_age", "year_length", "conditional_age_at_length" or
#'   "observations".
#' @param n_values The number of values.
#' @param model_data The `model_data` element of initialize_fims().
#' @param fleet The fleet, for a quantity by length bin, conditional
#'   age-at-length or observation.
#' @param fleet_data The fleet data of a data component, whose conditional
#'   age-at-length rows are its own, or NULL for the fleet's.
#' @param component The name of a data component with axis levels on the
#'   schedule core, whose observations are its own, or NA for the fleet's.
#' @return A list with `year` (the calendar year), `age` and `length`, with 1
#'   value per value of the quantity, or NA when it is not by age or by length
#'   bin.
#' @noRd
value_dimensions <- function(name, dimension, n_values, model_data,
                             fleet = NA, fleet_data = NULL, component = NA) {
  ages <- model_data[["ages"]]
  # The model data number years from 1, the first model year.
  first_year <- model_data[["start_year"]]
  if (dimension == "observations") {
    return(observation_dimensions(name, n_values, model_data, fleet, component))
  }
  if (dimension == "conditional_age_at_length") {
    if (is.null(fleet_data)) {
      fleet_data <- model_data[["fleets"]][[fleet]]
    }
    # The rows of the quantity's own data set, such as
    # conditional_age_at_length_retained for
    # conditional_age_at_length_retained_proportion.
    rows <- fleet_data[[sub("_proportion$", "", name)]]
    length_bins <- fleet_data[["length_bins"]]
    return(list(
      year = rep(first_year + rows[["year"]] - 1L, each = length(ages)),
      age = rep(ages, length(rows[["year"]])),
      length = rep(length_bins[rows[["length_bin"]]], each = length(ages))
    ))
  }
  # The population's bins are the ages, or the lower edges of the
  # population length bins of a length-structured model. A fit saved before
  # FIMS had length-structured models has only ages.
  is_by_length <- identical(model_data[["model_type"]], "LengthStructured")
  bins <- if (is_by_length) model_data[["bin_labels"]] else ages
  # Values by year are flattened by year, with 1 column per bin, 1 per age,
  # 1 per fleet length bin, or 1 for a quantity by year only.
  columns <- switch(dimension,
    year = NA,
    year_bin = bins,
    year_age = ages,
    year_length = model_data[["fleets"]][[fleet]][["length_bins"]]
  )
  n_years <- n_values / length(columns)
  if (!n_years %in% (model_data[["n_years"]] + 0:1)) {
    cli::cli_abort(c(
      "x" = "{.val {name}} has {.val {n_values}} values, which do not fit its
      dimension, {.val {dimension}}.",
      "i" = "A quantity has 1 value per model year, or 1 more year for the
      start of the year after the last model year, times the number of ages
      or length bins when it is also by age or length bin.",
      "i" = "Check its dimension with
      {.code FIMS:::quantity_dimensions[[\"{name}\"]]}."
    ))
  }
  is_age <- dimension == "year_age" ||
    (dimension == "year_bin" && !is_by_length)
  is_length <- dimension == "year_length" ||
    (dimension == "year_bin" && is_by_length)
  list(
    year = rep(first_year + seq_len(n_years) - 1L, each = length(columns)),
    age = if (is_age) rep(columns, n_years) else NA,
    length = if (is_length) rep(columns, n_years) else NA
  )
}

#' Year, age and length bin of each value of a data type's own quantity by
#' observation
#'
#' The quantity has 1 value per observation of the data set of its data type
#' (`quantities` in its entry), so each value takes the year, age and length
#' of its data row. A value with no row, such as a count of 0 in a keyed
#' layout, has NA. The data set is the component's, or the fleet's data set
#' with no axis levels.
#'
#' @inheritParams value_dimensions
#' @noRd
observation_dimensions <- function(name, n_values, model_data, fleet,
                                   component) {
  likelihoods <- model_data[["likelihoods"]]
  components <- model_data[["schedule"]][["components"]]
  data_set <- if (!is.na(component)) {
    likelihoods[[component]]
  } else {
    Filter(function(likelihood) {
      is_fleet_level <- components[[likelihood[["name"]]]][["is_fleet_level"]]
      likelihood[["fleet"]] == fleet && is_fleet_level && name %in% names(
        observation_types()[[likelihood[["data_type"]]]][["quantities"]]
      )
    }, likelihoods)[[1]]
  }
  rows <- data_set[["rows"]]
  value_row <- match(seq_len(n_values), data_set[["positions"]])
  column <- function(column_name) {
    if (!utils::hasName(rows, column_name)) {
      return(NA)
    }
    rows[[column_name]][value_row]
  }
  # The year of a row, not its time within the year. floor() of `timing` is
  # the `year` column FIMSFrame() adds, and it also reads the data of a fit
  # with no `year` column.
  list(
    year = floor(column("timing")), age = column("age"),
    length = column("length")
  )
}

# The derived-quantity rows that hold each data set's values: the
# natural-scale expected values, not the quantity the likelihood uses.
estimate_row_for_link <- c(
  log_catch_expected = "catch_expected",
  log_catch_retained_expected = "catch_retained_expected",
  log_catch_discarded_expected = "catch_discarded_expected",
  log_index_expected = "index_expected",
  agecomp_proportion = "agecomp_expected",
  lengthcomp_proportion = "lengthcomp_expected",
  agecomp_retained_proportion = "agecomp_retained_expected",
  lengthcomp_retained_proportion = "lengthcomp_retained_expected",
  agecomp_discarded_proportion = "agecomp_discarded_expected",
  lengthcomp_discarded_proportion = "lengthcomp_discarded_expected"
)

#' The report group of a data component's expected values
#'
#' A component with no axis levels is reported with its fleet.
#' @noRd
observation_report_group <- function(model_data, component_name) {
  component <- model_data[["schedule"]][["components"]][[component_name]]
  if (component[["is_fleet_level"]]) {
    paste0("fleet:", component[["fleet"]])
  } else {
    paste0("component:", component_name)
  }
}

#' The label of the get_estimates() rows that hold a data set's values
#'
#' A data type's own quantity on the log scale, `log_<name>`, has its data on
#' the rows of `<name>` when the type also makes it, as the index does.
#'
#' @param link The name of the quantity the data set is compared with.
#' @noRd
estimate_row_label <- function(link) {
  natural_scale <- sub("^log_", "", link)
  if (link %in% names(estimate_row_for_link)) {
    estimate_row_for_link[[link]]
  } else if (natural_scale %in% names(data_type_quantities())) {
    natural_scale
  } else {
    link
  }
}

#' Each observation's uncertainty formula with its fitted parameters
#'
#' The formula of the observation's data row, with each parameter the density
#' writes from its fitted values (`write` in its formula) at 6 significant
#' digits. Fixed values are rounded too, so joining the column back to the
#' data as `uncertainty` and refitting gives a fit close to this one, not the
#' same. A parameter `write` does not return, such as the multinomial `size`
#' and offsets, is kept as given.
#'
#' @param component The data set's likelihood (initialize_likelihoods()).
#' @param hyperparameters The density's parameters at the fitted values, by
#'   the names its log density uses.
#' @param n_observations The number of observations, flattened by year.
#' @return 1 formula per observation, NA for an observation with no data row.
#' @noRd
fitted_uncertainty <- function(component, hyperparameters, n_observations) {
  write <- density_functions[[component[["family"]]]][["formula"]][["write"]]
  data_row <- match(seq_len(n_observations), component[["positions"]])
  fitted <- lapply(write(hyperparameters), function(value) {
    rep_len(signif(as.numeric(flatten_by_year(value)), 6), n_observations)
  })
  given <- component[["rows"]][["uncertainty"]][data_row]
  # Data sets repeat a few formulas over many rows, so each distinct formula
  # and set of fitted values is written once.
  key <- do.call(paste, c(list(given), fitted))
  first <- match(unique(key), key)
  written <- vapply(first, function(i) {
    if (is.na(given[[i]])) {
      return(NA_character_)
    }
    formula <- str2lang(given[[i]])
    for (name in names(fitted)) {
      formula[[2]][[name]] <- fitted[[name]][[i]]
    }
    deparse1(formula)
  }, character(1))
  written[match(key, unique(key))]
}

#' Add observations and likelihood values to the derived-quantity rows
#'
#' `expected` holds the value the likelihood uses (log scale for lognormal
#' data, proportions for compositions). `likelihood` is the log-likelihood of
#' each observation and `lpdf` the total for the data set. Missing
#' observations are NA in `observed`, and so are the expected composition
#' counts in `estimated` where there is no observation. `fitted_uncertainty`
#' is each observation's uncertainty formula with the fitted parameters
#' (fitted_uncertainty()). A data set compared with a population quantity is
#' on that quantity's rows for the model years. A data set compared with a
#' parameter or a constant is not listed.
#' @noRd
fill_data_columns <- function(estimates, input, report, values, model) {
  estimates <- dplyr::mutate(
    estimates,
    expected = NA_real_, observed = NA_real_, lpdf = NA_real_,
    likelihood = NA_real_, log_sd = NA_real_, input_type = NA_character_,
    log_like_cv = NA_real_, fitted_uncertainty = NA_character_
  )
  observation_lpdf <- report[["observation_lpdf"]]
  n_earlier_observations <- 0
  for (density in input[["model_data"]][["densities"]]) {
    if (density[["distribution_type"]] != "data") {
      next
    }
    component <- input[["model_data"]][["likelihoods"]][[
      density[["observed"]][[1]][["name"]]
    ]]
    observed <- flatten_by_year(component[["observed"]])
    # Observations the density scores nothing for, such as each bin of a
    # multinomial year with a missing bin, are not data.
    skips <- density_functions[[component[["family"]]]][["skips"]]
    if (!is.null(skips)) {
      observed[flatten_by_year(skips(component[["observed"]]))] <- NA
    }
    n_observations <- length(observed)
    log_density <- observation_lpdf[
      n_earlier_observations + seq_len(n_observations)
    ]
    n_earlier_observations <- n_earlier_observations + n_observations
    expected_source <- density[["expected"]][[1]]
    if (!expected_source[["kind"]] %in% c("fleet", "population", "observation")) {
      next
    }
    link <- expected_source[["name"]]
    row_label <- estimate_row_label(link)
    # The rows of the group the expected values are reported in: the
    # fleet's, a data component's with axis levels, or the pooled
    # population's.
    owner_group <- switch(expected_source[["kind"]],
      fleet = paste0("fleet:", expected_source[["fleet"]]),
      observation = observation_report_group(
        input[["model_data"]], expected_source[["component"]]
      ),
      population = "population"
    )
    is_owner <- estimates[["report_group"]] %in% owner_group
    target <- which(estimates[["label"]] == row_label & is_owner)
    link_rows <- which(estimates[["label"]] == link & is_owner)
    # A population quantity by year can have 1 more year than the data,
    # which are compared with its model years (resolve_densities()).
    if (expected_source[["kind"]] == "population") {
      target <- utils::head(target, n_observations)
      link_rows <- utils::head(link_rows, n_observations)
    }
    if (length(target) != n_observations || length(link_rows) != n_observations) {
      owner <- if (expected_source[["kind"]] == "fleet") {
        cli::format_inline("fleet {.val {expected_source[['fleet']]}}")
      } else {
        "the population"
      }
      cli::cli_abort(c(
        "x" = "The data density {.val {density[['nll_label']]}} has
        {.val {n_observations}} observations, but there are
        {.val {length(target)}} {.val {row_label}} rows for {owner}.",
        "i" = "Each observation needs 1 expected value in the report.",
        "i" = "Compare the fleet's data, from
        {.code dplyr::count(get_data(data), fleet, type)}, with its
        {.val {row_label}} report."
      ))
    }
    estimates[["expected"]][target] <- estimates[["estimated"]][link_rows]
    estimates[["observed"]][target] <- observed
    estimates[["likelihood"]][target] <- log_density
    estimates[["lpdf"]][target] <- sum(log_density)
    # Only some families, such as the lognormal, have a log_sd. A log_sd with
    # 1 value per cell is a matrix like the observed values, so it is
    # flattened by year in the same way.
    hyperparameters <- density_inputs(
      density, values, model, input[["model_data"]]
    )[["hyperparameters"]]
    if (utils::hasName(hyperparameters, "log_sd")) {
      estimates[["log_sd"]][target] <- rep_len(
        flatten_by_year(hyperparameters[["log_sd"]]), n_observations
      )
    }
    estimates[["distribution"]][target] <-
      density_functions[[density[["family"]]]][["distribution"]]
    estimates[["fitted_uncertainty"]][target] <- fitted_uncertainty(
      component, hyperparameters, n_observations
    )
    estimates[["input_type"]][target] <- "data"
  }
  # Expected composition counts are the expected proportions scaled to the
  # number observed, so they are NA where there is no observation, including
  # every year of a fleet without that data type. The proportions are kept
  # because they are predictions.
  is_count_without_data <- is.na(estimates[["observed"]]) &
    estimates[["label"]] %in% c(
      "agecomp_expected", "lengthcomp_expected",
      "agecomp_retained_expected", "lengthcomp_retained_expected",
      "agecomp_discarded_expected", "lengthcomp_discarded_expected"
    )
  estimates[["estimated"]][is_count_without_data] <- NA
  estimates
}
