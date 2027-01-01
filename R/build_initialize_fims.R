# initialize_fims(): from the parameter tibble and the data to the inputs of
# RTMB::MakeADFun().

#' Initialize a FIMS model
#'
#' Takes the parameter tibble from setup_default_parameters() and the data,
#' and returns everything fit_fims() needs. The input checks run first. Then
#' the tibble becomes the RTMB parameters, map and random effects
#' (initialize_parameters()), the data are read by population and fleet
#' (initialize_model_data()), and priors, processes and data sets become
#' densities, each name looked up at setup (resolve_densities()).
#'
#' @param parameters A tibble of parameters, as from setup_default_parameters(),
#'   add_process() and add_priors(). The rows of a parameter with more than 1
#'   value are used in order of `timing`, then `age`, not in the order they
#'   appear in the tibble. So each row needs its own combination of `timing`
#'   and `age`.
#' @param data A FIMSFrame, or a data frame that FIMSFrame() accepts.
#' @return A list with `parameters`, `map` and `random` for
#'   RTMB::MakeADFun(), the model data (`model_data`, a list of class
#'   `strict_list` that stops with an error when code reads a name it does
#'   not have), the parameter table
#'   with the RTMB name of each row (`parameter_table`), the tibble as given
#'   (`tibble`), and the FIMSFrame (`frame`).
#' @keywords fit_fims
#' @export
#' @seealso
#' * [setup_default_parameters()]
#' * [FIMSFrame()]
#' * [fit_fims()]
#' @examples
#' \dontrun{
#' # Prepare data for FIMS model
#' data("data_big", package = "FIMS")
#' data_4_model <- FIMSFrame(data_big)
#' # Build the model inputs from the default parameters
#' parameters_list <- setup_default_parameters(data = data_4_model) |>
#'   initialize_fims(data = data_4_model)
#' }
initialize_fims <- function(parameters, data) {
  if (missing(parameters) || !tibble::is_tibble(parameters)) {
    cli::cli_abort(c(
      "x" = "The {.var parameters} argument must be a tibble.",
      "i" = "{.fn setup_default_parameters} returns the parameter tibble.",
      "i" = "Check what was given with {.code class(parameters)}."
    ))
  }
  # Every model runs on the schedule core. A script that asks for another
  # core stops, rather than running the schedule core with no message.
  core <- getOption("fims.core")
  if (!is.null(core) && !identical(core, "schedule")) {
    cli::cli_abort(c(
      "x" = "{.var fims.core} is set to {.val {core}}, but FIMS has 1 core,
      the schedule core. The catch-at-age core is removed.",
      "i" = "Remove the option with {.code options(fims.core = NULL)}."
    ))
  }
  # dplyr steps such as slice() work within groups, so a grouped tibble is
  # ungrouped first.
  parameters <- dplyr::ungroup(parameters)
  if (!methods::is(data, "FIMSFrame")) {
    data <- FIMSFrame(data)
  }
  tibble <- parameters
  model_type <- get_model_type(data)
  bin_column <- model_bins[[model_type]][["column"]]
  # An old label holds a value on the working scale, so it stops before any
  # value is read.
  check_renamed_labels(parameters)
  # Checked before the build, as its F checks read the values and estimation
  # types.
  if (!is.numeric(parameters[["value"]])) {
    cli::cli_abort(c(
      "x" = "The {.var value} column of {.var parameters} is
      {.cls {class(parameters[['value']])}}.",
      "i" = "Parameter values must be numbers.",
      "i" = "Convert it with {.code dplyr::mutate(parameters, value =
      as.numeric(value))} and check the rows that become {.code NA}."
    ))
  }
  check_estimation_types(parameters)
  check_prior_rows(parameters)
  check_fleet_log_q_rows(parameters)
  check_population_module_rows(parameters)
  check_survival_deviation_rows(parameters)
  check_log_numbers_at_age_rows(parameters)
  check_initial_numbers_rows(parameters, get_ages(data), model_type)
  check_maturity_rows(parameters)
  # The rules of a form's rows are found by its name (parameter_rules()), so
  # a form that is not in its table is named before any rule is read.
  check_form_names(parameters)
  check_dimension_rows(parameters, model_type)
  check_length_curve_rows(parameters, data)
  check_model_type_pieces(parameters, data)
  check_values_not_by_age(parameters, bin_column)
  # schedule_build() reads the partition and the schedule inputs, and leaves
  # the parameters that modules read.
  build <- schedule_build(parameters, data)
  parameters <- build[["parameters"]]
  axes <- build[["axes"]]
  categories <- build[["categories"]]
  check_initialize_inputs(parameters, data)
  check_catchability_rows(parameters, axes)
  check_retention_rows(parameters, categories, data)
  check_discard_data(parameters, data)
  check_discard_compositions(parameters, data)
  years <- get_start_year(data):get_end_year(data)
  check_fleet_parameter_sizes(
    parameters, length(years), axes, names(get_data(data))
  )
  # With axes, a year can have a total and catch or index rows by level, and
  # check_data_axes() checked the rows by level when it read the partition.
  if (length(axes) == 0) {
    check_catch_and_index_rows_by_year(data)
  }
  check_parameters_not_by_year(parameters)
  check_parameter_years(parameters, years, get_ages(data), axes, model_type)
  # With axes, check_parameter_axes() checked the ages of each category's
  # rows when it read the partition.
  if (length(axes) == 0) {
    check_parameter_ages(
      parameters, model_bin_labels(data), bin_column,
      resolve_fleet_length_bins(get_data(data))
    )
  }
  # The rows as given, so the warning names them as the user wrote them.
  check_values_after_data(tibble, data)
  # The tibble keeps the estimation types as given, where the parameter table
  # reads NA as constant. A row edited from derived still holds NA, so this
  # runs before the finite-value check of initialize_parameters().
  check_derived_rows(parameters, axes)
  model_parameters <- initialize_parameters(parameters, axes)
  parameter_table <- model_parameters[["parameter_table"]]
  model_data <- schedule_model_data(build, parameters, parameter_table, data)
  check_index_catchability_components(model_data)
  model_data[["split_parameters"]] <- model_parameters[["splits"]]
  # The forms read natural values (natural_parameters()). A prior on a
  # natural value adds its Jacobian only for MCMC (fit_fims()).
  model_data[["natural_parameters"]] <- natural_parameter_specs(
    parameter_table
  )
  model_data[["jacobian"]] <- FALSE
  # Only a model with derived values has them, so the inputs of other models,
  # such as the packaged fits, do not change.
  derived_parameters <- derived_parameter_specs(parameter_table, axes)
  if (length(derived_parameters) > 0) {
    model_data[["derived_parameters"]] <- derived_parameters
  }
  # A density reads a parameter by its name, or by its natural name, such as
  # a prior on M.
  parameter_names <- unique(c(
    parameter_table[["name"]], names(model_data[["natural_parameters"]])
  ))
  density_specs <- c(
    initialize_densities(parameter_table, axes, model_data),
    data_density_specs(
      model_data[["likelihoods"]], parameter_names, model_data[["n_years"]]
    )
  )
  # A density's mean and own parameters (sd, rho, an estimated data sd) are
  # read by flat name, not by module. as.character() gives character(0) for
  # a model with no density parameters. Assigning NULL would drop the name
  # from the model data.
  model_data[["density_parameter_names"]] <- as.character(intersect(
    unlist(lapply(density_specs, function(spec) {
      Filter(
        is.character, c(list(spec[["expected"]]), spec[["hyperparameters"]])
      )
    })),
    parameter_names
  ))
  check_density_parameters(density_specs, parameter_table)
  # A parameter is used if a density reads it, if a prior scores it or its
  # natural value, or if it is the mean of derived values.
  prior_targets <- unlist(lapply(density_specs, function(spec) {
    if (spec[["distribution_type"]] == "prior") spec[["target"]]
  }))
  model_data[["used_parameter_names"]] <- as.character(unique(c(
    model_data[["density_parameter_names"]],
    prior_targets,
    parameter_table[["name"]][
      parameter_table[["natural_name"]] %in% prior_targets
    ],
    unlist(lapply(derived_parameters, `[[`, "mean"))
  )))
  # Rows with a target_label belong to a prior or process, not a module. This
  # includes a process removed from its target, whose rows
  # hold_unused_process_parameters() holds constant. The forms read the
  # natural values of transformed parameters, not their working values.
  # Growth reads its working values (growth_to_working_scale()), so its
  # natural values, which only priors read, are left out instead.
  is_own_row <- !is.na(parameter_table[["target_label"]])
  natural_names <- names(model_data[["natural_parameters"]])
  working_names <- vapply(
    model_data[["natural_parameters"]], `[[`, character(1), "working_name"
  )
  is_growth_value <- startsWith(as.character(natural_names), "Growth.")
  not_module_parameter_names <- unique(c(
    model_data[["density_parameter_names"]],
    parameter_table[["name"]][is_own_row],
    parameter_table[["natural_name"]][is_own_row],
    working_names[!is_growth_value],
    natural_names[is_growth_value]
  ))
  # Set here, once, so the objective groups the parameters by these paths
  # and never splits a name.
  model_data[["module_parameter_paths"]] <- module_parameter_paths(
    parameter_table, not_module_parameter_names
  )
  held <- hold_unused_process_parameters(
    model_parameters[["map"]], parameter_table,
    model_data[["used_parameter_names"]]
  )
  model_parameters[["map"]] <- held[["map"]]
  parameter_table <- held[["parameter_table"]]
  # Each name a density reads is looked up here, at setup, so the model only
  # reads values by name.
  model_data[["densities"]] <- resolve_densities(
    density_specs,
    density_name_table(
      parameter_names, model_data[["model_type"]],
      names(model_data[["fleets"]]), names(model_data[["likelihoods"]]),
      components = model_data[["schedule"]][["components"]]
    )
  )
  check_shared_expected_rows(
    model_data[["densities"]], model_data[["schedule"]][["components"]]
  )
  check_random_effect_densities(
    model_parameters[["random"]], model_data[["densities"]]
  )
  # An estimated value given as NA starts at its process mean, when that mean
  # is a model quantity, such as log_r at the stock-recruit curve
  # (check_finite_values()). An estimated log_r has a process
  # (check_recruitment_process()). The tibble keeps NA, so a change to the
  # curve's parameters moves these start values with it.
  if (anyNA(unlist(model_parameters[["parameters"]]))) {
    start <- fill_process_means(model_parameters[["parameters"]], model_data)
    is_filled <- is.na(parameter_table[["value"]]) &
      !is.na(parameter_table[["rtmb_name"]])
    for (name in unique(parameter_table[["rtmb_name"]][is_filled])) {
      rows <- which(parameter_table[["rtmb_name"]] == name)
      position <- value_position(parameter_table[rows, ], start[[name]])
      parameter_table[["value"]][rows] <- as.vector(start[[name]])[position]
    }
    # A mean that is not finite, such as the log of 0 numbers for a state of
    # a category no fish reach, would make the objective not finite.
    filled_value <- parameter_table[["value"]]
    is_not_finite <- is_filled &
      (is.infinite(filled_value) | is.nan(filled_value))
    if (any(is_not_finite)) {
      rows <- parameter_table[is_not_finite, ]
      where <- paste0(
        rows[["original_label"]],
        dplyr::if_else(
          is.na(rows[["axis_key"]]), "", paste0(" (", rows[["axis_key"]], ")")
        ),
        dplyr::if_else(
          is.na(rows[["timing"]]), "", paste0(", year ", rows[["timing"]])
        ),
        dplyr::if_else(
          is.na(rows[["age"]]), "", paste0(", age ", rows[["age"]])
        )
      )
      cli::cli_abort(c(
        "x" = "{.val {nrow(rows)}} estimated value{?s} given as NA start{?s/}
        at a process mean that is not finite: {.val {utils::head(where, 3)}}.",
        "i" = "An NA value starts at its process mean, such as the
        stock-recruit curve for {.val log_r} or the log of the numbers
        predicted from the year before for {.val log_numbers_at_age}.",
        "i" = "The log of the numbers is not finite in a category that no
        fish reach, such as one with a recruitment share of 0 and no fish
        moving in. Give every category fish."
      ))
    }
    # An expected_mean row makes the process mean a parameter, so
    # fill_process_means() leaves the value NA, and the objective would be NA.
    is_missing <- is.na(parameter_table[["value"]]) &
      !is.na(parameter_table[["rtmb_name"]])
    if (any(is_missing)) {
      missing_names <- unique(parameter_table[["name"]][is_missing])
      cli::cli_abort(c(
        "x" = "{.val {missing_names}} {?has/have} {.val {sum(is_missing)}}
        estimated value{?s} that {?is/are} NA and cannot start at
        {?its/their} process mean.",
        "i" = "An NA value starts at its process mean when that mean is a
        model quantity, such as the stock-recruit curve for {.val log_r}. An
        {.val expected_mean} row whose {.var target_label} is the target makes
        the mean a parameter.",
        "i" = "Give each row a value, or remove the {.val expected_mean}
        rows.",
        "i" = "Find the rows with {.code dplyr::filter(parameters,
        is.na(value), !estimation_type %in% c(\"constant\", \"derived\"))}."
      ))
    }
    # get_estimates() reports original_value, the value before any change of
    # scale (growth_to_working_scale()). log_r has no other scale.
    parameter_table[["original_value"]][is_filled] <-
      parameter_table[["value"]][is_filled]
    model_parameters[["parameters"]] <- start
  }
  list(
    parameters = model_parameters[["parameters"]],
    map = model_parameters[["map"]],
    random = model_parameters[["random"]],
    model_data = strict_list(model_data),
    parameter_table = parameter_table,
    tibble = tibble,
    frame = data
  )
}

