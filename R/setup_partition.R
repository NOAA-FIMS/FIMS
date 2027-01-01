# Partitions: axes, categories and keys
#
# add_partition() splits a population into categories, 1 per combination of
# levels on its axes, such as females in the west. It writes 1 Partition row
# per category into the parameter tibble, with the category's level in each
# axis column, so a saved tibble and the data rebuild the model. Every other
# row gets the axis columns too, NA by default. NA on an axis means every
# level of it: a shared value for a parameter, and a sum for an observation.
#
# initialize_partition() reads the category table back from the Partition
# rows when the model is built, and checks the axis columns of the
# parameters and data. Only the build and printed output read axis names.
# The model reads categories by their row in the category table.

# Column names that cannot be axes: the parameter tibble's and the data's
# own columns, the columns initialize_fims() and get_estimates() add, and
# names reserved for proposed columns (#2045).
partition_reserved_names <- c(
  "module_name", "module_type", "module_id", "label", "fleet", "timing",
  "age", "length", "value", "estimation_type", "estimation_status",
  "distribution_type", "distribution", "map_group", "target_label",
  "re_structure", "type", "type_id", "observed", "unit", "uncertainty",
  "name", "flat_label", "original_label", "original_value", "working_scale",
  "natural_name", "lower", "upper", "parameter_id", "rtmb_name",
  "rtmb_level", "input", "estimated", "expected", "input_type", "lpdf",
  "likelihood", "log_sd", "log_like_cv", "fitted_uncertainty", "gradient",
  "axis_key", "category", "year", "season", "population", "joint", "from",
  "to", "fraction", "transition_name", "disposition", "timing_end",
  "dimension"
)

# The data columns FIMS reads. `disposition` is the part of the catch a
# catch row measures (data_set_type() in R/data_types.R), so it is never
# an axis. FIMSFrame() writes `year` from `timing`, and `timing_end` ends a
# catch row's fishing window. A data type can also read columns of its own,
# its `keys` (R/data_types.R), such as a birth year. Any other data column
# that is not an axis is ignored with a warning. check_fishing_columns() stops
# the build instead when setup split the Fmort rows by it.
data_columns <- c(
  "type", "fleet", "timing", "timing_end", "year", "age", "length",
  "observed", "unit", "uncertainty", "disposition"
)

