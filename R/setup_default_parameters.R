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
#' functions for data, catchability, fleet, selectivity, recruitment,
#' maturity, growth, natural mortality, initial numbers, and population
#' components, then combines those defaults into one tibble.
#' You can modify the returned tibble before fitting a model (for example,
#' updating maturity and selectivity parameter values).
#'
#' Growth defaults are chosen from the data. Models with population
#' weight-at-age data (rows with `fleet = NA`) default to `"EWAA"`. Models
#' without them but with length-composition data default to
#' `"VonBertalanffySchnute"`. The function warns when such data have
#' weight-at-age rows only under a fleet name and fixed age-to-length
#' conversion rows, as data written for EWAA do. With either default, a
#' fleet's own weight-at-age rows give its catch and index weight.
#'
#' Maturity defaults are also chosen from the data. Models with
#' `maturity_at_age` data default to `"Empirical"` maturity, models with
#' `maturity_at_length` data to `"EmpiricalAtLength"` maturity, and all other
#' models to `"Logistic"` maturity.
#'
#' By default, numbers at age in the first year are the unfished numbers at
#' age, scaled by the recruitment deviations of the cohorts in them (the
#' `"Equilibrium"` form of [setup_default_InitialNumbers()]).
#'
#' No fleet has retention rows, so every fleet keeps every fish it catches.
#' Add them with [setup_default_Retention()].
#'
#' @param data A `FIMSFrame` object returned from running [FIMSFrame()] on
#'   your long input data.
#' @param initial_numbers A string specifying the form of the initial numbers
#'   at age. Allowable forms include
#'   `r toString(names(initial_numbers_forms))` and the default is
#'   `r formals(setup_default_parameters)[["initial_numbers"]]`.
#'   `"Equilibrium"` writes `log_devs` from `n_ages - 2` years before the
#'   first model year, and `"Free"` from the 2nd model year (see
#'   [setup_default_InitialNumbers()]).
#' @return
#' A `tibble` containing default parameter values and metadata for your model.
#' Key columns are listed below:
#' \describe{
#'   \item{\code{module_name}:}{The name of the FIMS module (e.g.,
#'     "Data", "Selectivity", "Recruitment", "Growth", "Maturity"). These
#'     entries are always written in PascalCase to match the names used in the
#'     model code.}
#'   \item{\code{fleet}:}{The name of the fleet the module applies to. This
#'     will be `NA` for non-fleet-specific modules like "Recruitment".}
#'   \item{\code{module_type}:}{The specific type of the module (e.g.,
#'     "Logistic" for a "Selectivity" module). This column will always be written
#'     in PascalCase to match the names used in the model code.}
#'   \item{\code{dimension}:}{The bins a "Selectivity" or "Retention" curve
#'     reads: "age" or "length". A length-structured model reads only
#'     "length". Every row of a fleet's module gives the same value. It is
#'     `NA` for every other module.}
#'   \item{\code{label}:}{The parameter name (e.g., "inflection_point").}
#'   \item{\code{age}:}{The age the parameter applies to. `NA` gives 1
#'     value for every age. Only values the model reads by age, such as
#'     `M` and `sel_at_age`, can have an age.}
#'   \item{\code{length}:}{The length bin the parameter applies to.}
#'   \item{\code{timing}:}{The timing step (year) the parameter applies to.
#'     `NA` gives 1 value for every year. A parameter that varies by year
#'     needs 1 row for each model year.}
#'   \item{\code{value}:}{The initial value of the parameter.}
#'   \item{\code{estimation_type}:}{The estimation type (e.g., "constant",
#'     "fixed_effects", "random_effects").}
#'   \item{\code{distribution_type}:}{The type of distribution (e.g., "data",
#'     "process"), where a process distribution can refer to a fixed effect or a
#'     random effect but it does not fit to data, e.g., recruitment deviation.}
#'   \item{\code{distribution}:}{The distribution name (e.g., "Dlnorm",
#'     "Dmultinom"). This column will always be written
#'     in PascalCase to match the names used in the model code.}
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
setup_default_parameters <- function(data, initial_numbers = "Equilibrium") {
  is.FIMSFrame(data)
  initial_numbers <- rlang::arg_match(
    initial_numbers, names(initial_numbers_forms)
  )

  fleets <- get_fleets(data)

  # Create catchability and fleet parameters, each fleet's catchability
  # rows before its fleet rows
  fleet_defaults <- purrr::map_df(
    fleets,
    function(fleet_i) {
      dplyr::bind_rows(
        setup_default_Catchability(
          data = data,
          fleet = fleet_i
        ),
        setup_default_Fleet(
          data = data,
          fleet = fleet_i
        )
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
  recruitment_defaults <- setup_default_Recruitment(
    data = data,
    initial_numbers = initial_numbers
  )

  # Create maturity parameters, using empirical maturity data by age or by
  # length if present. FIMSFrame() stops data with both.
  maturity_type <- c(
    maturity_at_age = "Empirical", maturity_at_length = "EmpiricalAtLength"
  )[intersect(maturity_data_types, get_data(data)[["type"]])]
  if (length(maturity_type) == 1) {
    cli::cli_inform(c(
      "{.val {names(maturity_type)}} rows found. Maturity defaults to
      {.val {maturity_type}}.",
      "i" = "For Logistic maturity, replace the Maturity rows:
      {.code dplyr::filter(parameters, module_name != \"Maturity\") |>
      dplyr::bind_rows(setup_default_Maturity(data, \"Logistic\"))}."
    ))
  }
  maturity_defaults <- setup_default_Maturity(
    data = data,
    module_type = if (length(maturity_type) == 1) {
      unname(maturity_type)
    } else {
      "Logistic"
    }
  )

  # Create growth parameters
  growth_module_type <- choose_default_Growth_module_type(data = data)

  growth_defaults <- setup_default_Growth(
    data = data,
    module_type = growth_module_type
  )

  # Create natural mortality parameters
  natural_mortality_defaults <- setup_default_NaturalMortality(data = data)

  # Create initial numbers at age, of the form that set the log_devs years
  # above
  initial_numbers_defaults <- setup_default_InitialNumbers(
    data = data,
    module_type = initial_numbers
  )

  # Create population parameters
  population_defaults <- setup_default_Population(data = data)

  # Compile defaults
  default_parameters <- dplyr::bind_rows(
    selectivity_defaults,
    fleet_defaults,
    recruitment_defaults,
    maturity_defaults,
    growth_defaults,
    natural_mortality_defaults,
    initial_numbers_defaults,
    population_defaults
  )
}

#' Set up default initial numbers-at-age on the log scale
#'
#' @description
#' Helper used by the `"Free"` form of initial numbers
#' (`initial_numbers_forms` in R/module_initial_numbers.R) to compute
#' `log_init_naa` from unfished recruitment and natural mortality.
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
#' # Extract R0 from recruitment defaults
#' rzero <- recruitment_defaults |>
#'   dplyr::filter(.data[["label"]] == "R0") |>
#'   dplyr::pull(.data[["value"]])
#' # Set up default initial numbers-at-age on the log scale
#' log_init_naa <- FIMS:::setup_default_log_init_naa(
#'   n_ages = get_n_ages(fims_frame),
#'   log_rzero = log(rzero),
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
    dimension = NA_character_,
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
# Population weight-at-age rows trigger EWAA. A fleet's rows are its catch and
# index weight only. Without population rows, length compositions trigger
# model-derived Growth.
choose_default_Growth_module_type <- function(data) {
  is.FIMSFrame(data)
  model_type <- get_model_type(data)
  if (model_type != "AgeStructured") {
    growth_types <- growth_types_of(model_type)
    cli::cli_inform(c(
      "Growth defaults to {.val {growth_types[1]}} in a {.val {model_type}}
      model. Review the growth values before fitting.",
      "i" = "Use {.fn setup_default_Growth} to choose a different Growth
      module explicitly."
    ))
    return(growth_types[1])
  }

  is_weight_row <- data@data[["type"]] %in% "weight_at_age"
  has_weight_at_age <- any(is_weight_row & is.na(data@data[["fleet"]]))
  weight_fleets <- unique(data@data[["fleet"]][is_weight_row])
  # Weights only under a fleet name are not the population's.
  fleet_weight_note <- c(
    "i" = "The {.var weight_at_age} rows all have a fleet name
    ({.val {weight_fleets}}), so they give only each fleet's catch and index
    weight, not the population weight at age.",
    "i" = "For EWAA growth, which reads the population weight at age from the
    data, give the population rows {.code fleet = NA}.",
    "i" = "Use {.code dplyr::count(dplyr::filter(data, type ==
    'weight_at_age'), fleet)} to see the rows for each fleet."
  )
  has_fleet_weight_only <- any(is_weight_row) && !has_weight_at_age
  has_length_comp <- any(data@data$type == "length_comp", na.rm = TRUE)
  has_fixed_age_length_conversion <- any(data@data$type == "age_to_length_conversion", na.rm = TRUE)

  if (has_weight_at_age) {
    cli::cli_inform(
      "Population weight-at-age rows ({.code fleet = NA}) found. Growth
      defaults to {.val EWAA}."
    )

    return("EWAA")
  }

  if (has_length_comp && has_fixed_age_length_conversion) {
    # Fixed conversion rows are read only by EWAA, so with weights only under
    # a fleet name these are likely data meant for EWAA. Growth at its default
    # values would give the population weight at age, not those rows.
    if (has_fleet_weight_only) {
      cli::cli_warn(c(
        "!" = "Growth defaults to {.val VonBertalanffySchnute}, which does not
        read the fixed age-to-length conversion rows.",
        fleet_weight_note
      ))
    }
    cli::cli_inform(c(
      "Length compositions and fixed age-to-length conversion rows found, but population weight-at-age rows ({.code fleet = NA}) are absent.",
      "i" = "Growth defaults to {.val VonBertalanffySchnute}; length compositions will use the Growth-derived age-to-length conversion, not the supplied fixed conversion.",
      "i" = "Use {.fn setup_default_Growth} to choose a different Growth module explicitly."
    ))

    return("VonBertalanffySchnute")
  }

  if (has_length_comp) {
    cli::cli_inform(c(
      "Length compositions found and population weight-at-age rows ({.code fleet = NA}) are absent.",
      "i" = "Growth defaults to {.val VonBertalanffySchnute}. Review Growth and length-weight parameter values before fitting.",
      "i" = "Use {.fn setup_default_Growth} to choose a different Growth module explicitly."
    ))

    return("VonBertalanffySchnute")
  }

  cli::cli_abort(c(
    "Population weight-at-age rows ({.code fleet = NA}) are absent and length compositions are absent.",
    "x" = "FIMS cannot choose a default Growth module from the available data.",
    if (has_fleet_weight_only) fleet_weight_note,
    "i" = paste(
      "Use {.fn setup_default_Growth} to choose a Growth module explicitly,",
      "or provide population weight-at-age data for the default {.val EWAA}",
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
#' @details
#' `"VonBertalanffySchnute"` is von Bertalanffy growth through the mean
#' lengths at 2 reference ages (Schnute 1981).
#'
#' `"VonBertalanffySchnute"` parameters can vary by year, except the
#' reference ages and the delta-method SDs and correlations. Give 1 row per
#' model year, with the year in `timing`. Length is then carried along each
#' cohort: fish keep their length from the year before and add 1 year of
#' growth. Year y's parameters grow each cohort from year y to y + 1. A
#' change in 1 year changes the length of each cohort in every later year,
#' rather than redrawing the growth curve for every age.
#' In the first model year every age is on that year's curve. In every year
#' the ages up to the young reference age a1 are on that year's curve, and
#' so is the youngest age above a1 when a1 is not a model age. So when a1 is
#' a model age, as by default, k in year 20 first shows in mean length at
#' age at the start of year 21. When a1 is 1.5, k in year 20 already shows in
#' year 20 at age 2. A catch or survey at fraction f of year 20, such as a
#' catch at 0.5, uses each cohort's length after f of a year of growth on
#' year 20's values. So k in year 20 shows in that year's catch. The SD of
#' length at age and the length-weight values act in their own year.
#'
#' The oldest age is a plus group. It takes the length of the fish that
#' enter it, the age before it grown 1 year, and does not average in the
#' fish already in it. So its length can drop from 1 year to the next even
#' when no fish shrink.
#'
#' `"LinearGammaIncrement"` and `"LinearNormalIncrement"` give the mean
#' length 1 year after a length \eqn{L} as a linear increment,
#' \deqn{m(L) = L + a + b L,}
#' where:
#' * \eqn{a} is `increment_intercept`, and
#' * \eqn{b} is `increment_slope`, below 0 when larger fish grow less.
#'
#' The mean increment, \eqn{a + b L}, is 0 at \eqn{L = -a / b}. The length
#' 1 year later is spread around \eqn{m(L)}: gamma with mean \eqn{m(L)} and
#' scale `growth_scale` for `"LinearGammaIncrement"`, so its variance is
#' \eqn{m(L)} times the scale, or normal with SD `growth_sd` for
#' `"LinearNormalIncrement"`. Both spreads follow
#' [GMACS](https://github.com/GMACS-project/GMACS_Assessment_code), a model
#' for crab assessments.
#'
#' Recruits have the same kind of spread, with mean `recruit_mean_length`
#' and `recruit_scale` or `recruit_sd`. Both forms run in either model type.
#' `"LinearGammaIncrement"` is the default of a length-structured model.
#' * In a length-structured model, the fish of a length bin start at its
#'   midpoint and grow at the end of each year. The share that ends in each
#'   bin is the spread between its edges. Fish do not shrink, so a bin keeps
#'   the fish the spread puts below it, and the last bin takes the fish above
#'   its lower edge. Recruits enter the bins from the first to the one whose
#'   lower edge is `recruit_max_length`, which takes the recruits above it.
#'   Weight at length is `length_weight_a` times the bin midpoint to the power
#'   `length_weight_b`.
#' * In an age-structured model, length at the youngest age is normal with
#'   the recruits' mean and SD, and each age grows 1 year from the age before
#'   it. So each form gives the mean and SD of length at age, and weight at
#'   age as for von Bertalanffy growth. Growth steps at the year boundary, so
#'   length at age is the same all year. An age-structured model has no
#'   `recruit_max_length` row.
#'
#' Fish near \eqn{-a / b} differ between the 2 model types. In a
#' length-structured model, fish do not shrink, so the spread carries some of
#' them past \eqn{-a / b} each year. In an age-structured model, the mean
#' length at age approaches \eqn{-a / b}.
#'
#' The increment, the spread, and the length-weight values can vary by year.
#' Year \eqn{y}'s values grow every fish alive at the end of year \eqn{y},
#' in both model types. The recruit values do not vary by year.
#'
#' The default values are starting points from 2 lengths, \eqn{L_1} and
#' \eqn{L_n}. In a length-structured model, \eqn{L_1} is the midpoint of the
#' first population length bin and \eqn{L_n} the lower edge of the last. In
#' an age-structured model, they are 275 and 725, the von Bertalanffy
#' defaults. `increment_slope` is -0.2 and `increment_intercept` is 0.2
#' \eqn{L_n}, so the mean increment is 0 at \eqn{L_n}. 1 year of growth has
#' a CV of 0.1 at \eqn{L_n}, and the recruits a CV of 0.1 at \eqn{L_1}.
#' `recruit_max_length` is \eqn{L_n}, so recruits can enter any bin.
#' `increment_intercept` and `increment_slope` are estimated.
#' @param data A `FIMSFrame` object returned from running [FIMSFrame()] on
#'   your long input data. Required for every module type but `"EWAA"`.
#' @param module_type A character string specifying the type of growth module.
#'   The default is `"EWAA"`.
#' @return
#' A tibble containing default growth parameters. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @references
#' Schnute, J. 1981. A versatile growth model with statistically stable
#' parameters. Canadian Journal of Fisheries and Aquatic Sciences 38(9):
#' 1128-1140. \doi{10.1139/f81-153}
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
  module_type = c(
    "EWAA", "VonBertalanffySchnute", "LinearGammaIncrement",
    "LinearNormalIncrement"
  )
) {
  # Input check
  module_type <- rlang::arg_match(module_type)

  if (identical(module_type, "EWAA")) {
    if (!is.null(data)) {
      is.FIMSFrame(data)

      has_weight_at_age <- any(
        data@data[["type"]] %in% "weight_at_age" & is.na(data@data[["fleet"]])
      )

      if (!has_weight_at_age) {
        cli::cli_abort(c(
          "{.val EWAA} Growth requires empirical weight-at-age data for the
          population, rows with {.code fleet = NA}.",
          "i" = "Rows with a fleet name give only that fleet's catch and index
          weight.",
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
      "{.fn setup_default_Growth} requires {.var data} when
      {.code module_type = \"{module_type}\"}.",
      "i" = "Its defaults use the model ages or length bins."
    ))
  }

  is.FIMSFrame(data)
  if (module_type %in% c("LinearGammaIncrement", "LinearNormalIncrement")) {
    return(increment_growth_defaults(data, module_type))
  }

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
  # The delta-method option (delta_method_length_sd()) is not used in the
  # default setup, because it needs to be re-derived for the traditional von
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

#' The default rows of an increment growth form
#'
#' The values come from the lengths of the model (setup_default_Growth()).
#'
#' @param data A FIMSFrame.
#' @param module_type `"LinearGammaIncrement"` or `"LinearNormalIncrement"`.
#' @return The Growth rows of the parameter tibble.
#' @noRd
increment_growth_defaults <- function(data, module_type) {
  is_length_model <- get_model_type(data) == "LengthStructured"
  if (is_length_model) {
    lower_edges <- population_length_bins(get_data(data))
    smallest <- length_bin_midpoints(lower_edges)[1]
    largest <- max(lower_edges)
  } else {
    smallest <- 275
    largest <- 725
  }
  spread <- if (module_type == "LinearGammaIncrement") "scale" else "sd"
  # A CV of 0.1: the gamma variance is the mean times the scale.
  spread_value <- function(mean_length) {
    if (spread == "scale") 0.01 * mean_length else 0.1 * mean_length
  }
  labels <- c(
    "increment_intercept", "increment_slope", paste0("growth_", spread),
    "recruit_mean_length", paste0("recruit_", spread),
    if (is_length_model) "recruit_max_length",
    "length_weight_a", "length_weight_b"
  )
  values <- c(
    0.2 * largest, -0.2, spread_value(largest), smallest,
    spread_value(smallest), if (is_length_model) largest, 2.5e-11, 3
  )
  setup_default_parameters_template(n_parameters = length(labels)) |>
    dplyr::mutate(
      module_name = "Growth",
      module_type = .env$module_type,
      label = labels,
      age = NA_real_,
      value = values,
      estimation_type = dplyr::if_else(
        labels %in% c("increment_intercept", "increment_slope"),
        "fixed_effects", "constant"
      )
    )
}

#' Set up default population parameters
#'
#' @description
#' This function sets up default parameters for a population module.
#' @details
#' The function creates a tibble of the default proportion of females, and
#' checks that it is valid. Natural mortality and the initial numbers at age
#' are modules of their own (see [setup_default_NaturalMortality()] and
#' [setup_default_InitialNumbers()]).
#' @param proportion_female A numeric value or vector (length equal to the
#' number of ages) between 0 and 1 specifying the proportion of each age that
#' is female, which scales spawning biomass. Default is `0.5`.
#' @inheritParams setup_default_parameters
#' @return
#' A tibble of default population configurations, the proportion of females.
#' See \code{\link{setup_default_parameters}} for full column descriptions.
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
  proportion_female = 0.5
) {
  # Input checks
  is.FIMSFrame(data)

  # Extract necessary values from data
  n_ages <- get_n_ages(data)
  ages <- get_ages(data)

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

  # Create a list of default parameters
  default <- setup_default_parameters_template(
    n_parameters = length(proportion_female)
  ) |>
    # Add the label, value, and estimation type
    dplyr::mutate(
      label = "proportion_female",
      age = if (length(proportion_female) == 1) NA_real_ else ages,
      value = .env$proportion_female,
      estimation_type = "constant",
      module_name = "Population"
    )
}

#' Set up default selectivity parameters
#'
#' @description
#' This function sets up default parameters for a selectivity module.
#'
#' `"DoubleNormal"` is the double normal with a plateau of Methot and Wetzel
#' (2013). It has 6 estimated rows: `peak`, `plateau_fraction`, `width_asc`,
#' `width_desc`, `selectivity_first`, and `selectivity_last`.
#'
#' Its 3 constant rows tie the curve to the bins: `first_bin` and `last_bin`,
#' where `selectivity_first` and `selectivity_last` apply, and `bin_width`,
#' the shortest plateau. They start at the first and last bin and the median
#' bin width, and they cannot be estimated. See `vignette("fims-length")`.
#' @param fleet A string specifying the name of the fleet for which selectivity
#'   parameters are being created.
#' @param module_type A string specifying the desired form of selectivity. Allowable
#'   forms include `r toString(names(selectivity_forms))` and the default is
#'   `r formals(setup_default_Selectivity)[["module_type"]]`.
#' See \code{\link{setup_default_parameters}} for full column descriptions.
#' @param dimension The bins the curve reads, written in the `dimension`
#'   column of every row: "age" or "length". `NULL`, the default, gives the
#'   model's own bins, ages in an age-structured model and length bins in a
#'   length-structured model. In an age-structured model, a curve by length
#'   is read through the length at age of growth, such as
#'   `"VonBertalanffySchnute"`, and its defaults start from the fleet's own
#'   length bins.
#' @references Methot, R.D., and Wetzel, C.R. 2013. Stock synthesis: a
#'   biological and statistical framework for fish stock assessment and
#'   fishery management. Fisheries Research 142: 86-99.
#'   \doi{10.1016/j.fishres.2012.10.012}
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
  module_type = "Logistic",
  dimension = NULL
) {
  # Input checks
  is.FIMSFrame(data)
  assert_presence_of_fleet(data, fleet)

  # The forms and their default rows are in selectivity_forms in
  # R/module_selectivity.R.
  module_type <- rlang::arg_match(module_type, names(selectivity_forms))
  dimension <- curve_dimension(data, dimension)
  default <- form_rows(
    selectivity_forms, module_type, data, form_bins(data, dimension, fleet)
  ) |>
    dplyr::mutate(
      module_name = "Selectivity",
      fleet = .env$fleet,
      dimension = .env$dimension
    )
}

#' The bins a fleet's selectivity or retention curve reads
#'
#' @inheritParams setup_default_Selectivity
#' @return The dimension: "age" or "length".
#' @noRd
curve_dimension <- function(data, dimension) {
  model_type <- get_model_type(data)
  bins <- model_bins[[model_type]]
  dimension <- dimension %||% bins[["column"]]
  allowed <- bins[["curve_dimensions"]]
  if (!rlang::is_string(dimension) || !dimension %in% allowed) {
    cli::cli_abort(c(
      "x" = "{.arg dimension} is {.val {dimension}}, but the curves of a
      {.val {model_type}} model read {.or {.val {allowed}}}.",
      "i" = "{.arg dimension} names the bins the curve reads. Leave it
      {.code NULL} for the model's own bins."
    ))
  }
  dimension
}

#' Set up default catchability parameters
#'
#' @description
#' This function sets up default parameters for the catchability module of a
#' fleet. Catchability (q) scales the fleet's expected index. Let E be the
#' expected index without q, in the units of the fleet's index data. The
#' forms are:
#' * `"Linear"`: the expected index is `q * E`. `q` starts at 1
#'   and can vary by year or by axis level, for example with [add_process()],
#'   and can have a prior ([add_priors()]).
#' * `"Power"`: the expected index is `q * E^(1 + power)`, the power
#'   link of Stock Synthesis (Methot and Wetzel 2013). `power < 0` means the
#'   index changes more slowly
#'   than the population (hyperstability), and `power > 0` faster
#'   (hyperdepletion). `power` starts at 0 and is constant, so the form
#'   starts as `"Linear"`. Set its `estimation_type` to `"fixed_effects"` to
#'   estimate it.
#'
#' A fleet with no survey data, such as an index, has every catchability row
#' constant, as its q scales no data.
#'
#' @param fleet A character. Name of the fleet.
#' @param module_type A string specifying the form of catchability. Allowable
#'   forms include `r toString(names(catchability_forms))` and the default is
#'   `r formals(setup_default_Catchability)[["module_type"]]`.
#' @inherit setup_default_parameters
#' @return A tibble containing the default catchability parameters. See
#'   \code{\link{setup_default_parameters}} for full column descriptions.
#' @references
#' Methot, R.D. and Wetzel, C.R. 2013. Stock synthesis: a biological and
#' statistical framework for fish stock assessment and fishery management.
#' Fisheries Research 142: 86-99. \doi{10.1016/j.fishres.2012.10.012}
#' @export
#' @seealso
#' * [setup_default_parameters()]
#' @keywords setup_default_parameters
#' @examples
#' \dontrun{
#' default_catchability_parameters <- setup_default_Catchability(
#'   data = FIMSFrame(data_big),
#'   fleet = "survey1",
#'   module_type = "Power"
#' )
#' }
setup_default_Catchability <- function(
  data,
  fleet,
  module_type = "Linear"
) {
  # Input checks
  is.FIMSFrame(data)
  assert_presence_of_fleet(data, fleet)

  # The forms and their default rows are in catchability_forms in
  # R/module_catchability.R.
  module_type <- rlang::arg_match(module_type, names(catchability_forms))
  default <- form_rows(catchability_forms, module_type, data) |>
    dplyr::mutate(
      module_name = "Catchability",
      fleet = .env$fleet
    )
  fleet_rows <- get_data(data) |>
    dplyr::filter(.data$fleet == .env$fleet)
  fleet_types <- unique(fleet_rows[["type"]])
  # q scales the expected values of survey data, the data types with
  # `source` "survey" (R/data_types.R), such as an index.
  if (any(fleet_types %in% data_types_with("source", "survey"))) {
    return(default)
  }
  dplyr::mutate(default, estimation_type = "constant")
}

#' Set up default retention parameters
#'
#' @description
#' This function sets up default parameters for the retention module of a
#' fleet. Retention is the share of the fleet's catch at age that it keeps.
#' The rest is discarded, and `discard_mortality` is the share of discards
#' that die. A fleet with no retention rows keeps every fish it catches, so
#' [setup_default_parameters()] writes none.
#'
#' Retention at age is `asymptote * form(age)`, where the
#' form is a selectivity form, such as `"Logistic"`. The rows are:
#' * The form's parameters, as [setup_default_Selectivity()] writes them.
#' * `asymptote`: the highest share kept, where the form is 1, between 0
#'   and 1. It is estimated on the logit scale. It starts at `plogis(20)`,
#'   so all but 2e-9 of those fish are kept. Use `plogis(-20)` for a fleet
#'   that discards every fish. It has 1 value, or 1 per year.
#' * `discard_mortality`: from 0 to 1, as 1 row for all ages or 1 per age. It
#'   starts at 1. Give rows by year (`timing`) for a share that changes, such
#'   as after a change in how fish are released. It comes from studies
#'   outside the model, so it is always constant. Keep it at 1 when the
#'   discarded catch data count only the discards that die.
#'
#' A fleet with retention has 2 F. Capture F is the rate at which it catches
#' fish, from `Fmort` and selectivity. Total catch data (`catch` rows
#' with no `disposition`) are fit to the catch from capture F, every fish
#' caught, so total catch and compositions with no `disposition` are of all
#' catch, including fish released alive.
#'
#' Removal F is the rate at which the fleet kills fish, the kept fish and the
#' discards that die: capture F * (d + (1 - d) * R), with R the retention at
#' age and d the `discard_mortality`. Total mortality Z adds removal F. With
#' `discard_mortality` 1, removal F is capture F.
#'
#' Retention and removal F follow the FIMS discards design by Christopher M.
#' Legault, Ian G. Taylor, Kyle W. Shertzer, Jon K. T. Brodziak, Nathan R.
#' Vaughan and Matthew Supernaw.
#'
#' Every row starts constant. With `discard_mortality` 1, total catch data
#' say nothing about retention. Below 1 they inform it only through Z.
#' [initialize_fims()] warns when a fleet estimates retention with
#' `discard_mortality` 1 and no retained or discarded catch or composition
#' data above 0 that inform it in the years and levels it covers.
#'
#' Retained and discarded catch data, `catch` rows with the `disposition`
#' "retained" or "discarded", inform retention directly: the expected retained
#' catch is R times the catch at age, and the expected discarded catch, every
#' discarded fish alive or dead, is (1 - R) times the catch at age. Shares of
#' the catch retained or discarded, `catch` rows with a `disposition` and the
#' `unit` `"proportion_mt"` or `"proportion_number"`, inform it too. A fleet
#' needs Retention rows to fit discarded catch, a share, or catch and retained
#' catch in the same year, and [initialize_fims()] stops otherwise. To
#' estimate `asymptote`, start it below `plogis(20)`, such as at 0.5: on the
#' logit scale it is estimated on, the share kept barely changes near
#' `plogis(20)`, so its gradient is about 0.
#'
#' Age, length and conditional age-at-length compositions with the
#' `disposition` "retained" or "discarded" inform retention: they are compared
#' with the compositions of R times the catch at age, or of (1 - R) times the
#' catch at age. Retained compositions do not inform `asymptote`, which
#' scales R at every age and so cancels in their proportions. Discarded
#' compositions inform every value. A fleet needs Retention rows to fit
#' discarded compositions, or compositions of all of its catch and of its
#' retained catch of 1 type in the same year, and [initialize_fims()] stops
#' otherwise.
#'
#' [get_estimates()] reports, by year and age:
#' * `mortality_F`: removal F, summed over the fleets.
#' * `mortality_F_capture`: capture F, summed over the fleets, when a fleet
#'   has retention.
#'
#' and, for each fleet with retention, by year, and by year and age
#' (`_at_age`):
#' * `catch_retained_numbers`, `catch_retained_weight`: the kept catch.
#' * `catch_discarded_numbers`, `catch_discarded_weight`: the discards, live
#'   and dead.
#' * `catch_discarded_dead_numbers`, `catch_discarded_dead_weight`: the
#'   discards that die.
#'
#' @param fleet A character. Name of the fleet.
#' @param module_type A string specifying the form of retention, 1 of the
#'   selectivity forms. Allowable forms include
#'   `r toString(names(selectivity_forms))` and the default is
#'   `r formals(setup_default_Retention)[["module_type"]]`.
#' @param dimension The bins the form reads, written in the `dimension`
#'   column of every row: "age" or "length". `NULL`, the default, gives the
#'   model's own bins, ages in an age-structured model and length bins in a
#'   length-structured model. In an age-structured model, retention by length
#'   is read through the length at age of growth, its defaults start from the
#'   fleet's own length bins, and `discard_mortality` is still read by age.
#' @inherit setup_default_parameters
#' @return A tibble containing the default retention parameters. See
#'   \code{\link{setup_default_parameters}} for full column descriptions.
#' @export
#' @seealso
#' * [setup_default_parameters()]
#' * [setup_default_Selectivity()]
#' @keywords setup_default_parameters
#' @examples
#' \dontrun{
#' default_retention_parameters <- setup_default_Retention(
#'   data = FIMSFrame(data_big),
#'   fleet = "fleet1",
#'   module_type = "Logistic"
#' )
#' }
setup_default_Retention <- function(
  data,
  fleet,
  module_type = "Logistic",
  dimension = NULL
) {
  # Input checks
  is.FIMSFrame(data)
  assert_presence_of_fleet(data, fleet)

  # The forms and their default rows are in selectivity_forms in
  # R/module_selectivity.R. The Retention labels are in R/module_retention.R.
  module_type <- rlang::arg_match(module_type, names(selectivity_forms))
  dimension <- curve_dimension(data, dimension)
  retention_rows <- setup_default_parameters_template(
    n_parameters = length(retention_labels)
  ) |>
    dplyr::mutate(
      module_type = .env$module_type,
      label = retention_labels,
      # An asymptote of plogis(20) keeps every fish where the form is 1, and
      # discard_mortality 1 has every discard die.
      value = dplyr::case_when(
        label == "asymptote" ~ stats::plogis(20),
        label == "discard_mortality" ~ 1
      )
    )
  dplyr::bind_rows(
    form_rows(
      selectivity_forms, module_type, data, form_bins(data, dimension, fleet)
    ),
    retention_rows
  ) |>
    dplyr::mutate(
      module_name = "Retention",
      fleet = .env$fleet,
      dimension = .env$dimension,
      estimation_type = "constant"
    )
}

#' Set up default fleet parameters
#'
#' @description
#' This function sets up default parameters for a fleet module, including
#' fishing mortality (Fmort) for fleets. Fmort is the annual F, estimated on
#' the log scale. Catchability is a module of its own (see
#' [setup_default_Catchability()]).
#'
#' Fleets with catch data (`catch` rows of any `disposition`) have Fmort set
#' to "fixed_effects" at exp(-3), even if they also have index data. Fleets
#' without catch data, including composition-only fleets, have Fmort set to
#' "constant" at exp(-200).
#'
#' In a year and level in which the fleet caught nothing, a catch of 0 or
#' retained and discarded catch both 0, Fmort is also "constant" at
#' exp(-200), so fishing mortality is effectively 0 there. A retained or
#' discarded catch of 0 alone keeps Fmort estimated, because the fleet may
#' still have fished, as a bycatch fleet that keeps nothing does.
#' [initialize_fims()] warns there, because no catch data inform F in that
#' year.
#'
#' A fleet with no Retention parameters (rows from [setup_default_Retention()])
#' keeps every fish, so its retained catch is its catch. Set its Fmort in a
#' year with a retained catch of 0 to "constant" at exp(-200) by hand.
#'
#' A fleet gets 1 Fmort for each year and set of levels, such as a sex or an
#' area, in its total catch rows (`catch` rows with `disposition` `NA`). Each
#' level goes in a column of the same name, such as `sex`. With no total
#' catch rows, it gets them from its retained and discarded catch rows. So
#' retained catch of males only, with a catch of both sexes, still gives 1
#' Fmort a year. Shares of the catch retained or discarded (`unit`
#' `"proportion_mt"` or `"proportion_number"`) are not amounts, so they set
#' no Fmort rows.
#'
#' A year with catch by area and a sum over areas gets Fmort by area only.
#'
#' For F by sex, give `catch` by sex, or write Fmort rows by level with
#' [add_process()]. Every data column that FIMS does not read itself, such as
#' `area`, is taken as an axis, except a name [add_partition()] reserves, such
#' as `season`. Remove a column that is not an axis.
#'
#' [add_partition()] keeps the levels of the Fmort rows. A fleet with
#' catch data also gets 1 `Fmort_multiplier` row, fixed at 1 with `NA` on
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

  # Set up default parameters for fishing mortality: 1 per year for a fleet
  # without catch, and 1 per catch cell for a fleet with catch
  # (fishing_cells()), from the catch rows named in the roxygen above. A
  # share of the catch is not an amount, so it sets no cell. FIMSFrame()
  # stops a fleet with shares and no amounts.
  cells <- if (has_catch) {
    # F is by year, so a catch row's cell is its year, not the start of its
    # fishing window.
    amount_rows <- fleet_rows |>
      dplyr::filter(.data[["type"]] == "catch") |>
      dplyr::mutate(timing = .data[["year"]]) |>
      with_data_set_types() |>
      dplyr::filter(.data[["type"]] %in% catch_amount_types)
    cell_rows <- if ("catch" %in% amount_rows[["type"]]) {
      dplyr::filter(amount_rows, .data[["type"]] == "catch")
    } else {
      amount_rows
    }
    fishing_cells(cell_rows, amount_rows)
  } else {
    tibble::tibble(
      timing = get_start_year(data):get_end_year(data), is_zero = FALSE
    )
  }
  fmort_default <- setup_default_parameters_template(
    n_parameters = nrow(cells)
  ) |>
    dplyr::mutate(
      module_name = "Fleet",
      fleet = .env$fleet,
      label = "Fmort",
      # The data store years as doubles, and the parameter tibble as
      # integers.
      timing = as.integer(cells[["timing"]]),
      value = if (has_catch) exp(-3) else exp(-200),
      estimation_type = if (has_catch) "fixed_effects" else "constant"
    ) |>
    dplyr::bind_cols(dplyr::select(cells, -dplyr::any_of(c("timing", "is_zero"))))

  # A cell in which the fleet caught nothing (caught_nothing()) means the
  # fleet did not fish there. Nothing in the data informs F then, so F is
  # fixed at effectively 0 with the same exp(-200) used for fleets without
  # catch, rather than estimated. It is above 0, the lower bound of F.
  fmort_default <- fmort_default |>
    dplyr::mutate(
      value = dplyr::if_else(cells[["is_zero"]], exp(-200), .data$value),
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
    fmort_default,
    multiplier_default
  )
}

#' The catch cells of 1 fleet: 1 fishing mortality per cell
#'
#' The rows that set the cells are named in setup_default_Fleet(). A cell is a
#' year and the axis levels of that year's rows, so catch by area gives the
#' fleet its own F in each area that year. FIMSFrame() gives every year a row
#' of each of the fleet's catch dispositions, with -999 and NA on every axis
#' for a missing year, so a year with no catch keeps 1 F over the categories
#' the fleet fishes.
#'
#' In a year with a total and rows by area, only the rows by area are cells,
#' and the total is their sum, so a year has no cell that a more specific one
#' splits. This runs before add_partition() names the axes. It treats as an
#' axis each data column that FIMS does not read, that has a level in the
#' rows, and whose name add_partition() allows. check_fishing_columns() stops
#' the build when such a column is not named in add_partition() and changes
#' the cells.
#'
#' @param cell_rows The rows that set the cells: the fleet's catch rows with
#'   no disposition, or all its catch rows when it has none with no
#'   disposition. Their `type` is the data set type (with_data_set_types()).
#' @param amount_rows All the fleet's catch rows, with the data set type in
#'   `type`. Those at a cell's exact levels say whether the fleet caught
#'   nothing there.
#' @return A tibble with 1 row per cell: `timing`, 1 column per axis with
#'   levels, and `is_zero`, whether the fleet caught nothing in the cell
#'   (caught_nothing()).
#' @noRd
fishing_cells <- function(cell_rows, amount_rows) {
  # A reserved name, such as season, can never be an axis.
  axes_of <- function(rows) {
    Filter(function(column) {
      any(!is.na(rows[[column]]))
    }, setdiff(names(rows), c(data_columns, partition_reserved_names)))
  }
  axes <- axes_of(cell_rows)
  # Whether the fleet caught nothing in each cell, from its rows at the
  # cell's exact levels, which are NA on any other axis.
  # TODO: A cell from a -999 catch row stays estimated, and nothing warns,
  # when parts at other levels say the fleet caught nothing there: parts at
  # finer levels that are all 0, or a catch of -999 in each area with
  # retained and discarded catch both 0 at area NA. It could count as caught
  # nothing when parts of 0 cover every category of the cell.
  other_axes <- setdiff(axes_of(amount_rows), axes)
  is_at_cell_levels <- rowSums(!is.na(as.matrix(amount_rows[other_axes]))) == 0
  is_zero <- amount_rows[is_at_cell_levels, ] |>
    dplyr::summarize(
      is_zero = caught_nothing(.data[["type"]], .data[["observed"]]),
      .by = dplyr::all_of(c("timing", axes))
    )
  cells <- cell_rows |>
    dplyr::distinct(dplyr::across(dplyr::all_of(c("timing", axes)))) |>
    dplyr::arrange(.data[["timing"]]) |>
    dplyr::left_join(is_zero, by = c("timing", axes))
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

#' Set up default natural mortality parameters
#'
#' @description
#' This function sets up default parameters for the natural mortality module
#' of the population. M is the annual instantaneous rate, so the total
#' mortality is M + F. The forms are:
#' * `"AgeSpecific"`: `M` is 1 row, 0.2, for every age and year, estimated
#'   on the log scale. It can also be given by age, by year, or both, such
#'   as M at age from another study. [add_process()] gives it rows by age or
#'   year, such as `log(M) ~ 1 + (1 | year)` for 1 M per year or
#'   `log(M) ~ 1 + (1 | age:year)` with `data` for 1 M per age and year.
#' * `"WeightBased"`: M is a power of weight at age relative to the weight at
#'   a reference age:
#'   `M(a) = M_ref * (W(a) / W(reference_age))^weight_exponent`,
#'   where W is the weight at age of the population in each year, from the
#'   weight-at-age data or from length-based growth. So M at `reference_age`
#'   is `M_ref`, and a `weight_exponent` of 0 gives the same M at every age.
#'   `M_ref` starts at 0.2 and is estimated on the log scale,
#'   `weight_exponent` starts at -0.288 (Lorenzen 1996) and `reference_age`
#'   at the oldest age.
#'
#' Every row is constant. Set the `estimation_type` of `M`, `M_ref` or
#' `weight_exponent` to `"fixed_effects"` to estimate it. `reference_age` is
#' a whole age, so it is always constant.
#'
#' @param module_type A string specifying the form of natural mortality.
#'   Allowable forms include `r toString(names(natural_mortality_forms))` and
#'   the default is
#'   `r formals(setup_default_NaturalMortality)[["module_type"]]`.
#' @inherit setup_default_parameters
#' @return A tibble containing the default natural mortality parameters. See
#'   \code{\link{setup_default_parameters}} for full column descriptions.
#' @references
#' Lorenzen, K. 1996. The relationship between body weight and natural
#' mortality in juvenile and adult fish: a comparison of natural ecosystems
#' and aquaculture. Journal of Fish Biology 49(4): 627-642.
#' \doi{10.1111/j.1095-8649.1996.tb00060.x}
#' @export
#' @seealso
#' * [setup_default_parameters()]
#' @keywords setup_default_parameters
#' @examples
#' \dontrun{
#' default_natural_mortality_parameters <- setup_default_NaturalMortality(
#'   data = FIMSFrame(data_big),
#'   module_type = "WeightBased"
#' )
#' }
setup_default_NaturalMortality <- function(
  data,
  module_type = "AgeSpecific"
) {
  # Input checks
  is.FIMSFrame(data)
  # The forms and their default rows are in natural_mortality_forms in
  # R/module_natural_mortality.R.
  module_type <- rlang::arg_match(module_type, names(natural_mortality_forms))
  form_rows(natural_mortality_forms, module_type, data) |>
    dplyr::mutate(module_name = "NaturalMortality")
}

#' Set up default initial numbers at age
#'
#' @description
#' This function sets up default parameters for the initial numbers module
#' of the population: the numbers at age in the first model year, including
#' that year's recruits. The forms are:
#' * `"Equilibrium"`, the default: the unfished numbers at age
#'   \eqn{N^U_a}, unfished recruitment \eqn{R_0} times the numbers per
#'   recruit, which follow 1 recruit through the first year's natural
#'   mortality, transitions, and recruitment times, scaled by an offset and
#'   by the recruitment deviation \eqn{\epsilon} of each cohort:
#'   \deqn{N_a = N^U_a \exp\left(\delta + \epsilon_{y_1 - (a - a_1)}\right),}
#'   where \eqn{\delta} is `log_init_rzero_offset`, \eqn{a_1} is the
#'   youngest age and \eqn{y_1} is the first year. The deviations are the
#'   `log_devs` rows of [setup_default_Recruitment()], so they share its
#'   process and `sd`. Ages whose cohort has no `log_devs` row, and the
#'   plus group, use \eqn{\epsilon = 0}. To give the oldest cohorts no
#'   deviation, remove their `log_devs` rows, starting with the earliest
#'   `timing`. \eqn{\delta} starts constant at 0. The population starts
#'   unfished, with no fishing before the first year. With recruitment as
#'   `log_r` ([add_process()]), every \eqn{\epsilon} is 0, so the first year
#'   starts at the unfished age structure. `log_r` starts in the 2nd year,
#'   because the stock-recruit curve reads the spawning biomass of the year
#'   before.
#' * `"Free"`: `init_naa` has 1 estimated value per age, estimated on the
#'   log scale. The values are
#'   the unfished equilibrium of the default unfished recruitment \eqn{R_0}
#'   ([setup_default_Recruitment()]) and natural mortality \eqn{M} in the
#'   first year ([setup_default_NaturalMortality()]):
#'   \deqn{N_a = R_0 \exp\left(-\sum_{j < a} M_j\right)}
#'   for ages below the plus group, and for the plus group \eqn{A}, which
#'   accumulates survivors each year,
#'   \deqn{N_A = \frac{R_0 \exp\left(-\sum_{j < A} M_j\right)}{1 -
#'   \exp(-M_A)}.}
#'
#' @param module_type A string specifying the form of the initial numbers.
#'   Allowable forms include `r toString(names(initial_numbers_forms))` and
#'   the default is `r formals(setup_default_InitialNumbers)[["module_type"]]`.
#' @inherit setup_default_parameters
#' @return A tibble containing the default initial numbers parameters. See
#'   \code{\link{setup_default_parameters}} for full column descriptions.
#' @export
#' @seealso
#' * [setup_default_parameters()]
#' @keywords setup_default_parameters
#' @examples
#' \dontrun{
#' default_initial_numbers_parameters <- setup_default_InitialNumbers(
#'   data = FIMSFrame(data_big)
#' )
#' }
setup_default_InitialNumbers <- function(
  data,
  module_type = "Equilibrium"
) {
  # Input checks
  is.FIMSFrame(data)
  # The forms and their default rows are in initial_numbers_forms in
  # R/module_initial_numbers.R.
  module_type <- rlang::arg_match(module_type, names(initial_numbers_forms))
  form_rows(initial_numbers_forms, module_type, data) |>
    dplyr::mutate(module_name = "InitialNumbers")
}

#' Set up default maturity parameters
#'
#' @description
#' This function sets up default parameters for a maturity module.
#' @param module_type A string specifying the type of maturity module. The
#'   available options are `r toString(names(maturity_forms))`.
#'   `"Empirical"` reads the proportion mature at age from the
#'   `maturity_at_age` rows in `data`. It has no parameters, so it returns 1
#'   placeholder row. `"EmpiricalAtLength"` reads the proportion mature in
#'   each population length bin from the `maturity_at_length` rows, which can
#'   differ by category, such as a mature category with maturity 1. It also
#'   returns 1 placeholder row. An age-structured model reads their mean at
#'   age over the length at age of growth at the spawning time. `"Logistic"`
#'   is evaluated at the exact ages of the fish at the spawning time, age +
#'   `spawning_fraction`, so its `inflection_point` is an exact age at the
#'   spawning time.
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
  module_type = "Logistic"
) {
  # Input checks
  is.FIMSFrame(data)
  # The forms and their default rows are in maturity_forms in
  # R/module_maturity.R.
  module_type <- rlang::arg_match(module_type, names(maturity_forms))
  data_type <- intersect(
    maturity_data_types, maturity_forms[[module_type]][["inputs"]]
  )
  if (length(data_type) == 1 && !data_type %in% get_data(data)[["type"]]) {
    cli::cli_abort(c(
      "x" = "The data have no {.code type = \"{data_type}\"} rows.",
      "i" = "{.val {module_type}} maturity needs these rows. Add them, or use
      {.code module_type = \"Logistic\"}.",
      "i" = "Use {.code dplyr::count(get_data(data), type)} to see the types
      in the data."
    ))
  }
  default <- form_rows(maturity_forms, module_type, data) |>
    # Maturity is not in the likelihood, so its parameters cannot be estimated
    # and are set to constant. See
    # https://github.com/orgs/NOAA-FIMS/discussions/944.
    dplyr::mutate(
      estimation_type = "constant",
      module_name = "Maturity"
    )
}

#' Set up default DnormDistribution parameters
#'
#' @description
#' This function sets up default parameters to calculate the density of a
#' normal distribution, i.e., `DnormDistribution`, module.
#' @param value The sd, a number > 0. The default is 1.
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
  value = 1,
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
      label = "sd",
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
#' @param value The sd of the log values, a number > 0. The default is 0.1.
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

  default <- setup_default_parameters_template(
    n_parameters = get_n_years(data)
  ) |>
    # Add the module label and the natural sd
    dplyr::mutate(
      label = "sd",
      value = !!value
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
#' This function sets up default parameters for the recruitment module of the
#' population: a stock-recruit form, named in `module_type`, and the
#' recruitment process. The forms are:
#' * `"BevertonHolt"`, the default: the Beverton-Holt curve with steepness
#'   (Francis 1992),
#'   `R = 0.8 R0 h S / (0.2 phi0 R0 (1 - h) + S (h - 0.2))`. `R0`, unfished
#'   recruitment, starts at 1e6 and is estimated on the log scale.
#'   `steepness`, between 0.2 and 1 and estimated on the logit scale with
#'   those bounds, starts at 0.75 and is constant.
#' * `"Mean"`: recruitment of R0 in every year, with no stock-recruit
#'   relationship. `R0`, whose log is the mean of log recruitment, starts at
#'   1e6 and is estimated on the log scale.
#' * `"Ricker"`: the Ricker (1954) curve with steepness,
#'   `R = R0 (S / S0) (5 h)^(1.25 (1 - S / S0))`, with `S0 = phi0 R0`. This is
#'   `R = alpha S exp(-beta S)` with `alpha = (5 h)^1.25 / phi0` and
#'   `beta = 1.25 log(5 h) / S0`, as in WHAM (Stock and Miller 2021).
#'   `R0` starts at 1e6 and is
#'   estimated on the log scale. Ricker steepness can be above 1, so it runs
#'   from 0.2 to `steep_max`, a constant that starts at 5, and is estimated
#'   on the logit scale with those bounds. `steepness` starts at 0.75 and is
#'   constant.
#'
#' Every form has `R0`, because the unfished population starts from R0.
#'
#' The process is `log_devs`, the log deviations of recruitment from the
#' form, as random effects. Their years follow `initial_numbers`.
#' `add_process(log_r ~ (1 | year), module_name = "Recruitment", data = data)`
#' replaces them with `log_r`, log recruitment as random effects around the
#' form. With Free initial numbers, these are 2 ways to write the same model.
#'
#' @param module_type A string specifying the stock-recruit form. Allowable
#'   forms include `r toString(names(recruitment_forms))` and the default is
#'   `r formals(setup_default_Recruitment)[["module_type"]]`.
#' @param distribution A string specifying the distribution for the recruitment process.
#'   The available options are
#'   `r toString(eval(formals(setup_default_Recruitment)[["distribution"]]))`.
#'   With `NA`, `log_devs` are constant and have no process.
#' @inherit setup_default_parameters
#' @return
#' A tibble containing default recruitment parameters. See \code{\link{setup_default_parameters}}
#' for full column descriptions.
#' @references
#' Francis, R.I.C.C. 1992. Use of risk analysis to assess fishery management
#' strategies: a case study using orange roughy (*Hoplostethus atlanticus*) on
#' the Chatham Rise, New Zealand. Canadian Journal of Fisheries and Aquatic
#' Sciences 49(5): 922-930. \doi{10.1139/f92-102}
#'
#' Ricker, W.E. 1954. Stock and recruitment. Journal of the Fisheries
#' Research Board of Canada 11(5): 559-623. \doi{10.1139/f54-039}
#'
#' Stock, B.C. and Miller, T.J. 2021. The Woods Hole Assessment Model
#' (WHAM): a general state-space assessment framework that incorporates
#' time- and age-varying processes via random effects and links to
#' environmental covariates. Fisheries Research 240: 105967.
#' \doi{10.1016/j.fishres.2021.105967}
#' @export
#' @keywords setup_default_parameters
#' @seealso
#' * [setup_default_parameters()]
#' @examples
#' \dontrun{
#' default_recruitment_parameters <- setup_default_Recruitment(
#'   data = FIMSFrame(data_big),
#'   module_type = "Ricker",
#'   distribution = "Dnorm"
#' )
#' }
setup_default_Recruitment <- function(
  data,
  module_type = "BevertonHolt",
  distribution = c("Dnorm", NA_character_),
  initial_numbers = "Equilibrium"
) {
  # Input checks
  is.FIMSFrame(data)
  # The forms and their default rows are in recruitment_forms in
  # R/module_recruitment.R.
  module_type <- rlang::arg_match(module_type, names(recruitment_forms))
  distribution <- rlang::arg_match(distribution)
  initial_numbers <- rlang::arg_match(
    initial_numbers, names(initial_numbers_forms)
  )

  stock_recruit_default <- form_rows(recruitment_forms, module_type, data)
  # Free initial numbers include the first year's recruits, so log_devs start
  # in the 2nd year. Equilibrium initial numbers also read the log_devs of
  # the cohorts in the first-year numbers at age, except the plus group.
  first_dev_year <- if (initial_numbers_reads_cohort_devs(
    initial_numbers, get_model_type(data)
  )) {
    get_start_year(data) - max(get_n_ages(data) - 2, 0)
  } else {
    get_start_year(data) + 1
  }
  dev_years <- first_dev_year:get_end_year(data)
  log_devs <- setup_default_parameters_template(
    n_parameters = length(dev_years)
  ) |>
    dplyr::mutate(
      label = "log_devs",
      value = 0.0,
      timing = dev_years,
      estimation_type = "random_effects",
      distribution_type = "process",
      distribution = .env$distribution
    )
  if (is.na(distribution)) {
    log_devs <- dplyr::mutate(
      log_devs,
      estimation_type = "constant",
      distribution_type = NA_character_
    )
  }

  # Keep an empty tibble with the same columns so bind_rows() always works.
  distribution_default <- log_devs |>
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
          label = "sd",
          estimation_type = "fixed_effects"
        ),
        by = "label"
      )
  }

  dplyr::bind_rows(stock_recruit_default, log_devs, distribution_default) |>
    dplyr::mutate(
      module_name = "Recruitment",
      module_type = .env$module_type
    )
}