#' Hold a process's own parameters constant when no process uses them
#'
#' A process mean, sd or rho row whose target has no process, such as the
#' recruitment sd in a model without a recruitment process, does
#' not affect the model. Estimating it would leave a gradient of 0 and a
#' singular Hessian, so it is held at its starting value, with a message,
#' and is not listed in get_estimates().
#'
#' @param map The map from initialize_parameters().
#' @param parameter_table The parameter table from initialize_parameters().
#' @param used_names The flat names of the parameters a density uses.
#' @return A list with the updated `map` and `parameter_table`.
#' @noRd
hold_unused_process_parameters <- function(map, parameter_table, used_names) {
  # The table's labels are on the working scale, such as log_sd for sd.
  is_unused <- parameter_table[["label"]] %in%
    c(
      "expected_mean", "log_sd", "logit_rho", "logit_rho_age",
      "logit_rho_year"
    ) &
    !parameter_table[["distribution_type"]] %in% "prior" &
    !parameter_table[["name"]] %in% used_names &
    parameter_table[["estimation_type"]] != "constant"
  if (!any(is_unused)) {
    return(list(map = map, parameter_table = parameter_table))
  }
  unused_names <- unique(parameter_table[["natural_name"]][is_unused])
  cli::cli_inform(c(
    "i" = "{.val {unused_names}} {?is/are} not used by any process, so
    {?it is/they are} held at {?its/their} starting value{?s}.",
    "i" = "Add the process back with {.fn add_process}, or set
    {.var estimation_type} to {.val constant}."
  ))
  for (rtmb_name in unique(parameter_table[["rtmb_name"]][is_unused])) {
    map[[rtmb_name]] <- factor(rep(NA, length(map[[rtmb_name]])))
  }
  parameter_table[["estimation_type"]][is_unused] <- "constant"
  parameter_table[["rtmb_level"]][is_unused] <- NA_integer_
  list(map = map, parameter_table = parameter_table)
}

#' Check the number of Catchability, asymptote and Fmort values of
#' each fleet
#'
#' Each Catchability parameter, such as q, and the Retention
#' asymptote have 1 value or 1 per year. Fmort has 1 per year.
#'
#' @inheritParams initialize_fims
#' @param n_years Number of model years.
#' @param axes The axes of the partition. Each set of levels has its own
#'   values.
#' @param data_columns The columns of the data.
#' @noRd
check_fleet_parameter_sizes <- function(parameters, n_years,
                                        axes = character(0),
                                        data_columns = character(0)) {
  # With axes, each set of levels has its own values.
  keys <- axis_key(parameters, axes)
  # A process's or prior's own rows (with a target_label) are not values of
  # the module.
  is_value <- is.na(add_process_columns(parameters)[["target_label"]])
  for (fleet in stats::na.omit(unique(parameters[["fleet"]]))) {
    count <- function(label, module_name = "Fleet") {
      is_label <- parameters[["fleet"]] %in% fleet & is_value &
        parameters[["label"]] == label &
        parameters[["module_name"]] == module_name
      if (!any(is_label)) {
        return(0L)
      }
      as.vector(table(keys[is_label], useNA = "ifany"))
    }
    is_catchability <- parameters[["fleet"]] %in% fleet & is_value &
      parameters[["module_name"]] %in% "Catchability"
    for (label in unique(parameters[["label"]][is_catchability])) {
      n_values <- count(label, "Catchability")
      if (!all(n_values %in% c(1, n_years))) {
        cli::cli_abort(c(
          "x" = "Fleet {.val {fleet}} has a {label} size mismatch:
          {.val {n_values}} Catchability {label} value{?s}.",
          "i" = "{label} needs 1 value, or 1 value per year
          ({.val {n_years}}).",
          "i" = "Count the rows with {.code dplyr::count(parameters,
          module_name, fleet, label)}."
        ))
      }
    }
    # asymptote scales every age of its year (fleet_retention()), so it
    # has 1 value or 1 per year. check_values_not_by_age() has already
    # stopped rows with an age.
    n_asymptote <- count("asymptote", "Retention")
    if (!all(n_asymptote %in% c(0, 1, n_years))) {
      cli::cli_abort(c(
        "x" = "Fleet {.val {fleet}} has an asymptote size mismatch:
        {.val {n_asymptote}} Retention asymptote value{?s}.",
        "i" = "asymptote scales every age of its year, so it needs 1
        value, or 1 value per year ({.val {n_years}}), with no age.",
        "i" = "Count the rows with {.code dplyr::count(parameters,
        module_name, fleet, label, age)}."
      ))
    }
    n_fmort <- count("Fmort")
    # Every fleet needs Fmort rows, though only a fleet with catch reads
    # them. check_fishing_rows() stops on the rows of a fleet without catch
    # unless they are the constant rows setup_default_parameters() writes.
    if (sum(n_fmort) == 0) {
      cli::cli_abort(c(
        "x" = "Fleet {.val {fleet}} has no Fmort rows.",
        "i" = "Every fleet needs Fmort rows. A fleet without catch, such
        as a survey, keeps the constant Fmort rows that
        {.fn setup_default_parameters} writes, 1 per year.",
        "i" = "Count the rows with {.code dplyr::count(parameters, module_name,
        fleet, label)}."
      ))
    }
    # With axes, Fmort follows the catch rows, which can differ by year,
    # and check_fishing_rows() checks that each category the fleet fishes
    # has 1 value per year.
    if (length(axes) == 0 && any(n_fmort != n_years)) {
      is_fmort <- parameters[["fleet"]] %in% fleet &
        parameters[["label"]] == "Fmort" &
        parameters[["module_name"]] == "Fleet"
      # A data column gives a year more than 1 row through
      # setup_default_parameters(), as in tied_fishing_rows(). A column only
      # in the parameters did not come from the data.
      fmort_rows <- parameters[is_fmort, ]
      level_columns <- if (anyDuplicated(fmort_rows[["timing"]]) > 0) {
        Filter(function(column) {
          any(!is.na(fmort_rows[[column]]))
        }, intersect(
          setdiff(names(parameters), partition_reserved_names), data_columns
        ))
      }
      cli::cli_abort(c(
        "x" = "Fleet {.val {fleet}} has a Fmort size mismatch:
        {.val {n_fmort}} Fmort value{?s}.",
        "i" = "Fmort needs 1 value per year ({.val {n_years}}).",
        "i" = if (length(level_columns) > 0) {
          "For each fleet and year, {.fn setup_default_parameters} writes 1
          Fmort row per set of axis levels in that year's catch rows. In
          a year with a total and rows by level, it writes the rows by level
          only. It treats every data column FIMS does not use, such as
          {.val {level_columns}}, as an axis. Remove the column from the data
          if it is not one."
        },
        "i" = "Count the rows with {.code dplyr::count(parameters, module_name,
        fleet, label)}."
      ))
    }
  }
  invisible(TRUE)
}

#' Stop when a fleet has more than 1 catch or index row in a year, with no
#' partition
#'
#' With no partition, the model predicts 1 catch and 1 index per fleet and
#' year. A 2nd row in a year, such as a total and a row by a data column FIMS
#' does not read, would give the data more observations than expected values.
#' FIMSFrame() lets such rows through, since with a partition they can be rows
#' by level. A size check can miss them. In a year with a total and 1 catch
#' row by a column, setup_default_parameters() writes only the Fmort row
#' by the column. With axes, a year can have a total and rows by level. Every
#' other data type with 1 value per year (`layout` "year" in its entry) is
#' checked the same way. Each disposition of catch is its own data set
#' (data_set_type()), so a year can have catch and retained catch.
#'
#' @param data A FIMSFrame.
#' @noRd
check_catch_and_index_rows_by_year <- function(data) {
  data_rows <- get_data(data)
  for (data_type in data_types_with("layout", "year")) {
    type_rows <- dplyr::filter(
      data_rows, data_set_type(data_rows) == .env[["data_type"]]
    )
    repeated <- type_rows |>
      dplyr::count(.data[["fleet"]], .data[["year"]]) |>
      dplyr::filter(.data[["n"]] > 1)
    if (nrow(repeated) == 0) {
      next
    }
    fleet <- repeated[["fleet"]][1]
    years <- repeated[["year"]][repeated[["fleet"]] == fleet]
    rows <- dplyr::filter(
      type_rows,
      .data[["fleet"]] == .env[["fleet"]], .data[["year"]] %in% years
    )
    # The data columns FIMS does not read whose values differ among the rows
    # of a year, as in check_data_axes().
    columns <- Filter(function(column) {
      any(tapply(rows[[column]], rows[["year"]], dplyr::n_distinct) > 1)
    }, setdiff(names(rows), data_columns))
    keep_hint <- if (data_type == "catch") ", such as the total" else ""
    # The data set in words, such as "retained catch", and as a filter on
    # the data. Rows with no disposition are all of the catch.
    row_type <- rows[["type"]][1]
    disposition <- c(rows[["disposition"]], NA)[1]
    data_set <- paste(c(stats::na.omit(disposition), row_type), collapse = " ")
    condition <- sprintf("type == \"%s\"", row_type)
    if (utils::hasName(rows, "disposition")) {
      condition <- paste0(condition, ", ", if (is.na(disposition)) {
        "is.na(disposition)"
      } else {
        sprintf("disposition == \"%s\"", disposition)
      })
    }
    # A share and an amount of 1 disposition differ in unit.
    if (data_type %in% catch_share_types) {
      data_set <- catch_share_words[[data_type]]
      condition <- paste0(
        condition, ", unit %in% c(\"proportion_mt\", \"proportion_number\")"
      )
    }
    cli::cli_abort(c(
      "x" = "Fleet {.val {fleet}} has more than 1 {data_set} row in
      {cli::qty(length(years))}year{?s} {year_ranges(years)}.",
      "i" = "With no partition, the model predicts 1 {data_set} per fleet and
      year, so it reads 1 {data_set} row a year. Keep 1 row in each
      year{keep_hint}.",
      "i" = if (length(columns) > 0) {
        "The rows differ in {.val {columns}}, which FIMS does not read."
      },
      "i" = "Count the rows with {.code dplyr::count(dplyr::filter(get_data(data),
      {condition}), fleet, year) |> dplyr::filter(n > 1)}."
    ))
  }
  invisible(TRUE)
}

