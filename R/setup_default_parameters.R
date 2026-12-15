# TODO: Document the names/items in each list that are returned

#' Set up default parameters for a FIMS model
#'
#' @description
#' Initializing a FIMS model, i.e., `initialize_fims()` requires a `FIMSFrame`
#' object and a tibble of parameters. The parameter tibble can be automatically
#' generated using this function or by building up your own tibble from
#' helper functions used within this function. The resulting tibble will have
#' all of the necessary parameters, specific to your data, to run a FIMS
#' model.
#' Initializing a FIMS model, i.e., `initialize_fims()` requires a `FIMSFrame`
#' object and a tibble of parameters. The parameter tibble can be automatically
#' generated using this function or by building up your own tibble from
#' helper functions used within this function. The resulting tibble will have
#' all of the necessary parameters, specific to your data, to run a FIMS
#' model.
#'
#' @details
#' The function builds module-specific defaults by calling helper
#' functions for data, fleet, selectivity, recruitment, maturity, growth, and
#' population components, then combines those defaults into one tibble.
#' You can modify the returned tibble before fitting a model (for example,
#' updating maturity and selectivity parameter values).
#'
#' Growth defaults are chosen from the data. Models with empirical weight-at-age
#' data default to `"EWAA"`. Models without empirical weight-at-age data but with
#' length-composition data default to `"VonBertalanffySchnute"`.
#' Likewise, each flow in `transition_at_age` data gets 1 Transition row with
#' the form `"Empirical"` and no value, as the data hold its proportions.
#'
#' To create the default initial numbers at age, this function uses the defaults
#' from `setup_default_Population()` and `setup_default_Recruitment()`, which
#' are passed to `setup_default_init_naa()` to calculate initial numbers at age.
#'
#' @param data A `FIMSFrame` object returned from running [FIMSFrame()] on
#'   your long input data.
#' @return
#' A `tibble` containing default parameter values and metadata for your model.
#' Key columns are listed below:
#' \describe{
#'   \item{\code{module_name}:}{The name of the FIMS module (e.g.,
#'     "Data", "Selectivity", "Recruitment", "Growth", "Maturity"). These
#'     entries are always written in PascalCase to match the names used in the
#'     C++ code.}
#'   \item{\code{fleet}:}{The name of the fleet the module applies to. This
#'     will be `NA` for non-fleet-specific modules like "Recruitment".}
#'   \item{\code{module_type}:}{The specific type of the module (e.g.,
#'     "Logistic" for a "Selectivity" module). This column will always be written
#'     in PascalCase to match the names used in the C++ code.}
#'   \item{\code{label}:}{The parameter name (e.g., "inflection_point").}
#'   \item{\code{age}:}{The age the parameter applies to.}
#'   \item{\code{length}:}{The length bin the parameter applies to.}
#'   \item{\code{timing}:}{The timing step (year) the parameter applies to.}
#'   \item{\code{value}:}{The initial value of the parameter.}
#'   \item{\code{estimation_type}:}{The estimation type (e.g., "constant",
#'     "fixed_effects", "random_effects").}
#'   \item{\code{distribution_type}:}{The type of distribution (e.g., "data",
#'     "process"), where a process distribution can refer to a fixed effect or a
#'     random effect but it does not fit to data, e.g., recruitment deviation.}
#'   \item{\code{distribution}:}{The distribution name (e.g., "Dlnorm",
#'     "Dmultinom"). This column will always be written
#'     in PascalCase to match the names used in the C++ code.}
#' }
#' @export
#' @keywords setup_default_parameters
#' @seealso
#' * [FIMSFrame()]
#' * [initialize_fims()]
#' @examples
#' \dontrun{
#' # Load the example dataset and create a FIMS data frame
#' data("data_big")
#' fims_frame <- FIMSFrame(data_big)
#'
#' # Set up default parameters
#' default_parameters <- setup_default_parameters(data = fims_frame)
#'
#' # Update selectivity parameters for survey1
#' updated_parameters <- default_parameters |>
#'   dplyr::rows_update(
#'     tibble::tibble(
#'       fleet = "survey1",
#'       label = c("inflection_point", "slope"),
#'       value = c(1.5, 2)
#'     ),
#'     by = c("fleet", "label")
#'   )
#'
#' # Do the same as above except, model fleet1 with double logistic selectivity
#' # To see the parameters double logistic selectivity needs, run
#' # setup_default_parameters() with module_type = "DoubleLogistic" as below
#' parameters_with_double_logistic <- updated_parameters |>
#'   dplyr::filter(!(fleet == "fleet1" & module_name == "Selectivity")) |>
#'   dplyr::bind_rows(
#'     setup_default_Selectivity(
#'       data = fims_frame,
#'       fleet = "fleet1",
#'       module_type = "DoubleLogistic"
#'     )
#'   )
#' }
setup_default_parameters <- function(data) {
  is.FIMSFrame(data)

  fleets <- get_fleets(data)

  # Create fleet parameters
  fleet_defaults <- purrr::map_df(
    fleets,
    function(fleet_i) {
      setup_default_Fleet(
        data = data,
        fleet = fleet_i
      )
    }
  )

  # Create selectivity parameters
  selectivity_defaults <- purrr::map(
    fleets,
    function(fleet_i) {
      setup_default_Selectivity(
        data = data,
        fleet = fleet_i
      )
    }
  ) |>
    dplyr::bind_rows()

  # Create recruitment parameters
  recruitment_defaults <- setup_default_Recruitment(data = data)

  # Create maturity parameters
  maturity_defaults <- setup_default_Maturity(data = data)

  # Create growth parameters
  growth_module_type <- choose_default_Growth_module_type(data = data)

  growth_defaults <- setup_default_Growth(
    data = data,
    module_type = growth_module_type
  )

  # Suppress the known informational alert about log_init_naa being NA here,
  # because this function computes and sets log_init_naa immediately below.
  population_defaults <- withCallingHandlers(
    setup_default_Population(data = data),
    message = function(message_condition) {
      message_text <- conditionMessage(message_condition)
      is_log_init_naa_message <-
        grepl("log_init_naa", message_text, fixed = TRUE) &&
          grepl("Please set the initial numbers at age", message_text, fixed = TRUE)

      if (is_log_init_naa_message) {
        invokeRestart("muffleMessage")
      }
    }
  )

  # Calculate initial numbers at age based on log_rzero and M_value
  # Set natural mortality rate
  log_M <- population_defaults |>
    dplyr::filter(
      .data[["label"]] == "log_M",
      .data[["timing"]] == get_start_year(data)
    ) |>
    dplyr::pull(.data[["value"]])

  log_rzero <- recruitment_defaults |>
    dplyr::filter(.data[["label"]] == "log_rzero") |>
    dplyr::pull(.data[["value"]])
  log_init_naa <- setup_default_log_init_naa(
    n_ages = get_n_ages(data),
    log_rzero = log_rzero,
    log_M = log_M
  )

  # Create population parameters
  population_defaults <- population_defaults |>
    dplyr::rows_update(
      tibble::tibble(
        label = "log_init_naa",
        age = get_ages(data),
        value = log_init_naa
      ),
      by = c("label", "age")
    )

  # Compile defaults
  default_parameters <- dplyr::bind_rows(
    selectivity_defaults,
    fleet_defaults,
    recruitment_defaults,
    maturity_defaults,
    growth_defaults,
    population_defaults,
    setup_default_Transition(data)
  )
}