#' Split the population into categories
#'
#' Each category is 1 combination of levels on the axes, such as females in
#' the west. Give the axes as named character vectors of levels, which are
#' crossed, or give 1 table with 1 column per axis and 1 row per category.
#' Only the categories in the result are modeled, so an excluded combination
#' never holds fish.
#'
#' The parameter tibble gains 1 column per axis, `NA` on every row, and 1
#' Partition row per category. `NA` on an axis means every level: a shared
#' value for a parameter and a sum for an observation. The data need the same
#' columns, and parameters that differ by category get rows with levels in
#' them, such as from
#' `add_process(log(M) ~ sex, module_name = "NaturalMortality")`. A column
#' the parameter tibble already has keeps its levels, such as the `Fmort`
#' rows by area that [setup_default_parameters()] writes for catch by area.
#'
#' All categories share 1 stock-recruit curve, which reads the spawning
#' output summed over all categories. Stocks with their own stock-recruit
#' curves are not supported.
#'
#' @param parameters The parameter tibble.
#' @param ... Axes as named character vectors of levels, such as
#'   `sex = c("female", "male")`, or 1 data frame of categories.
#' @param exclude An expression in the axis names that is `TRUE` for the
#'   combinations to leave out, such as
#'   `maturity == "immature" & shell == "old"`. Only with crossed axes.
#' @return The parameter tibble with the axis columns and Partition rows.
#' @keywords setup_default_parameters
#' @export
#' @examples
#' \dontrun{
#' parameters <- setup_default_parameters(FIMSFrame(data_big)) |>
#'   add_partition(sex = c("female", "male"))
#' # Tanner crab: immature crabs molt every year, so none are old shell.
#' parameters <- setup_default_parameters(FIMSFrame(data_big)) |>
#'   add_partition(
#'     sex = c("female", "male"), maturity = c("immature", "mature"),
#'     shell = c("new", "old"), exclude = maturity == "immature" & shell == "old"
#'   )
#' }
add_partition <- function(parameters, ..., exclude = NULL) {
  axes <- rlang::list2(...)
  exclude <- rlang::enquo(exclude)
  if (length(partition_axes(parameters)) > 0) {
    cli::cli_abort(c(
      "x" = "The parameter tibble already has a partition, on the axes
      {.val {partition_axes(parameters)}}.",
      "i" = "Use 1 call to {.fn add_partition} with every axis."
    ))
  }
  is_table <- length(axes) == 1 && is.data.frame(axes[[1]]) &&
    is.null(names(axes))
  categories <- if (is_table) {
    if (!rlang::quo_is_null(exclude)) {
      cli::cli_abort(c(
        "x" = "{.arg exclude} was given with a table of categories.",
        "i" = "A table lists only the categories to model. Leave the others
        out of it."
      ))
    }
    tibble::as_tibble(axes[[1]])
  } else {
    check_partition_axes(axes)
    crossed <- tidyr::expand_grid(!!!axes)
    if (!rlang::quo_is_null(exclude)) {
      is_excluded <- rlang::eval_tidy(exclude, crossed)
      if (!is.logical(is_excluded) || length(is_excluded) != nrow(crossed) ||
        anyNA(is_excluded)) {
        cli::cli_abort(c(
          "x" = "{.arg exclude} did not give {.val TRUE} or {.val FALSE} for
          each of the {.val {nrow(crossed)}} combinations of levels.",
          "i" = "Write it in the axis names, such as
          {.code exclude = maturity == \"immature\" & shell == \"old\"}."
        ))
      }
      crossed <- crossed[!is_excluded, ]
    }
    crossed
  }
  check_category_table(categories)
  # setup_default_parameters() writes axis columns for the Fmort rows of
  # a fleet with catch by level, and those levels stay.
  for (axis in setdiff(names(categories), names(parameters))) {
    parameters[[axis]] <- NA_character_
  }
  partition_rows <- dplyr::mutate(
    categories,
    module_name = "Partition", label = "category", value = 1,
    estimation_type = "constant"
  )
  dplyr::bind_rows(parameters, partition_rows)
}

#' Stop unless crossed axes are named vectors of distinct levels
#' @noRd
check_partition_axes <- function(axes) {
  if (length(axes) == 0 || is.null(names(axes)) || any(names(axes) == "")) {
    cli::cli_abort(c(
      "x" = "Every axis needs a name.",
      "i" = "Give axes as {.code add_partition(sex = c(\"female\",
      \"male\"))}, or 1 table of categories."
    ))
  }
  for (axis in names(axes)) {
    levels <- axes[[axis]]
    if (!is.character(levels) || length(levels) < 2 || anyNA(levels) ||
      anyDuplicated(levels) > 0) {
      cli::cli_abort(c(
        "x" = "The axis {.val {axis}} has the levels {.val {levels}}.",
        "i" = "An axis needs at least 2 distinct levels, as text with no
        {.code NA}."
      ))
    }
  }
  invisible(TRUE)
}

#' Stop unless a table of categories can be the model's category table
#' @noRd
check_category_table <- function(categories) {
  axes <- names(categories)
  reserved <- intersect(axes, c(partition_reserved_names, data_type_keys()))
  if (length(reserved) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {reserved}} cannot be {?an axis/axes}.",
      "i" = "FIMS uses or reserves these names for its own columns or for
      data type keys.",
      "i" = "The reserved names are listed in
      {.code FIMS:::partition_reserved_names}, and the keys in
      {.code FIMS:::data_type_keys()}."
    ))
  }
  is_text <- vapply(categories, is.character, logical(1))
  if (length(axes) == 0 || nrow(categories) == 0 || !all(is_text) ||
    anyNA(categories)) {
    cli::cli_abort(c(
      "x" = "The categories must be a table with at least 1 row and 1 text
      column per axis, with no {.code NA}.",
      "i" = "Check the table, or the levels and {.arg exclude}."
    ))
  }
  if (anyDuplicated(categories) > 0) {
    cli::cli_abort(c(
      "x" = "The table of categories repeats a category.",
      "i" = "List each combination of levels once."
    ))
  }
  invisible(TRUE)
}

#' The axes of the partition, from its Partition rows
#'
#' An axis is a column with a level on every Partition row that is not a
#' reserved name.
#'
#' @param parameters The parameter tibble.
#' @return The axis names, character(0) with no partition.
#' @noRd
partition_axes <- function(parameters) {
  rows <- parameters[parameters[["module_name"]] %in% "Partition", ]
  if (nrow(rows) == 0) {
    return(character(0))
  }
  candidates <- setdiff(names(rows), partition_reserved_names)
  candidates[vapply(
    candidates, function(column) all(!is.na(rows[[column]])), logical(1)
  )]
}