#' The name of each parameter row in messages
#'
#' @param rows Parameter rows.
#' @return The module, the fleet if the row has one, and the label, such as
#'   "NaturalMortality.M" or "Selectivity.fleet1.sel_at_age".
#' @noRd
parameter_row_names <- function(rows) {
  dplyr::if_else(
    is.na(rows[["fleet"]]),
    paste(rows[["module_name"]], rows[["label"]], sep = "."),
    paste(rows[["module_name"]], rows[["fleet"]], rows[["label"]], sep = ".")
  )
}

#' The problem with the ages or years of 1 parameter's rows in 1 category
#'
#' Every category has the model's ages. The model reads values by age in
#' order of age, so a value by age needs 1 row for each of the model's ages
#' in each year. Rows at other ages would be read against the wrong ages, or
#' recycled with no error. A label with the by_age rule "each_after_first",
#' such as log_survival_devs, needs a row for each age above the youngest
#' instead. A row with no age gives 1 value for every age,
#' which only labels with the by_age rule "each_or_all" can have, such as
#' M and proportion_female. A label with no by_age rule is not read by
#' age, and check_values_not_by_age() has already stopped its rows with an
#' age. The model reads all of 1 category's values with no age or all by age,
#' and all with no year or all by year. 2 rows at the same age and year are
#' left to check_unique_rows() with no axes, and to category_rows() with
#' axes.
#'
#' @param rows The rows of 1 parameter that 1 category reads.
#' @param ages The ages of the model.
#' @param name The parameter's name (parameter_row_names()).
#' @param by_age The parameter's by_age rule: "each", "each_or_all",
#'   "each_after_first" or NA (parameter_rules()).
#' @param category The category's label, or NULL with no axes.
#' @param bin_column The column that names a row's bin: "age", or "length"
#'   in a length-structured model, whose bins are the lower edges of the
#'   population length bins (model_bins).
#' @param bins_of Whose bins `ages` are, for the message: "model", or
#'   "fleet" for a curve by length in an age-structured model
#'   (parameter_bins()).
#' @return NULL, or the bullets of a cli message: the problem ("x"), what the
#'   parameter needs ("i"), and how to find its rows ("i").
#' @noRd
check_rows_by_age <- function(rows, ages, name, by_age, category = NULL,
                              bin_column = "age", bins_of = "model") {
  label <- rows[["label"]][1]
  is_by_age <- by_age %in% c("each", "each_after_first")
  if (is.na(by_age)) {
    return(NULL)
  }
  # The bins in words: ages as ranges, as a list of more than 20 ages is
  # cut short in a message, and length bins by their lower edges.
  bin_word <- if (bin_column == "age") "age" else "length bin"
  bin_text <- function(bins) {
    if (bin_column == "age") {
      year_ranges(bins)
    } else {
      cli::format_inline("{bins}")
    }
  }
  # Survival deviations have no row at the youngest age, whose numbers come
  # from recruitment.
  which_ages <- paste0(bin_word, "s")
  if (by_age %in% "each_after_first") {
    ages <- ages[-1]
    which_ages <- "ages above the youngest"
  }
  of_category <- if (is.null(category)) {
    ""
  } else {
    cli::format_inline(" for the category {.val {category}}")
  }
  in_each_year <- if (any(!is.na(rows[["timing"]]))) {
    " in each year"
  } else {
    ""
  }
  needs <- if (by_age %in% "each_or_all") {
    cli::format_inline(
      "The {bins_of}'s {which_ages} are {bin_text(ages)}. {.val {label}}
      needs 1 row with no {bin_column}, or 1 row for each of them."
    )
  } else {
    cli::format_inline(
      "The {bins_of}'s {which_ages} are {bin_text(ages)}. {.val {label}}
      needs 1 row for each of them{in_each_year}."
    )
  }
  fleet <- if (is.na(rows[["fleet"]][1])) {
    ""
  } else {
    paste0(", fleet == \"", rows[["fleet"]][1], "\"")
  }
  find_rows <- cli::format_inline(
    "Find the rows with {.code dplyr::filter(parameters,
    label == \"{label}\"{fleet})}."
  )
  # With axes, a category can read rows with no year from rows that cover
  # every category and rows by year from its own rows.
  if (anyNA(rows[["timing"]]) && !all(is.na(rows[["timing"]]))) {
    return(c(
      "x" = cli::format_inline(
        "{.val {name}} has rows with no year and rows by year{of_category}."
      ),
      "i" = cli::format_inline(
        "Give {.val {label}} rows with no year in {.var timing}, or rows for
        each year{of_category}."
      ),
      "i" = find_rows
    ))
  }
  for (timing in unique(rows[["timing"]])) {
    year_ages <- rows[[bin_column]][rows[["timing"]] %in% timing]
    in_year <- if (is.na(timing)) {
      ""
    } else {
      cli::format_inline(" in year {.val {timing}}")
    }
    n_rows <- length(year_ages)
    problem <- if (anyNA(year_ages) && !all(is.na(year_ages))) {
      cli::format_inline(
        "{.val {name}} has rows with no {bin_column} and rows by
        {bin_column}{of_category}{in_year}."
      )
    } else if (all(is.na(year_ages))) {
      if (is_by_age) {
        cli::format_inline(
          "{.val {name}} has {n_rows} row{?s} with no
          {bin_column}{of_category}{in_year}."
        )
      }
    } else if (!setequal(year_ages, ages)) {
      missing <- setdiff(ages, year_ages)
      extra <- sort(setdiff(year_ages, ages))
      at_extra <- if (length(extra) > 0) {
        cli::format_inline(
          "at the {bin_word}{cli::qty(length(extra))}{?s} {bin_text(extra)}"
        )
      }
      if (length(missing) == 0) {
        cli::format_inline(
          "{.val {name}} has rows{of_category} {at_extra}{in_year}, which the
          {bins_of} does not have."
        )
      } else {
        paste(c(
          cli::format_inline(
            "{.val {name}} has no row{of_category} at the
            {bin_word}{cli::qty(length(missing))}{?s}
            {bin_text(missing)}{in_year}."
          ),
          if (length(extra) > 0) {
            cli::format_inline(
              "It also has rows {at_extra}, which the {bins_of} does not
              have."
            )
          }
        ), collapse = " ")
      }
    }
    if (!is.null(problem)) {
      return(c("x" = problem, "i" = needs, "i" = find_rows))
    }
  }
  if (anyNA(rows[[bin_column]]) && !all(is.na(rows[[bin_column]]))) {
    return(c(
      "x" = cli::format_inline(
        "{.val {name}} has rows with no {bin_column} in some years and rows by
        {bin_column} in others{of_category}."
      ),
      "i" = needs,
      "i" = find_rows
    ))
  }
  NULL
}

#' Check the ages of the values by age, with no axes
#'
#' With axes, check_parameter_axes() checks the rows each category reads.
#'
#' @inheritParams initialize_fims
#' @inheritParams check_rows_by_age
#' @param ages The bins of the model: the ages, or the lower edges of the
#'   population length bins.
#' @param fleet_length_bins The lower edges of each fleet's length bins
#'   (resolve_fleet_length_bins()), which a curve by length in an
#'   age-structured model reads.
#' @noRd
check_parameter_ages <- function(parameters, ages, bin_column = "age",
                                 fleet_length_bins = list()) {
  parameters <- add_process_columns(parameters)
  by_age_rule <- parameter_rules(parameters)[["by_age"]]
  # A process's own rows (with a target_label) are not values by age.
  is_by_age <- by_age_rule %in% c("each", "each_or_all", "each_after_first") &
    is.na(parameters[["target_label"]])
  by_age <- parameters[is_by_age, ]
  by_age_rule <- by_age_rule[is_by_age]
  names <- parameter_row_names(by_age)
  for (name in unique(names)) {
    is_name <- names == name
    bins <- parameter_bins(
      by_age[is_name, ], ages, bin_column, fleet_length_bins
    )
    problem <- check_rows_by_age(
      by_age[is_name, ], bins[["bins"]], name, by_age_rule[is_name][1],
      bin_column = bins[["column"]], bins_of = bins[["of"]]
    )
    if (!is.null(problem)) {
      cli::cli_abort(problem)
    }
  }
  invisible(TRUE)
}

#' Whether each row is a value of a curve by length
#'
#' The rows of a Selectivity or Retention curve with the dimension "length"
#' are values of a curve of length. Retention's own labels are not part of
#' its curve, so they are not read by length bin: `asymptote` is 1 value or
#' 1 per year, and `discard_mortality` is by age.
#'
#' @param rows Rows of the parameter tibble.
#' @noRd
is_curve_by_length <- function(rows) {
  rows[["dimension"]] %in% "length" &
    !(rows[["module_name"]] %in% "Retention" &
      rows[["label"]] %in% retention_labels)
}

#' The bins the rows of 1 parameter are read at
#'
#' A curve by length in an age-structured model reads the fleet's own length
#' bins, named by their lower edges in `length`. Every other row reads the
#' model's bins.
#'
#' @param rows The rows of 1 parameter.
#' @inheritParams check_parameter_ages
#' @return A list with the `bins`, the `column` that names them, and whose
#'   bins they are (`of`), "model" or "fleet".
#' @noRd
parameter_bins <- function(rows, ages, bin_column, fleet_length_bins) {
  if (bin_column == "age" && any(is_curve_by_length(rows))) {
    return(list(
      bins = fleet_length_bins[[rows[["fleet"]][1]]],
      column = "length",
      of = "fleet"
    ))
  }
  list(bins = ages, column = bin_column, of = "model")
}