#' Set up the rows of the Empirical transitions in the data
#'
#' transition_at_age rows input a transition's proportions, as weight_at_age
#' rows input EWAA growth. Each flow in them, a transition_name, from level
#' and to level, gets 1 Transition row with module_type "Empirical", the
#' label transition_at_age and no value, so the build and get_schedule() find
#' the flow. The from level is in the column of its axis. As for the log_Fmort
#' rows of catch by area (fishing_cells()), the axes are the data columns
#' FIMS does not read itself that have a level in these rows, so the rows can
#' be written before add_partition() names the axes.
#'
#' @param data A FIMSFrame.
#' @return A tibble with 1 row per flow, or NULL with no transition_at_age
#'   rows.
#' @noRd
setup_default_Transition <- function(data) {
  rows <- dplyr::filter(get_data(data), .data[["type"]] == "transition_at_age")
  if (nrow(rows) == 0) {
    return(NULL)
  }
  axes <- Filter(function(column) {
    any(!is.na(rows[[column]]))
  }, setdiff(names(rows), data_columns))
  flows <- dplyr::distinct(rows[c("transition_name", axes, "to")])
  transition_names <- unique(flows[["transition_name"]])
  cli::cli_inform(
    "{.val transition_at_age} rows found. {cli::qty(transition_names)}The
    transition{?s} {.val {transition_names}} {?is/are} {.val Empirical}."
  )
  dplyr::mutate(
    flows,
    module_name = "Transition", module_type = "Empirical",
    label = "transition_at_age", value = NA_real_,
    estimation_type = NA_character_, .before = 1
  )
}

#' Set up default initial numbers-at-age on the log scale
#'
#' @description
#' Helper used by [setup_default_parameters()] to compute `log_init_naa` from
#' recruitment defaults and a natural mortality value.
#' @param n_ages An integer specifying the number of ages in the population. Can be obtained from [get_n_ages()].
#' @param log_rzero A scalar natural-log unfished recruitment value. Can be obtained from the recruitment defaults tibble.
#' @param log_M A scalar natural-log mortality value or a vector of natural-log mortality values of length `n_ages`.
#' @return A numeric vector of log initial numbers-at-age. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @seealso
#' * [setup_default_parameters()]
#' @noRd
#' @examples
#' \dontrun{
#' # Load the example dataset and create a FIMS data frame
#' data("data_big")
#' fims_frame <- FIMSFrame(data_big)
#' # Set up default recruitment parameters
#' recruitment_defaults <- setup_default_Recruitment(data = fims_frame)
#' # Extract log_rzero from recruitment defaults
#' log_rzero <- recruitment_defaults |>
#'   dplyr::filter(.data[["label"]] == "log_rzero") |>
#'   dplyr::pull(.data[["value"]])
#' # Set up default initial numbers-at-age on the log scale
#' log_init_naa <- FIMS:::setup_default_log_init_naa(
#'   n_ages = get_n_ages(fims_frame),
#'   log_rzero = log_rzero,
#'   log_M = log(0.2)
#' )
#' }
setup_default_log_init_naa <- function(
  n_ages,
  log_rzero,
  log_M = log(0.2)
) {
  assert_numeric_length(
    x = log_M,
    x_name = "log_M",
    valid_lengths = c(1, n_ages),
    requirement = "a single numeric value or a vector of length equal to n_ages"
  )

  m <- rep(exp(log_M), length.out = n_ages)
  log_init_naa <- log_rzero - c(0, cumsum(m))[seq_len(n_ages)]
  # -expm1(-m) is 1 - exp(-m) without losing precision when m is small
  log_init_naa[n_ages] <- log_init_naa[n_ages] - log(-expm1(-m[n_ages]))
  log_init_naa
}

