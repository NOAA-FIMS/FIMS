# Parameters: from the parameter tibble to RTMB and back
#
# RTMB needs a flat list of parameters. initialize_parameters() names each
# parameter "module.fleet.label" (or "module.label" when there is no fleet),
# builds the map (which values are fixed or shared) and the list of random
# effects. A transition's rows are named by their transition_name in place
# of a fleet, "Transition.Movement.logit_probability". Inside the model,
# group_parameters() groups the values by the module, owner and label of
# each name, set at the build, so module code reads
# module_parameters$Selectivity$fleet1$slope.
# The tibble gives natural values, such as M = 0.2. A label with a log or
# logit transformation in its rules (R/core_forms.R) is estimated on that scale,
# under its working label, such as log_M (rules_to_working_scale()).
# assemble_split_parameters() rejoins parameters that initialize_parameters()
# split into random and fixed parts, derive_parameters() computes the
# values of a process whose random effects are shared across rows, and
# natural_parameters() turns the working values back for the forms.

#' Turn the parameter tibble into a flat RTMB parameter list
#'
#' Every row with a value becomes a parameter value. A process or prior
#' hyperparameter row (expected_mean, log_sd, logit_rho) with a
#' `target_label` is named after its target, e.g.,
#' "Catchability.survey1.log_q_log_sd". Constant values are parameters too,
#' but fixed with `map`, so the model reads all values the same way.
#'
#' Shapes: a parameter with rows by year (timing) is a matrix with 1 row per
#' year (1 column, or 1 column per age). By age only, it is a vector by age.
#' Otherwise it has 1 value (check_unique_rows()).
#'
#' `map`: constant rows are fixed (NA). Rows of the same parameter (module,
#' fleet and label) with the same `map_group` share 1 estimate. Every other
#' estimated row has its own.
#' `map_group` numbers are per parameter, so the same number in 2 parameters
#' does not share a value between them.
#'
#' With axes, a parameter whose rows differ by axis level is 1 vector in row
#' order, sorted by `axis_key` (the row's levels), then timing and age. The
#' model reads each category's values by position (parameter_sets()).
#'
#' @param parameters The parameter tibble.
#' @param axes The axes of the partition, character(0) with none.
#' @return A list with `parameters`, `map`, `random`, `splits` and
#'   `parameter_table` (the tibble with the RTMB name and map level of each
#'   row).
#' @noRd
initialize_parameters <- function(parameters, axes = character(0)) {
  parameter_table <- parameters |>
    # The EWAA weight_at_age row and the Empirical maturity_at_age row are
    # placeholders: the values come from the data, whatever their estimation
    # type. Any other row with no estimation type is a constant.
    dplyr::filter(
      !(.data[["module_name"]] %in% "Growth" &
        .data[["label"]] == "weight_at_age"),
      !(.data[["module_name"]] %in% "Maturity" &
        .data[["label"]] == "maturity_at_age")
    ) |>
    # The reference age of weight-based natural mortality picks an age, so it
    # is an input, not a parameter (natural_mortality_inputs()).
    dplyr::filter(
      !(.data[["module_name"]] %in% "NaturalMortality" &
        .data[["label"]] == "reference_age")
    ) |>
    dplyr::mutate(estimation_type = dplyr::coalesce(
      .data[["estimation_type"]], "constant"
    ))
  check_finite_values(parameter_table)
  parameter_table <- parameter_table |>
    growth_to_working_scale() |>
    add_process_columns() |>
    rules_to_working_scale()
  parameter_table[["flat_label"]] <- flat_label(parameter_table)
  # A transition's rows are keyed by their to level too, so 2 flows out of 1
  # level are 2 values (add_transition()).
  parameter_table[["axis_key"]] <- axis_key(
    parameter_table, c(axes, intersect("to", names(parameter_table)))
  )
  parameter_table[["name"]] <- flat_name(
    parameter_table, parameter_table[["flat_label"]]
  )
  # The name of the natural value, such as "NaturalMortality.M" for
  # "NaturalMortality.log_M", or "Catchability.survey1.log_q_sd" for the sd
  # of a process on log_q. A prior on a natural value names it.
  parameter_table[["natural_name"]] <- flat_name(
    parameter_table,
    flat_label(
      dplyr::mutate(parameter_table, label = .data[["original_label"]])
    )
  )
  check_unique_rows(parameter_table)
  # Each value goes with its own year and age, whatever the row order of the
  # tibble.
  parameter_table <- parameter_table |>
    dplyr::arrange(
      factor(.data[["name"]], levels = unique(.data[["name"]])),
      .data[["axis_key"]], .data[["timing"]], .data[["age"]]
    )

  model_parameters <- list()
  map <- list()
  random <- character(0)
  splits <- list()
  # An id for each value, used in get_estimates() and in the sdreport's
  # names.
  parameter_table[["parameter_id"]] <- seq_len(nrow(parameter_table))
  parameter_table[["rtmb_name"]] <- NA_character_
  parameter_table[["rtmb_level"]] <- NA_integer_
  for (name in unique(parameter_table[["name"]])) {
    row_index <- which(parameter_table[["name"]] == name)
    rows <- dplyr::slice(parameter_table, row_index)
    # Derived values are computed from their process's mean and deviations
    # (derive_parameters()), so they are not RTMB parameters.
    if (all(rows[["estimation_type"]] == "derived")) {
      next
    }
    value <- shape_parameter(rows)
    # Position of each row in as.vector(value), which is how RTMB reads a
    # parameter and its map (by column).
    position <- value_position(rows, value)
    estimation_type <- rows[["estimation_type"]]
    is_random <- estimation_type == "random_effects"
    if (any(is_random) && any(!is.na(rows[["map_group"]][is_random]))) {
      cli::cli_abort(c(
        "x" = "Random effects in {.val {name}} cannot share values through
        {.var map_group}.",
        "i" = "A shared random effect would be scored once per row by its
        process density.",
        "i" = "Find the rows with {.code dplyr::filter(parameters,
        estimation_type == \"random_effects\", !is.na(map_group))}."
      ))
    }
    # RTMB marks random effects by parameter name, so a parameter with both
    # random and other values is split into 2 RTMB parameters. The model puts
    # them back together (assemble_split_parameters()).
    is_split <- any(is_random) && !all(is_random)
    if (is_split) {
      splits[[name]] <- list(
        length = length(value),
        random = position[is_random], fixed = position[!is_random],
        dim = dim(value)
      )
    }
    parts <- if (is_split) {
      list(
        list(name = paste0(name, "|random"), rows = which(is_random)),
        list(name = paste0(name, "|fixed"), rows = which(!is_random))
      )
    } else {
      list(list(name = name, rows = seq_along(estimation_type)))
    }
    for (part in parts) {
      part_rows <- part[["rows"]]
      map_level <- map_levels(
        estimation_type[part_rows] != "constant", rows[["map_group"]][part_rows]
      )
      if (length(parts) == 1) {
        # Values and map in the parameter's own order (by column).
        model_parameters[[part[["name"]]]] <- value
        map_in_value_order <- integer(length(map_level))
        map_in_value_order[position] <- map_level
        map[[part[["name"]]]] <- factor(map_in_value_order)
      } else {
        # Split parts are plain vectors in row order.
        model_parameters[[part[["name"]]]] <- rows[["value"]][part_rows]
        map[[part[["name"]]]] <- factor(map_level)
      }
      if (all(estimation_type[part_rows] == "random_effects")) {
        random <- c(random, part[["name"]])
      }
      check_shared_values(part[["name"]], rows[["value"]][part_rows], map_level)
      parameter_table[["rtmb_name"]][row_index[part_rows]] <- part[["name"]]
      parameter_table[["rtmb_level"]][row_index[part_rows]] <- map_level
    }
  }
  list(
    parameters = model_parameters, map = map, random = random,
    splits = splits, parameter_table = parameter_table
  )
}