#' Stop when a fleet's selectivity or retention rows do not name 1 dimension
#'
#' The `dimension` of a Selectivity or Retention row names the bins its form
#' reads, "age" or "length" (`curve_dimensions` in model_bins). The model
#' reads 1 curve per fleet and module type, so all of its rows name the same
#' dimension. A row of any other module type names none, as it would be
#' ignored. A process's or prior's own rows (with a target_label) follow
#' their target, so they are not checked.
#'
#' @inheritParams initialize_fims
#' @param model_type The model type, from get_model_type().
#' @noRd
check_dimension_rows <- function(parameters, model_type) {
  bins <- model_bins[[model_type]]
  allowed <- bins[["curve_dimensions"]]
  if (!utils::hasName(parameters, "dimension")) {
    cli::cli_abort(c(
      "x" = "The parameters have no {.var dimension} column.",
      "i" = "Each Selectivity and Retention row names the bins its curve
      reads in {.var dimension}: {.or {.val {allowed}}}.
      {.fn setup_default_Selectivity} and {.fn setup_default_Retention}
      write it.",
      "i" = "Add it with {.code dplyr::mutate(parameters, dimension =
      dplyr::if_else(module_name %in% c(\"Selectivity\", \"Retention\"),
      \"{bins[['column']]}\", NA))}."
    ))
  }
  parameters <- add_process_columns(parameters)
  rows <- parameters[is.na(parameters[["target_label"]]), ]
  reads_dimension <- rows[["module_name"]] %in% dimension_module_names
  others <- unique(rows[["module_name"]][
    !reads_dimension & !is.na(rows[["dimension"]])
  ])
  if (length(others) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {others}} rows have a {.var dimension}.",
      "i" = "Only {.val {dimension_module_names}} rows read
      {.var dimension}, so the others need {.code NA}.",
      "i" = "Find the rows with {.code dplyr::filter(parameters,
      !module_name %in% c(\"Selectivity\", \"Retention\"),
      !is.na(dimension))}."
    ))
  }
  curves <- rows[reads_dimension, ]
  modules <- unique(curves[c("module_name", "fleet")])
  for (i in seq_len(nrow(modules))) {
    module_name <- modules[["module_name"]][i]
    fleet <- modules[["fleet"]][i]
    dimensions <- unique(curves[["dimension"]][
      curves[["module_name"]] %in% module_name & curves[["fleet"]] %in% fleet
    ])
    find_rows <- cli::format_inline(
      "Find the rows with {.code dplyr::filter(parameters, module_name ==
      \"{module_name}\", fleet == \"{fleet}\")}."
    )
    problem <- if (anyNA(dimensions)) {
      cli::format_inline(
        "Some {module_name} rows of fleet {.val {fleet}} have no
        {.var dimension}."
      )
    } else if (length(dimensions) > 1) {
      cli::format_inline(
        "The {module_name} rows of fleet {.val {fleet}} name more than 1
        {.var dimension}: {.val {dimensions}}."
      )
    } else if (!dimensions %in% allowed) {
      cli::format_inline(
        "The {module_name} rows of fleet {.val {fleet}} have the
        {.var dimension} {.val {dimensions}}, but the curves of a
        {.val {model_type}} model read {.or {.val {allowed}}}."
      )
    }
    if (!is.null(problem)) {
      cli::cli_abort(c(
        "x" = problem,
        "i" = "{.var dimension} names the bins the curve reads, 1 of
        {.or {.val {allowed}}} on every row of the fleet's {module_name}.",
        "i" = find_rows
      ))
    }
  }
  invisible(TRUE)
}

#' Stop when a curve by length in an age-structured model cannot be read
#'
#' A curve by length reads the fish of each age through the length at age
#' of growth (R/core_length_curves.R), so growth must model length. A curve
#' with 1 value per length bin reads the fleet's own length bins, which its
#' length data or `length_bin` rows give. A process or prior finds its values
#' by year and age (R/density_terms.R), so it cannot target values by length
#' bin, as in a length-structured model (check_model_type_pieces()).
#'
#' @inheritParams initialize_fims
#' @noRd
check_length_curve_rows <- function(parameters, data) {
  if (get_model_type(data) != "AgeStructured") {
    return(invisible(TRUE))
  }
  all_rows <- add_process_columns(parameters)
  rows <- all_rows[
    is.na(all_rows[["target_label"]]) & is_curve_by_length(all_rows), ,
    drop = FALSE
  ]
  if (nrow(rows) == 0) {
    return(invisible(TRUE))
  }
  fleets <- unique(rows[["fleet"]])
  growth_type <- module_type(parameters, "Growth")
  if (length(growth_type) == 1 &&
    isFALSE(growth_modules[[growth_type]][["models_length"]])) {
    cli::cli_abort(c(
      "x" = "{cli::qty(length(fleets))}Fleet{?s} {.val {fleets}} read{?s/}
      a curve by length, but growth is {.val {growth_type}}, which gives no
      length at age.",
      "i" = "A curve by length reaches each age through the length at age
      of growth. Use a growth module that models length, such as
      {.code setup_default_Growth(data, module_type =
      \"VonBertalanffySchnute\")}, or read the curve by age."
    ))
  }
  fleet_bins <- resolve_fleet_length_bins(get_data(data))
  by_bin <- unique(rows[["fleet"]][!is.na(rows[["length"]])])
  no_bins <- by_bin[lengths(fleet_bins[by_bin]) == 0]
  if (length(no_bins) > 0) {
    cli::cli_abort(c(
      "x" = "{cli::qty(length(no_bins))}Fleet{?s} {.val {no_bins}}
      {?has/have} curve values by length bin but no length bins.",
      "i" = "A value by length bin is read at the fleet's own length bins,
      which its length data or {.var length_bin} rows give.",
      "i" = "Give the fleet {.var length_bin} rows, or choose a curve with no
      values by length bin, such as {.val Logistic}.",
      "i" = "Use {.code dplyr::count(get_data(data), fleet, type)} to see
      each fleet's data."
    ))
  }
  # A process or prior targets the rows of its module and fleet, by the label
  # or by its scale, such as logit_sel_at_age (working_label()).
  by_bin_rows <- rows[!is.na(rows[["length"]]), , drop = FALSE]
  target_rows <- all_rows[!is.na(all_rows[["target_label"]]), , drop = FALSE]
  target_keys <- paste(
    target_rows[["module_name"]], target_rows[["fleet"]],
    target_rows[["target_label"]]
  )
  row_keys <- function(label) {
    paste(by_bin_rows[["module_name"]], by_bin_rows[["fleet"]], label)
  }
  is_target <- row_keys(by_bin_rows[["label"]]) %in% target_keys |
    row_keys(working_label(by_bin_rows)) %in% target_keys
  by_bin_targets <- unique(by_bin_rows[["label"]][is_target])
  if (length(by_bin_targets) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {by_bin_targets}} {?has/have} a process or prior and rows
      by length bin.",
      "i" = "Processes and priors find their values by year and age, so they
      cannot target the values of a curve by length bin.",
      "i" = "Find the process and prior rows with {.code
      dplyr::filter(parameters, !is.na(target_label))}."
    ))
  }
  invisible(TRUE)
}

#' Stop when a piece of the model needs what its model type does not have
#'
#' Each piece states what it needs, so a new form or growth module is
#' checked with no edit here. A growth module lists the model types it runs
#' in (`model_types` in growth_modules). A form whose 1st input is `age`
#' reads ages (bin_inputs in R/core_forms.R), which a length-structured
#' model does not have, as FIMSFrame() stops data types by age. 4 pieces are
#' always by age and declare nothing: a parameter row with an `age`, survival
#' deviations, the states of numbers at age, and the recruitment deviations
#' of the cohorts in the first-year numbers.
#'
#' @inheritParams initialize_fims
#' @noRd
check_model_type_pieces <- function(parameters, data) {
  model_type <- get_model_type(data)
  growth_type <- module_type(parameters, "Growth")
  growth_types <- growth_types_of(model_type)
  if (length(growth_type) == 1 && !growth_type %in% growth_types &&
    !is.null(growth_modules[[growth_type]])) {
    cli::cli_abort(c(
      "x" = "Growth is {.val {growth_type}}, which does not run in a
      {.val {model_type}} model.",
      "i" = "The growth modules of a {.val {model_type}} model are
      {.val {growth_types}}."
    ))
  }
  if (model_type == "AgeStructured") {
    # A curve by length names its values by length bin in `length`
    # (check_length_curve_rows()).
    has_length <- !is.na(parameters[["length"]]) &
      !is_curve_by_length(parameters)
    if (any(has_length)) {
      cli::cli_abort(c(
        "x" = "{.val {unique(parameters[['label']][has_length])}} rows have a
        {.var length}, but the model is {.val AgeStructured}.",
        "i" = "An age-structured model reads values by age, so each row gives
        its age in {.var age}, with a {.var length} of {.code NA}. Only a
        Selectivity or Retention curve with the {.var dimension}
        {.val length} reads values by length bin.",
        "i" = "Find the rows with {.code dplyr::filter(parameters,
        !is.na(length))}."
      ))
    }
    return(invisible(TRUE))
  }
  not_by_length <- function(what, why, find_rows) {
    cli::cli_abort(c(
      "x" = "{what}, but the model is {.val {model_type}}.",
      "i" = cli::format_inline(
        "A length-structured model counts fish by length bin, so ", why, "."
      ),
      "i" = find_rows
    ))
  }
  forms <- declared_forms()
  for (module_name in names(forms)) {
    used <- module_type(parameters, module_name)
    reads_age <- vapply(used, function(form) {
      identical(forms[[module_name]][[form]][["inputs"]][1], "age")
    }, logical(1))
    if (any(reads_age)) {
      not_by_length(
        cli::format_inline(
          "The {module_name} form {.val {used[reads_age]}} reads ages"
        ),
        "it has no ages",
        cli::format_inline(
          "Choose another form with {.code dplyr::filter(parameters,
          module_name == \"{module_name}\")}."
        )
      )
    }
  }
  if (any(!is.na(parameters[["age"]]))) {
    not_by_length(
      cli::format_inline(
        "{.val {unique(parameters[['label']][!is.na(parameters[['age']])])}}
        rows have an {.var age}"
      ),
      "a value by bin gives its bin's lower edge in {.var length}, with an
      {.var age} of {.code NA}",
      "Find the rows with {.code dplyr::filter(parameters, !is.na(age))}."
    )
  }
  by_age_labels <- c("log_survival_devs", "log_numbers_at_age")
  if (any(parameters[["label"]] %in% by_age_labels)) {
    not_by_length(
      cli::format_inline(
        "The parameters have {.val {intersect(by_age_labels,
        parameters[['label']])}} rows"
      ),
      "it has no survival deviations or states of numbers at age",
      "Find the rows with {.code dplyr::filter(parameters, label %in%
      c(\"log_survival_devs\", \"log_numbers_at_age\"))}."
    )
  }
  # A process or prior on values by length bin would need its own rules for
  # length, as processes by age have. It names its target by the label or by
  # its scale, such as log_M for M (working_label()).
  rows <- add_process_columns(parameters)
  targets <- unique(stats::na.omit(rows[["target_label"]]))
  value_rows <- rows[
    is.na(rows[["target_label"]]) & !is.na(rows[["length"]]), ,
    drop = FALSE
  ]
  is_target <- value_rows[["label"]] %in% targets |
    working_label(value_rows) %in% targets
  by_length_targets <- unique(value_rows[["label"]][is_target])
  if (length(by_length_targets) > 0) {
    not_by_length(
      cli::format_inline(
        "{.val {by_length_targets}} {?has/have} a process or prior and rows
        by length bin"
      ),
      "processes and priors, which FIMS defines by age, cannot target its values
      by length bin",
      "Find the process and prior rows with {.code dplyr::filter(parameters,
      !is.na(target_label))}."
    )
  }
  is_cohort_dev <- parameters[["module_name"]] %in% "Recruitment" &
    parameters[["label"]] %in% "log_devs" &
    !is.na(parameters[["timing"]]) &
    parameters[["timing"]] <= get_start_year(data)
  if (any(is_cohort_dev)) {
    not_by_length(
      cli::format_inline(
        "{.val log_devs} has rows in the years
        {year_ranges(sort(parameters[['timing']][is_cohort_dev]))}, up to the
        first year"
      ),
      "its first-year numbers have no cohorts, and recruitment deviations
      start in the 2nd year",
      "Find the rows with {.code dplyr::filter(parameters, label ==
      \"log_devs\", timing <= get_start_year(data))}."
    )
  }
  invisible(TRUE)
}