#' Set up a template for default parameters for a FIMS model
#'
#' @description
#' This function creates a template for default parameters used in a Fisheries
#' Integrated Modeling System (FIMS) model.
#' @param n_parameters An integer specifying the number of parameters in the
#' template.
#' @return
#' A tibble template for a FIMS model. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @seealso
#' * [setup_default_parameters()]
#' @noRd
#' @examples
#' FIMS:::setup_default_parameters_template(n_parameters = 3)
setup_default_parameters_template <- function(n_parameters = 1) {
  template <- tibble::tibble(
    module_name = NA_character_,
    fleet = NA_character_,
    module_type = NA_character_,
    label = NA_character_,
    age = NA_real_,
    length = NA_real_,
    timing = NA_integer_,
    value = NA_real_,
    estimation_type = NA_character_,
    distribution_type = NA_character_,
    distribution = NA_character_
  ) |>
    dplyr::slice(rep(1, each = n_parameters))
}

# Choose the default Growth module type from the user input data.
# Empirical weight-at-age triggers EWAA. If empirical weight-at-age is absent,
# length compositions trigger model-derived Growth.
choose_default_Growth_module_type <- function(data) {
  is.FIMSFrame(data)

  has_weight_at_age <- any(data@data$type == "weight_at_age", na.rm = TRUE)
  has_length_comp <- any(data@data$type == "length_comp", na.rm = TRUE)
  has_fixed_age_length_conversion <- any(data@data$type == "age_to_length_conversion", na.rm = TRUE)

  if (has_weight_at_age) {
    cli::cli_inform(
      "Empirical weight-at-age rows found. Growth defaults to {.val EWAA}."
    )

    return("EWAA")
  }

  if (has_length_comp && has_fixed_age_length_conversion) {
    cli::cli_inform(c(
      "Length compositions and fixed age-to-length conversion rows found, but empirical weight-at-age rows are absent.",
      "i" = "Growth defaults to {.val VonBertalanffySchnute}; length compositions will use the Growth-derived age-to-length conversion, not the supplied fixed conversion.",
      "i" = "Use {.fn setup_default_Growth} to choose a different Growth module explicitly."
    ))

    return("VonBertalanffySchnute")
  }

  if (has_length_comp) {
    cli::cli_inform(c(
      "Length compositions found and empirical weight-at-age rows are absent.",
      "i" = "Growth defaults to {.val VonBertalanffySchnute}. Review Growth and length-weight parameter values before fitting.",
      "i" = "Use {.fn setup_default_Growth} to choose a different Growth module explicitly."
    ))

    return("VonBertalanffySchnute")
  }

  cli::cli_abort(c(
    "Empirical weight-at-age rows are absent and length compositions are absent.",
    "x" = "FIMS cannot choose a default Growth module from the available data.",
    "i" = paste(
      "Use {.fn setup_default_Growth} to choose a Growth module explicitly,",
      "or provide empirical weight-at-age data for the default {.val EWAA}",
      "path or length-composition data for the default {.val VonBertalanffySchnute} path."
    )
  ))
}

#' Set up default growth parameters
#'
#' @description
#' This function creates default growth parameters for a Fisheries Integrated
#' Modeling System (FIMS) model. It generates a tibble with fields for
#' module name, module type, label, value, and estimation type.
#' @param data A `FIMSFrame` object returned from running [FIMSFrame()] on
#'   your long input data. Required when `module_type = "VonBertalanffySchnute"`.
#' @param module_type A character string specifying the type of growth module.
#'   The default is `"EWAA"`.
#' @return
#' A tibble containing default growth parameters. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @export
#' @keywords setup_default_parameters
#' @seealso
#' * [setup_default_parameters()]
#' @examples
#' \dontrun{
#' # Set up default growth parameters
#' default_growth_parameters <- setup_default_Growth()
#' }
setup_default_Growth <- function(
  data = NULL,
  module_type = c("EWAA", "VonBertalanffySchnute")
) {
  # Input check
  module_type <- rlang::arg_match(module_type)

  if (identical(module_type, "EWAA")) {
    if (!is.null(data)) {
      is.FIMSFrame(data)

      has_weight_at_age <- any(data@data$type == "weight_at_age", na.rm = TRUE)

      if (!has_weight_at_age) {
        cli::cli_abort(c(
          "{.val EWAA} Growth requires empirical weight-at-age data.",
          "i" = "Provide {.val weight_at_age} rows or use {.fn setup_default_Growth} with {.code module_type = \"VonBertalanffySchnute\"}."
        ))
      }
    }

    default <- setup_default_parameters_template(
      n_parameters = 1
    ) |>
      dplyr::mutate(
        module_name = "Growth",
        module_type = .env$module_type,
        label = "weight_at_age"
      )

    return(default)
  }

  if (is.null(data)) {
    cli::cli_abort(c(
      "{.fn setup_default_Growth} requires {.var data} when {.code module_type = \"VonBertalanffySchnute\"}.",
      "i" = "VonBertalanffySchnute defaults use the model ages to choose reference ages."
    ))
  }

  is.FIMSFrame(data)

  ages <- get_ages(data)
  if (length(ages) == 0 || all(is.na(ages))) {
    reference_age_for_length_young <- 0
    n_ages <- get_n_ages(data)
    reference_age_for_length_old <- if (n_ages > 0) n_ages - 1 else 0
  } else {
    reference_age_for_length_young <- min(ages, na.rm = TRUE)
    reference_age_for_length_old <- max(ages, na.rm = TRUE)
  }

  # Use interpolation SD anchors as the default von Bertalanffy--Schnute variability path.
  # The delta-method wiring is retained in the backend, but it is not used
  # in the default setup until it is re-derived for the traditional Von
  # Bertalanffy parameterization.
  default <- setup_default_parameters_template(n_parameters = 9) |>
    dplyr::mutate(
      module_name = "Growth",
      module_type = "VonBertalanffySchnute",
      label = c(
        "mean_length_young",
        "mean_length_old",
        "growth_coefficient",
        "reference_age_for_length_young",
        "reference_age_for_length_old",
        "length_weight_a",
        "length_weight_b",
        "length_at_age_sd_young",
        "length_at_age_sd_old"
      ),
      age = NA_real_,
      value = c(
        275,
        725,
        0.18,
        reference_age_for_length_young,
        reference_age_for_length_old,
        2.5e-11,
        3,
        28,
        73
      ),
      estimation_type = c(
        "fixed_effects",
        "fixed_effects",
        "fixed_effects",
        "constant",
        "constant",
        "constant",
        "constant",
        "constant",
        "constant"
      )
    )

  return(default)
}