#' Parameter columns with levels that are not axes
#'
#' A level on a parameter row in a column that is not an axis would limit the
#' row to fish the model does not track, so every category would read it.
#' setup_default_parameters() writes Fmort rows with the levels of each
#' data column FIMS does not read, and a process or prior on Fmort copies
#' them. So Fmort rows may have levels in data columns, which
#' check_fishing_columns() and the Fmort size checks read.
#'
#' @param parameters The parameter tibble.
#' @param axes The axes of the partition.
#' @param data_columns The column names of the data.
#' @return The column names, character(0) when there are none.
#' @noRd
non_axis_columns <- function(parameters, axes, data_columns) {
  is_fmort <- parameters[["label"]] %in% "Fmort" |
    add_process_columns(parameters)[["target_label"]] %in% "log_Fmort"
  Filter(function(column) {
    is_checked <- !(is_fmort & column %in% data_columns)
    any(!is.na(parameters[[column]][is_checked]))
  }, setdiff(names(parameters), c(partition_reserved_names, axes)))
}

#' The category table: 1 row per category, 1 column per axis
#'
#' A model with no axes has 1 category and no columns.
#'
#' @param parameters The parameter tibble.
#' @noRd
category_table <- function(parameters) {
  axes <- partition_axes(parameters)
  if (length(axes) == 0) {
    return(tibble::tibble(.rows = 1))
  }
  rows <- parameters[parameters[["module_name"]] %in% "Partition", ]
  tibble::as_tibble(rows[axes])
}

#' The categories a key covers
#'
#' @param categories The category table.
#' @param key A named list or 1-row table of levels by axis. An axis that is
#'   missing or `NA` covers every level.
#' @return The rows of the category table, in order.
#' @noRd
categories_covered <- function(categories, key) {
  is_covered <- rep(TRUE, nrow(categories))
  for (axis in names(categories)) {
    level <- if (utils::hasName(key, axis)) key[[axis]][[1]] else NA
    if (!is.na(level)) {
      is_covered <- is_covered & categories[[axis]] == level
    }
  }
  which(is_covered)
}

#' A label for each category, such as "female west", for printed output
#' @noRd
category_labels <- function(categories) {
  if (ncol(categories) == 0) {
    return(rep("all", nrow(categories)))
  }
  do.call(paste, unname(as.list(categories)))
}

#' Split recruits among categories by shares on each axis
#'
#' Each category's share of recruitment is the product of its levels' shares,
#' so with `sex = c(female = 0.5, male = 0.5)` and
#' `area = c(west = 0.7, east = 0.3)`, females in the west get 0.35. The
#' shares on each axis sum to 1, so the products sum to 1 over the crossed
#' categories. Writes 1 constant `recruitment_proportion` Population row per
#' category. For shares that are not a product, such as a sex ratio that
#' differs by area, or with excluded categories, write the rows by category.
#'
#' All categories share 1 stock-recruit curve, which reads the spawning
#' output summed over all categories. Stocks with their own stock-recruit
#' curves are not supported.
#'
#' @param parameters The parameter tibble, after [add_partition()].
#' @param ... 1 named vector of shares per axis, named by level.
#' @return The parameter tibble with the `recruitment_proportion` rows.
#' @keywords setup_default_parameters
#' @export
add_recruitment_split <- function(parameters, ...) {
  shares <- rlang::list2(...)
  categories <- category_table(parameters)
  axes <- names(categories)
  if (length(axes) == 0) {
    cli::cli_abort(c(
      "x" = "The parameter tibble has no partition.",
      "i" = "Call {.fn add_partition} first."
    ))
  }
  if (!setequal(names(shares), axes)) {
    cli::cli_abort(c(
      "x" = "Shares were given for {.val {names(shares)}}, but the axes are
      {.val {axes}}.",
      "i" = "Give 1 named vector of shares for each axis."
    ))
  }
  for (axis in axes) {
    levels <- unique(categories[[axis]])
    share <- shares[[axis]]
    if (!is.numeric(share) || !setequal(names(share), levels) ||
      any(share < 0) || abs(sum(share) - 1) > 1e-10) {
      cli::cli_abort(c(
        "x" = "The shares on {.val {axis}} are {.val {share}} for
        {.val {names(share)}}.",
        "i" = "Give 1 share per level ({.val {levels}}), each at least 0,
        summing to 1."
      ))
    }
  }
  value <- rep(1, nrow(categories))
  for (axis in axes) {
    value <- value * shares[[axis]][categories[[axis]]]
  }
  if (abs(sum(value) - 1) > 1e-10) {
    cli::cli_abort(c(
      "x" = "The products of the shares sum to {.val {sum(value)}} over the
      categories, not 1.",
      "i" = "Some combinations are excluded from the partition. Write the
      {.val recruitment_proportion} rows by category instead."
    ))
  }
  if (any(parameters[["label"]] %in% "recruitment_proportion")) {
    cli::cli_abort(c(
      "x" = "The parameter tibble already has {.val recruitment_proportion}
      rows.",
      "i" = "Use 1 call, or write the rows by category."
    ))
  }
  share_rows <- dplyr::mutate(
    categories,
    module_name = "Population", label = "recruitment_proportion",
    value = unname(value), estimation_type = "constant"
  )
  dplyr::bind_rows(parameters, share_rows)
}