#' Each row's owner within its module: its fleet, or its transition
#'
#' A selectivity row belongs to a fleet, and a transition row to its
#' transition, so their flat names are "Selectivity.fleet1.slope" and
#' "Transition.Movement.logit_probability".
#' @noRd
parameter_owner <- function(parameters) {
  if (!"transition_name" %in% names(parameters)) {
    return(parameters[["fleet"]])
  }
  dplyr::coalesce(parameters[["fleet"]], parameters[["transition_name"]])
}

#' Each row's label in the model
#'
#' A row's label is its tibble label, except for a process's or prior's own
#' parameters. A process's own parameters are named after its target
#' (log_q_log_sd), and a prior's after its target and "prior"
#' (log_q_prior_log_sd). So a prior on a process's own parameter, such as the
#' recruitment log_sd, does not share its name (log_sd_prior_log_sd).
#'
#' @param parameters The parameter tibble, with a `target_label` column.
#' @return A character vector with 1 label per row.
#' @noRd
flat_label <- function(parameters) {
  dplyr::case_when(
    is.na(parameters[["target_label"]]) ~ parameters[["label"]],
    parameters[["distribution_type"]] %in% "prior" ~ paste(
      parameters[["target_label"]], "prior", parameters[["label"]],
      sep = "_"
    ),
    .default = paste(
      parameters[["target_label"]], parameters[["label"]],
      sep = "_"
    )
  )
}

#' Each row's flat name: "module.owner.label", or "module.label" with no
#' owner
#'
#' @param parameters The parameter table.
#' @param labels The label of each row in the name, such as its flat_label().
#' @noRd
flat_name <- function(parameters, labels) {
  owner <- parameter_owner(parameters)
  dplyr::if_else(
    is.na(owner),
    paste(parameters[["module_name"]], labels, sep = "."),
    paste(parameters[["module_name"]], owner, labels, sep = ".")
  )
}

#' Add the columns processes and priors use, when the tibble does not have
#' them
#'
#' setup_default_parameters() does not write these columns.
#' @noRd
add_process_columns <- function(parameters) {
  defaults <- list(
    map_group = NA_integer_, target_label = NA_character_,
    re_structure = NA_character_
  )
  for (column in names(defaults)) {
    if (!column %in% names(parameters)) {
      parameters[[column]] <- defaults[[column]]
    }
  }
  parameters
}

#' Each row's levels on the axes as 1 text key, NA with no axes
#'
#' Rows with the same key are the values of 1 set of categories.
#' @noRd
axis_key <- function(parameters, axes) {
  if (length(axes) == 0) {
    return(rep(NA_character_, nrow(parameters)))
  }
  do.call(paste, c(
    lapply(axes, function(axis) paste0(axis, "=", parameters[[axis]])),
    sep = "|"
  ))
}

#' A parameter's value in its model shape (see initialize_parameters())
#' @noRd
shape_parameter <- function(rows) {
  value <- rows[["value"]]
  # Values that differ by axis level stay 1 vector in row order.
  if (dplyr::n_distinct(rows[["axis_key"]]) > 1) {
    return(value)
  }
  has_timing <- all(!is.na(rows[["timing"]]))
  has_age <- all(!is.na(rows[["age"]]))
  if (!has_timing) {
    return(value)
  }
  n_years <- dplyr::n_distinct(rows[["timing"]])
  n_ages <- if (has_age) dplyr::n_distinct(rows[["age"]]) else 1
  if (n_years * n_ages != length(value)) {
    cli::cli_abort(c(
      "x" = "Parameter {.val {rows[['name']][1]}} has
      {.val {length(value)}} row{?s}.",
      "i" = "It needs 1 row per year{if (has_age) ' and age' else ''}
      ({.val {n_years * n_ages}}).",
      "i" = "Count its rows by year with {.code dplyr::count(parameters,
      module_name, fleet, label, timing)}."
    ))
  }
  # Rows are sorted by timing, then age, so fill by row (year).
  matrix(value, n_years, n_ages, byrow = TRUE)
}

#' Position of each row's value in as.vector(value)
#' @noRd
value_position <- function(rows, value) {
  if (!is.matrix(value)) {
    return(seq_len(nrow(rows)))
  }
  row_number_in_matrix <- matrix(
    seq_len(nrow(rows)), nrow(value), ncol(value),
    byrow = TRUE
  )
  match(seq_len(nrow(rows)), as.vector(row_number_in_matrix))
}

#' Map levels: NA for fixed values, 1 shared level per map_group, and 1 level
#' for every other estimated value
#' @noRd
map_levels <- function(is_estimated, map_group) {
  key <- dplyr::if_else(
    is.na(map_group), paste0("own_", seq_along(map_group)),
    paste0("group_", map_group)
  )
  key[!is_estimated] <- NA
  as.integer(factor(key, levels = unique(stats::na.omit(key))))
}

#' Refuse values that are not finite
#'
#' The model reads every value, estimated or constant, so 1 that is not
#' finite would make the objective NaN. A derived value is computed from its
#' process's mean and deviation, so its row holds NA (add_process()). An
#' estimated value whose label's process mean is a model quantity, such as
#' log_r, may hold NA too. initialize_fims() starts it at that mean
#' (fill_process_means()), unless it shares 1 estimate with other rows.
#' @noRd
check_finite_values <- function(parameter_table) {
  process_mean <- parameter_rules(parameter_table)[["process_mean"]]
  # The labels whose process mean is a model quantity, for the message.
  rules <- declared_rules()
  mean_labels <- unique(
    rules[["label"]][!rules[["process_mean"]] %in% c(NA, "zero")]
  )
  starts_at_mean <- is.na(parameter_table[["value"]]) &
    parameter_table[["estimation_type"]] != "constant" &
    !process_mean %in% c(NA, "zero")
  # The mean differs by year, so rows that share 1 estimate would start at
  # different values, which check_shared_values() refuses later.
  is_shared_start <- starts_at_mean & !is.na(parameter_table[["map_group"]])
  if (any(is_shared_start)) {
    shared_labels <- unique(parameter_table[["label"]][is_shared_start])
    n_shared <- sum(is_shared_start)
    cli::cli_abort(c(
      "x" = "{.val {n_shared}} row{?s} of {.val {shared_labels}} with a
      {.var map_group} {cli::qty(n_shared)}{?holds/hold} NA.",
      "i" = "An NA value starts at its process mean, which differs by year.
      Rows that share 1 estimate need 1 start value.",
      "i" = "Give the shared rows 1 value. Find them with
      {.code dplyr::filter(parameters, is.na(value), !is.na(map_group))}."
    ))
  }
  not_finite <- dplyr::filter(
    parameter_table,
    !is.finite(.data[["value"]]),
    !.data[["estimation_type"]] %in% "derived",
    !starts_at_mean
  )
  if (nrow(not_finite) > 0) {
    labels <- dplyr::if_else(
      is.na(not_finite[["fleet"]]),
      paste(not_finite[["module_name"]], not_finite[["label"]], sep = "."),
      paste(not_finite[["module_name"]], not_finite[["fleet"]],
        not_finite[["label"]],
        sep = "."
      )
    )
    cli::cli_abort(c(
      "x" = "{.val {nrow(not_finite)}} row{?s} of {.var parameters}
      {?has/have} no finite value: {.val {unique(labels)}}.",
      "i" = "Every value the model reads, estimated or constant, must be a
      finite number. An estimated {.val {mean_labels}} value may be NA, as it
      starts at its process mean.",
      "i" = "Find the rows with {.code dplyr::filter(parameters,
      !is.finite(value), !label %in% c(\"weight_at_age\",
      \"maturity_at_age\"), !estimation_type %in% \"derived\",
      !(is.na(value) & estimation_type != \"constant\" &
      label %in% {deparse(mean_labels)}))}."
    ))
  }
  invisible(parameter_table)
}