#' Set up default population parameters
#'
#' @description
#' This function sets up default parameters for a population module.
#' @details
#' The function creates a tibble of default population configurations, including
#' log natural mortality rate, log initial numbers at age, and proportion of
#' females. The function performs input checks to ensure that the provided
#' arguments are valid.
#' @param log_M A numeric value or vector (length equal to the number of ages *
#' number of years) specifying the log natural mortality rate. Default is `log(0.2)`.
#' @param log_init_naa A numeric value or vector (length equal to the number of
#' ages) specifying the log initial numbers at age. Default is `NA_real_`, in
#' which case [setup_default_parameters()] fills it with the unfished
#' equilibrium implied by unfished recruitment \eqn{R_0} and natural mortality
#' \eqn{M}:
#' \deqn{N_a = R_0 \exp\left(-\sum_{j < a} M_j\right)}
#' for ages below the plus group, and for the plus group \eqn{A}, which
#' accumulates survivors each year,
#' \deqn{N_A = \frac{R_0 \exp\left(-\sum_{j < A} M_j\right)}{1 - \exp(-M_A)}.}
#' @param proportion_female A numeric value or vector (length equal to the
#' number of ages) between 0 and 1 specifying the proportion of each age that
#' is female, which scales spawning biomass. Default is `0.5`.
#' @inheritParams setup_default_parameters
#' @return
#' A tibble of default population configurations, including initial numbers at
#' age, natural mortality rate, and proportion of females. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @export
#' @seealso
#' * [setup_default_parameters()]
#' @keywords setup_default_parameters
#' @examples
#' \dontrun{
#' default_population_parameters <- setup_default_Population(data = FIMSFrame(data_big))
#' }
setup_default_Population <- function(
  data,
  log_M = log(0.2),
  log_init_naa = NA_real_,
  proportion_female = 0.5
) {
  # Input checks
  is.FIMSFrame(data)

  # Extract necessary values from data
  n_years <- get_n_years(data)
  n_ages <- get_n_ages(data)

  # Define age and year vectors needed for the rep() calls ===
  ages <- get_ages(data)
  years <- get_start_year(data):get_end_year(data)

  # Check log_M is a scalar or a full age-year vector.
  assert_numeric_length(
    x = log_M,
    x_name = "log_M",
    valid_lengths = c(1, n_ages * n_years),
    requirement = "a single numeric value or a vector of length equal to the number of ages * number of years"
  )

  # Check log_init_naa is a scalar or a full age vector.
  assert_numeric_length(
    x = log_init_naa,
    x_name = "log_init_naa",
    valid_lengths = c(1, n_ages),
    requirement = "a single numeric value or a vector of length equal to the number of ages"
  )

  # Check proportion_female is a scalar or a full age vector between 0 and 1.
  assert_numeric_length(
    x = proportion_female,
    x_name = "proportion_female",
    valid_lengths = c(1, n_ages),
    requirement = "a single numeric value or a vector of length equal to the number of ages"
  )
  invalid_proportion <- is.na(proportion_female) |
    proportion_female < 0 |
    proportion_female > 1
  if (any(invalid_proportion)) {
    cli::cli_abort(c(
      "x" = "{.var proportion_female} has values that are missing or outside
      0 to 1: {.val {proportion_female[invalid_proportion]}}.",
      "i" = "{.var proportion_female} is the proportion of each age that is
      female, so every value must be between 0 and 1."
    ))
  }

  # If log_init_naa is NA, print a message to the user and advise them to set it
  # using dplyr::rows_update() or dplyr::mutate() before running the model
  if (any(is.na(log_init_naa))) {
    cli::cli_alert_info(
      "The {.var log_init_naa} parameter is set to {.val NA}.\nPlease set the initial numbers at age using {.code dplyr::rows_update()} or {.code dplyr::mutate()} before running the model."
    )
  }

  # Create a list of default parameters
  default <- setup_default_parameters_template(
    n_parameters = n_years * n_ages
  ) |>
    # Add the module type, label, value, and estimation type
    dplyr::mutate(
      label = "log_M",
      value = .env$log_M,
      age = rep(ages, n_years),
      timing = rep(years, each = n_ages),
      estimation_type = "constant"
    ) |>
    dplyr::add_row(
      label = "log_init_naa",
      age = get_ages(data),
      value = .env$log_init_naa,
      estimation_type = "fixed_effects"
    ) |>
    dplyr::add_row(
      label = "proportion_female",
      age = if (length(proportion_female) == 1) NA else ages,
      value = .env$proportion_female,
      estimation_type = "constant"
    ) |>
    dplyr::mutate(
      module_name = "Population"
    )
}

