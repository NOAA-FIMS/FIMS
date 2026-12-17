# inspect_fims(): how a model is set up, printed and returned as tables.

#' Print how a FIMS model is set up
#'
#' Prints the structure of a model, before or after it is fit:
#' 1. The model core, years, ages, length bins, fleets and categories.
#' 2. The form of each module, such as `Selectivity (Logistic)` for a fleet.
#' 3. On the schedule core, the categories and the order of events in the
#'    year, as [get_schedule()] prints them. On the catch-at-age core,
#'    `get_schedule(parameters, data)` prints the order of events.
#' 4. 1 line per parameter, with its number of values, how many are
#'    estimated, what they vary by and their role in a process or prior.
#' 5. 1 line per data set, with the years its likelihood scores, its family
#'    and, with a partition, the axis levels it matches and the axes it sums
#'    over.
#'
#' Given a parameter tibble, it calls [initialize_fims()] first, so the same
#' checks run and the counts match the model that is fit. The estimates are
#' read from the `map` and `random` of the model, as [fit_fims()] reads them,
#' so edits to those after [initialize_fims()] are counted.
#'
#' A process is described by its structure (`"iid process"`, `"AR1 process"`
#' or `"random walk"`), the columns its values vary by, and its own rows
#' (`"process mean"`, `"process log_sd"`, `"process logit_rho"`). A
#' parameter built as a process mean plus deviations has the role
#' `"mean + deviation"`. A prior is `"prior <family>"` on its target, with
#' `"prior mean"` and `"prior log_sd"` rows.
#'
#' The `parameters` table has these columns:
#' * `name`: the parameter's name, its module, fleet or transition, and
#'   label, as in [initialize_fims()]'s `parameter_table`.
#' * `rows`: the number of rows, 1 per value.
#' * `fixed_effects`, `random_effects`: the number of values estimated as
#'   fixed and random effects. Rows that share 1 estimate through `map_group`
#'   count once. A parameter with 0 of both is constant or derived.
#' * `by`: the columns that any of its rows has a value in: `year` (from
#'   `timing`), `age`, `length`, the axes, and `flow` for transitions.
#' * `role`: its role in a process, prior or data density, or `NA`.
#' * `overrides`: the number of rows that replace a more general row for
#'   some categories, because the more specific row wins. 0 without a
#'   partition.
#'
#' The `data_sets` table has 1 row per data set: its `name`, `fleet`,
#' `type`, the `years` its likelihood scores, its likelihood `family`, the
#' axis `levels` it matches, the axes it is `pooled_over` (a data set with
#' `NA` on an axis is the sum over that axis's levels), the number of
#' `categories` it covers, and the `fraction` of the year it is read at (`NA`
#' for catch and its compositions, which are over the whole year). The
#' likelihood leaves out a missing value (-999), a catch of 0, and a
#' multinomial year with a missing value, so `years` leaves them out too.
#'
#' @param x A parameter tibble, with `data`, the output of
#'   [initialize_fims()], or a fit from [fit_fims()].
#' @param data A FIMSFrame or a data frame that FIMSFrame() accepts, when `x`
#'   is a parameter tibble.
#' @return A list of tibbles, invisibly: `dimensions` (1 row with the core,
#'   years, ages, the age of the plus group, number of length bins, fleets,
#'   number of categories and axes), `modules` (the `owner`, `NA` for the
#'   population, `module_name` and `module_type` of each module),
#'   `categories` (1 row per category), `schedule` (as from
#'   [get_schedule()], `NULL` on the catch-at-age core), `parameters` and
#'   `data_sets`.
#' @keywords fit_fims
#' @export
#' @seealso
#' * [get_schedule()]
#' * [initialize_fims()]
#' @examples
#' \dontrun{
#' data <- FIMSFrame(data_big)
#' parameters <- setup_default_parameters(data)
#' inspect_fims(parameters, data)
#' }
inspect_fims <- function(x, data = NULL) {
  input <- if (tibble::is_tibble(x)) {
    if (is.null(data)) {
      cli::cli_abort(c(
        "x" = "{.arg data} is missing.",
        "i" = "Give the data with the parameter tibble, as for
        {.fn initialize_fims}."
      ))
    }
    initialize_fims(x, data)
  } else if (methods::is(x, "FIMSFit")) {
    get_input(x)
  } else {
    x
  }
  model_parts <- c(
    "parameters", "map", "tibble", "frame", "parameter_table", "model_data"
  )
  if (!is.list(input) || !all(utils::hasName(input, model_parts))) {
    cli::cli_abort(c(
      "x" = "{.arg x} is not a FIMS model.",
      "i" = "Give the parameter tibble and the data, the output of
      {.fn initialize_fims}, or a fit from {.fn fit_fims}."
    ))
  }
  # The map and `random` can be edited after initialize_fims(), so each
  # row's estimate is read from them as fit_fims() reads it.
  input[["map"]] <- lapply(input[["map"]], function(map) {
    if (is.factor(map)) droplevels(map) else map
  })
  input[["parameter_table"]] <- levels_from_map(input)
  model_data <- input[["model_data"]]
  is_schedule <- model_data[["model_type"]] == "Schedule"
  schedule <- if (is_schedule) model_data[["schedule"]]
  categories <- if (is_schedule) {
    schedule[["categories"]]
  } else {
    tibble::tibble(.rows = 1)
  }
  inspection <- list(
    dimensions = inspect_dimensions(input, categories, is_schedule),
    modules = inspect_modules(input[["tibble"]]),
    categories = categories,
    schedule = if (is_schedule) {
      schedule_table(schedule[["events"]], categories, schedule[["years"]])
    },
    parameters = inspect_parameters(input, categories),
    data_sets = inspect_data_sets(input, categories, is_schedule)
  )
  print_inspection(inspection, schedule)
  invisible(inspection)
}