#' Refuse 2 rows for the same value of a parameter
#'
#' Each value of a parameter is 1 row, found by its `timing` and `age`. A
#' repeated row would otherwise be recycled over ages or put in the wrong
#' year.
#' @noRd
check_unique_rows <- function(parameter_table) {
  # Named by the user's label, such as NaturalMortality.M.
  repeated <- parameter_table |>
    dplyr::count(
      .data[["natural_name"]], .data[["axis_key"]], .data[["timing"]],
      .data[["age"]]
    ) |>
    dplyr::filter(.data[["n"]] > 1) |>
    dplyr::pull(.data[["natural_name"]]) |>
    unique()
  if (length(repeated) > 0) {
    first <- parameter_table[
      parameter_table[["natural_name"]] == repeated[1],
    ][1, ]
    fleet_filter <- if (is.na(first[["fleet"]])) {
      "is.na(fleet)"
    } else {
      paste0("fleet == \"", first[["fleet"]], "\"")
    }
    cli::cli_abort(c(
      "x" = "{.val {repeated}} {?has/have} more than 1 row with the same
      {.var timing} and {.var age}.",
      "i" = "Each value needs its own row, with its year in {.var timing}
      and its {.var age} when it varies by age. The rows are sorted by
      {.var timing} and {.var age} before they are used, so a value that
      changes by year needs its year in {.var timing}.",
      "i" = "Find the rows of {.val {repeated[1]}} with
      {.code dplyr::filter(parameters, module_name ==
      \"{first[['module_name']]}\", {fleet_filter},
      label == \"{first[['original_label']]}\") |>
      dplyr::count(timing, age) |> dplyr::filter(n > 1)}."
    ))
  }
  invisible(parameter_table)
}

#' Refuse shared values with different starting values
#'
#' Values that share 1 estimate (the same map level) must start from the
#' same value. Otherwise the model would start from, and report at
#' optimize = FALSE, a value other than the tibble's. A value that starts at
#' its process mean is NA here (fill_process_means()), so values are compared
#' with unique(), which counts NA as 1 value.
#' @noRd
check_shared_values <- function(name, value, map_level) {
  differs <- tapply(value, map_level, function(x) length(unique(x)) > 1)
  if (any(differs)) {
    differing_levels <- as.integer(names(differs)[differs])
    first_level <- differing_levels[1]
    cli::cli_abort(c(
      "x" = "Values of {.val {name}} that share 1 estimate have different
      starting values.",
      "i" = "Map levels with different starting values:
      {.val {differing_levels}}. Level {.val {first_level}} has
      {.val {value[map_level %in% first_level]}}.",
      "i" = "Use identical starting values to share a parameter. Compare
      them with {.code dplyr::filter(parameters, !is.na(map_group))}."
    ))
  }
  invisible(value)
}

#' Each row's map level in the map the fit uses
#'
#' initialize_fims() stores each row's map level, but `input[["map"]]` can be
#' edited by name before fit_fims(). Standard errors, gradients and the
#' sdreport's names are matched to rows by map level, so the levels are read
#' again from the map that RTMB uses. A parameter with no map entry has 1
#' level per value. Each row's estimation type follows RTMB too, so a
#' constant row given a level in the map is estimated. It stops when the map
#' changes the levels of a parameter with a prior, or which values of a
#' process are constant.
#'
#' @param input The input to fit_fims(), with the `parameters`, `map` and
#'   `random` given to RTMB::MakeADFun().
#' @return The `parameter_table` with `rtmb_level` and `estimation_type` from
#'   the map.
#' @noRd
levels_from_map <- function(input) {
  parameter_table <- input[["parameter_table"]]
  parameters <- input[["parameters"]]
  map <- input[["map"]]
  stored_level <- parameter_table[["rtmb_level"]]
  for (name in names(parameters)) {
    rows <- which(parameter_table[["rtmb_name"]] == name)
    # RTMB reads a parameter and its map in the order of as.vector(value).
    position <- value_position(parameter_table[rows, ], parameters[[name]])
    map_level <- if (is.null(map[[name]])) {
      seq_along(parameters[[name]])
    } else {
      as.integer(map[[name]])
    }
    check_shared_values(name, as.vector(parameters[[name]]), map_level)
    parameter_table[["rtmb_level"]][rows] <- map_level[position]
  }
  # A prior scores each estimate once, by the levels initialize_fims() set,
  # and a process scores the values initialize_fims() set as estimated, so
  # neither follows a map edited by hand. A process scores every estimated
  # value, so sharing them in the map does not change it, but holding a
  # value or estimating a constant one does.
  targets_of <- function(distribution_type) {
    unique(unlist(lapply(
      input[["model_data"]][["densities"]],
      function(density) {
        if (density[["distribution_type"]] == distribution_type) {
          density_targets(density)
        }
      }
    )))
  }
  remapped_priors <- purrr::keep(targets_of("prior"), function(target) {
    rows <- parameter_table[["name"]] == target
    !identical(stored_level[rows], parameter_table[["rtmb_level"]][rows])
  })
  remapped_processes <- purrr::keep(targets_of("process"), function(target) {
    rows <- parameter_table[["name"]] == target
    !identical(
      is.na(stored_level[rows]), is.na(parameter_table[["rtmb_level"]][rows])
    )
  })
  remapped_targets <- unique(c(remapped_priors, remapped_processes))
  if (length(remapped_targets) > 0) {
    cli::cli_abort(c(
      "x" = "{.code input[[\"map\"]]} was edited for {.val {remapped_targets}},
      which {?has a prior or process/have priors or processes}.",
      "i" = "A prior is scored once per estimate, and a process leaves out its
      constant values, as {.fn initialize_fims} set them. Neither follows an
      edited map.",
      "i" = "Share values with the {.var map_group} column, or hold them
      constant with {.var estimation_type} {.val constant}, in the parameter
      tibble. Then run {.fn initialize_fims} again."
    ))
  }
  # RTMB holds a value with no level at its starting value and integrates
  # out the parameters named in `random`.
  parameter_table[["estimation_type"]] <- dplyr::case_when(
    parameter_table[["estimation_type"]] %in% "derived" ~ "derived",
    is.na(parameter_table[["rtmb_level"]]) ~ "constant",
    parameter_table[["rtmb_name"]] %in% input[["random"]] ~ "random_effects",
    .default = "fixed_effects"
  )
  parameter_table
}

#' Growth parameters on the scale they are estimated on
#'
#' The tibble gives natural-scale values, but some growth parameters are
#' estimated on a log, bounded logit or log-difference scale, which keeps them
#' in their valid range (each growth type's `working_scale` in
#' growth_modules). This transforms them and renames them log_*, logit_* or
#' log_difference_*, so the transform is visible. The original label and
#' value are kept for get_estimates(), which reports them on the natural
#' scale. von Bertalanffy reference ages are data (see
#' von_bertalanffy_schnute_growth_inputs()), so they are dropped here.
#' A row by year reads the other length of its own year, or its only row
#' (growth_value_in_year()).
#' @noRd
growth_to_working_scale <- function(parameters) {
  parameters[["original_label"]] <- parameters[["label"]]
  parameters[["original_value"]] <- parameters[["value"]]
  parameters[["working_scale"]] <- NA_character_
  is_growth <- parameters[["module_name"]] %in% "Growth"
  growth_type <- unique(stats::na.omit(parameters[["module_type"]][is_growth]))
  if (length(growth_type) == 0) {
    return(parameters)
  }
  growth_rows <- dplyr::filter(parameters, is_growth)
  parameters[["working_scale"]][is_growth] <-
    growth_modules[[growth_type]][["working_scale"]](growth_rows)
  is_log <- parameters[["working_scale"]] %in% "log"
  parameters[["value"]][is_log] <- log(parameters[["value"]][is_log])
  is_logit <- parameters[["working_scale"]] %in% "logit"
  if (any(is_logit)) {
    # Logit bounded by 0 and L2, so L1 stays below L2: log(L1 / (L2 - L1)).
    mean_length_old <- growth_value_in_year(
      parameters[is_logit, ], growth_rows, "mean_length_old"
    )
    parameters[["value"]][is_logit] <- logit(
      0, mean_length_old, parameters[["value"]][is_logit]
    )
  }
  is_log_difference <- parameters[["working_scale"]] %in% "log_difference"
  if (any(is_log_difference)) {
    # An estimated L2 is L1 plus a positive difference, log(L2 - L1), so L2
    # stays above L1. initialize_fims() has checked that L2 > L1.
    mean_length_young <- growth_value_in_year(
      parameters[is_log_difference, ], growth_rows, "mean_length_young"
    )
    parameters[["value"]][is_log_difference] <- log(
      parameters[["value"]][is_log_difference] - mean_length_young
    )
  }
  is_transformed <- !is.na(parameters[["working_scale"]])
  parameters[["label"]][is_transformed] <- paste0(
    parameters[["working_scale"]][is_transformed], "_",
    parameters[["label"]][is_transformed]
  )
  is_reference_age <- is_growth & grepl("^reference_age", parameters[["label"]])
  dplyr::filter(parameters, !is_reference_age)
}

#' The value of a growth parameter in the year of each row
#'
#' A growth parameter with 1 row has that value in every year, also in a
#' tibble with no `timing` column. With rows by year, each row reads the row
#' of its own year.
#'
#' @param rows The rows that need the value.
#' @param growth_rows The Growth rows of the parameter tibble.
#' @param label The tibble label of the growth parameter, such as
#'   "mean_length_old".
#' @return 1 value per row of `rows`.
#' @noRd
growth_value_in_year <- function(rows, growth_rows, label) {
  label_rows <- growth_rows[growth_rows[["label"]] == label, ]
  if (nrow(label_rows) == 1) {
    return(rep(label_rows[["value"]], nrow(rows)))
  }
  label_rows[["value"]][match(rows[["timing"]], label_rows[["timing"]])]
}

#' The path of each module parameter in the grouped parameters
#'
#' A path is the module, the owner (fleet or transition) when the row has
#' one, and the label, such as c("Selectivity", "fleet1", "slope"). The paths
#' are set once, at the build, from the same columns as the flat names. So
#' the model groups its parameters with no name parsing in the objective,
#' and a fleet or transition name may contain a ".". A transformed parameter
#' has the path of its natural label, such as c("NaturalMortality", "M"), as
#' the forms read its natural value (natural_parameters()).
#'
#' @param parameter_table The parameter table from initialize_parameters().
#' @param skip Flat names the modules do not read.
#' @return A named list by flat name, with the path of each module
#'   parameter.
#' @noRd
module_parameter_paths <- function(parameter_table, skip) {
  natural_rows <- parameter_table[!is.na(parameter_table[["lower"]]), ]
  natural_rows[["flat_label"]] <- flat_label(
    dplyr::mutate(natural_rows, label = .data[["original_label"]])
  )
  natural_rows[["name"]] <- natural_rows[["natural_name"]]
  parameter_table <- dplyr::bind_rows(parameter_table, natural_rows)
  rows <- parameter_table[
    !duplicated(parameter_table[["name"]]) &
      !parameter_table[["name"]] %in% skip,
  ]
  owner <- parameter_owner(rows)
  paths <- lapply(seq_len(nrow(rows)), function(row) {
    if (is.na(owner[row])) {
      c(rows[["module_name"]][row], rows[["flat_label"]][row])
    } else {
      c(rows[["module_name"]][row], owner[row], rows[["flat_label"]][row])
    }
  })
  stats::setNames(paths, rows[["name"]])
}

#' Module parameters on the scale they are estimated on
#'
#' The tibble gives natural values, such as M = 0.2. A label whose rules
#' (parameter_rules()) have a log or logit transformation is estimated on
#' that scale, so this checks each value against its bounds, transforms it
#' once and renames it log_* or logit_*, as growth_to_working_scale() does
#' for growth. The process on such a label, and its own rows, name it by
#' that working label (add_process()). Each transformed row keeps the bounds
#' of its natural value in `lower` and `upper`, for the model, which turns
#' the working values back before the forms run (natural_parameters()), and
#' for get_estimates(). A bound named by a label, such as steep_max for
#' Ricker steepness, is that row's value.
#'
#' @param parameters The parameter table, after growth_to_working_scale().
#' @return The table with working values and labels, and the columns
#'   `lower` and `upper` (NA for a row that is not transformed here).
#' @noRd
rules_to_working_scale <- function(parameters) {
  rules <- parameter_rules(parameters)
  transformation <- rules[["transformation"]]
  lower <- vapply(seq_len(nrow(parameters)), function(row) {
    bound_value(parameters, row, rules[["lower"]][[row]])
  }, numeric(1))
  upper <- vapply(seq_len(nrow(parameters)), function(row) {
    bound_value(parameters, row, rules[["upper"]][[row]])
  }, numeric(1))
  check_natural_values(parameters, transformation, lower, upper)
  is_log <- transformation == "log"
  is_logit <- transformation == "logit"
  is_transformed <- is_log | is_logit
  parameters[["value"]][is_log] <- log(parameters[["value"]][is_log])
  parameters[["value"]][is_logit] <- logit(
    lower[is_logit], upper[is_logit], parameters[["value"]][is_logit]
  )
  parameters[["working_scale"]][is_transformed] <-
    transformation[is_transformed]
  parameters[["lower"]] <- dplyr::if_else(is_transformed, lower, NA_real_)
  parameters[["upper"]] <- dplyr::if_else(is_transformed, upper, NA_real_)
  parameters[["label"]] <- working_label(parameters, transformation)
  parameters
}

#' Each row's label on the scale the model estimates it
#'
#' log_M for M, logit_steepness for steepness, and the label itself for a
#' label that is not transformed.
#'
#' @param parameters Rows of the parameter tibble.
#' @param transformation Each row's transformation, from parameter_rules().
#' @noRd
working_label <- function(parameters,
                          transformation = parameter_rules(
                            parameters
                          )[["transformation"]]) {
  dplyr::if_else(
    transformation == "identity", parameters[["label"]],
    paste(transformation, parameters[["label"]], sep = "_")
  )
}

#' The value of 1 row's bound
#'
#' @param parameters The parameter table.
#' @param row The row's position.
#' @param bound A number, or the label of the row of the same module and
#'   owner whose value is the bound, such as steep_max.
#' @return 1 number, NA when the named row is missing.
#' @noRd
bound_value <- function(parameters, row, bound) {
  if (is.numeric(bound)) {
    return(bound)
  }
  owner <- parameter_owner(parameters)
  is_bound_row <- parameters[["module_name"]] %in%
    parameters[["module_name"]][row] &
    owner %in% owner[row] & parameters[["label"]] == bound
  parameters[["value"]][is_bound_row][1]
}

#' A natural value on its working scale, and back
#'
#' @param value Values of 1 label.
#' @param transformation "identity", "log" or "logit".
#' @param lower,upper The bounds of a logit.
#' @noRd
to_working_scale <- function(value, transformation, lower, upper) {
  switch(transformation,
    identity = value,
    log = log(value),
    logit = logit(lower, upper, value)
  )
}

#' @rdname to_working_scale
#' @noRd
to_natural_scale <- function(value, transformation, lower, upper) {
  switch(transformation,
    identity = value,
    log = exp(value),
    logit = inv_logit(lower, upper, value),
    # An estimated L2 is L1 + exp(x), with L1 as `lower`.
    log_difference = lower + exp(value)
  )
}

#' Stop when a natural value is outside the bounds of its label
#'
#' A log value must be above 0 and a logit value between its bounds, or its
#' working value would not be finite. A derived value is NA, as the model
#' computes it.
#'
#' @param parameters The parameter table, with natural values.
#' @param transformation,lower,upper Each row's transformation and bounds.
#' @noRd
check_natural_values <- function(parameters, transformation, lower, upper) {
  value <- parameters[["value"]]
  is_outside <- transformation != "identity" & !is.na(value) &
    !(value > lower & value < upper)
  is_outside[is.na(is_outside)] <- TRUE
  if (!any(is_outside)) {
    return(invisible(TRUE))
  }
  outside <- unique(paste(
    parameters[["module_name"]][is_outside],
    parameters[["label"]][is_outside]
  ))
  first <- which(is_outside)[1]
  label <- parameters[["label"]][first]
  bounds <- if (transformation[first] == "log") {
    "above 0"
  } else {
    paste("above", lower[first], "and below", upper[first])
  }
  cli::cli_abort(c(
    "x" = "{cli::qty(length(outside))}{.val {outside}}
    {?has a value/have values} outside {?its/their} bounds.",
    "i" = "{.val {label}} is {.val {value[first]}}. It must be {bounds}, so
    that its {transformation[first]} is finite.",
    "i" = "Values are on the natural scale, such as 0.2 for M. For a value on
    a bound, use a value just inside it, such as {.code plogis(20)} for 1 or
    {.code exp(-200)} for 0.",
    "i" = "Find the rows with {.code dplyr::filter(parameters, module_name ==
    \"{parameters[['module_name']][first]}\", label == \"{label}\")}."
  ))
}

#' The natural values of the transformed parameters, for the forms
#'
#' Each parameter estimated on a log or logit scale (rules_to_working_scale())
#' is added under its natural name, such as "NaturalMortality.M", with the
#' expressions the forms used before they read natural values, so the
#' objective does not change: exp(x) and inv_logit(lower, upper, x) =
#' lower + (upper - lower) / (1 + exp(-x)). A growth value is added only for
#' a prior on it, and the bound of a growth length is the other length, read
#' by its natural name (growth_natural_specs()).
#'
#' @param parameters The flat parameter list, with derived values.
#' @param model_data The model data, whose `natural_parameters` give the
#'   working name, transformation and bounds of each natural name.
#' @return The parameter list with the natural values added.
#' @noRd
natural_parameters <- function(parameters, model_data) {
  for (natural_name in names(model_data[["natural_parameters"]])) {
    spec <- model_data[["natural_parameters"]][[natural_name]]
    parameters[[natural_name]] <- to_natural_scale(
      parameters[[spec[["working_name"]]]], spec[["transformation"]],
      model_bound(spec[["lower"]], parameters),
      model_bound(spec[["upper"]], parameters)
    )
  }
  parameters
}

#' The value of a bound in the model
#'
#' A number, or for a growth length the other length, by its natural name
#' (growth_natural_specs()). With `positions`, a bound with more than 1 value
#' is read at them, the values a prior scores.
#'
#' @param bound A number or a natural name.
#' @param parameters The flat parameter list, with natural values.
#' @param positions The positions to read, or NULL for every value.
#' @noRd
model_bound <- function(bound, parameters, positions = NULL) {
  if (!is.character(bound)) {
    return(bound)
  }
  value <- parameters[[bound]]
  if (is.null(positions) || length(value) == 1) value else value[positions]
}

#' The working name, transformation and bounds of each natural name
#'
#' Growth values follow, only those a prior scores (growth_natural_specs()).
#'
#' @param parameter_table The parameter table from initialize_parameters().
#' @return A list by natural name, for `model_data$natural_parameters`.
#' @noRd
natural_parameter_specs <- function(parameter_table) {
  rows <- dplyr::filter(parameter_table, !is.na(.data[["lower"]]))
  rows <- rows[!duplicated(rows[["natural_name"]]), ]
  specs <- lapply(seq_len(nrow(rows)), function(row) {
    list(
      working_name = rows[["name"]][row],
      transformation = rows[["working_scale"]][row],
      lower = rows[["lower"]][row],
      upper = rows[["upper"]][row]
    )
  })
  c(
    stats::setNames(specs, rows[["natural_name"]]),
    growth_natural_specs(parameter_table)
  )
}

#' Log of the derivative of each natural value by its working value
#'
#' For MCMC, a prior on a natural value is a density of the natural value,
#' and the model samples the working value, so the posterior needs
#' log |d natural / d working|. For x = exp(w) it is log(x). For
#' x = a + (b - a) / (1 + exp(-w)) it is log(x - a) + log(b - x) -
#' log(b - a), so log(L1) + log(L2 - L1) - log(L2) for L1 on the logit scale
#' bounded by 0 and L2. For an estimated L2 = L1 + exp(w) it is log(L2 - L1).
#'
#' @param natural_value The natural values the prior scores.
#' @param jacobian The prior's `jacobian`: the `transformation`, `lower`
#'   and `upper` of its target. A bound that is a growth length holds its
#'   values (model_bound()).
#' @noRd
log_jacobian <- function(natural_value, jacobian) {
  if (jacobian[["transformation"]] == "log") {
    return(log(natural_value))
  }
  lower <- jacobian[["lower"]]
  if (jacobian[["transformation"]] == "log_difference") {
    return(log(natural_value - lower))
  }
  upper <- jacobian[["upper"]]
  log(natural_value - lower) + log(upper - natural_value) - log(upper - lower)
}

#' Log Jacobian of the natural values a prior scores
#'
#' A prior on 1 target has a log density for each value, so it gets a log
#' Jacobian for each value. A multivariate normal prior has 1 log density,
#' and its `jacobian` has 1 entry per target, NULL for a target on the scale
#' the model estimates it. Its log Jacobian is the sum over every value of
#' its natural targets, which is the log determinant of the derivatives of
#' the natural values by the working values. That matrix is triangular.
#' Each natural value depends on its own working value, and an estimated
#' L2 = L1 + exp(w) also depends on L1. So the determinant is the product of
#' its diagonal.
#'
#' @param density The prior's density, from resolve_densities().
#' @param natural_value The values it scores, joined target by target.
#' @param parameters The flat parameter list, with natural values.
#' @noRd
prior_log_jacobian <- function(density, natural_value, parameters) {
  # The bound of a growth length is the other length, read at the values
  # the prior scores.
  with_bounds <- function(jacobian, positions) {
    jacobian[["lower"]] <- model_bound(
      jacobian[["lower"]], parameters, positions
    )
    jacobian[["upper"]] <- model_bound(
      jacobian[["upper"]], parameters, positions
    )
    jacobian
  }
  if (density[["family"]] != "dmvnorm") {
    positions <- density[["observed"]][[1]][["positions"]]
    return(log_jacobian(
      natural_value, with_bounds(density[["jacobian"]], positions)
    ))
  }
  # Each target's values are at its own positions (resolve_densities()).
  target_positions <- lapply(density[["observed"]], `[[`, "positions")
  target_of_value <- rep(seq_along(target_positions), lengths(target_positions))
  total <- 0
  for (index in seq_along(density[["jacobian"]])) {
    jacobian <- density[["jacobian"]][[index]]
    if (!is.null(jacobian)) {
      total <- total + sum(log_jacobian(
        natural_value[target_of_value == index],
        with_bounds(jacobian, target_positions[[index]])
      ))
    }
  }
  total
}

# Labels that were written on their working scale, by their old label, with
# the natural label that replaced them and how an old value x becomes natural
# (cli markup, for check_renamed_labels()).
# initialize_fims(), add_process() and add_priors() stop on an old label, so
# an old value is never read as a natural one.
renamed_labels <- tibble::tribble(
  ~old_label, ~label, ~conversion,
  "log_M", "M", "{.code exp(x)}",
  "log_M_ref", "M_ref", "{.code exp(x)}",
  "log_rzero", "R0", "{.code exp(x)}",
  "logit_steep", "steepness", paste(
    "{.code inv_logit(0.2, 1, x)}, or {.code inv_logit(0.2, steep_max, x)}",
    "for Ricker"
  ),
  "log_init_naa", "init_naa", "{.code exp(x)}",
  "log_q", "q", "{.code exp(x)}",
  "log_Fmort", "Fmort", "{.code exp(x)}",
  "logit_sel_at_age", "sel_at_age", "{.code inv_logit(0, 1, x)}",
  "logit_asymptote", "asymptote", "{.code inv_logit(0, 1, x)}",
  "log_sd", "sd", "{.code exp(x)}",
  "logit_rho", "rho", "{.code inv_logit(-1, 1, x)}",
  "logit_rho_age", "rho_age", "{.code inv_logit(-1, 1, x)}",
  "logit_rho_year", "rho_year", "{.code inv_logit(-1, 1, x)}"
)

#' Stop on a row with an old label
#'
#' A prior's own rows are labeled by its density's parameters, such as
#' log_sd, so they are not old labels.
#'
#' @param parameters The parameter tibble.
#' @noRd
check_renamed_labels <- function(parameters) {
  parameters <- add_process_columns(parameters)
  is_prior_row <- parameters[["distribution_type"]] %in% "prior" &
    !is.na(parameters[["target_label"]])
  old_labels <- unique(parameters[["label"]][
    parameters[["label"]] %in% renamed_labels[["old_label"]] & !is_prior_row
  ])
  if (length(old_labels) == 0) {
    return(invisible(TRUE))
  }
  renamed <- renamed_labels[
    match(old_labels, renamed_labels[["old_label"]]),
  ]
  # 1 line per old label, so a script with several old labels is fixed in 1
  # pass.
  renamed_lines <- vapply(seq_len(nrow(renamed)), function(i) {
    cli::format_inline(paste0(
      "{.val {renamed[['old_label']][i]}} is now ",
      "{.val {renamed[['label']][i]}}. An old value x is ",
      renamed[["conversion"]][i], "."
    ))
  }, character(1))
  cli::cli_abort(c(
    "x" = "{.var parameters} has rows labeled {.val {old_labels}}.",
    "i" = "Values are on the natural scale, under natural labels, such as
    {.code M = 0.2} for {.code log_M = log(0.2)}.",
    stats::setNames(renamed_lines, rep("*", length(renamed_lines))),
    "i" = "{.fn setup_default_parameters} writes the natural labels and
    values.",
    "i" = "Find the rows with {.code dplyr::filter(parameters, label ==
    \"{old_labels[1]}\")}."
  ))
}

#' Regroup flat parameter names into a nested list
#'
#' Puts "Selectivity.fleet1.slope" at module_parameters$Selectivity$
#' fleet1$slope, by the path set at the build (module_parameter_paths()).
#' The result is a strict list, so a misspelled module, fleet or label stops
#' with an error.
#'
#' @param parameters The flat parameter list.
#' @param paths The path of each module parameter, by flat name. Names not
#'   in `paths` are left out.
#' @noRd
group_parameters <- function(parameters, paths) {
  grouped <- list()
  for (name in names(paths)) {
    path <- paths[[name]]
    module <- path[1]
    if (is.null(grouped[[module]])) {
      grouped[[module]] <- list()
    }
    if (length(path) == 2) {
      grouped[[module]][[path[2]]] <- parameters[[name]]
    } else {
      fleet <- path[2]
      if (is.null(grouped[[module]][[fleet]])) {
        grouped[[module]][[fleet]] <- list()
      }
      grouped[[module]][[fleet]][[path[3]]] <- parameters[[name]]
    }
  }
  strict_list(grouped)
}

#' Put back together parameters that mix random and fixed effects
#'
#' RTMB marks random effects by parameter name, so initialize_parameters()
#' splits a parameter whose values mix the 2 (e.g., a random walk, whose first
#' year is a fixed effect) into "name|random" and "name|fixed". This rebuilds
#' the original parameter, in its original shape, before the model uses it.
#'
#' @param parameters The flat parameter list.
#' @param splits The `splits` element of initialize_parameters().
#' @noRd
assemble_split_parameters <- function(parameters, splits) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector.
  "[<-" <- RTMB::ADoverload("[<-")
  for (name in names(splits)) {
    split_info <- splits[[name]]
    whole <- numeric(split_info[["length"]])
    whole[split_info[["random"]]] <- parameters[[paste0(name, "|random")]]
    whole[split_info[["fixed"]]] <- parameters[[paste0(name, "|fixed")]]
    if (!is.null(split_info[["dim"]])) {
      whole <- RTMB::matrix(whole, split_info[["dim"]][1], split_info[["dim"]][2])
    }
    parameters[[paste0(name, "|random")]] <- NULL
    parameters[[paste0(name, "|fixed")]] <- NULL
    parameters[[name]] <- whole
  }
  parameters
}