#' Set up default logistic parameters
#'
#' @description
#' This function sets up default parameters for a logistic function. There are
#' two specified parameters, the inflection point and slope.
#' @return
#' A tibble containing the default logistic parameters, with inflection_point
#' and slope values and their estimation type. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @noRd
#' @seealso
#' * [setup_default_parameters()]
#' @examples
#' \dontrun{
#' default_logistic_parameters <- FIMS:::setup_default_Logistic()
#' }
setup_default_Logistic <- function() {
  # Create a template for default parameters
  default <- setup_default_parameters_template(n_parameters = 2) |>
    # Add the module type, label, value, and estimation type
    dplyr::mutate(
      module_type = "Logistic",
      label = c("inflection_point", "slope"),
      value = c(2, 1),
      estimation_type = "fixed_effects"
    )
}

#' Set up default double logistic parameters
#'
#' @description
#' This function sets up default parameters for a double logistic function.
#' There are four specified parameters, two for the ascending and two for the
#' descending inflection points and slopes.
#' @return
#' A tibble containing the default double logistic parameters,
#' inflection_point_asc, slope_asc, inflection_point_desc, and slope_desc
#' values and their estimation type. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @seealso
#' * [setup_default_parameters()]
#' @noRd
#' @examples
#' \dontrun{
#' default_double_logistic_parameters <- FIMS:::setup_default_DoubleLogistic()
#' }
setup_default_DoubleLogistic <- function() {
  default <- setup_default_parameters_template(n_parameters = 4) |>
    dplyr::mutate(
      module_type = "DoubleLogistic",
      label = c(
        "inflection_point_asc",
        "slope_asc",
        "inflection_point_desc",
        "slope_desc"
      ),
      # TODO: Determine if inflection_point_desc should really be 4?
      value = c(2, 1, 4, 1),
      estimation_type = "fixed_effects"
    )
}

#' Create default age-specific selectivity parameters
#'
#' @description
#' This function sets up default parameters for age-specific selectivity.
#' Defaults based on what would be realized for a logistic curve with
#' inflection point=2 and slope=1.
#' Following recommended practices for age-specific selectivity, default
#' realized selectivity at ages >= 10 is functionally equal to 1.
#' The default estimation type for the max age selectivity parameter
#' is also set to "constant".
#' @return
#' A tibble containing the default age-specific parameters on the logit scale.
#' Number of parameters is equal to the number of age classes
#' @seealso
#' * [setup_default_parameters()]
#' @noRd
#' @examples
#' \dontrun{
#' default_age_specific_parameters <- FIMS:::setup_default_AgeSpecific()
#' }
setup_default_AgeSpecific <- function(
  data
) {
  default <- setup_default_parameters_template(n_parameters = get_n_ages(data)) |>
    dplyr::mutate(
      module_type = "AgeSpecific",
      label = "logit_sel_at_age",
      age = get_ages(data),
      # The logit of a logistic curve with inflection point 2 and slope 1.
      # Written directly, because plogis() rounds to 1 above age 38, which
      # qlogis() turns into Inf.
      value = get_ages(data) - 2,
      estimation_type = c(
        rep("fixed_effects", length(get_ages(data)) - 1),
        "constant"
      )
    )
}

#' Set up default selectivity parameters
#'
#' @description
#' This function sets up default parameters for a selectivity module.
#' @param fleet A string specifying the name of the fleet for which selectivity
#'   parameters are being created.
#' @param module_type A string specifying the desired form of selectivity. Allowable
#'   forms include `r toString(eval(formals(setup_default_Selectivity)[["module_type"]]))`
#'   and the default is
#'   `r toString(eval(formals(setup_default_Selectivity)[["module_type"]])[1])`.
#' See \code{\link{setup_default_parameters}} for full column descriptions.
#' @inherit setup_default_parameters
#' @return A tibble containing the default selectivity parameters. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @export
#' @keywords setup_default_parameters
#' @seealso
#' * [setup_default_parameters()]
#' @examples
#' \dontrun{
#' default_selectivity_parameters <- FIMS:::setup_default_Selectivity(
#'   data = FIMSFrame(data_big),
#'   fleet = "fleet1",
#'   module_type = "Logistic"
#' )
#' }
setup_default_Selectivity <- function(
  data,
  fleet,
  module_type = c("Logistic", "DoubleLogistic", "AgeSpecific")
) {
  # Input checks
  is.FIMSFrame(data)
  assert_presence_of_fleet(data, fleet)

  module_type <- rlang::arg_match(module_type)
  # NOTE: All new forms of selectivity must be placed in the vector of default
  # arguments for `form` and their methods but be placed below in the call to
  # `switch`
  default <- switch(module_type,
    "Logistic" = setup_default_Logistic(),
    "DoubleLogistic" = setup_default_DoubleLogistic(),
    "AgeSpecific" = setup_default_AgeSpecific(data)
  ) |>
    dplyr::mutate(
      module_name = "Selectivity",
      fleet = .env$fleet
    )
}