# The build -------------------------------------------------------------------

#' Read and check the partition when the model is built
#'
#' Reads the category table from the Partition rows and checks the axis
#' columns of the parameter tibble and the data. Every failed check is
#' reported in 1 error.
#'
#' @param parameters The parameter tibble.
#' @param data A FIMSFrame.
#' @return A list with the `categories` table, the `axes`, and the
#'   `parameters` without the Partition rows.
#' @noRd
initialize_partition <- function(parameters, data) {
  categories <- category_table(parameters)
  axes <- names(categories)
  # Partition rows name the categories, and the model reads no value from
  # them, so another estimation type than constant would do nothing. A row
  # with no estimation_type is constant (initialize_parameters()).
  is_partition <- parameters[["module_name"]] %in% "Partition"
  not_constant <- parameters[
    is_partition & !parameters[["estimation_type"]] %in% c("constant", NA),
  ]
  parameters <- dplyr::filter(parameters, !is_partition)
  non_axes <- non_axis_columns(parameters, axes, names(get_data(data)))
  data_rows <- get_data(data)
  catch_fleets <- unique(
    data_rows[["fleet"]][data_rows[["type"]] %in% "catch"]
  )
  # With no axes, the model has 1 category and the existing checks of the
  # parameter tibble cover it.
  problems <- c(
    if (nrow(not_constant) > 0) {
      cli::format_inline(
        "{.val Partition} rows of {.val {category_labels(not_constant[axes])}}
        have the {.var estimation_type}
        {.val {unique(not_constant[['estimation_type']])}}. They name the
        categories, so they are constant."
      )
    },
    if (length(non_axes) > 0) {
      cli::format_inline(
        "Parameter rows have levels in {.val {non_axes}}, which {?is not an
        axis/are not axes}, so every category would read them. Add {?it/them}
        with {.fn add_partition}, or remove {?the column/the columns}. Find
        the rows with {.code dplyr::filter(parameters,
        !is.na({non_axes[1]}))}."
      )
    },
    if (length(axes) > 0) {
      check_parameter_axes(
        parameters, categories, model_bin_labels(data), catch_fleets,
        model_bins[[get_model_type(data)]][["column"]],
        resolve_fleet_length_bins(get_data(data))
      )
    },
    # With no axes, the catch-row and Fmort size checks of
    # initialize_fims() report a column that splits a year.
    if (length(axes) > 0) {
      check_fishing_columns(parameters, axes, names(data_rows))
    },
    check_recruitment_shares(parameters),
    check_data_axes(data_rows, categories, get_model_type(data))
  )
  if (length(problems) > 0) {
    # A problem from check_rows_by_age() comes with its own "i" bullets.
    bullets <- rlang::names2(problems)
    cli::cli_abort(c(
      stats::setNames(problems, dplyr::if_else(bullets == "", "x", bullets)),
      "i" = if (length(axes) > 0) {
        "The axes are {.val {axes}}. {.code NA} on an axis covers every level
        of it."
      } else {
        "The model has no axes."
      }
    ))
  }
  list(categories = categories, axes = axes, parameters = parameters)
}