#' The model core, years, ages, length bins, fleets and categories
#' @noRd
inspect_dimensions <- function(input, categories, is_schedule) {
  frame <- input[["frame"]]
  axes <- names(categories)
  axis_levels <- vapply(axes, function(axis) {
    paste0(axis, " (", paste(unique(categories[[axis]]), collapse = ", "), ")")
  }, character(1))
  tibble::tibble(
    core = if (is_schedule) "schedule" else "catch at age",
    start_year = get_start_year(frame),
    end_year = get_end_year(frame),
    ages = year_ranges(get_ages(frame)),
    plus_group_age = max(get_ages(frame)),
    n_length_bins = get_n_lengths(frame),
    fleets = paste(names(input[["model_data"]][["fleets"]]), collapse = ", "),
    n_categories = nrow(categories),
    axes = paste(axis_levels, collapse = ", ")
  )
}

#' The form of each module, by population, fleet or transition
#'
#' `owner` is `NA` for the population's modules, which come first.
#' @noRd
inspect_modules <- function(parameters) {
  parameters |>
    dplyr::mutate(owner = parameter_owner(parameters)) |>
    dplyr::filter(!is.na(.data[["module_type"]])) |>
    dplyr::select(dplyr::all_of(c("owner", "module_name", "module_type"))) |>
    dplyr::distinct() |>
    dplyr::arrange(!is.na(.data[["owner"]]))
}

#' 1 row per parameter: its values, estimates, what they vary by and role
#' @noRd
inspect_parameters <- function(input, categories) {
  parameter_table <- input[["parameter_table"]]
  roles <- parameter_roles(input[["model_data"]])
  names <- unique(parameter_table[["name"]])
  rows_by_name <- split(
    parameter_table, factor(parameter_table[["name"]], levels = names)
  )
  dplyr::bind_rows(lapply(unname(rows_by_name), function(parameter_rows) {
    name <- parameter_rows[["name"]][1]
    role <- if (is.null(roles[[name]])) {
      NA_character_
    } else {
      paste(roles[[name]], collapse = ", ")
    }
    tibble::tibble(
      name = name,
      rows = nrow(parameter_rows),
      fixed_effects = n_estimated(parameter_rows, "fixed_effects"),
      random_effects = n_estimated(parameter_rows, "random_effects"),
      by = column_variation(parameter_rows, names(categories)),
      role = role,
      overrides = n_overrides(parameter_rows, categories)
    )
  }))
}

#' The number of estimated values of 1 estimation type
#'
#' Rows that share 1 estimate have the same RTMB name and map level.
#' @noRd
n_estimated <- function(rows, estimation_type) {
  rows <- rows[rows[["estimation_type"]] %in% estimation_type &
    !is.na(rows[["rtmb_level"]]), c("rtmb_name", "rtmb_level")]
  nrow(dplyr::distinct(rows))
}

#' The columns any of a parameter's rows has a value in, such as "year, sex"
#' @noRd
column_variation <- function(rows, axes) {
  has_level <- function(column) {
    utils::hasName(rows, column) && any(!is.na(rows[[column]]))
  }
  columns <- c(
    if (has_level("timing")) "year",
    Filter(has_level, c("age", "length", axes)),
    if (has_level("to")) "flow"
  )
  if (length(columns) == 0) NA_character_ else paste(columns, collapse = ", ")
}