#' Set up default fleet parameters
#'
#' @description
#' This function sets up default parameters for a fleet module, including natural log of
#' catchability coefficients (log_q) and fishing mortality (log_Fmort) for fleets.
#' Fleets with index data have log_q set to "fixed_effects"; otherwise, log_q is
#' set to "constant". The default value of log_q is 0. Fleets with catch data
#' have log_Fmort set to "fixed_effects" at -3, even if they also have index data.
#' Fleets without catch data, including composition-only fleets, have log_Fmort
#' set to "constant" at -200. For a year with a catch of 0, log_Fmort is also set
#' to "constant" at -200, so fishing mortality is effectively 0 that year.
#'
#' log_Fmort follows the catch rows. Every data column that FIMS does not
#' read itself, such as `area`, is taken as an axis, so remove a column that
#' is not one. A fleet gets 1 log_Fmort for each year and set of levels in
#' that year's catch rows, in a column of the same name. A catch of 0 sets
#' only the log_Fmort of its year and levels to -200. A year with catch by
#' area and a sum over areas gets log_Fmort by area only. [add_partition()] keeps these levels. A fleet
#' with catch data also gets 1 `Fmort_multiplier` row, fixed at 1 with `NA` on
#' every axis: the fleet fishes every category its catch rows cover at its
#' full F until more specific rows set 0 or a fraction.
#'
#' @param fleet A character. Name of the fleet.
#' @inherit setup_default_parameters
#' @return A tibble containing the default fleet parameters. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @export
#' @seealso
#' * [setup_default_parameters()]
#' @keywords setup_default_parameters
#' @examples
#' \dontrun{
#' default_fleet_parameters <- setup_default_Fleet(
#'   data = FIMSFrame(data_big),
#'   fleet = "fleet1"
#' )
#' }
setup_default_Fleet <- function(
  data,
  fleet
) {
  # Input checks
  is.FIMSFrame(data)
  assert_presence_of_fleet(data, fleet)

  # Extract fleet's type
  fleet_rows <- get_data(data) |>
    dplyr::filter(.data$fleet == .env$fleet)
  fleet_types <- unique(fleet_rows[["type"]])

  # Evaluate conditions upfront
  has_catch <- "catch" %in% fleet_types
  has_index <- "index" %in% fleet_types

  # Set up default parameters for catchability
  q_default <- setup_default_parameters_template(n_parameters = 1) |>
    dplyr::mutate(
      module_name = "Fleet",
      fleet = .env$fleet,
      label = "log_q",
      value = 0,
      estimation_type = if (has_index) "fixed_effects" else "constant"
    )

  # Set up default parameters for fishing mortality: 1 per year for a fleet
  # without catch, and 1 per catch cell for a fleet with catch
  # (fishing_cells()).
  cells <- if (has_catch) {
    fishing_cells(dplyr::filter(fleet_rows, .data$type == "catch"))
  } else {
    tibble::tibble(
      timing = get_start_year(data):get_end_year(data), is_zero = FALSE
    )
  }
  log_Fmort_default <- setup_default_parameters_template(
    n_parameters = nrow(cells)
  ) |>
    dplyr::mutate(
      module_name = "Fleet",
      fleet = .env$fleet,
      label = "log_Fmort",
      # The data store years as doubles, and the parameter tibble as
      # integers.
      timing = as.integer(cells[["timing"]]),
      value = if (has_catch) -3 else -200,
      estimation_type = if (has_catch) "fixed_effects" else "constant"
    ) |>
    dplyr::bind_cols(dplyr::select(cells, -dplyr::any_of(c("timing", "is_zero"))))

  # A catch of 0 means the fleet did not fish that year. Nothing in the data
  # informs F then, so F is fixed at effectively 0 with the same -200 used for
  # fleets without catch, rather than estimated.
  log_Fmort_default <- log_Fmort_default |>
    dplyr::mutate(
      value = dplyr::if_else(cells[["is_zero"]], -200, .data$value),
      estimation_type = dplyr::if_else(
        cells[["is_zero"]], "constant", .data$estimation_type
      )
    )

  # A fleet with catch fishes each category its catch rows cover at its full
  # F. Rows with axis levels, added after add_partition(), override this row
  # for their categories: 0 where the fleet does not fish and a fraction where
  # it fishes less. Surveys fish no category, so they have no row.
  multiplier_default <- if (has_catch) {
    setup_default_parameters_template(n_parameters = 1) |>
      dplyr::mutate(
        module_name = "Fleet",
        fleet = .env$fleet,
        label = "Fmort_multiplier",
        value = 1,
        estimation_type = "constant"
      )
  }
  # Compile all default parameters into a single list
  default <- dplyr::bind_rows(
    q_default,
    log_Fmort_default,
    multiplier_default
  )
}