#' Problems with the axis columns of the parameter tibble
#'
#' @param parameters The parameter tibble, without Partition rows.
#' @param categories The category table.
#' @param ages The bins of the model: the ages, or the lower edges of the
#'   population length bins.
#' @param catch_fleets The fleets with catch rows in the data.
#' @inheritParams check_rows_by_age
#' @inheritParams check_parameter_ages
#' @return A character vector with 1 message per problem.
#' @noRd
check_parameter_axes <- function(parameters, categories, ages,
                                 catch_fleets, bin_column = "age",
                                 fleet_length_bins = list()) {
  axes <- names(categories)
  problems <- character(0)
  for (axis in axes) {
    unknown <- setdiff(stats::na.omit(parameters[[axis]]), categories[[axis]])
    if (length(unknown) > 0) {
      problems <- c(problems, cli::format_inline(
        "Parameter rows have {.val {axis}} levels {.val {unknown}}, which
        are not levels of the partition."
      ))
    }
  }
  if (length(problems) > 0) {
    return(problems)
  }
  parameters <- add_process_columns(parameters)
  # A process's or prior's own rows are read with its target. A transition's
  # rows are flows, not values by category, and transition_flows() checks
  # them.
  module_rows <- dplyr::filter(parameters, is.na(.data[["target_label"]]))
  if ("to" %in% names(module_rows)) {
    module_rows <- dplyr::filter(module_rows, is.na(.data[["to"]]))
  }
  coverage <- row_coverage(module_rows, categories)
  rules <- parameter_rules(module_rows)
  names <- parameter_row_names(module_rows)
  for (name in unique(names)) {
    rows <- which(names == name)
    label <- module_rows[["label"]][rows[1]]
    # Each category reads 1 value per timing and age. Where rows overlap, it
    # reads the more specific one (category_rows()).
    read <- category_rows(
      module_rows[rows, ], categories, value_keys(module_rows[rows, ])
    )
    # Fmort rows follow the catch rows, so only the categories a fleet
    # fishes need them, which check_fishing_rows() checks year by year.
    missing <- which(lengths(read[["rows"]]) == 0)
    if (length(missing) > 0 && label != "Fmort") {
      problems <- c(problems, cli::format_inline(
        "{.val {name}} has no row for the category
        {.val {category_labels(categories)[missing[1]]}}."
      ))
    }
    # For a fleet with catch, check_fishing_rows() reports 2 Fmort rows
    # for 1 category and year, and names the column that splits them. It
    # does not read fleets without catch, such as a survey.
    is_fishing_fmort <- label == "Fmort" &&
      module_rows[["fleet"]][rows[1]] %in% catch_fleets
    if (!is_fishing_fmort) {
      problems <- c(problems, read[["problems"]])
    }
    # The first category whose rows do not have the model's ages.
    bins <- parameter_bins(
      module_rows[rows, ], ages, bin_column, fleet_length_bins
    )
    for (category in seq_along(read[["rows"]])) {
      problem <- check_rows_by_age(
        module_rows[rows[read[["rows"]][[category]]], ], bins[["bins"]], name,
        by_age = rules[["by_age"]][rows[1]],
        category = category_labels(categories)[category],
        bin_column = bins[["column"]], bins_of = bins[["of"]]
      )
      if (!is.null(problem)) {
        problems <- c(problems, problem)
        break
      }
    }
    if (rules[["per_category"]][rows[1]] &&
      any(lengths(coverage[rows]) > 1)) {
      problems <- c(problems, cli::format_inline(
        "{.val {name}} has rows that cover more than 1 category. With axes,
        each of its rows needs a level on every axis, so no category gets a
        value meant for several."
      ))
    }
  }
  # In an age-structured model, growth gives weight at age and the
  # age-to-length key, which length data read for every category, as
  # weight-at-age data are (check_data_axes()). A length-structured model
  # gives each category its own growth matrix and recruit size.
  growth_rows <- parameters[parameters[["module_name"]] %in% "Growth", axes]
  if (bin_column == "age" && any(!is.na(as.matrix(growth_rows)))) {
    problems <- c(problems, cli::format_inline(
      "{.val Growth} rows have axis levels. In an age-structured model,
      growth is shared by every category."
    ))
  }
  c(
    problems,
    check_by_category_rows(parameters, categories, "Population",
      "recruitment_proportion",
      hint = "Write them with {.fn add_recruitment_split} or by category."
    )
  )
}

#' The categories each row covers
#'
#' @param rows Rows with axis columns.
#' @param categories The category table.
#' @return A list with the covered category rows of each row.
#' @noRd
row_coverage <- function(rows, categories) {
  lapply(seq_len(nrow(rows)), function(row) {
    categories_covered(categories, rows[row, names(categories)])
  })
}

#' The key of the value each row gives: its timing and bin
#'
#' Rows with different keys give different values of 1 parameter, such as 2
#' years, so they never overlap.
#' @noRd
value_keys <- function(rows) {
  paste(rows[["timing"]], row_bins(rows))
}