#' Stop when a row of a target with shared deviations or a covariate is not
#' derived
#'
#' A process whose random effects are shared across rows by axis level or
#' flow, or a formula with a covariate (add_process()), makes every row of
#' its target derived: its mean plus each covariate's effect plus the
#' deviation of its group (derive_parameters()). A target row with another
#' estimation type was edited afterward. The model would replace its value,
#' or, when no row is derived, leave the process's deviations and
#' coefficients with nothing that reads them. So the check starts from the
#' deviation and coefficient rows, not from the derived rows.
#' A derived row holds NA, as the model computes its value. A number there
#' would be ignored, so it stops too.
#'
#' @param parameters The parameter tibble, with the estimation types as
#'   given.
#' @param axes The axes of the partition.
#' @noRd
check_derived_rows <- function(parameters, axes) {
  parameters <- add_process_columns(parameters)
  owner <- parameter_owner(parameters)
  # A covariate's coefficient is a process's own row that is not its mean,
  # deviations, sd, rho or a prior (derived_value_sources()).
  is_source <- !is.na(parameters[["target_label"]]) &
    !parameters[["distribution_type"]] %in% "prior" &
    (parameters[["label"]] %in% "deviation" |
      !parameters[["label"]] %in% process_own_labels)
  processes <- dplyr::distinct(tibble::tibble(
    module_name = parameters[["module_name"]][is_source],
    owner = owner[is_source],
    target = parameters[["target_label"]][is_source]
  ))
  key_columns <- c("timing", "age", axes, intersect("to", names(parameters)))
  # The deviations name their target by the scale the model estimates it on,
  # such as log_q for the q rows.
  working_labels <- working_label(parameters)
  for (process in seq_len(nrow(processes))) {
    module_name <- processes[["module_name"]][process]
    target <- processes[["target"]][process]
    rows <- parameters[
      parameters[["module_name"]] %in% module_name &
        owner %in% processes[["owner"]][process] &
        working_labels %in% target &
        is.na(parameters[["target_label"]]),
    ]
    edited <- rows[!rows[["estimation_type"]] %in% "derived", ]
    valued <- rows[
      rows[["estimation_type"]] %in% "derived" & !is.na(rows[["value"]]),
    ]
    if (nrow(edited) == 0 && nrow(valued) == 0) {
      next
    }
    # Each row by its year, age and levels, such as "timing 5, sex female".
    row_names <- function(table) {
      vapply(seq_len(nrow(table)), function(row) {
        values <- unlist(lapply(table[row, key_columns], as.character))
        given <- values[!is.na(values)]
        paste(names(given), given, collapse = ", ")
      }, character(1))
    }
    # A transition's rows have its transition_name and no fleet.
    owner_name <- processes[["owner"]][process]
    owner_filter <- if (!is.na(rows[["fleet"]][1])) {
      paste0(", fleet == \"", owner_name, "\"")
    } else if (!is.na(owner_name)) {
      paste0(", transition_name == \"", owner_name, "\"")
    } else {
      ""
    }
    # The user's label, such as q, not the log_q the model estimates.
    label <- rows[["label"]][1]
    name <- paste(c(module_name, stats::na.omit(owner_name), label),
      collapse = "."
    )
    if (nrow(edited) > 0) {
      cli::cli_abort(c(
        "x" = "{.val {name}} has derived values, from a random term shared
        across rows or a covariate, and {cli::qty(nrow(edited))}{?a row
        is/rows are} {.val {unique(edited[['estimation_type']])}}, not
        {.val derived}: {.val {row_names(edited)}}.",
        "i" = "{.fn add_process} sets these rows. Each derived value is its
        mean plus a deviation or a covariate's effect, so a value edited
        afterward would not keep its value. Constant values among derived
        values are not implemented.",
        "i" = "Count the rows by estimation type with
        {.code dplyr::count(dplyr::filter(parameters, module_name ==
        \"{module_name}\"{owner_filter}, label == \"{label}\"),
        estimation_type)}."
      ))
    }
    cli::cli_abort(c(
      "x" = "{.val {name}} has derived values, from a random term shared
      across rows or a covariate, and {nrow(valued)} derived row{?s}
      {?has/have} a number as {?its/their} value: {.val {row_names(valued)}}.",
      "i" = "Each derived value is its mean plus a deviation or a covariate's
      effect, computed in the model, so {.fn add_process} writes {.val NA} as
      the value of a derived row. A number there would be ignored. Set start
      values on the {.val expected_mean}, {.val deviation} or coefficient
      rows instead.",
      "i" = "Find the rows with {.code dplyr::filter(parameters, module_name
      == \"{module_name}\"{owner_filter}, label == \"{label}\",
      !is.na(value))}."
    ))
  }
  invisible(TRUE)
}