#' The catch cells of 1 fleet: 1 fishing mortality per cell
#'
#' F follows the catch rows. A cell is a year and the axis levels of that
#' year's catch rows, so catch by area gives the fleet its own F in each area
#' that year. FIMSFrame() gives every year a catch row, with -999 and NA on
#' every axis for a missing year, so a year with no catch keeps 1 F over the
#' categories the fleet fishes. In a year with a total and rows by area, only
#' the rows by area are cells, and the total is their sum, so a year has no
#' cell that a more specific one splits. The axes are the data columns that
#' FIMS does not read itself and that have a level in the catch rows.
#'
#' @param catch_rows The catch rows of 1 fleet.
#' @return A tibble with 1 row per cell: `timing`, 1 column per axis with
#'   levels, and `is_zero`, whether every catch of the cell is 0.
#' @noRd
fishing_cells <- function(catch_rows) {
  axes <- Filter(function(column) {
    any(!is.na(catch_rows[[column]]))
  }, setdiff(names(catch_rows), data_columns))
  cells <- catch_rows |>
    dplyr::summarize(
      is_zero = all(.data[["observed"]] == 0),
      .by = dplyr::all_of(c("timing", axes))
    ) |>
    dplyr::arrange(.data[["timing"]])
  levels <- as.matrix(cells[axes])
  # A cell is split when another cell of its year has its levels and more.
  is_split <- vapply(seq_len(nrow(cells)), function(cell) {
    given <- !is.na(levels[cell, ])
    others <- setdiff(which(cells[["timing"]] == cells[["timing"]][cell]), cell)
    any(vapply(others, function(other) {
      identical(levels[other, given], levels[cell, given])
    }, logical(1)))
  }, logical(1))
  cells[!is_split, c("timing", axes, "is_zero")]
}

#' Set up default maturity parameters
#'
#' @description
#' This function sets up default parameters for a maturity module.
#' @param module_type A string specifying the type of maturity module. The
#'   available options are `r toString(eval(formals(setup_default_Maturity)[["module_type"]]))`.
#' @inherit setup_default_parameters
#' @return
#' A tibble containing default maturity parameters. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @export
#' @keywords setup_default_parameters
#' @seealso
#' * [setup_default_parameters()]
#' @examples
#' \dontrun{
#' default_maturity_parameters <- setup_default_Maturity(
#'   data = FIMSFrame(data_big),
#'   module_type = "Logistic"
#' )
#' }
setup_default_Maturity <- function(
  data,
  module_type = c("Logistic")
) {
  # Input checks
  is.FIMSFrame(data)
  module_type <- rlang::arg_match(module_type)

  # Developer note: All new module_type of maturity must be placed in the vector of default
  # arguments for `module_type` and their methods but be placed below in the call to
  # `switch`
  default <- switch(module_type,
    "Logistic" = setup_default_Logistic()
  ) |>
    # We don't have an option to input maturity data into FIMS, so the maturity
    # parameters aren't really estimable. The parameters should be constant for
    # now. See more details from
    # https://github.com/orgs/NOAA-FIMS/discussions/944.
    dplyr::mutate(
      estimation_type = "constant",
      module_name = "Maturity"
    )
}

#' Set up default Beverton--Holt recruitment parameters
#'
#' @description
#' This function sets up default parameters for a Beverton--Holt recruitment
#' relationship. Parameters include the natural log of unfished recruitment,
#' the logit transformation of the slope of the stock--recruitment curve to
#' keep it between zero and one, and the time series of stock--recruitment
#' deviations on the natural log scale.
#' @param distribution A string specifying the distribution for the stock--recruitment
#'   deviations. The default is `Dnorm`.
#' @inherit setup_default_parameters
#' @return
#' A tibble containing default recruitment parameters. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @seealso
#' * [setup_default_parameters()]
#' @noRd
#' @examples
#' \dontrun{
#' default_recruitment_parameters <- FIMS:::setup_default_BevertonHoltRecruitment(
#'   data = FIMSFrame(data_big),
#'   distribution = "Dnorm"
#' )
#' }
setup_default_BevertonHoltRecruitment <- function(
  data,
  distribution = c("Dnorm")
) {
  is.FIMSFrame(data)

  # Set up default parameters for Beverton--Holt recruitment
  log_rzero <- setup_default_parameters_template(
    n_parameters = 1
  ) |>
    dplyr::mutate(
      label = "log_rzero",
      value = log(1e+06),
      estimation_type = "fixed_effects"
    )
  logit_steep <- setup_default_parameters_template(
    n_parameters = 1
  ) |>
    dplyr::mutate(
      label = "logit_steep",
      value = -log(1.0 - 0.75) + log(0.75 - 0.2),
      estimation_type = "constant"
    )

  log_devs <- setup_default_parameters_template(
    n_parameters = get_n_years(data) - 1
  ) |>
    dplyr::mutate(
      # TODO: should this be log_recruit_dev to match output?
      label = "log_devs",
      value = 0.0,
      timing = (get_start_year(data) + 1):get_end_year(data),
      estimation_type = "random_effects",
      distribution_type = "process",
      distribution = .env$distribution
    )
  if (is.na(distribution)) {
    log_devs <- log_devs |>
      dplyr::rows_update(
        tibble::tibble(
          label = "log_devs",
          timing = (get_start_year(data) + 1):get_end_year(data),
          estimation_type = "constant",
          distribution_type = NA_character_
        ),
        by = c("label", "timing")
      )
  }

  default <- dplyr::bind_rows(
    log_rzero,
    logit_steep,
    log_devs
  ) |>
    dplyr::mutate(
      module_name = "Recruitment",
      module_type = "BevertonHolt"
    )
}