#' The rows each category reads, the more specific row winning
#'
#' A row covers the categories with its levels, and NA covers every level.
#' When 2 rows with the same key cover a category, the category reads the
#' more specific one: the row whose categories are all covered by the other
#' too. So a row with `sex = NA` sets every category but the males in the
#' east, who read their own row, as weight at age reads a fleet's own rows in
#' place of the rows with `fleet = NA`. 2 rows with the same levels,
#' or 2 rows of which neither is more specific, such as 1 for males and 1 for
#' the east, are a problem, since nothing says which a category reads.
#'
#' @param rows The rows of 1 parameter, with axis columns.
#' @param categories The category table.
#' @param keys The key of each row's value (value_keys()).
#' @return A list with `rows`, by category the rows it reads (1 per key),
#'   `problems`, a character vector with 1 message per problem, and `ties`,
#'   1 element per problem with the `category` and the `rows` that tie.
#' @noRd
category_rows <- function(rows, categories, keys = rep("", nrow(rows))) {
  coverage <- row_coverage(rows, categories)
  labels <- category_labels(categories)
  problems <- character(0)
  ties <- list()
  read <- lapply(seq_len(nrow(categories)), function(category) {
    covering <- which(vapply(coverage, function(covered) {
      category %in% covered
    }, logical(1)))
    winners <- integer(0)
    for (key in unique(keys[covering])) {
      candidates <- covering[keys[covering] == key]
      is_most_specific <- vapply(candidates, function(row) {
        all(vapply(candidates, function(other) {
          all(coverage[[row]] %in% coverage[[other]])
        }, logical(1)))
      }, logical(1))
      if (sum(is_most_specific) != 1) {
        problems <<- c(problems, cli::format_inline(
          "{.val {unique(rows[['label']])}} has {length(candidates)} rows for
          the category {.val {labels[category]}} at the same timing and age,
          and none is more specific than the others. Give the category its
          own row, or remove a row."
        ))
        ties[[length(ties) + 1]] <<- list(
          category = category, rows = candidates
        )
        is_most_specific <- seq_along(candidates) == 1
      }
      winners <- c(winners, candidates[is_most_specific])
    }
    sort(winners)
  })
  list(rows = read, problems = unique(problems), ties = ties)
}

#' Problems when a label has no rows with axes
#' @noRd
check_by_category_rows <- function(parameters, categories, module_name,
                                   label, hint) {
  if (any(parameters[["module_name"]] %in% module_name &
    parameters[["label"]] %in% label)) {
    return(character(0))
  }
  cli::format_inline(
    "The model has axes but no {.val {label}} rows. {hint}"
  )
}

#' Problems with the recruitment shares
#'
#' The model reads 1 share per category and splits each year's recruits by
#' them. The shares must be constant, from 0 to 1, and sum to 1, as nothing
#' keeps estimated shares summing to 1.
#'
#' @param parameters The parameter tibble, without Partition rows.
#' @return A character vector with 1 message per problem.
#' @noRd
check_recruitment_shares <- function(parameters) {
  shares <- dplyr::filter(
    add_process_columns(parameters),
    .data[["label"]] %in% "recruitment_proportion",
    is.na(.data[["target_label"]])
  )
  if (nrow(shares) == 0) {
    return(character(0))
  }
  # A row with no estimation_type is a constant (initialize_parameters()).
  if (!all(shares[["estimation_type"]] %in% c("constant", NA))) {
    return(cli::format_inline(
      "{.val recruitment_proportion} rows are estimated. Give them the
      {.var estimation_type} {.val constant}, as nothing keeps estimated
      shares summing to 1."
    ))
  }
  if (any(!is.na(shares[["timing"]]) | !is.na(row_bins(shares)))) {
    return(cli::format_inline(
      "{.val recruitment_proportion} rows have a {.var timing} or {.var age}.
      The model reads 1 share per category. Give them a {.var timing} and
      {.var age} of {.code NA}."
    ))
  }
  values <- shares[["value"]]
  if (anyNA(values) || any(values < 0 | values > 1)) {
    return(cli::format_inline(
      "{.val recruitment_proportion} rows have the values
      {.val {unique(values[is.na(values) | values < 0 | values > 1])}}. Give
      each a share from 0 to 1."
    ))
  }
  total <- sum(values)
  if (abs(total - 1) > 1e-10) {
    return(cli::format_inline(
      "The {.val recruitment_proportion} rows sum to {.val {total}}. Give
      values that sum to 1, as each year's recruits are split by them."
    ))
  }
  character(0)
}