#' Stop when a value the model does not read by age has rows with an age
#'
#' Only labels with a by_age rule, such as M and sel_at_age, are
#' read by age. Any other value, such as a selectivity inflection point, a
#' transition parameter or a growth value, is 1 value for every age. Its rows
#' by age would be read as several values of 1 parameter, or only the first
#' would be read, and an age on 1 row would be ignored, with no error.
#'
#' @inheritParams initialize_fims
#' @inheritParams check_rows_by_age
#' @noRd
check_values_not_by_age <- function(parameters, bin_column = "age") {
  parameters <- add_process_columns(parameters)
  by_age_rule <- parameter_rules(parameters)[["by_age"]]
  # A process's or prior's own rows (with a target_label) are checked
  # against their target in initialize_densities(). A row's bin is its age,
  # or its length bin in a length-structured model (row_bins()).
  by_age <- dplyr::filter(
    parameters,
    is.na(.data[["target_label"]]),
    !is.na(row_bins(parameters)),
    is.na(by_age_rule)
  )
  if (nrow(by_age) > 0) {
    names <- unique(parameter_row_names(by_age))
    rules <- declared_rules()
    read_by_age <- unique(rules[["label"]][
      rules[["by_age"]] %in% c("each", "each_or_all", "each_after_first")
    ])
    is_ewaa <- by_age[["module_name"]] == "Growth" &
      by_age[["label"]] == "weight_at_age"
    cli::cli_abort(c(
      "x" = "{.val {names}} {?has/have} rows by {bin_column}, but the model
      does not read {?it/them} by {bin_column}.",
      "i" = "Keep 1 row of each, or 1 per year, with {.var {bin_column}}
      {.code NA}. The model reads only {.val {read_by_age}} by
      {bin_column}.",
      "i" = if (any(is_ewaa)) {
        "EWAA growth reads weight at age from the {.val weight_at_age} data
        rows."
      },
      "i" = "Find the rows with {.code dplyr::filter(parameters,
      module_name == \"{by_age[['module_name']][1]}\",
      label == \"{by_age[['label']][1]}\", !is.na({bin_column}))}."
    ))
  }
  invisible(TRUE)
}

#' Stop when a parameter the model does not read by year has a timing
#'
#' The rules of the forms and module types say which parameters the model
#' reads by age only, such as proportion female, or as 1 value, such as the
#' stock-recruit parameters and the growth reference ages
#' (parameter_rules()). Values by year would be recycled against ages or
#' years, with no error.
#'
#' @inheritParams initialize_fims
#' @noRd
check_parameters_not_by_year <- function(parameters) {
  parameters <- add_process_columns(parameters)
  by_year_rule <- parameter_rules(parameters)[["by_year"]]
  # A process's or prior's own rows (with a target_label) are checked
  # against their target in initialize_densities().
  by_year <- dplyr::filter(
    parameters,
    is.na(.data[["target_label"]]),
    !is.na(.data[["timing"]]),
    by_year_rule %in% "no"
  )
  if (nrow(by_year) > 0) {
    labels <- unique(paste(by_year[["module_name"]], by_year[["label"]],
      sep = "."
    ))
    cli::cli_abort(c(
      "x" = "{.val {labels}} {?has/have} rows with a {.var timing}, but the
      model does not read {?it/them} by year.",
      "i" = "Give these rows a {.var timing} of {.code NA}.",
      "i" = "Find the rows with {.code dplyr::filter(parameters,
      module_name == \"{by_year[['module_name']][1]}\",
      label == \"{by_year[['label']][1]}\", !is.na(timing))}."
    ))
  }
  invisible(TRUE)
}

#' Check that a parameter given by year has a row for each model year
#'
#' The model reads a parameter's values by year in order, so a missing year
#' would move every later value to the year before. A parameter with 1 row
#' and a timing of NA has the same value in every year. 1 module row with a
#' timing is an error unless the model has 1 year, because it is neither 1
#' value for every year nor 1 value for each year. 1 row of a density's own
#' parameter (a data sd, or a process or prior row) is 1 value whatever its
#' timing. A penalty on a model quantity, such as spawning biomass, has rows
#' only in the years it scores, which quantity_prior_density() checks.
#'
#' Recruitment deviations (log_devs) start in the 2nd model year with Free
#' initial numbers, whose values include the first year's recruits. With
#' Equilibrium initial numbers, log_devs also cover the cohorts in the
#' first-year numbers at age except the plus group, from up to n_ages - 2
#' years before the first year.
#'
#' Labels with the by_year rule "after_first" start in the 2nd model year
#' with either InitialNumbers form, as the first year's numbers at age come
#' from the initial numbers: log recruitment (log_r), whose mean, the
#' stock-recruit curve, reads the spawning biomass of the year before, and
#' survival deviations (log_survival_devs).
#'
#' The deviations need their years even when no other parameter is given by
#' year. The rows of their process or prior, such as a log_sd by year, have
#' the same years, so each is read with the deviation of its own year.
#'
#' @inheritParams initialize_fims
#' @param years The model years.
#' @param ages The model ages.
#' @param axes The axes of the partition. Each set of levels needs its own
#'   years.
#' @param model_type The model type (FIMSFrame()). A length-structured model
#'   has no cohorts in its first-year numbers.
#' @noRd
check_parameter_years <- function(parameters, years, ages,
                                  axes = character(0),
                                  model_type = "AgeStructured") {
  parameters <- add_process_columns(parameters)
  # The by_year rule of each row's label, or of its target_label for the rows
  # of a process or prior, which have the years of their target. A row with a
  # target_label reads the rule of its own label, such as sd
  # (parameter_rules()), so target_label is cleared.
  by_year_rule <- parameter_rules(dplyr::mutate(
    parameters,
    label = dplyr::coalesce(.data[["target_label"]], .data[["label"]]),
    target_label = NA_character_
  ))[["by_year"]]
  cohort_form <- Filter(
    function(form) initial_numbers_reads_cohort_devs(form, model_type),
    module_type(parameters, "InitialNumbers")
  )
  reads_cohort_devs <- length(cohort_form) > 0
  deviation_years <- years[-1]
  if (reads_cohort_devs) {
    log_devs_years <- parameters[["timing"]][
      parameters[["module_name"]] %in% "Recruitment" &
        parameters[["label"]] %in% "log_devs" &
        is.na(parameters[["target_label"]])
    ]
    first_deviation_year <- max(
      min(c(log_devs_years, years[1]), na.rm = TRUE),
      years[1] - (length(ages) - 2)
    )
    deviation_years <- first_deviation_year:years[length(years)]
  }
  parameters[["name"]] <- dplyr::if_else(
    is.na(parameters[["fleet"]]),
    paste(parameters[["module_name"]], flat_label(parameters), sep = "."),
    paste(parameters[["module_name"]], parameters[["fleet"]],
      flat_label(parameters),
      sep = "."
    )
  )
  # The rows of every set of levels of a parameter share this name.
  parameters[["parameter_name"]] <- parameters[["name"]]
  if (length(axes) > 0) {
    parameters[["name"]] <- paste(
      parameters[["name"]], axis_key(parameters, axes)
    )
  }
  for (name in unique(parameters[["name"]])) {
    rows <- parameters[parameters[["name"]] == name, ]
    # The deviations and the rows of their process or prior, such as a
    # process mean by year. The recruitment process rows from
    # setup_default_parameters() have no target_label, so their own label,
    # such as sd, is the target here. They belong to log_devs
    # (process_densities()).
    target <- dplyr::coalesce(rows[["target_label"]][1], rows[["label"]][1])
    is_deviation <- rows[["module_name"]][1] == "Recruitment" &&
      target %in% c("log_devs", "expected_mean", "sd", "rho")
    is_deviation_value <- is_deviation && is.na(rows[["target_label"]][1]) &&
      target == "log_devs"
    # Labels with the by_year rule "after_first" have rows from the 2nd model
    # year, such as log_r and survival deviations. So do the rows of their
    # process.
    is_after_first <- by_year_rule[parameters[["name"]] == name][1] %in%
      "after_first"
    is_after_first_value <- is_after_first && is.na(rows[["target_label"]][1])
    # 1 value with a timing of NA is the same in every year. With axes,
    # Fmort rows of 1 set of levels cover only the years with catch by
    # those levels (check_fishing_rows()). So do the rows of a process on
    # them, which are matched to the Fmort rows when the process is read
    # (check_density_parameter_rows(), derived_parameter_specs()).
    is_fmort_by_level <- length(axes) > 0 &&
      target %in% c("Fmort", "log_Fmort")
    # Module parameters need a timing of NA or 1 row per year. 1 row of a
    # density's own parameter (a data sd, or a process or prior row) is 1
    # value whatever its timing (check_density_parameter_rows(),
    # data_density_specs()).
    is_density_parameter <- !is.na(rows[["target_label"]][1]) ||
      (is_deviation && !is_deviation_value) ||
      rows[["module_name"]][1] == "Data"
    is_one_value <- all(is.na(rows[["timing"]])) ||
      (nrow(rows) == 1 && is_density_parameter)
    # A penalty on a model quantity, such as spawning biomass, has rows only
    # in the years it scores (quantity_prior_density()).
    is_quantity_prior <- rows[["module_name"]][1] == "Population" &&
      any(rows[["distribution_type"]] %in% "prior") &&
      rows[["target_label"]][1] %in% prior_quantities
    if (is_fmort_by_level || is_quantity_prior ||
      (!is_deviation_value && !is_after_first_value && is_one_value)) {
      next
    }
    # 1 row with a timing is a matrix of 1 year (shape_parameter()), with no
    # values for the other years. Reading it as 1 value for every year would
    # ignore its timing. It is a full set only in a model of 1 year.
    if (nrow(rows) == 1 && !is_deviation_value && !is_after_first_value &&
      !identical(as.numeric(rows[["timing"]]), as.numeric(years))) {
      # Rows by year with NA for some of this row's levels, such as sex NA
      # for a female row, give its level a value in every year, where the
      # most specific row wins (category_rows()). A timing of NA would add a
      # 2nd value to each year.
      is_covering <- parameters[["parameter_name"]] ==
        rows[["parameter_name"]] & parameters[["name"]] != name &
        !is.na(parameters[["timing"]])
      for (axis in axes) {
        is_covering <- is_covering & (is.na(parameters[[axis]]) |
          parameters[[axis]] %in% rows[[axis]])
      }
      covering_levels <- unique(axis_key(parameters[is_covering, ], axes))
      fix <- if (any(is_covering)) {
        "Its rows by year with {.val {covering_levels}} give this level a
        value in every year. Give it 1 row for each model year, or remove
        its row."
      } else {
        "Give it a {.var timing} of {.code NA} for 1 value in every year, or
        1 row for each model year."
      }
      fleet_condition <- if (is.na(rows[["fleet"]])) {
        ""
      } else {
        paste0(" fleet == \"", rows[["fleet"]], "\",")
      }
      cli::cli_abort(c(
        "x" = "{.val {name}} has 1 row, with a {.var timing} of
        {.val {rows[['timing']]}}.",
        "i" = fix,
        "i" = "Find the row with {.code dplyr::filter(parameters,
        module_name == \"{rows[['module_name']]}\",{fleet_condition}
        label == \"{rows[['label']]}\", !is.na(timing))}."
      ))
    }
    expected_years <- if (is_deviation) {
      deviation_years
    } else if (is_after_first) {
      years[-1]
    } else {
      years
    }
    given_years <- sort(unique(stats::na.omit(rows[["timing"]])))
    if (anyNA(rows[["timing"]]) ||
      !identical(as.numeric(given_years), as.numeric(expected_years))) {
      no_timing <- if (anyNA(rows[["timing"]])) ", some with no timing" else ""
      first_year <- if (is_after_first) {
        "the 2nd model year"
      } else if (!is_deviation) {
        "model year"
      } else if (!reads_cohort_devs) {
        "the 2nd model year"
      } else {
        "year"
      }
      why <- if (is_after_first) {
        " The first year's numbers at age come from the initial numbers."
      } else if (!is_deviation) {
        ""
      } else if (!reads_cohort_devs) {
        " Recruitment in the first year comes from the initial numbers at
        age."
      } else {
        cli::format_inline(" With {cohort_form[1]} initial numbers, log_devs
        start in the first model year or up to {.val {length(ages) - 2}}
        years before it, 1 for each cohort in the first-year numbers at age
        except the plus group.")
      }
      cli::cli_abort(c(
        "x" = "{.val {name}} has {.val {nrow(rows)}} row{?s} for the
        year{?s} {.val {given_years}}{no_timing}.",
        "i" = "It needs rows for each year from {first_year}
        {.val {expected_years[1]}} to
        {.val {expected_years[length(expected_years)]}}, with the year in
        {.var timing}.{why}",
        "i" = "Count the rows by year with {.code dplyr::filter(parameters,
        module_name == \"{rows[['module_name']][1]}\",
        label == \"{rows[['label']][1]}\") |> dplyr::count(fleet,
        timing)}."
      ))
    }
  }
  invisible(TRUE)
}