#' The number of rows that replace a more general row for some categories
#'
#' A row overrides another with the same timing and age when every category
#' it covers is covered by the other too, as the more specific row wins
#' (category_rows()). A process's or prior's own rows and a transition's
#' flows are read with their target or transition, not by category, so they
#' have none.
#' @noRd
n_overrides <- function(rows, categories) {
  is_by_category <- ncol(categories) > 0 &&
    all(is.na(rows[["target_label"]])) &&
    !(utils::hasName(rows, "to") && any(!is.na(rows[["to"]])))
  if (!is_by_category) {
    return(0L)
  }
  coverage <- row_coverage(rows, categories)
  keys <- value_keys(rows)
  is_override <- vapply(seq_len(nrow(rows)), function(row) {
    others <- setdiff(which(keys == keys[row]), row)
    length(coverage[[row]]) > 0 && any(vapply(others, function(other) {
      all(coverage[[row]] %in% coverage[[other]])
    }, logical(1)))
  }, logical(1))
  sum(is_override)
}

#' The role of each parameter in the model's densities
#'
#' A process's values are its structure (iid, AR1 or random walk, or the
#' family's name for another), a prior's target is "prior <family>", and the
#' mean and own parameters of each density are named by the density type,
#' such as "process log_sd". Derived values are their process's mean plus a
#' deviation.
#'
#' @param model_data The model data from initialize_fims().
#' @return A list of roles, named by parameter name.
#' @noRd
parameter_roles <- function(model_data) {
  process_words <- c(
    dnorm = "iid process", ar1 = "AR1 process", rw = "random walk"
  )
  roles <- list()
  add_role <- function(sources, role) {
    for (density_source in sources) {
      if (density_source[["kind"]] == "parameter") {
        name <- density_source[["name"]]
        roles[[name]] <<- c(roles[[name]], role)
      }
    }
  }
  for (density in model_data[["densities"]]) {
    type <- density[["distribution_type"]]
    family <- density[["family"]]
    add_role(density[["observed"]], if (type == "process") {
      unname(dplyr::coalesce(process_words[family], paste(family, "process")))
    } else {
      paste(type, family)
    })
    # A data density's own parameters are named by its data set.
    owner <- if (type == "data") density[["nll_label"]] else type
    add_role(density[["expected"]], paste(owner, "mean"))
    for (role in names(density[["hyperparameters"]])) {
      add_role(density[["hyperparameters"]][[role]], paste(owner, role))
    }
  }
  # The process's density scores the deviations, so its mean is named here.
  if (utils::hasName(model_data, "derived_parameters")) {
    for (name in names(model_data[["derived_parameters"]])) {
      roles[[name]] <- c(roles[[name]], "mean + deviation")
      mean_name <- model_data[["derived_parameters"]][[name]][["mean"]]
      roles[[mean_name]] <- c(roles[[mean_name]], "process mean")
    }
  }
  roles
}

#' 1 row per data set: its years, family, and the categories it matches
#'
#' The schedule core keeps its data components in the model data. The
#' catch-at-age model has 1 data set per fleet and data type. Both cores
#' name each likelihood by its component.
#' @noRd
inspect_data_sets <- function(input, categories, is_schedule) {
  model_data <- input[["model_data"]]
  components <- if (is_schedule) {
    model_data[["schedule"]][["components"]]
  } else {
    observation_components(
      input[["frame"]], categories, names(model_data[["fleets"]])
    )
  }
  axes <- names(categories)
  dplyr::bind_rows(lapply(unname(components), function(component) {
    likelihood <- model_data[["likelihoods"]][[component[["name"]]]]
    years <- scored_years(likelihood)
    key <- component[["key"]]
    is_matched <- vapply(axes, function(axis) {
      !is.na(key[[axis]][1])
    }, logical(1))
    levels <- vapply(axes[is_matched], function(axis) {
      paste(axis, key[[axis]][1])
    }, character(1))
    tibble::tibble(
      name = component[["name"]],
      fleet = component[["fleet"]],
      type = component[["data_type"]],
      years = if (length(years) == 0) NA_character_ else year_ranges(years),
      family = likelihood[["family"]],
      levels = if (length(levels) == 0) {
        NA_character_
      } else {
        paste(levels, collapse = ", ")
      },
      pooled_over = if (any(!is_matched)) {
        paste(axes[!is_matched], collapse = ", ")
      } else {
        NA_character_
      },
      categories = length(component[["categories"]]),
      fraction = component[["fraction"]]
    )
  }))
}

#' The years of a data set that its likelihood scores
#'
#' A missing value (-999) and a catch of 0 (read_catch()) are NA in the
#' observations. A family can also skip values that are not missing, such as
#' every bin of a multinomial year with a missing bin (`skips` in
#' density_functions).
#'
#' @param likelihood 1 entry of the model data's `likelihoods`.
#' @return The sorted years, possibly none.
#' @noRd
scored_years <- function(likelihood) {
  observed <- likelihood[["observed"]]
  is_scored <- !is.na(flatten_by_year(observed))
  skips <- density_functions[[likelihood[["family"]]]][["skips"]]
  if (!is.null(skips)) {
    is_scored <- is_scored & !flatten_by_year(skips(observed))
  }
  # `positions` is where each data row's value falls in the flat observations.
  timing <- likelihood[["rows"]][["timing"]]
  sort(unique(timing[is_scored[likelihood[["positions"]]]]))
}