#' Problems with the axis columns of the data
#'
#' @param data_rows The data rows of the FIMSFrame.
#' @param categories The category table.
#' @param model_type The model type, which says how fecundity is given
#'   (check_fecundity_rows()).
#' @return A character vector with 1 message per problem.
#' @noRd
check_data_axes <- function(data_rows, categories, model_type) {
  axes <- names(categories)
  read_columns <- c(data_columns, data_type_keys())
  ignored <- setdiff(names(data_rows), c(read_columns, axes))
  if (length(ignored) > 0) {
    cli::cli_warn(c(
      "!" = "The data columns {.val {ignored}} are ignored.",
      "i" = if (length(axes) > 0) {
        "FIMS reads {.val {read_columns}} and the axes of the partition
        ({.val {axes}}). A column for an axis needs the axis's name."
      } else {
        "FIMS reads {.val {read_columns}}. A column becomes an axis through
        {.fn add_partition}."
      }
    ))
  }
  problems <- character(0)
  missing_axes <- setdiff(axes, names(data_rows))
  if (length(missing_axes) > 0) {
    return(cli::format_inline(
      "The data have no {.val {missing_axes}} column. Every axis needs a data
      column, even if it is all {.code NA}."
    ))
  }
  for (axis in axes) {
    unknown <- setdiff(stats::na.omit(data_rows[[axis]]), categories[[axis]])
    if (length(unknown) > 0) {
      problems <- c(problems, cli::format_inline(
        "Data rows have {.val {axis}} levels {.val {unknown}}, which are not
        levels of the partition."
      ))
    }
  }
  if (length(problems) > 0 || length(axes) == 0) {
    return(problems)
  }
  observation_rows <- dplyr::filter(
    data_rows,
    .data[["type"]] %in% names(observation_types())
  )
  # Rows that differ in a data type's key, such as a birth year, or in
  # disposition, such as retained and discarded catch, are different
  # observations. So are a share and an amount of 1 disposition, which
  # differ in unit.
  shared <- c(
    "type", "fleet", "year", "age", "length", "disposition", "unit",
    data_type_keys()
  )
  repeated <- observation_rows |>
    dplyr::count(dplyr::across(dplyr::any_of(c(shared, axes)))) |>
    dplyr::filter(.data[["n"]] > 1)
  if (nrow(repeated) > 0) {
    # The ignored columns whose values differ among the first repeated rows.
    first_rows <- dplyr::semi_join(
      observation_rows, repeated[1, ],
      by = setdiff(names(repeated), "n")
    )
    splitting <- Filter(function(column) {
      dplyr::n_distinct(first_rows[[column]]) > 1
    }, ignored)
    problems <- c(problems, cli::format_inline(
      "{.val {nrow(repeated)}} observation row{?s} share every axis level
      and {.var {shared}} with another row, such as
      {.val {repeated[['fleet']][1]}} {.val {repeated[['type']][1]}} in
      {.val {repeated[['year']][1]}}.",
      if (length(splitting) > 0) {
        " They differ in {.val {splitting}}, which FIMS does not read. Remove
        the column from the data if it is not an axis, or add it as one with
        {.fn add_partition}."
      }
    ))
  }
  by_category_data <- dplyr::filter(
    data_rows,
    .data[["type"]] %in% c(
      "weight_at_age", "maturity_at_age", "age_to_length_conversion",
      "ageing_error", "length_bin"
    ),
    dplyr::if_any(dplyr::all_of(axes), ~ !is.na(.x))
  )
  if (nrow(by_category_data) > 0) {
    problems <- c(problems, cli::format_inline(
      "{.val {unique(by_category_data[['type']])}} rows have axis levels.
      These inputs are shared by every category."
    ))
  }
  c(problems, check_fecundity_rows(data_rows, categories, model_type))
}

#' Problems with Fmort rows split by a column that is not an axis
#'
#' setup_default_parameters() runs before add_partition() names the axes. Its
#' fishing_cells() writes 1 Fmort row per catch cell and treats every data
#' column FIMS does not read as an axis. A column that is not an axis can then
#' keep an extra row, such as a total, whose F an area reads in place of its
#' own. The check reads the parameter rows, not the data. A column only in the
#' parameters stops too, as it can be left from data that had it.
#'
#' @param parameters The parameter tibble, without Partition rows.
#' @param axes The axes of the partition.
#' @param data_columns The columns of the data.
#' @return A character vector with 1 message per problem.
#' @noRd
check_fishing_columns <- function(parameters, axes, data_columns) {
  fishing_rows <- dplyr::filter(parameters, .data[["label"]] %in% "Fmort")
  columns <- Filter(function(column) {
    any(!is.na(fishing_rows[[column]]))
  }, setdiff(names(fishing_rows), c(partition_reserved_names, axes)))
  problems <- character(0)
  for (fleet in unique(fishing_rows[["fleet"]])) {
    # fishing_cells() reads each row as 1 catch row with no disposition.
    # observed = 1 keeps a row from being read as zero catch.
    cells <- fishing_rows |>
      dplyr::filter(.data[["fleet"]] == .env[["fleet"]]) |>
      dplyr::select(dplyr::all_of(c("timing", axes, columns))) |>
      dplyr::mutate(type = "catch", observed = 1)
    splitting <- Filter(function(column) {
      length(years_split_by_columns(cells, column)) > 0
    }, columns)
    # Columns that change the rows only together are all named.
    if (length(splitting) == 0 &&
      length(years_split_by_columns(cells, columns)) > 0) {
      splitting <- columns
    }
    if (length(splitting) == 0) {
      next
    }
    years <- sort(years_split_by_columns(cells, splitting))
    # As in tied_fishing_rows(), a column only in the parameters gets its own
    # hint, since the data already lack it.
    in_data <- intersect(splitting, data_columns)
    in_parameters <- setdiff(splitting, data_columns)
    problems <- c(
      problems,
      cli::format_inline(
        "The {.val Fmort} rows of {.val {fleet}} in
        {cli::qty(length(years))}year{?s} {year_ranges(years)} differ in
        {.val {splitting}}, which {?is not an axis/are not axes}."
      ),
      "i" = if (length(in_data) > 0) {
        cli::format_inline(
          "{.fn setup_default_parameters} splits {.val Fmort} rows by each
          data column FIMS does not read. Run it on data without
          {.val {in_data}}, or make {?it an axis/them axes} with
          {.fn add_partition}."
        )
      },
      "i" = if (length(in_parameters) > 0) {
        cli::format_inline(
          "{.val {in_parameters}} {?is/are} in the parameters but not the data.
          Rerun {.fn setup_default_parameters} to write the {.val Fmort}
          rows from the data, or remove {?it/them} from the parameters to keep
          the rows as they are. A row with {.code NA} on an axis then gives its
          F to every level that has no row of its own."
        )
      }
    )
  }
  problems
}