#' Where the values of each derived parameter come from
#'
#' A process whose random effects are shared across rows, or a formula with
#' a covariate (add_process()), makes its target's rows derived. Each is its
#' mean, plus each covariate's coefficient times the covariate in its year,
#' plus its deviation (derived_value_sources()). So 1 deviation by year can
#' be shared by every category. check_derived_rows() has checked that every
#' row of such a target is derived.
#'
#' @param parameter_table The parameter table from initialize_parameters().
#' @param axes The axes of the partition.
#' @param data The FIMSFrame, whose covariate rows give each covariate's
#'   value by year.
#' @return A list by derived parameter name. Each has the flat names of its
#'   `mean`, its `deviation` (NULL with no random term) and its covariate
#'   `coefficients`, the positions of each value's mean and deviation in
#'   them, the `covariate_values` (1 row per value, 1 column per
#'   coefficient), and the derived parameter's `positions`, `length` and
#'   `dim` (NULL for a vector).
#' @noRd
derived_parameter_specs <- function(parameter_table, axes, data) {
  is_derived <- parameter_table[["estimation_type"]] %in% "derived"
  names <- unique(parameter_table[["name"]][is_derived])
  lapply(stats::setNames(names, names), function(name) {
    rows <- parameter_table[parameter_table[["name"]] == name, ]
    sources <- derived_value_sources(parameter_table, rows, axes)
    means <- sources[["means"]]
    deviations <- sources[["deviations"]]
    mean_of <- sources[["mean_of"]]
    deviation_of <- sources[["deviation_of"]]
    has_deviations <- nrow(deviations) > 0
    if (length(unique(means[["name"]])) != 1 || anyNA(mean_of) ||
      (has_deviations &&
        (length(unique(deviations[["name"]])) != 1 || anyNA(deviation_of))) ||
      (!has_deviations && nrow(sources[["coefficients"]]) == 0)) {
      cli::cli_abort(c(
        "x" = "The derived values of {.val {name}} do not each have 1
        {.val expected_mean} row, and 1 {.val deviation} row or a covariate.",
        "i" = "Each derived value is its mean plus the deviation of its
        group or a covariate's effect. {.fn add_process} writes these rows.
        Check rows edited after it."
      ))
    }
    coefficients <- sources[["coefficients"]]
    value <- shape_parameter(rows)
    list(
      mean = means[["name"]][1],
      mean_positions = value_position(means, shape_parameter(means))[mean_of],
      deviation = if (has_deviations) deviations[["name"]][1],
      deviation_positions = if (has_deviations) {
        value_position(deviations, shape_parameter(deviations))[deviation_of]
      },
      coefficients = coefficients[["name"]],
      covariate_values = covariate_values(
        data, coefficients[["original_label"]], rows[["timing"]], name
      ),
      positions = value_position(rows, value),
      length = nrow(rows),
      dim = dim(value)
    )
  })
}