#' Print the tables of inspect_fims()
#'
#' Like get_schedule(), this writes to the console with cat() and print(),
#' not with messages, so options(rlib_message_verbosity = "quiet") does not
#' hide it. Data set columns that say nothing for the model are left out: the
#' axis columns without a partition, and the fraction on the catch-at-age
#' core.
#'
#' @param inspection The list of tables inspect_fims() returns.
#' @param schedule The `schedule` element of the model data, or NULL on the
#'   catch-at-age core.
#' @noRd
print_inspection <- function(inspection, schedule) {
  dimensions <- inspection[["dimensions"]]
  is_schedule <- dimensions[["core"]] == "schedule"
  has_axes <- ncol(inspection[["categories"]]) > 0
  cat("Model\n")
  print_lines(c(
    paste("Core:", dimensions[["core"]]),
    paste0(
      "Years: ", dimensions[["start_year"]], "-", dimensions[["end_year"]]
    ),
    paste0(
      "Ages: ", dimensions[["ages"]], ", with a plus group at ",
      dimensions[["plus_group_age"]]
    ),
    if (dimensions[["n_length_bins"]] > 0) {
      paste("Length bins:", dimensions[["n_length_bins"]])
    },
    paste("Fleets:", dimensions[["fleets"]]),
    paste0(
      "Categories: ", dimensions[["n_categories"]],
      if (has_axes) paste(", on", dimensions[["axes"]]) else " (no partition)"
    )
  ))
  cat("Modules\n")
  modules <- inspection[["modules"]]
  owners <- dplyr::coalesce(modules[["owner"]], "population")
  print_lines(vapply(unique(owners), function(owner) {
    owned <- modules[owners == owner, ]
    paste0(owner, ": ", paste0(
      owned[["module_name"]], " (", owned[["module_type"]], ")",
      collapse = ", "
    ))
  }, character(1)))
  if (is_schedule) {
    print_schedule(schedule)
  } else {
    cat("Schedule\n")
    print_lines("get_schedule(parameters, data) prints the order of events.")
  }
  parameters <- inspection[["parameters"]]
  cat(
    "Parameters: ", sum(parameters[["fixed_effects"]]), " fixed effects, ",
    sum(parameters[["random_effects"]]), " random effects\n",
    sep = ""
  )
  print_lines(vapply(
    seq_len(nrow(parameters)),
    function(row) parameter_line(parameters[row, ]),
    character(1)
  ))
  cat("Data sets\n")
  data_sets <- dplyr::select(inspection[["data_sets"]], -"fleet", -"type")
  if (!has_axes) {
    data_sets <- dplyr::select(
      data_sets, -"levels", -"pooled_over", -"categories"
    )
  }
  if (!is_schedule) {
    data_sets <- dplyr::select(data_sets, -"fraction")
  }
  print_table(data_sets)
  invisible(inspection)
}

#' Print lines of text, indented and wrapped to the console width
#' @noRd
print_lines <- function(lines) {
  writeLines(strwrap(lines, width = getOption("width"), indent = 2, exdent = 4))
}

#' 1 printed line for 1 parameter
#'
#' Such as "Recruitment.log_devs: 40 rows by year, 40 random effects, iid
#' process". A count of 0 is left out, and a parameter with no estimates is
#' "not estimated".
#'
#' @param parameter 1 row of the parameters table.
#' @noRd
parameter_line <- function(parameter) {
  estimates <- c(
    count_of(parameter[["fixed_effects"]], "fixed effect"),
    count_of(parameter[["random_effects"]], "random effect")
  )
  paste0(
    parameter[["name"]], ": ", count_of(parameter[["rows"]], "row"),
    if (!is.na(parameter[["by"]])) {
      paste(" by", sub(",([^,]*)$", " and\\1", parameter[["by"]]))
    },
    ", ",
    if (length(estimates) == 0) {
      "not estimated"
    } else {
      paste(estimates, collapse = ", ")
    },
    if (!is.na(parameter[["role"]])) paste0(", ", parameter[["role"]]),
    if (parameter[["overrides"]] > 0) {
      paste0(", ", count_of(parameter[["overrides"]], "override"))
    }
  )
}

#' A count and its noun, such as "1 row" or "30 rows", or NULL for 0
#' @noRd
count_of <- function(count, noun) {
  if (count > 0) paste(count, if (count == 1) noun else paste0(noun, "s"))
}

#' Print a table with a blank for each NA
#' @noRd
print_table <- function(table) {
  table <- dplyr::mutate(table, dplyr::across(
    dplyr::everything(),
    function(column) dplyr::if_else(is.na(column), "", as.character(column))
  ))
  print(as.data.frame(table), row.names = FALSE)
}