#' Warn when a value is estimated in a year after the last data
#'
#' No data inform a value in a year after the last year with data
#' (years_with_data()), such as Fmort in a year added with the `years`
#' argument of FIMSFrame() to project. A fixed effect there has a flat
#' likelihood and makes the Hessian singular. Values that something else
#' scores give no warning, as check_retention_rows() treats them: a random
#' effect (check_random_effect_densities()), a value of a process, a target
#' of a prior, and a row that shares 1 estimate (`map_group`) with a row in
#' a year with data. A process's own rows, such as the mean of a time block
#' after the data, are checked like any other row. Rows with a timing of NA
#' are not by year.
#'
#' @inheritParams initialize_fims
#' @noRd
check_values_after_data <- function(parameters, data) {
  parameters <- add_process_columns(parameters)
  data_years <- years_with_data(get_data(data))
  if (length(data_years) == 0) {
    return(invisible(TRUE))
  }
  last_data_year <- max(data_years)
  is_fixed <- parameters[["estimation_type"]] %in% "fixed_effects"
  is_after <- is_fixed & !is.na(parameters[["timing"]]) &
    parameters[["timing"]] > last_data_year
  if (!any(is_after)) {
    return(invisible(TRUE))
  }
  owner <- paste(parameters[["module_name"]], parameter_owner(parameters))
  estimate <- paste(
    owner, parameters[["label"]],
    map_levels(is_fixed, parameters[["map_group"]])
  )
  is_shared <- estimate %in% estimate[is_fixed & !is_after]
  # A prior names its target by the natural label, such as Fmort, or by the
  # label on the scale it is estimated on, such as log_Fmort or
  # log_growth_coefficient, so its link is removed as in
  # check_old_growth_label().
  is_prior <- parameters[["distribution_type"]] %in% "prior"
  target_labels <- parameters[["target_label"]][is_prior]
  prior_targets <- paste(owner[is_prior], c(
    target_labels, sub("^(log_difference|logit|log)_", "", target_labels)
  ))
  candidates <- parameters[is_after & !is_shared, ]
  candidate_owner <- owner[is_after & !is_shared]
  # A process's values have no target_label. Its own rows name the target.
  is_process_value <- candidates[["distribution_type"]] %in% "process" &
    is.na(candidates[["target_label"]])
  has_density <- is_process_value |
    paste(candidate_owner, candidates[["label"]]) %in% prior_targets
  after_data <- candidates[!has_density, ]
  if (nrow(after_data) == 0) {
    return(invisible(TRUE))
  }
  # "Fmort of fleet1 in years 31 to 35"
  values <- after_data |>
    dplyr::summarize(
      n_years = dplyr::n_distinct(.data[["timing"]]),
      years = paste(year_runs(sort(unique(.data[["timing"]]))),
        collapse = ", "
      ),
      .by = c("module_name", "label", "fleet")
    ) |>
    dplyr::mutate(value = paste0(
      .data[["label"]], " of ",
      dplyr::if_else(
        is.na(.data[["fleet"]]), .data[["module_name"]], .data[["fleet"]]
      ),
      dplyr::if_else(.data[["n_years"]] == 1, " in year ", " in years "),
      .data[["years"]]
    )) |>
    dplyr::pull(.data[["value"]])
  cli::cli_warn(c(
    "!" = "Fixed effects are estimated after year {last_data_year}, the last
    year with data: {values}.",
    "i" = "No data, process or prior inform these values, so their likelihood
    is flat and the Hessian is singular.",
    "i" = "Set their {.var estimation_type} to {.val constant} before
    {.fn initialize_fims}, as the Model dimensions section of
    {.code vignette(\"fims-input-data\", package = \"FIMS\")} does.",
    "i" = "Find the rows with {.code dplyr::filter(parameters,
    estimation_type == \"fixed_effects\", timing > {last_data_year})}."
  ))
  invisible(TRUE)
}

#' Stop when a random effect has no process or prior
#'
#' The Laplace approximation integrates the joint likelihood over the random
#' effects. With no process or prior, their density is flat, and the
#' integral adds a term that depends on the data's curvature alone.
#'
#' @param random The names of the random effects from initialize_parameters().
#' @param densities The densities from resolve_densities().
#' @noRd
check_random_effect_densities <- function(random, densities) {
  targets <- unlist(lapply(densities, density_targets))
  # A parameter with random and other values is split, and its random part
  # is named "<name>|random".
  no_density <- random[!sub("|random", "", random, fixed = TRUE) %in% targets]
  if (length(no_density) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {no_density}} {?is a random effect/are random effects}
      with no process or prior.",
      "i" = "A random effect needs a density to integrate over. Add a
      process with {.fn add_process}, or set {.var estimation_type} to
      {.val fixed_effects} or {.val constant}.",
      "i" = "Find the rows with {.code dplyr::filter(parameters,
      estimation_type == \"random_effects\")}."
    ))
  }
  invisible(TRUE)
}

#' Stop for an estimation type the model does not know
#'
#' A row with no estimation type is constant (initialize_parameters()).
#'
#' @inheritParams initialize_fims
#' @noRd
check_estimation_types <- function(parameters) {
  # Derived values are computed from a process's mean and deviations
  # (add_process()).
  valid_estimation_types <- c(
    "constant", "fixed_effects", "random_effects", "derived"
  )
  invalid_estimation_types <- parameters |>
    dplyr::filter(!.data[["estimation_type"]] %in% valid_estimation_types) |>
    dplyr::pull(.data[["estimation_type"]]) |>
    unique() |>
    stats::na.omit()
  if (length(invalid_estimation_types) > 0) {
    cli::cli_abort(c(
      "x" = "The `estimation_type` must be one of: {valid_estimation_types}.",
      "i" = "Invalid values found: {.val {invalid_estimation_types}}.",
      "i" = "Count the values with
      {.code dplyr::count(parameters, estimation_type)}."
    ))
  }
  invisible(TRUE)
}

#' Stop when a prior's own rows are not constant
#'
#' A prior's mean and sd are fixed numbers that score its target
#' (prior_densities()). Estimated with the target, the sd would shrink
#' toward 0 and the objective would have no minimum. A process's own
#' parameters (expected_mean, sd, rho) can be estimated.
#'
#' @inheritParams initialize_fims
#' @noRd
check_prior_rows <- function(parameters) {
  parameters <- add_process_columns(parameters)
  is_not_constant <- parameters[["distribution_type"]] %in% "prior" &
    !is.na(parameters[["target_label"]]) &
    !parameters[["estimation_type"]] %in% c("constant", NA)
  if (!any(is_not_constant)) {
    return(invisible(TRUE))
  }
  rows <- parameters[is_not_constant, ]
  # The names in the model, as in the parameter table.
  prior_names <- unique(dplyr::if_else(
    is.na(rows[["fleet"]]),
    paste(rows[["module_name"]], flat_label(rows), sep = "."),
    paste(rows[["module_name"]], rows[["fleet"]], flat_label(rows), sep = ".")
  ))
  cli::cli_abort(c(
    "x" = "The prior {cli::qty(length(prior_names))}row{?s}
    {.val {prior_names}} {?is/are} not constant:
    {.var estimation_type} {.val {unique(rows[['estimation_type']])}}.",
    "i" = "A prior's mean and sd are fixed numbers. Estimated with its target,
    the sd would shrink toward 0, and the objective would have no minimum. To
    estimate a mean and sd shared by many values, use {.fn add_process}.",
    "i" = "Find the rows with {.code dplyr::filter(parameters,
    distribution_type == \"prior\", !estimation_type %in% c(\"constant\",
    NA))}."
  ))
}

