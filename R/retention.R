# Retention modules
#
# Retention is the share of a fleet's catch at age that it keeps. The rest is
# discarded, and `discard_mortality` is the share of discards that die. A
# fleet with no Retention rows keeps every fish it catches.
#
# Retention has the selectivity forms (R/selectivity.R), so a retention curve
# rises with age as a selectivity curve does, or is dome-shaped for a slot
# limit. Retention at age is
#   R(a) = asymptote * form(a),
# so asymptote, between 0 and 1, is the highest share kept, where the form is
# 1. It is estimated on the logit scale. Its default of plogis(20) keeps all
# but 2e-9 of those fish, and a constant plogis(-20) stands in for
# discarding every fish.
#
# A fleet with retention has 2 F at age:
# - capture F, the rate at which it catches fish: annual F * selectivity.
#   Its catch C, every fish it catches, follows from capture F, and the
#   catch data are fit to C.
# - removal F, the rate at which it kills fish: the kept fish and the
#   discards that die. Z adds removal F.
# With d the discard mortality:
#   removal F = capture F * (d + (1 - d) * R),
#   retained catch = R * C,
#   discarded catch = (1 - R) * C, live and dead,
#   dead discards = d * (1 - R) * C.
# With d = 1, removal F is capture F, so Z does not change. A fleet with no
# retention has 1 F, which is both.

# The labels of the Retention module itself. The other Retention labels are
# those of its form.
retention_labels <- c("asymptote", "discard_mortality")

#' Retention at age and discard mortality of 1 fleet in each year
#'
#' @param module_type The fleet's Retention form, a selectivity form such as
#'   "Logistic".
#' @param parameters The fleet's Retention parameters by label, or 1 set of
#'   them with axes: the form's labels, `asymptote` and
#'   `discard_mortality`.
#' @param ages Ages in years.
#' @param n_years The number of model years.
#' @return A list of years-by-ages matrices: `retention_at_age` and
#'   `discard_mortality_at_age`.
#' @noRd
fleet_retention <- function(module_type, parameters, ages, n_years) {
  form <- evaluate_by_year(
    selectivity_forms, module_type, ages,
    parameters[setdiff(names(parameters), retention_labels)], n_years
  )
  # 1 value per year, which scales every age of its year (row).
  asymptote <- per_year(parameters[["asymptote"]], n_years)
  list(
    retention_at_age = asymptote * form,
    discard_mortality_at_age = discard_mortality_at_age(
      parameters[["discard_mortality"]], n_years, length(ages)
    )
  )
}

#' Discard mortality as a years-by-ages matrix
#'
#' @param discard_mortality 1 value, 1 per age, or a matrix with 1 row per
#'   year and 1 column, or 1 column per age.
#' @param n_years The number of model years.
#' @param n_ages The number of ages.
#' @noRd
discard_mortality_at_age <- function(discard_mortality, n_years, n_ages) {
  if (is.matrix(discard_mortality)) {
    columns <- rep_len(seq_len(ncol(discard_mortality)), n_ages)
    return(discard_mortality[, columns, drop = FALSE])
  }
  by_age <- discard_mortality[rep_len(seq_along(discard_mortality), n_ages)]
  RTMB::matrix(by_age, n_years, n_ages, byrow = TRUE)
}

#' Removal F at age of a fleet with retention
#'
#' The kept fish and the discards that die: capture F * (d + (1 - d) * R).
#'
#' @param fishing_mortality_at_age The fleet's capture F at age, years by
#'   ages.
#' @param retention The fleet's fleet_retention().
#' @noRd
removal_mortality_at_age <- function(fishing_mortality_at_age, retention) {
  dead <- retention[["discard_mortality_at_age"]]
  kept <- retention[["retention_at_age"]]
  fishing_mortality_at_age * (dead + (1 - dead) * kept)
}