#' Years whose catch cells change without some columns
#'
#' Rows that differ only in `columns` share every axis level. Those are ties,
#' which tied_fishing_rows() reports with its own message, so they do not
#' count here.
#'
#' @param catch_rows Catch rows of 1 fleet with no disposition, or its Fmort
#'   rows as such rows, with `type` "catch". Each row sets a cell.
#' @param columns Columns that FIMS does not read and that are not axes.
#' @return The years in which leaving out `columns` changes the axis levels
#'   of the cells from fishing_cells().
#' @noRd
years_split_by_columns <- function(catch_rows, columns) {
  if (length(columns) == 0) {
    return(numeric(0))
  }
  rows_without_columns <- dplyr::select(catch_rows, -dplyr::all_of(columns))
  without_columns <- fishing_cells(rows_without_columns, rows_without_columns)
  keys <- setdiff(names(without_columns), "is_zero")
  with_columns <- dplyr::distinct(
    fishing_cells(catch_rows, catch_rows), dplyr::across(dplyr::all_of(keys))
  )
  without_columns <- dplyr::distinct(
    without_columns, dplyr::across(dplyr::all_of(keys))
  )
  changed <- dplyr::bind_rows(
    dplyr::anti_join(with_columns, without_columns, by = keys),
    dplyr::anti_join(without_columns, with_columns, by = keys)
  )
  unique(changed[["timing"]])
}

#' Problems with the fecundity rows when the model has axes
#'
#' Every category needs its own fecundity at age or at length, with no shared
#' row, so no category counts toward spawning output unless the data say so.
#' A length-structured model has no ages, so it reads fecundity by length.
#'
#' @inheritParams check_data_axes
#' @return A character vector with 1 message per problem.
#' @noRd
check_fecundity_rows <- function(data_rows, categories, model_type) {
  types <- if (model_type == "LengthStructured") {
    "fecundity_at_length"
  } else {
    c("fecundity_at_age", "fecundity_at_length")
  }
  rows <- dplyr::filter(data_rows, .data[["type"]] %in% types)
  if (nrow(rows) == 0) {
    if (model_type == "LengthStructured") {
      return(cli::format_inline(
        "The model has axes but no {.val fecundity_at_length} data. Give the
        spawning output of 1 mature fish in each population length bin for
        every category, 0 for a category that does not spawn."
      ))
    }
    return(cli::format_inline(
      "The model has axes but no {.val fecundity_at_age} or
      {.val fecundity_at_length} data. Give the spawning output of 1 mature
      fish at each age, or in each population length bin, for every category,
      0 for a category that does not spawn."
    ))
  }
  # FIMSFrame() stops data with both types (validate_inputs_by_age_or_length()).
  type <- unique(rows[["type"]])
  coverage <- row_coverage(rows, categories)
  problems <- character(0)
  if (any(lengths(coverage) != 1)) {
    problems <- c(problems, cli::format_inline(
      "{.val {type}} has rows that cover more than 1 category. Each row needs
      a level on every axis."
    ))
  }
  missing <- setdiff(seq_len(nrow(categories)), unlist(coverage))
  if (length(missing) > 0) {
    problems <- c(problems, cli::format_inline(
      "{.val {type}} has no rows for
      {.val {category_labels(categories)[missing]}}."
    ))
  }
  problems
}