#' Check the parameter tibble and data before the model is built
#'
#' @inheritParams initialize_fims
#' @noRd
check_initialize_inputs <- function(parameters, data) {
  # A cell in which a fleet caught nothing (caught_nothing()) is left out of
  # the likelihood (read_catch()), so an estimated F there has nothing in the
  # data to inform it. A fleet with no Retention rows keeps every fish, so
  # its retained catch of 0 is a catch of 0. A retained or a discarded catch
  # of 0 alone gets its own warning, as the fleet may still have fished. A
  # share of the catch is not an amount, so it says nothing about whether the
  # fleet fished.
  retention_fleets <- parameters[["fleet"]][
    parameters[["module_name"]] %in% "Retention"
  ]
  # Fmort rows are by year, so each catch row is matched by its year, not
  # the start of its fishing window.
  catch_rows <- get_data(data) |>
    dplyr::filter(.data[["type"]] == "catch") |>
    dplyr::mutate(timing = .data[["year"]]) |>
    with_data_set_types() |>
    dplyr::filter(.data[["type"]] %in% catch_amount_types) |>
    dplyr::mutate(kept_type = dplyr::if_else(
      .data[["type"]] == "catch_retained" &
        !.data[["fleet"]] %in% retention_fleets,
      "catch", .data[["type"]]
    ))
  join_columns <- c(
    "fleet", "timing",
    intersect(setdiff(names(catch_rows), data_columns), names(parameters))
  )
  is_given_zero <- function(observed) {
    given <- observed[observed != -999]
    length(given) > 0 && all(given == 0)
  }
  zero_catch <- catch_rows |>
    dplyr::summarize(
      is_zero = caught_nothing(.data[["type"]], .data[["observed"]]),
      is_zero_kept = caught_nothing(.data[["kept_type"]], .data[["observed"]]),
      is_zero_part = is_given_zero(.data[["observed"]]),
      .by = dplyr::all_of(join_columns)
    ) |>
    dplyr::filter(
      .data[["is_zero"]] | .data[["is_zero_kept"]] | .data[["is_zero_part"]]
    )
  estimated_zero_catch_fmort <- parameters |>
    dplyr::filter(
      .data[["label"]] == "Fmort",
      .data[["estimation_type"]] != "constant"
    ) |>
    dplyr::inner_join(zero_catch, by = join_columns)
  zero_part_fmort <- dplyr::filter(
    estimated_zero_catch_fmort,
    !.data[["is_zero"]], !.data[["is_zero_kept"]]
  )
  estimated_zero_catch_fmort <- dplyr::filter(
    estimated_zero_catch_fmort,
    .data[["is_zero"]] | .data[["is_zero_kept"]]
  )
  axes <- setdiff(join_columns, c("fleet", "timing"))
  # Catch above 0 at an overlapping level, such as discards by sex under a
  # retained catch of 0 for both sexes, informs F there.
  is_informed <- vapply(seq_len(NROW(zero_part_fmort)), function(row) {
    is_overlapping <-
      catch_rows[["fleet"]] == zero_part_fmort[["fleet"]][row] &
        catch_rows[["timing"]] == zero_part_fmort[["timing"]][row]
    for (axis in axes) {
      level <- zero_part_fmort[[axis]][row]
      is_overlapping <- is_overlapping & (is.na(level) |
        is.na(catch_rows[[axis]]) | catch_rows[[axis]] %in% level)
    }
    any(catch_rows[["observed"]][is_overlapping] > 0)
  }, logical(1))
  zero_part_fmort <- dplyr::filter(zero_part_fmort, !.env[["is_informed"]])
  with_levels <- if (length(axes) > 0) ", with their axis levels," else ""
  # "fleet1 3 area north" for fleet1 in year 3 in the north.
  cell_labels <- function(rows) {
    labels <- paste(rows[["fleet"]], rows[["timing"]])
    for (axis in axes) {
      level <- rows[[axis]]
      labels[!is.na(level)] <- paste(
        labels[!is.na(level)], axis, level[!is.na(level)]
      )
    }
    labels
  }
  if (NROW(zero_part_fmort) > 0) {
    zero_part_labels <- cell_labels(zero_part_fmort)
    cli::cli_warn(c(
      "!" = "{.var Fmort} is estimated for the following {.var fleet} and
      {.var timing} combinations{with_levels} in which the only catch given
      is a retained or discarded catch of 0: {.val {zero_part_labels}}.",
      "i" = "A retained or discarded catch of 0 is left out of the likelihood,
      so no catch data inform F there. The fleet may still have fished, so F
      stays estimated.",
      "i" = "Give the other part of the catch there if it is known.",
      "i" = "Use {.code dplyr::filter(get_data(data), type == 'catch',
      observed == 0)} to find the rows."
    ))
  }
  if (NROW(estimated_zero_catch_fmort) > 0) {
    zero_catch_labels <- cell_labels(estimated_zero_catch_fmort)
    cli::cli_warn(c(
      "!" = "{.var Fmort} is estimated for the following {.var fleet} and
      {.var timing} combinations{with_levels} in which the fleet caught
      nothing: {.val {zero_catch_labels}}.",
      "i" = "A catch of 0, or retained and discarded catch both 0, is left
      out of the likelihood, so nothing informs F there.",
      "i" = if (!all(estimated_zero_catch_fmort[["is_zero"]])) {
        "A fleet with no Retention parameters (rows from
        {.fn setup_default_Retention}) keeps every fish, so its retained
        catch of 0 is a catch of 0."
      },
      "i" = "Set the {.var estimation_type} of those {.var Fmort} rows to
      {.val constant} and their {.var value} to exp(-200), as
      {.fn setup_default_parameters} does for a catch of 0.",
      "i" = "Use {.code dplyr::filter(parameters, label == 'Fmort',
      estimation_type != 'constant')} to find the rows."
    ))
  }

  fleets <- stats::na.omit(unique(parameters[["fleet"]]))
  if (length(fleets) == 0) {
    cli::cli_abort(c(
      "x" = "No fleets found in the provided {.var parameters}.",
      "i" = "The {.var fleet} column is empty or all {.code NA}.",
      "i" = "Create {.var parameters} with {.fn setup_default_parameters},
      which fills in {.var fleet} for each fleet."
    ))
  }
  # Only fleets in the parameter tibble are in the model, so data for any
  # other fleet would be left out of the likelihood.
  data_fleets_missing <- setdiff(get_fleets(data), fleets)
  if (length(data_fleets_missing) > 0) {
    cli::cli_abort(c(
      "x" = "The data have fleet{?s} {.val {data_fleets_missing}}, which
      {?is/are} not in {.var parameters}.",
      "i" = "Each fleet in the data needs its rows in the parameter tibble.
      The fleets in {.var parameters} are {.val {fleets}}.",
      "i" = "Check the names with {.code get_fleets(data)} and
      {.code unique(parameters[[\"fleet\"]])}."
    ))
  }

  check_recruitment_process(parameters)
  check_steep_max(parameters)
  check_double_normal_rows(parameters)
  check_module_rows(parameters)

  growth <- dplyr::filter(parameters, .data[["module_name"]] == "Growth")
  check_growth_process_labels(growth)
  if ("VonBertalanffySchnute" %in% growth[["module_type"]]) {
    validate_von_bertalanffy_schnute_growth_inputs(growth)
  }
  increment_forms <- c("LinearGammaIncrement", "LinearNormalIncrement")
  growth_type <- intersect(growth[["module_type"]], increment_forms)
  if (length(growth_type) == 1) {
    validate_increment_growth_inputs(growth, growth_type)
  }
  invisible(TRUE)
}

#' Check the rows of an increment growth form
#'
#' Each label of the form has rows, no row has a label the form does not
#' read, and each value the model estimates on the log scale is above 0
#' (increment_working_scale()). The gamma form also needs a mean length after
#' growth above 0 at every length. recruit_max_length is checked against the
#' bins when the model is built (increment_growth_inputs()).
#'
#' @param growth The Growth rows of the parameter tibble.
#' @param growth_type The increment form, such as "LinearGammaIncrement".
#' @noRd
validate_increment_growth_inputs <- function(growth, growth_type) {
  check_growth_rows <- "Check the Growth rows with
    {.code dplyr::filter(parameters, module_name == \"Growth\")}."
  form_labels <- setdiff(
    names(formals(growth_modules[[growth_type]][["evaluate"]])),
    "increment_inputs"
  )
  form_labels <- sub("^log_", "", form_labels)
  values <- dplyr::filter(
    add_process_columns(growth), is.na(.data[["target_label"]])
  )
  missing_labels <- setdiff(form_labels, values[["label"]])
  if (length(missing_labels) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {growth_type}} growth has no {.val {missing_labels}}
      row{?s}.",
      "i" = "{.fn setup_default_Growth} writes every label of the form.",
      "i" = check_growth_rows
    ))
  }
  form_labels <- c(form_labels, "recruit_max_length")
  extra_labels <- setdiff(values[["label"]], form_labels)
  if (length(extra_labels) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {growth_type}} growth has {.val {extra_labels}} row{?s},
      which it does not read.",
      "i" = "Its labels are {.val {form_labels}}.",
      "i" = check_growth_rows
    ))
  }
  is_log <- increment_working_scale(values) %in% "log"
  is_not_positive <- is_log & !(is.finite(values[["value"]]) &
    values[["value"]] > 0)
  if (any(is_not_positive)) {
    cli::cli_abort(c(
      "x" = "The {.val {growth_type}} {.val
      {unique(values[['label']][is_not_positive])}} {?is/are}
      {.val {values[['value']][is_not_positive]}}.",
      "i" = "Growth values estimated on the log scale must be above 0.",
      "i" = check_growth_rows
    ))
  }
  if (growth_type == "LinearGammaIncrement") {
    # The gamma spread has mean m(L) = a + (1 + b) L, which must be above 0.
    # a above 0 and b above -1 keep it above 0 at every length from 0.
    value <- values[["value"]]
    is_out <- (values[["label"]] == "increment_intercept" &
      !(is.finite(value) & value > 0)) |
      (values[["label"]] == "increment_slope" &
        !(is.finite(value) & value > -1))
    if (any(is_out)) {
      cli::cli_abort(c(
        "x" = "The {.val {growth_type}} {.val
        {unique(values[['label']][is_out])}} {?is/are}
        {.val {value[is_out]}}.",
        "i" = "The mean length after growth, L + {.val increment_intercept} +
        {.val increment_slope} L, is the mean of a gamma spread, so it must be
        above 0 at every length. {.val increment_intercept} must be above 0
        and {.val increment_slope} above -1.",
        "i" = check_growth_rows
      ))
    }
  }
  invisible(TRUE)
}