#' Retained, discarded and dead discarded catch of 1 fleet
#'
#' The catch-at-age core has 1 category. The schedule core gives the catch
#' and retention of each category the fleet fishes, since retention and
#' discard mortality can differ by category.
#'
#' @param catch_numbers_at_age A list of the fleet's catch numbers at age,
#'   years by ages, 1 per category.
#' @param retention A list of the fleet's fleet_retention(), 1 per category.
#' @param in_weight A function that turns a list of numbers at age, 1 per
#'   category, into weight at age summed over the categories.
#' @return A list of the fleet's retained, discarded and dead discarded
#'   catch, by year and age and by year.
#' @noRd
retention_quantities <- function(catch_numbers_at_age, retention, in_weight) {
  retained <- Map(function(catch, by_category) {
    by_category[["retention_at_age"]] * catch
  }, catch_numbers_at_age, retention)
  discarded <- Map(function(catch, by_category) {
    (1 - by_category[["retention_at_age"]]) * catch
  }, catch_numbers_at_age, retention)
  dead <- Map(function(discards, by_category) {
    by_category[["discard_mortality_at_age"]] * discards
  }, discarded, retention)
  quantities <- list(
    catch_retained_numbers_at_age = Reduce(`+`, retained),
    catch_retained_weight_at_age = in_weight(retained),
    catch_discarded_numbers_at_age = Reduce(`+`, discarded),
    catch_discarded_weight_at_age = in_weight(discarded),
    catch_discarded_dead_numbers_at_age = Reduce(`+`, dead),
    catch_discarded_dead_weight_at_age = in_weight(dead)
  )
  quantities[["catch_retained_numbers"]] <-
    RTMB::rowSums(quantities[["catch_retained_numbers_at_age"]])
  quantities[["catch_retained_weight"]] <-
    RTMB::rowSums(quantities[["catch_retained_weight_at_age"]])
  quantities[["catch_discarded_numbers"]] <-
    RTMB::rowSums(quantities[["catch_discarded_numbers_at_age"]])
  quantities[["catch_discarded_weight"]] <-
    RTMB::rowSums(quantities[["catch_discarded_weight_at_age"]])
  quantities[["catch_discarded_dead_numbers"]] <-
    RTMB::rowSums(quantities[["catch_discarded_dead_numbers_at_age"]])
  quantities[["catch_discarded_dead_weight"]] <-
    RTMB::rowSums(quantities[["catch_discarded_dead_weight_at_age"]])
  quantities
}

# Checks ----------------------------------------------------------------------