#' The value of each covariate in each year
#'
#' @param data The FIMSFrame.
#' @param covariates The covariate names.
#' @param years The year of each derived value.
#' @param name The derived parameter's flat name, for messages.
#' @return A matrix with 1 row per year and 1 column per covariate.
#' @noRd
covariate_values <- function(data, covariates, years, name) {
  rows <- dplyr::filter(get_data(data), .data[["type"]] %in% "covariate")
  values <- matrix(
    NA_real_,
    nrow = length(years), ncol = length(covariates),
    dimnames = list(NULL, covariates)
  )
  for (covariate in covariates) {
    covariate_rows <- rows[rows[["fleet"]] %in% covariate, ]
    if (nrow(covariate_rows) == 0) {
      cli::cli_abort(c(
        "x" = "The formula for {.val {name}} names the covariate
        {.val {covariate}}, which the data do not have.",
        "i" = "Give its values as data rows with
        {.code type = \"covariate\"}, {.code fleet = \"{covariate}\"}, the
        year in {.var timing} and the value in {.var observed}.",
        "i" = "List the covariates in the data with
        {.code dplyr::distinct(dplyr::filter(get_data(data), type ==
        \"covariate\"), fleet)}."
      ))
    }
    value <- covariate_rows[["observed"]][
      match(years, covariate_rows[["timing"]])
    ]
    value[value %in% -999] <- NA
    is_missing <- !is.finite(value)
    if (any(is_missing)) {
      missing_years <- unique(years[is_missing])
      cli::cli_abort(c(
        "x" = "The covariate {.val {covariate}} has no value in
        {cli::qty(length(missing_years))}year{?s} {.val {missing_years}},
        which {.val {name}} needs.",
        "i" = "A covariate is exact, so it needs a value in every year of the
        parameter its formula is on.",
        "i" = if (any(missing_years < get_start_year(data))) {
          "Years before the first model year are those of the cohorts in the
          first year's numbers at age, whose recruitment deviations
          Equilibrium initial numbers read. Give the covariate in those years
          too."
        },
        "i" = "Find the rows with {.code dplyr::filter(get_data(data), type ==
        \"covariate\", fleet == \"{covariate}\")}."
      ))
    }
    values[, covariate] <- value
  }
  values
}

#' The mean, coefficient and deviation rows of each derived value
#'
#' Each derived row reads the expected_mean row with the same year, age and
#' levels, and the deviation row whose year, age and levels it has. A
#' deviation with NA on an axis or on `to` covers every level of it. A
#' covariate's coefficient is 1 row of the process labeled by the
#' covariate's name, so it is any of the process's own rows that is not its
#' mean, deviations, sd, rho or a prior (process_own_labels).
#'
#' @param parameter_table The parameter table from initialize_parameters().
#' @param rows The rows of 1 derived parameter.
#' @param axes The axes of the partition.
#' @return A list with the `means`, `deviations` and covariate
#'   `coefficients` rows of the process, and for each derived row the row of
#'   its mean (`mean_of`) and of its deviation (`deviation_of`), NA where
#'   there is not exactly 1.
#' @noRd
derived_value_sources <- function(parameter_table, rows, axes) {
  owner <- parameter_owner(parameter_table)
  key_columns <- c(
    "timing", "age", axes, intersect("to", names(parameter_table))
  )
  # A process's own rows name its target by the scale the model estimates
  # it on, such as log_q.
  is_own <- parameter_table[["target_label"]] %in% rows[["label"]][1] &
    parameter_table[["module_name"]] == rows[["module_name"]][1] &
    owner %in% parameter_owner(rows)[1]
  process_rows <- function(label) {
    parameter_table[is_own & parameter_table[["original_label"]] %in% label, ]
  }
  means <- process_rows("expected_mean")
  deviations <- process_rows("deviation")
  coefficients <- parameter_table[
    is_own & !parameter_table[["original_label"]] %in% process_own_labels &
      !parameter_table[["distribution_type"]] %in% "prior",
  ]
  row_keys <- function(table) do.call(paste, unname(as.list(table[key_columns])))
  deviation_of <- vapply(seq_len(nrow(rows)), function(row) {
    is_match <- rep(TRUE, nrow(deviations))
    for (column in key_columns) {
      is_match <- is_match & (is.na(deviations[[column]]) |
        deviations[[column]] %in% rows[[column]][row])
    }
    if (sum(is_match) != 1) NA_integer_ else which(is_match)
  }, integer(1))
  list(
    means = means,
    deviations = deviations,
    coefficients = coefficients,
    mean_of = match(row_keys(rows), row_keys(means)),
    deviation_of = deviation_of
  )
}

#' Compute the values of each derived parameter: its mean, plus each
#' covariate's effect, plus its deviation
#'
#' @param parameters The flat parameter list, with split parameters put
#'   back together.
#' @param model_data The model data. Its `derived_parameters`
#'   (derived_parameter_specs()) are there only when the model has derived
#'   values.
#' @return The parameter list with the derived parameters added.
#' @noRd
derive_parameters <- function(parameters, model_data) {
  if (!utils::hasName(model_data, "derived_parameters")) {
    return(parameters)
  }
  derived <- model_data[["derived_parameters"]]
  # RTMB: lets `x[i] <- value` store AD values in a plain vector.
  "[<-" <- RTMB::ADoverload("[<-")
  for (name in names(derived)) {
    spec <- derived[[name]]
    whole <- numeric(spec[["length"]])
    value <- parameters[[spec[["mean"]]]][spec[["mean_positions"]]]
    if (!is.null(spec[["deviation"]])) {
      value <- value +
        parameters[[spec[["deviation"]]]][spec[["deviation_positions"]]]
    }
    # The covariates are data, so each effect is linear in its coefficient.
    for (index in seq_along(spec[["coefficients"]])) {
      value <- value + parameters[[spec[["coefficients"]][index]]] *
        spec[["covariate_values"]][, index]
    }
    whole[spec[["positions"]]] <- value
    if (!is.null(spec[["dim"]])) {
      whole <- RTMB::matrix(whole, spec[["dim"]][1], spec[["dim"]][2])
    }
    parameters[[name]] <- whole
  }
  parameters
}

#' Set the missing values of a process at its mean, when the mean is a model
#' quantity
#'
#' The mean of log_r is the log of the stock-recruit curve, which reads the
#' spawning biomass of the year before. That biomass reads the recruitment of
#' earlier years, so the mean depends on the values being set. Each pass runs
#' the model in plain R and sets the missing values (NA) to their mean plus
#' `residuals`. A value's mean reads only the years before it, so each pass
#' sets the values of at least 1 more year at their final numbers, and 1 pass
#' per year after the first sets them all. A missing value whose mean is not
#' known yet stays NA until a later pass, as NA carries through the model.
#' Values that are not missing are kept. A process with an expected_mean row
#' has a parameter as its mean, so its missing values stay NA, and
#' initialize_fims() stops on them.
#'
#' @param parameters The flat parameter list, with split parameters in their
#'   parts.
#' @param model_data The model data, with its densities.
#' @param residuals A list by target of the residuals added to the mean, 1
#'   per value the process scores. A target with none is set at its mean.
#' @return The parameter list with the missing values set.
#' @noRd
fill_process_means <- function(parameters, model_data, residuals = list()) {
  splits <- model_data[["split_parameters"]]
  # A process whose mean is a model quantity scores 1 target, such as
  # Recruitment.log_r.
  densities <- Filter(function(density) {
    density[["distribution_type"]] == "process" &&
      density[["expected"]][[1]][["kind"]] == "population"
  }, model_data[["densities"]])
  targets <- vapply(densities, density_targets, character(1))
  whole <- assemble_split_parameters(parameters, splits)
  is_missing <- lapply(whole[targets], is.na)
  for (pass in seq_len(model_data[["n_years"]] - 1)) {
    model <- model_predictions(parameters, model_data)
    for (index in seq_along(densities)) {
      target <- targets[[index]]
      inputs <- density_inputs(
        densities[[index]], model[["parameters"]], model, model_data
      )
      value <- model[["parameters"]][[target]]
      # The process scores the values at its positions, or every value.
      positions <- densities[[index]][["observed"]][[1]][["positions"]]
      if (is.null(positions)) {
        positions <- seq_along(value)
      }
      residual <- residuals[[target]]
      if (is.null(residual)) {
        residual <- 0
      }
      mean <- value
      mean[positions] <- inputs[["expected"]] + residual
      value[is_missing[[index]]] <- mean[is_missing[[index]]]
      # A split target keeps its random and fixed values in 2 parts, in row
      # order (assemble_split_parameters()).
      if (utils::hasName(splits, target)) {
        for (part in c("random", "fixed")) {
          parameters[[paste0(target, "|", part)]] <-
            as.vector(value)[splits[[target]][[part]]]
        }
      } else {
        parameters[[target]][] <- value
      }
    }
  }
  parameters
}