#' Check the von Bertalanffy-Schnute growth rows
#'
#' Both reference ages must be given, and length variability must come from
#' exactly 1 of the 2 options: the interpolation SDs or the full delta-method
#' block. L1, L2, k and the length-weight parameters must be positive, and
#' the old reference age and L2 must be above the young ones.
#'
#' @param growth The Growth rows of the parameter tibble.
#' @noRd
validate_von_bertalanffy_schnute_growth_inputs <- function(growth) {
  value <- function(label) growth[["value"]][growth[["label"]] == label]
  check_growth_rows <- "Check the Growth rows with
    {.code dplyr::filter(parameters, module_name == \"Growth\")}."
  missing_reference_labels <- setdiff(
    c("reference_age_for_length_young", "reference_age_for_length_old"),
    growth[["label"]]
  )
  if (length(missing_reference_labels) > 0) {
    cli::cli_abort(c(
      "x" = "VonBertalanffySchnute growth requires reference-age inputs, but
      {.val {missing_reference_labels}} {?is/are} missing.",
      "i" = "{.fn setup_default_parameters} writes both reference ages. Give
      both when you write the Growth rows yourself.",
      "i" = check_growth_rows
    ))
  }
  delta_method_labels <- c(
    "log_sd_mean_length_young", "log_sd_mean_length_old",
    "log_sd_growth_coefficient",
    "mean_length_young_mean_length_old_logit_corr",
    "mean_length_young_growth_coefficient_logit_corr",
    "mean_length_old_growth_coefficient_logit_corr"
  )
  interpolation_labels <- c("length_at_age_sd_young", "length_at_age_sd_old")
  sd_rows <- dplyr::filter(growth, .data[["label"]] %in% interpolation_labels)
  has_interpolation <- nrow(sd_rows) > 0
  present_delta <- intersect(delta_method_labels, growth[["label"]])
  if (length(present_delta) > 0 && length(present_delta) < length(delta_method_labels)) {
    cli::cli_abort(c(
      "x" = "VonBertalanffySchnute delta-method variability inputs are
      incomplete: {.val {setdiff(delta_method_labels, present_delta)}}
      {?is/are} missing.",
      "i" = "The delta-method option needs all 6 of
      {.val {delta_method_labels}}.",
      "i" = check_growth_rows
    ))
  }
  if (length(present_delta) == length(delta_method_labels)) {
    # The 3 correlations are a valid correlation matrix only if its
    # determinant is at least 0. The model would otherwise floor a negative
    # variance at 0 and give a length distribution with no meaning.
    correlation_value <- function(label) {
      inv_logit(-1, 1, growth[["value"]][growth[["label"]] == label][1])
    }
    young_old <- correlation_value(delta_method_labels[4])
    young_coefficient <- correlation_value(delta_method_labels[5])
    old_coefficient <- correlation_value(delta_method_labels[6])
    determinant <- 1 - young_old^2 - young_coefficient^2 -
      old_coefficient^2 + 2 * young_old * young_coefficient * old_coefficient
    if (determinant < 0) {
      cli::cli_abort(c(
        "x" = "VonBertalanffySchnute growth: the correlations of
        mean_length_young and mean_length_old
        ({.val {signif(young_old, 3)}}), mean_length_young and
        growth_coefficient ({.val {signif(young_coefficient, 3)}}), and
        mean_length_old and growth_coefficient
        ({.val {signif(old_coefficient, 3)}}) are not a valid correlation
        matrix.",
        "i" = "The correlation matrix must be positive semi-definite, so its
        determinant must be at least 0. Here it is
        {.val {signif(determinant, 3)}}.",
        "i" = check_growth_rows
      ))
    }
  }
  if (has_interpolation && length(present_delta) == length(delta_method_labels)) {
    cli::cli_abort(c(
      "x" = "VonBertalanffySchnute growth has rows for both length
      variability options: interpolation and the delta method.",
      "i" = "Use exactly 1 option. The default setup uses interpolation, with
      {.val length_at_age_sd_young} and {.val length_at_age_sd_old}. To use
      the delta method, remove those 2 rows.",
      "i" = check_growth_rows
    ))
  }
  if (!has_interpolation && length(present_delta) == 0) {
    cli::cli_abort(c(
      "x" = "VonBertalanffySchnute growth has no length variability rows.",
      "i" = "Use exactly 1 option: {.val length_at_age_sd_young} and
      {.val length_at_age_sd_old} (interpolation), or all 6 delta-method
      rows.",
      "i" = check_growth_rows
    ))
  }
  # Each SD may have 1 row, or 1 row per year (check_parameter_years()).
  # check_values_not_by_age() has already stopped rows with an age.
  if (has_interpolation &&
    !setequal(sd_rows[["label"]], interpolation_labels)) {
    cli::cli_abort(c(
      "x" = "VonBertalanffySchnute interpolation-based variability inputs are
      malformed: {.val {nrow(sd_rows)}} row{?s} with labels
      {.val {sd_rows[['label']]}}.",
      "i" = "Give both {.val length_at_age_sd_young} and
      {.val length_at_age_sd_old} rows. Their ages are the reference ages.",
      "i" = check_growth_rows
    ))
  }
  # Reference ages with rows by year are stopped by
  # check_parameters_not_by_year(), which names them.
  young_age <- value("reference_age_for_length_young")
  old_age <- value("reference_age_for_length_old")
  if (length(young_age) == 1 && length(old_age) == 1 && old_age <= young_age) {
    cli::cli_abort(c(
      "x" = "The VonBertalanffySchnute reference ages are
      {.val {value('reference_age_for_length_young')}} (young) and
      {.val {value('reference_age_for_length_old')}} (old).",
      "i" = "reference_age_for_length_old must be >
      reference_age_for_length_young.",
      "i" = check_growth_rows
    ))
  }
  for (label in c(
    "mean_length_young", "mean_length_old", "growth_coefficient",
    "length_weight_a", "length_weight_b"
  )) {
    if (!all(is.finite(value(label))) || any(value(label) <= 0)) {
      cli::cli_abort(c(
        "x" = "The VonBertalanffySchnute {.val {label}} is
        {.val {value(label)}}.",
        "i" = "{label} must be > 0.",
        "i" = check_growth_rows
      ))
    }
  }
  # L1 and L2 in each year, from their rows by year or their only row.
  young_rows <- dplyr::filter(growth, .data[["label"]] == "mean_length_young")
  old_rows <- dplyr::filter(growth, .data[["label"]] == "mean_length_old")
  year_rows <- if (nrow(old_rows) >= nrow(young_rows)) old_rows else young_rows
  young <- growth_value_in_year(year_rows, growth, "mean_length_young")
  old <- growth_value_in_year(year_rows, growth, "mean_length_old")
  # A missing year is left to check_parameter_years().
  is_not_above <- !is.na(young) & !is.na(old) & old <= young
  if (any(is_not_above)) {
    years <- year_rows[["timing"]]
    in_years <- if (is.null(years) || anyNA(years)) {
      ""
    } else {
      cli::format_inline(
        " in {cli::qty(sum(is_not_above))}year{?s}
        {.val {years[is_not_above]}}"
      )
    }
    cli::cli_abort(c(
      "x" = "The VonBertalanffySchnute mean lengths are
      {.val {young[is_not_above]}} (young) and {.val {old[is_not_above]}}
      (old){in_years}.",
      "i" = "mean_length_old must be > mean_length_young.",
      "i" = check_growth_rows
    ))
  }
  # An estimated L2 is L1 + exp(x), and an estimated L1 below a constant L2
  # is L2 / (1 + exp(-x)) (von_bertalanffy_schnute_working_scale()). So when
  # the length it is built on varies by year and it has 1 row, its natural
  # value changes every year, and its 1 row could not show it.
  working_scale <- von_bertalanffy_schnute_working_scale(growth)
  is_by_year <- function(rows) nrow(rows) > 1
  moving <- if ("log_difference" %in% working_scale &&
    is_by_year(young_rows) && !is_by_year(old_rows)) {
    c(
      moving = "mean_length_old", by_year = "mean_length_young",
      form = paste(
        "An estimated mean_length_old is mean_length_young plus an estimated",
        "difference."
      ),
      shared = "the difference from mean_length_young"
    )
  } else if ("logit" %in% working_scale &&
    is_by_year(old_rows) && !is_by_year(young_rows)) {
    c(
      moving = "mean_length_young", by_year = "mean_length_old",
      form = paste(
        "An estimated mean_length_young below a constant mean_length_old is",
        "a fraction of it."
      ),
      shared = "the fraction of mean_length_old"
    )
  }
  if (!is.null(moving)) {
    cli::cli_abort(c(
      "x" = "{.val {moving[['by_year']]}} varies by year, and the estimated
      {.val {moving[['moving']]}} has 1 row.",
      "i" = "{moving[['form']]} So {.val {moving[['moving']]}} would change
      every year with {.val {moving[['by_year']]}}, and its 1 row could not
      show it.",
      "i" = "Give {.val {moving[['moving']]}} 1 row per year, or hold it
      constant. Rows that share 1 estimate with {.var map_group} share
      {moving[['shared']]}, not the length, so the length still changes every
      year.",
      "i" = check_growth_rows
    ))
  }
  invisible(TRUE)
}

#' Check the upper bound of Ricker steepness
#'
#' steep_max is a bound the user sets, so it is constant. Estimated with
#' steepness, 2 parameters would give 1 steepness. It must be above 0.2,
#' the lower bound, or steepness is 0.2 or less and the curve lies on or
#' below the replacement line. A missing value is left to the check of
#' finite values, which names the row.
#'
#' @inheritParams initialize_fims
#' @noRd
check_steep_max <- function(parameters) {
  rows <- parameters[
    parameters[["module_name"]] %in% "Recruitment" &
      parameters[["module_type"]] %in% "Ricker" &
      parameters[["label"]] %in% "steep_max",
  ]
  find_rows <- "Find the row with {.code dplyr::filter(parameters,
    module_name == \"Recruitment\", label == \"steep_max\")}."
  if (any(!rows[["estimation_type"]] %in% c("constant", NA))) {
    cli::cli_abort(c(
      "x" = "The Recruitment {.val steep_max} is
      {.val {rows[['estimation_type']]}}.",
      "i" = "steep_max is the upper bound of Ricker steepness, so it cannot be
      estimated. Set its {.var estimation_type} to {.val constant}, and
      estimate {.val steepness}.",
      "i" = find_rows
    ))
  }
  if (any(rows[["value"]] <= 0.2, na.rm = TRUE)) {
    cli::cli_abort(c(
      "x" = "The Recruitment {.val steep_max} is {.val {rows[['value']]}}.",
      "i" = "steep_max must be > 0.2, the lower bound of Ricker steepness.",
      "i" = find_rows
    ))
  }
  invisible(TRUE)
}

#' Check the constant inputs of double normal selectivity
#'
#' first_bin and last_bin are where a DoubleNormal curve reaches
#' selectivity_first and selectivity_last, and bin_width is its shortest
#' plateau. They place the curve on the bins, so they are inputs the user
#' sets, not estimates, and last_bin is above first_bin. Rows by axis level
#' are compared across levels, so each last_bin of a fleet's curve is above
#' each of its first_bin values. A missing value is left to the check of
#' finite values, which names the row.
#'
#' @inheritParams initialize_fims
#' @noRd
check_double_normal_rows <- function(parameters) {
  rows <- parameters[
    parameters[["module_name"]] %in% dimension_module_names &
      parameters[["module_type"]] %in% "DoubleNormal",
  ]
  fixed_labels <- c("first_bin", "last_bin", "bin_width")
  find_rows <- "Find the rows with {.code dplyr::filter(parameters,
    module_type == \"DoubleNormal\", label %in% c(\"first_bin\",
    \"last_bin\", \"bin_width\"))}."
  is_estimated <- rows[["label"]] %in% fixed_labels &
    !rows[["estimation_type"]] %in% c("constant", NA)
  if (any(is_estimated)) {
    estimated_labels <- unique(rows[["label"]][is_estimated])
    estimated_curves <- unique(
      paste(rows[["fleet"]], rows[["module_name"]])[is_estimated]
    )
    cli::cli_abort(c(
      "x" = "The DoubleNormal {.val {estimated_labels}} of
      {.val {estimated_curves}} {cli::qty(length(estimated_labels))}{?is/are}
      estimated.",
      "i" = "first_bin, last_bin, and bin_width are constant inputs that tie
      the curve to the bins. Set their {.var estimation_type} to
      {.val constant}.",
      "i" = find_rows
    ))
  }
  reversed <- rows |>
    dplyr::summarise(
      reversed = any(
        outer(
          .data[["value"]][.data[["label"]] == "last_bin"],
          .data[["value"]][.data[["label"]] == "first_bin"],
          `<=`
        ),
        na.rm = TRUE
      ),
      .by = c("module_name", "fleet")
    ) |>
    dplyr::filter(.data[["reversed"]])
  if (nrow(reversed) > 0) {
    curves <- paste(reversed[["fleet"]], reversed[["module_name"]])
    cli::cli_abort(c(
      "x" = "The DoubleNormal {.val {curves}} curve{?s} {?has/have} a
      {.val last_bin} at or below {?its/their} {.val first_bin}.",
      "i" = "last_bin is where the curve reaches selectivity_last, above
      first_bin, where it reaches selectivity_first.",
      "i" = find_rows
    ))
  }
  invisible(TRUE)
}

#' Check that the recruitment process and its parameters agree
#'
#' @inheritParams initialize_fims
#' @noRd
check_recruitment_process <- function(parameters) {
  check_recruitment_rows <- "Check the Recruitment rows with
    {.code dplyr::filter(parameters, module_name == \"Recruitment\")}."
  process_rows <- dplyr::filter(
    parameters,
    .data[["module_name"]] == "Recruitment",
    .data[["distribution_type"]] %in% "process",
    !is.na(.data[["distribution"]])
  )
  if (nrow(process_rows) == 0) {
    process_parameter <- dplyr::filter(
      parameters,
      .data[["module_name"]] == "Recruitment",
      .data[["label"]] %in% c("log_devs", "log_r")
    )
    process_parameter_name <- unique(process_parameter[["label"]])
    if (any(process_parameter[["estimation_type"]] %in% c("fixed_effects", "random_effects"))) {
      cli::cli_abort(c(
        "x" = "Missing required inputs for recruitment process random or
        fixed effects. {.val {process_parameter_name}} is estimated, but no
        Recruitment row has a process.",
        "i" = "An estimated {.val {process_parameter_name}} needs a process.
        Set {.var distribution_type} to {.val process} and
        {.var distribution} to {.val Dnorm} on its rows and on the
        Recruitment {.val sd} row of the parameter tibble, or add a
        process with {.fn add_process}. Otherwise set its
        {.var estimation_type} to {.val constant}.",
        "i" = check_recruitment_rows
      ))
    }
    return(invisible(TRUE))
  }
  process_label <- unique(setdiff(process_rows[["label"]], "sd"))
  if (length(process_label) == 0) {
    cli::cli_abort(c(
      "x" = "Missing required inputs for recruitment process random or
      fixed effects. The Recruitment rows with a process are
      {.val {process_rows[['label']]}} only.",
      "i" = "A recruitment process needs {.val log_devs} or {.val log_r} rows
      with an {.var estimation_type} of {.val random_effects} or
      {.val fixed_effects}. Otherwise set {.var distribution_type} and
      {.var distribution} to {.code NA} on the Recruitment rows of the
      parameter tibble.",
      "i" = check_recruitment_rows
    ))
  }
  if (all(process_rows[["estimation_type"]][process_rows[["label"]] != "sd"] %in% "constant")) {
    cli::cli_abort(c(
      "x" = "Missing required inputs for recruitment process random or
      fixed effects. {.val {process_label}} has a process, but its
      {.var estimation_type} is {.val constant}.",
      "i" = "A process needs estimated values. Set the
      {.var estimation_type} of {.val {process_label}} to
      {.val random_effects} or {.val fixed_effects}, or set
      {.var distribution_type} and {.var distribution} to {.code NA} on the
      Recruitment rows of the parameter tibble.",
      "i" = check_recruitment_rows
    ))
  }
  # Some constant deviations are allowed. The process density leaves them out
  # and warns when that matters (check_estimated_process()).
  invisible(TRUE)
}