#' Check the Retention rows
#'
#' Each fleet with Retention rows needs 1 form, named by `module_type` in
#' every row, and 1 set of `asymptote` and `discard_mortality` rows
#' besides its form's. The model finds a fleet's retention by its fleet and
#' form, so a row with no fleet or no form would be left out with no message.
#' `discard_mortality` is a share, from 0 to 1, taken from studies outside the
#' model, so it is constant. A missing value is left to the check of finite
#' values, which names the row.
#'
#' No data in the model give retained or discarded catch. So with
#' `discard_mortality` 1, which leaves Z unchanged, nothing informs retention,
#' and an estimated Retention value has a gradient of 0. This warns, as
#' check_initialize_inputs() does for Fmort in a year with a catch of 0.
#' With axes, each category reads the more specific of 2 rows
#' (category_rows()), so a value is informed when any category that reads it
#' has `discard_mortality` below 1.
#'
#' @param parameters The parameter tibble.
#' @param categories The category table (category_table()).
#' @noRd
check_retention_rows <- function(parameters,
                                 categories = tibble::tibble(.rows = 1)) {
  parameters <- add_process_columns(parameters)
  rows <- parameters[parameters[["module_name"]] %in% "Retention", ]
  if (any(is.na(rows[["fleet"]]))) {
    cli::cli_abort(c(
      "x" = "{sum(is.na(rows[['fleet']]))} Retention row{?s} {?has/have} no
      {.var fleet}.",
      "i" = "Retention belongs to 1 fleet. Make its rows with
      {.code setup_default_Retention(data, fleet)}.",
      "i" = "Find the rows with {.code dplyr::filter(parameters,
      module_name == \"Retention\", is.na(fleet))}."
    ))
  }
  is_value <- is.na(rows[["target_label"]])
  is_estimated <- !rows[["estimation_type"]] %in% c("constant", NA)
  for (fleet in unique(rows[["fleet"]])) {
    find_rows <- "Find the rows with {.code dplyr::filter(parameters,
      module_name == \"Retention\", fleet == \"{fleet}\")}."
    of_fleet <- rows[["fleet"]] %in% fleet
    module_type <- unique(rows[["module_type"]][of_fleet])
    if (length(module_type) != 1 || is.na(module_type)) {
      cli::cli_abort(c(
        "x" = "Fleet {.val {fleet}} has Retention rows with
        {.var module_type} {.val {module_type}}.",
        "i" = "Retention has 1 form for each fleet, such as {.val Logistic},
        and every Retention row of the fleet names it.",
        "i" = find_rows
      ))
    }
    missing_labels <- setdiff(
      retention_labels, rows[["label"]][of_fleet & is_value]
    )
    if (length(missing_labels) > 0) {
      cli::cli_abort(c(
        "x" = "Fleet {.val {fleet}} has Retention rows but no
        {.val {missing_labels}} row{?s}.",
        "i" = "Retention needs rows for its form and for
        {.val {retention_labels}}. Make them with
        {.code setup_default_Retention(data, \"{fleet}\")}.",
        "i" = find_rows
      ))
    }
    is_discard_mortality <- of_fleet &
      rows[["label"]] %in% "discard_mortality" & is_value
    if (any(is_discard_mortality & is_estimated) ||
      any(of_fleet & rows[["target_label"]] %in% "discard_mortality")) {
      cli::cli_abort(c(
        "x" = "Fleet {.val {fleet}} estimates {.val discard_mortality}, or
        gives it a process or prior.",
        "i" = "{.val discard_mortality} comes from studies outside the model,
        so it is constant. Set its {.var estimation_type} to
        {.val constant}.",
        "i" = find_rows
      ))
    }
    discard_mortality <- rows[["value"]][is_discard_mortality]
    outside <- discard_mortality[
      !is.na(discard_mortality) &
        (discard_mortality < 0 | discard_mortality > 1)
    ]
    if (length(outside) > 0) {
      cli::cli_abort(c(
        "x" = "Fleet {.val {fleet}} has {.val discard_mortality} outside 0 to
        1: {.val {outside}}.",
        "i" = "{.val discard_mortality} is the share of discards that die,
        from 0 to 1.",
        "i" = find_rows
      ))
    }
    # Each category reads 1 row of each label in each year and age, the more
    # specific of 2 (category_rows()). Its retention changes its Z when the
    # discard_mortality it reads is below 1 in any year or age.
    values <- rows[of_fleet & is_value, ]
    read <- category_rows(
      values, categories, paste(values[["label"]], value_keys(values))
    )[["rows"]]
    is_dead <- values[["label"]] %in% "discard_mortality"
    is_informed <- vapply(read, function(read_rows) {
      !all(values[["value"]][intersect(read_rows, which(is_dead))] %in% 1)
    }, logical(1))
    is_estimated_value <- is_estimated[of_fleet & is_value]
    is_uninformed <- vapply(seq_len(nrow(values)), function(row) {
      readers <- vapply(read, function(read_rows) {
        row %in% read_rows
      }, logical(1))
      is_estimated_value[row] && any(readers) && !any(is_informed[readers])
    }, logical(1))
    uninformed <- values[is_uninformed, ]
    if (nrow(uninformed) > 0) {
      levels <- unlist(lapply(names(categories), function(axis) {
        level <- unique(stats::na.omit(uninformed[[axis]]))
        if (length(level) > 0) cli::format_inline("{axis} {.val {level}}")
      }))
      for_levels <- if (length(levels) > 0) {
        paste0(" for ", paste(levels, collapse = ", "))
      } else {
        ""
      }
      labels <- unique(uninformed[["label"]])
      cli::cli_warn(c(
        "!" = "Nothing in the data informs the estimated Retention
        {.val {labels}} of fleet {.val {fleet}}{for_levels}.",
        "i" = "With {.val discard_mortality} 1, every discard dies, so
        retention does not change Z or any prediction the data are fit to.
        The gradient is 0.",
        "i" = "Set {.var estimation_type} to {.val constant}, or set
        {.val discard_mortality} below 1 from a study of discard survival.",
        "i" = find_rows
      ))
    }
  }
  invisible(TRUE)
}

# The rules of the Retention labels that are not labels of a form. The
# columns are described in "Module declarations" in R/modules.R. Retention is
# not required, because a fleet with no Retention rows keeps every fish.
# discard_mortality has 1 row for all ages or 1 per age, in every year or in
# each year. asymptote has 1 value or 1 per year, between 0 and 1, which
# check_fleet_parameter_sizes() checks. The form's labels follow the rules of
# the selectivity forms, such as 1 row per age for AgeSpecific.
retention_declaration <- list(
  forms = "selectivity_forms",
  owner = "fleet",
  required = FALSE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
    ~upper, ~schedule_only, ~is_input, ~process_mean, ~process_structures,
    "asymptote", NA, NA, FALSE, "logit", 0, 1, FALSE, FALSE, NA, NA,
    "discard_mortality", "each_or_all", NA, FALSE, "identity", -Inf, Inf,
    FALSE, FALSE, NA, NA
  )
)