#' Set up default DnormDistribution parameters
#'
#' @description
#' This function sets up default parameters to calculate the density of a
#' normal distribution, i.e., `DnormDistribution`, module.
#' @param value A real number that is passed to `log_sd`. The default value is
#'   `0.1`.
#' @param input_type A string specifying the input type. The available options
#'   are
#'   `r toString(formals(setup_default_DnormDistribution)[["input_type"]])`.
#'   The default is
#'   `r toString(formals(setup_default_DnormDistribution)[["input_type"]][1])`.
#' @inherit setup_default_parameters
#' @return A tibble containing the default DnormDistribution parameters.
#' See \code{\link{setup_default_parameters}} for full column descriptions.
#' @seealso
#' * [setup_default_parameters()]
#' @noRd
setup_default_DnormDistribution <- function(
  value = 0.1,
  data,
  input_type = c("data", "process", "prior")
) {
  # Input checks
  is.FIMSFrame(data)
  input_type <- rlang::arg_match(input_type)

  # Set up default parameters
  default <- setup_default_parameters_template(
    n_parameters = length(value)
  ) |>
    # Add the module type and label
    dplyr::mutate(
      label = "log_sd",
      value = !!value,
      estimation_type = "constant",
      distribution_type = input_type,
      distribution = "Dnorm"
    )
}

#' Set up default DlnormDistribution parameters
#'
#' @description
#' This function sets up default parameters to calculate the density of a
#' log-normal distribution, i.e., `DlnormDistribution`, module.
#' @param value Default value for `log_sd`.
#' @param input_type A string specifying the input type. The available options
#'   are
#'   `r toString(formals(setup_default_DlnormDistribution)[["input_type"]])`.
#'   The default is
#'   `r toString(formals(setup_default_DlnormDistribution)[["input_type"]][1])`.
#' @inherit setup_default_parameters
#' @return A tibble containing the default DlnormDistribution parameters.
#' See \code{\link{setup_default_parameters}} for full column descriptions.
#' @seealso
#' * [setup_default_parameters()]
#' @noRd
setup_default_DlnormDistribution <- function(
  value = 0.1,
  data,
  input_type = c("data", "process", "prior")
) {
  # Input checks
  is.FIMSFrame(data)
  # TODO: Determine if value can be a vector?
  if (!is.numeric(value) || any(value <= 0, na.rm = TRUE)) {
    cli::cli_abort(c(
      "i" = "Inputs to {.var value} must be positive and numeric.",
      "x" = "{.var value} is {.var {value}}."
    ))
  }
  input_type <- rlang::arg_match(input_type)

  log_value <- log(value)
  # Create the default list with log standard deviation
  default <- setup_default_parameters_template(
    n_parameters = get_n_years(data)
  ) |>
    # Add the module label and value
    dplyr::mutate(
      label = "log_sd",
      value = log_value
    )

  default <- default |>
    dplyr::mutate(
      estimation_type = "constant",
      distribution_type = input_type,
      distribution = "Dlnorm"
    )
}

#' Set up default recruitment parameters
#'
#' @description
#' This function sets up default parameters for a recruitment module.
#'
#' @param module_type A string specifying the type of recruitment model. The
#'   available options are
#'   `r toString(eval(formals(setup_default_Recruitment)[["module_type"]]))`.
#' @param distribution A string specifying the distribution for the recruitment process.
#'   The available options are
#'   `r toString(eval(formals(setup_default_Recruitment)[["distribution"]]))`.
#' @inherit setup_default_parameters
#' @return
#' A tibble containing default recruitment parameters. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @export
#' @keywords setup_default_parameters
#' @seealso
#' * [setup_default_parameters()]
#' @examples
#' \dontrun{
#' default_recruitment_parameters <- setup_default_Recruitment(
#'   data = FIMSFrame(data_big),
#'   module_type = "BevertonHolt",
#'   distribution = "Dnorm"
#' )
#' }
setup_default_Recruitment <- function(
  data,
  module_type = c("BevertonHolt"),
  distribution = c("Dnorm", NA_character_)
) {
  # Input checks
  # TODO: extend this code when there is more than one form of recruitment
  #       (i.e., multiple populations)
  is.FIMSFrame(data)
  module_type <- rlang::arg_match(module_type)
  distribution <- rlang::arg_match(distribution)

  # Set up default parameters based on the recruitment form
  # NOTE: All new forms of recruitment must be placed in the vector of default
  # arguments for `form` and their methods but be placed below in the call to
  # `switch`
  module_type_default <- switch(module_type,
    "BevertonHolt" = setup_default_BevertonHoltRecruitment(data, distribution)
  )

  # Keep an empty tibble with the same columns so bind_rows() always works.
  distribution_default <- module_type_default |>
    dplyr::slice(0)

  if (!is.na(distribution)) {
    distribution_default <- switch(distribution,
      "Dnorm" = setup_default_DnormDistribution(
        data = data,
        input_type = "process"
      )
    )
    distribution_default <- distribution_default |>
      dplyr::rows_update(
        tibble::tibble(
          label = "log_sd",
          estimation_type = "fixed_effects"
        ),
        by = "label"
      )
  }

  default <- dplyr::bind_rows(module_type_default, distribution_default) |>
    tidyr::fill(dplyr::all_of(c("module_name", "module_type")))
}
