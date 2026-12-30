# Retention modules
#
# Retention is the share of a fleet's catch at age that it keeps. The rest is
# discarded, and `discard_mortality` is the share of discards that die. A
# fleet with no retention, neither Retention rows of its own nor those of
# another fleet it reads (add_shared_module()), keeps every fish it catches.
#
# Retention has the selectivity forms (R/module_selectivity.R), so a retention
# curve rises with age as a selectivity curve does, or is dome-shaped for a slot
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
#' The model gives the catch and retention of each category the fleet
#' fishes, since retention and discard mortality can differ by category.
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

#' Expected retained and discarded catch of 1 fleet, in its data's units
#'
#' Only for the dispositions the fleet has data of
#' (`observed_catch_retained_units` and `observed_catch_discarded_units` in its
#' fleet data), so the report of other fleets does not change. The discards are
#' all discarded fish, alive or dead, so discard mortality does not change them.
#' A fleet with no retention keeps every fish, so its retained catch is its
#' catch. check_discard_data() stops a fleet with no retention that has
#' discarded catch data, so a fleet with them has retention_quantities(). The
#' schedule core calls this in observation_predictions()
#' (R/core_schedule_step_year.R).
#'
#' The share retained or discarded, by weight or by numbers
#' (`observed_catch_retained_proportion_units` and
#' `observed_catch_discarded_proportion_units`), is that part of the catch
#' over the catch, each summed over ages first. In the schedule core, both
#' are summed over the categories the data set covers, so a share with NA on
#' an axis is the share of the summed catch, not the mean of the shares.
#' check_discard_data() stops a fleet with shares and no retention.
#'
#' @param quantities The fleet's catch quantities, with its
#'   retention_quantities() when it has retention.
#' @param fleet_data The fleet's data and settings (initialize_fleet()).
#' @return `quantities`, with `catch_retained_expected` and its log,
#'   `catch_discarded_expected` and its log,
#'   `catch_retained_proportion_expected` and
#'   `catch_discarded_proportion_expected`, for the types the fleet has.
#' @noRd
retained_and_discarded_expected <- function(quantities, fleet_data) {
  in_units <- function(name, units) {
    quantities[[paste0(name, if (units == "number") "_numbers" else "_weight")]]
  }
  if (utils::hasName(fleet_data, "observed_catch_retained_units")) {
    kept <- if (utils::hasName(quantities, "catch_retained_numbers")) {
      "catch_retained"
    } else {
      "catch"
    }
    quantities[["catch_retained_expected"]] <-
      in_units(kept, fleet_data[["observed_catch_retained_units"]])
    quantities[["log_catch_retained_expected"]] <-
      log(quantities[["catch_retained_expected"]])
  }
  if (utils::hasName(fleet_data, "observed_catch_discarded_units")) {
    quantities[["catch_discarded_expected"]] <- in_units(
      "catch_discarded", fleet_data[["observed_catch_discarded_units"]]
    )
    quantities[["log_catch_discarded_expected"]] <-
      log(quantities[["catch_discarded_expected"]])
  }
  for (part in c("catch_retained", "catch_discarded")) {
    units_name <- paste0("observed_", part, "_proportion_units")
    if (utils::hasName(fleet_data, units_name)) {
      units <- fleet_data[[units_name]]
      quantities[[paste0(part, "_proportion_expected")]] <-
        in_units(part, units) / in_units("catch", units)
    }
  }
  quantities
}

#' Expected compositions of the retained and discarded catch of 1 fleet
#'
#' Only for the compositions the fleet has data of, such as
#' `age_comp_retained` in its fleet data, so the report of other fleets does
#' not change. The numbers at age of each part, R C for the retained catch
#' and (1 - R) C for the discarded catch (retention_quantities()), become
#' compositions as the catch numbers at age do in composition_predictions()
#' and age_to_length_predictions() (R/core_compositions.R): ageing error moves
#' the age composition and conditional age-at-length to read ages, and the
#' age-to-length key moves the proportions at true age to length. A fleet
#' with no retention keeps every fish, so its retained numbers are its
#' catch numbers. check_discard_compositions() stops a fleet with no
#' retention that has discarded compositions, so a fleet with them has
#' retention_quantities(). The schedule core calls this in
#' observation_predictions() (R/core_schedule_step_year.R).
#'
#' @param fleet_data The fleet's data and settings (initialize_fleet()).
#' @param catch_and_index The fleet's catch quantities, with its
#'   retention_quantities() when it has retention.
#' @param age_to_length The fleet's age-to-length key, or NULL.
#' @return A list of the expected compositions of each part the fleet has
#'   data of: `agecomp_<part>_expected` and `agecomp_<part>_proportion`,
#'   `lengthcomp_<part>_expected` and `lengthcomp_<part>_proportion`, and
#'   `conditional_age_at_length_<part>_proportion`, where `<part>` is
#'   "retained" or "discarded".
#' @noRd
retained_and_discarded_compositions <- function(fleet_data, catch_and_index,
                                                age_to_length) {
  ageing_error <- if (utils::hasName(fleet_data, "ageing_error")) {
    fleet_data[["ageing_error"]]
  }
  quantities <- list()
  for (part in c("retained", "discarded")) {
    age_comp <- paste0("age_comp_", part)
    length_comp <- paste0("length_comp_", part)
    conditional <- paste0("conditional_age_at_length_", part)
    if (!any(utils::hasName(
      fleet_data, c(age_comp, length_comp, conditional)
    ))) {
      next
    }
    numbers_name <- paste0("catch_", part, "_numbers_at_age")
    numbers <- if (utils::hasName(catch_and_index, numbers_name)) {
      catch_and_index[[numbers_name]]
    } else {
      catch_and_index[["catch_numbers_at_age"]]
    }
    age_composition <- evaluate_age_comp(
      numbers, if (utils::hasName(fleet_data, age_comp)) fleet_data[[age_comp]]
    )
    if (utils::hasName(fleet_data, age_comp)) {
      expected <- age_composition[["expected"]]
      proportion <- age_composition[["proportion"]]
      if (!is.null(ageing_error)) {
        expected <- apply_ageing_error(expected, ageing_error)
        proportion <- apply_ageing_error(proportion, ageing_error)
      }
      quantities[[paste0("agecomp_", part, "_expected")]] <- expected
      quantities[[paste0("agecomp_", part, "_proportion")]] <- proportion
    }
    # The length composition uses true ages, as for all of the catch.
    if (utils::hasName(fleet_data, length_comp)) {
      length_composition <- evaluate_length_comp(
        age_composition[["proportion"]], age_to_length,
        fleet_data[[length_comp]]
      )
      quantities[[paste0("lengthcomp_", part, "_expected")]] <-
        length_composition[["expected"]]
      quantities[[paste0("lengthcomp_", part, "_proportion")]] <-
        length_composition[["proportion"]]
    }
    if (utils::hasName(fleet_data, conditional)) {
      observed <- fleet_data[[conditional]]
      quantities[[paste0(conditional, "_proportion")]] <-
        expected_conditional_age_at_length(
          numbers, age_to_length, observed[["year"]], observed[["length_bin"]],
          ageing_error = ageing_error
        )
    }
  }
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
#' Retained and discarded catch and compositions, and shares of the catch
#' retained or discarded, inform retention. Without them, and with
#' `discard_mortality` 1, which leaves Z unchanged, nothing informs
#' retention, and an estimated Retention value has a gradient of 0.
#' A retained composition is R C over the sum of R C, in which `asymptote`
#' cancels, so it informs the form's values only. This
#' warns, as check_initialize_inputs() does for Fmort in a year with a
#' catch of 0. Each category reads the more specific of 2 rows
#' (category_rows()), and a row with a timing of NA is read in every year. So
#' a value is informed when a category that reads it has retained or
#' discarded data above 0, or a share of its catch, that inform it in a year
#' it is read, or a `discard_mortality` below 1 in a year and age it is read.
#' An age of NA is every age, and a data row with NA on an axis covers every
#' level of it.
#'
#' Rows that share 1 estimate (`map_group`) are informed when 1 of them is. A
#' label with a process or a prior counts as informed, as the process ties
#' its values to each other and the prior scores them. The data of a fleet
#' that reads the retention of another fleet (add_shared_module()) inform the
#' rows of the fleet it reads from.
#'
#' @param parameters The parameter tibble.
#' @param categories The category table (category_table()).
#' @param data A FIMSFrame, or NULL for no retained or discarded data.
#' @param shared_modules The links of add_shared_module()
#'   (read_shared_modules()).
#' @noRd
check_retention_rows <- function(parameters,
                                 categories = tibble::tibble(.rows = 1),
                                 data = NULL,
                                 shared_modules = no_shared_modules) {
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
  # Retained and discarded data that inform retention: rows with a
  # disposition. An amount of 0 is left out of the likelihood (read_catch()),
  # so it informs nothing, and a composition with no count above 0 adds
  # nothing that depends on retention. A share of 0 is data, so it informs. A
  # missing value, NA, informs nothing either. Retention rows are by year, so
  # the data rows are read by their year, not their time within it.
  fit_rows <- if (is.null(data)) {
    tibble::tibble()
  } else {
    dplyr::mutate(get_data(data), timing = .data[["year"]])
  }
  fit_data_sets <- data_set_type(fit_rows)
  fit_rows <- fit_rows[which(
    fit_data_sets != fit_rows[["type"]] &
      (fit_rows[["observed"]] > 0 |
        (fit_data_sets %in% catch_share_types &
          fit_rows[["observed"]] != -999))
  ), ]
  # asymptote scales retention at every age, so it cancels in a retained
  # composition, R C over the sum of R C, and only the other rows inform it.
  fit_rows[["informs_asymptote"]] <- !(
    fit_rows[["type"]] %in% data_types_with("composition") &
      fit_rows[["disposition"]] %in% "retained"
  )
  # 1 row per fleet, year, axis levels and kind, as the bins of a
  # composition inform the same values.
  fit_rows <- dplyr::distinct(fit_rows[intersect(
    c("fleet", "timing", names(categories), "informs_asymptote"),
    names(fit_rows)
  )])
  # Whether 2 timings share a year, or 2 ages are the same age. NA is every
  # year or age.
  overlaps <- function(level, other) {
    is.na(level) | is.na(other) | level == other
  }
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
    # specific of 2 (category_rows()).
    values <- rows[of_fleet & is_value, ]
    read <- category_rows(
      values, categories, paste(values[["label"]], value_keys(values))
    )[["rows"]]
    is_dead <- values[["label"]] %in% "discard_mortality"
    # The retained or discarded data rows of the fleet, and of the fleets that
    # read its retention, that cover each category. On an axis, a data row
    # with NA covers every level.
    sharing_fleets <- shared_modules[["fleet"]][
      shared_modules[["module_name"]] == "Retention" &
        shared_modules[["shared_from"]] == fleet
    ]
    fleet_fit_rows <- fit_rows[
      fit_rows[["fleet"]] %in% c(fleet, sharing_fleets),
    ]
    is_covering <- lapply(seq_len(nrow(categories)), function(category) {
      vapply(seq_len(nrow(fleet_fit_rows)), function(row) {
        category %in% categories_covered(categories, fleet_fit_rows[row, ])
      }, logical(1))
    })
    # A row is informed when a category that reads it has retained or
    # discarded data above 0, or a share, that inform it in a year it is
    # read, or reads a discard_mortality below 1 in a year and age it is
    # read, through which retention changes Z.
    is_estimated_value <- is_estimated[of_fleet & is_value]
    readers <- lapply(seq_len(nrow(values)), function(row) {
      which(vapply(read, `%in%`, logical(1), x = row))
    })
    is_informed <- vapply(seq_len(nrow(values)), function(row) {
      timing <- values[["timing"]][row]
      age <- values[["age"]][row]
      informs_value <- fleet_fit_rows[["informs_asymptote"]] |
        !values[["label"]][row] %in% "asymptote"
      any(vapply(readers[[row]], function(category) {
        dead <- intersect(read[[category]], which(is_dead))
        dead <- dead[overlaps(values[["timing"]][dead], timing) &
          overlaps(values[["age"]][dead], age)]
        fit_timings <- fleet_fit_rows[["timing"]][
          is_covering[[category]] & informs_value
        ]
        any(!values[["value"]][dead] %in% 1) ||
          any(overlaps(fit_timings, timing))
      }, logical(1)))
    }, logical(1))
    # Rows of 1 label with the same map level share 1 estimate, which is
    # informed when 1 of them is. A process or prior on a label also informs
    # its rows.
    estimate <- paste(
      values[["label"]],
      map_levels(is_estimated_value, values[["map_group"]])
    )
    # A process or prior names its target by the natural label, such as
    # asymptote, or by the label on the scale it is estimated on, such as
    # logit_asymptote for logit(asymptote) ~ ...
    targets <- rows[["target_label"]][of_fleet]
    has_density <- values[["label"]] %in% targets |
      working_label(values) %in% targets
    is_uninformed <- is_estimated_value & lengths(readers) > 0 &
      !is_informed & !has_density &
      !estimate %in% estimate[is_estimated_value & is_informed]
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
      ages <- unique(stats::na.omit(uninformed[["age"]]))
      ages <- ages[order(ages)]
      at_ages <- if (length(ages) > 0) {
        cli::format_inline(
          " at {cli::qty(length(ages))}age{?s} {year_ranges(ages)}"
        )
      } else {
        ""
      }
      years <- unique(stats::na.omit(uninformed[["timing"]]))
      years <- years[order(years)]
      in_years <- if (length(years) > 0) {
        cli::format_inline(
          " in {cli::qty(length(years))}year{?s} {year_ranges(years)}"
        )
      } else {
        ""
      }
      labels <- unique(uninformed[["label"]])
      cli::cli_warn(c(
        "!" = "Nothing in the data informs the estimated Retention
        {.val {labels}} of fleet
        {.val {fleet}}{for_levels}{at_ages}{in_years}.",
        "i" = "With {.val discard_mortality} 1, every discard dies, so
        retention does not change Z or any prediction the data are fit to.
        The gradient is 0.",
        "i" = "Set {.var estimation_type} to {.val constant}, set
        {.val discard_mortality} below 1 from a study of discard survival,
        or fit retained or discarded catch or compositions: rows with the
        {.var disposition} {.val retained} or {.val discarded}.",
        "i" = if ("asymptote" %in% labels) {
          "Retained compositions do not inform {.val asymptote}. It scales
          retention at every age, so it cancels in the proportions of the
          retained catch."
        },
        "i" = find_rows
      ))
    }
  }
  invisible(TRUE)
}

#' Check the catch, retained and discarded catch data of each fleet
#'
#' Retained and discarded catch are catch rows with the `disposition`
#' "retained" or "discarded", and they are parts of the catch, the catch
#' rows with no disposition. So in a year, a catch of 0 stops when it covers
#' retained or discarded catch above 0, and a catch above 0 stops when a
#' retained and a discarded catch of 0 both cover it.
#'
#' On an axis, NA is the sum over the levels, so a row covers another when,
#' on every axis, its level is NA or the same. A catch of 0 in 1 area does
#' not contradict retained catch in another. Nor does a catch above 0 of
#' both sexes with retained and discarded catch of males both 0, as the
#' fleet may have caught females.
#'
#' A fleet with no retention keeps every fish, so it has no discards, and
#' data that imply discards cannot be fit. This stops for:
#' - discarded catch rows, whose expected value would be 0.
#' - catch and retained catch given in the same year, 0 included, which
#'   would both be its whole catch when they are at the same axis levels.
#' - shares of the catch retained or discarded. Without Retention rows the
#'   fleet keeps all of its catch, so its share retained is 1 and its share
#'   discarded is 0.
#' A fleet with only catch, or only retained catch, never stops here.
#'
#' Shares are not amounts, so the rules for a catch of 0 and for parts that
#' contradict the catch read only the catch, retained and discarded catch.
#'
#' A fleet with Retention rows and catch, retained and discarded catch above
#' 0 in the same year gets a warning: the catch may be counted twice in the
#' likelihood, as it is when the discards are the catch minus the retained
#' catch. With catch and exactly 1 of its parts above 0 in a year, it gets a
#' message instead: the part is in the catch, so the 2 are not independent. A
#' share counts as its part in both, given when it is not -999, as a share of
#' 0 is data. A fleet with discarded catch above 0 or shares, and
#' `discard_mortality` 1 in every row, gets a message, as every discarded
#' fish then dies.
#'
#' The stop for discards is by fleet and year, whatever the axis levels of
#' the rows. The warning and the message for 1 part are by year and catch
#' row: a part counts for a catch row when their levels overlap, the same
#' level or NA on every axis. Catch of females and retained catch of males
#' do not overlap, so they are independent. Rows of -999 or NA are missing,
#' so they do not count, apart from the stop for discarded catch rows. A 0
#' is left out of the likelihood (read_catch()), so it does not count as
#' fit.
#'
#' A fleet that reads the retention of another fleet (add_shared_module())
#' has that fleet's Retention rows.
#'
#' @param parameters The parameter tibble.
#' @param data A FIMSFrame.
#' @param shared_modules The links of add_shared_module()
#'   (read_shared_modules()).
#' @noRd
check_discard_data <- function(parameters, data,
                               shared_modules = no_shared_modules) {
  parameters <- add_process_columns(parameters)
  retention_rows <- parameters[parameters[["module_name"]] %in% "Retention", ]
  # The rows of a year are compared with each other and with the Retention
  # rows by year, so each is read by its year, not its time within it.
  data_rows <- dplyr::mutate(get_data(data), timing = .data[["year"]])
  # Below, `type` is the data set type, such as "catch", "catch_retained" or
  # "catch_discarded_proportion".
  catch_rows <- with_data_set_types(
    data_rows[data_rows[["type"]] %in% "catch", ]
  )
  for (fleet in unique(catch_rows[["fleet"]])) {
    find_data_rows <- "Find the rows with {.code dplyr::filter(get_data(data),
      fleet == \"{fleet}\", type == \"catch\")}."
    # The fleet whose Retention rows this fleet reads, itself unless it reads
    # them from another fleet.
    retention_fleet <- module_owner(shared_modules, "Retention", fleet)
    fleet_rows <- catch_rows[catch_rows[["fleet"]] %in% fleet, ]
    share_rows <- fleet_rows[fleet_rows[["type"]] %in% catch_share_types, ]
    has_shares <- nrow(share_rows) > 0
    fleet_rows <- fleet_rows[fleet_rows[["type"]] %in% catch_amount_types, ]
    # A value of NA is left to the check of finite values, which names it.
    given_rows <- fleet_rows[which(fleet_rows[["observed"]] != -999), ]
    # The axes with a level in the fleet's catch rows.
    axes <- Filter(function(column) {
      any(!is.na(fleet_rows[[column]]))
    }, setdiff(names(fleet_rows), data_columns))
    # Each catch row with the retained and discarded rows of its year.
    pairs <- dplyr::inner_join(
      given_rows[given_rows[["type"]] == "catch", ],
      given_rows[given_rows[["type"]] != "catch", ],
      by = "timing", suffix = c("", "_part"), relationship = "many-to-many"
    )
    # The axis levels of the rows of each pair, such as ' with sex "male"',
    # with braces doubled for cli.
    with_levels <- function(suffix) {
      if (length(axes) == 0 || nrow(pairs) == 0) {
        return(rep("", nrow(pairs)))
      }
      levels <- lapply(axes, function(axis) {
        level <- as.character(pairs[[paste0(axis, suffix)]])
        paste(axis, encodeString(level, quote = "\""))
      })
      text <- paste0(" with ", do.call(paste, c(levels, sep = ", ")))
      gsub("([{}])", "\\1\\1", text)
    }
    pairs[["catch_levels"]] <- with_levels("")
    pairs[["part_levels"]] <- with_levels("_part")
    # Whether the catch row of each pair covers the other row, or the reverse.
    # On an axis, NA is the sum over the levels, so a row covers another when,
    # on every axis, its level is NA or the same.
    covers <- function(outer, inner) {
      Reduce(`&`, lapply(axes, function(axis) {
        outer_level <- pairs[[paste0(axis, outer)]]
        inner_level <- pairs[[paste0(axis, inner)]]
        is.na(outer_level) | (!is.na(inner_level) & outer_level == inner_level)
      }), rep(TRUE, nrow(pairs)))
    }
    # A catch of 0 that covers retained or discarded catch above 0.
    zero_catch <- pairs[pairs[["observed"]] == 0 &
      pairs[["observed_part"]] > 0 & covers("", "_part"), ]
    # A catch above 0 that a retained and a discarded catch of 0 both cover.
    zero_parts <- pairs[pairs[["observed"]] > 0 &
      pairs[["observed_part"]] == 0 & covers("_part", ""), ] |>
      dplyr::summarize(
        retained_levels = .data[["part_levels"]][
          .data[["type_part"]] == "catch_retained"
        ][1],
        discarded_levels = .data[["part_levels"]][
          .data[["type_part"]] == "catch_discarded"
        ][1],
        .by = c("timing", "catch_levels")
      ) |>
      dplyr::filter(
        !is.na(.data[["retained_levels"]]),
        !is.na(.data[["discarded_levels"]])
      )
    # Each contradiction as a line of the message, in each of its years.
    contradictions <- dplyr::bind_rows(
      tibble::tibble(
        timing = zero_catch[["timing"]],
        line = sprintf(
          "Catch%s is 0, and %s%s is above 0",
          zero_catch[["catch_levels"]],
          catch_amount_words[zero_catch[["type_part"]]],
          zero_catch[["part_levels"]]
        )
      ),
      tibble::tibble(
        timing = zero_parts[["timing"]],
        line = sprintf(
          "Catch%s is above 0, and retained catch%s and discarded catch%s
          are both 0",
          zero_parts[["catch_levels"]], zero_parts[["retained_levels"]],
          zero_parts[["discarded_levels"]]
        )
      )
    )
    if (nrow(contradictions) > 0) {
      in_years <- function(years) {
        years <- sort(unique(years))
        paste(if (length(years) > 1) "years" else "year", year_ranges(years))
      }
      lines <- dplyr::summarize(
        contradictions,
        years = in_years(.data[["timing"]]),
        .by = "line"
      )
      bullets <- stats::setNames(
        sprintf("%s, in %s.", lines[["line"]], lines[["years"]]),
        rep("*", nrow(lines))
      )
      part_types <- c("catch_retained", "catch_discarded")
      parts <- catch_amount_words[part_types[
        part_types %in% zero_catch[["type_part"]] | nrow(zero_parts) > 0
      ]]
      cli::cli_abort(c(
        "x" = "Fleet {.val {fleet}} has catch that contradicts its
        {.or {parts}}.",
        bullets,
        "i" = "Retained and discarded catch are parts of the catch, so they
        are 0 where the catch is 0, and the catch is 0 where both are 0. A row
        with NA on an axis is the sum over its levels.",
        "i" = "Correct the values, or use -999 for a value that is not known.",
        "i" = find_data_rows
      ))
    }
    # In each year, the types given above 0, which are fit, and the types
    # given only as 0.
    years <- given_rows |>
      dplyr::summarize(
        fit = list(unique(.data[["type"]][.data[["observed"]] > 0])),
        zero = list(setdiff(
          .data[["type"]], .data[["type"]][.data[["observed"]] > 0]
        )),
        .by = "timing"
      ) |>
      dplyr::arrange(.data[["timing"]])
    has <- function(types, data_type) {
      vapply(types, `%in%`, logical(1), x = data_type)
    }
    if (!retention_fleet %in% retention_rows[["fleet"]]) {
      has_discards <- "catch_discarded" %in% fleet_rows[["type"]]
      is_given <- function(data_type) {
        has(years[["fit"]], data_type) | has(years[["zero"]], data_type)
      }
      both_years <- years[["timing"]][
        is_given("catch") & is_given("catch_retained")
      ]
      if (has_discards || has_shares || length(both_years) > 0) {
        implies_discards <- has_discards || length(both_years) > 0
        data_words <- if (implies_discards) {
          "data that imply discards"
        } else {
          "shares of its catch retained or discarded"
        }
        fit_what <- if (implies_discards) "discards" else "shares"
        cli::cli_abort(c(
          "x" = "Fleet {.val {fleet}} has {data_words}, but no Retention
          parameters (rows from {.fn setup_default_Retention}).",
          "i" = "Retention parameters set the share of the catch a fleet
          keeps. Without them, it keeps every fish.",
          "i" = if (has_discards) {
            "It has discarded catch, catch rows with the {.var disposition}
            {.val discarded}."
          },
          "i" = if (has_shares) {
            "It has shares of its catch retained or discarded, catch rows
            with the {.var unit} {.or {.val {share_units}}}. As it keeps all
            of its catch, its share retained is 1 and its share discarded is
            0."
          },
          "i" = if (length(both_years) > 0) {
            "It has catch and retained catch for
            {cli::qty(length(both_years))}year{?s} {year_ranges(both_years)}."
          },
          "i" = "To fit {fit_what}, add Retention parameters:
          {.code parameters <- dplyr::bind_rows(parameters,
          setup_default_Retention(data, \"{fleet}\"))}, or read another
          fleet's with {.fn add_shared_module}.",
          "i" = if (has_discards) {
            "Or give dead discards as the {.val catch} of a separate fleet."
          },
          "i" = if (length(both_years) > 0) {
            "Or give catch or retained catch in each year, not both."
          },
          "i" = find_data_rows
        ))
      }
      next
    }
    # The parts above 0 that each catch row above 0 overlaps, in its year. A
    # share counts as its part, such as the share discarded as discarded
    # catch, as with the catch it gives that part. A share of 0 is data, so
    # it counts. On every axis, the 2 rows have the same level or 1 of them
    # has NA, the sum over the axis. A part is fit on its own and again
    # inside the catch it overlaps.
    given_shares <- share_rows[which(share_rows[["observed"]] != -999), ]
    part_pairs <- dplyr::bind_rows(
      pairs[pairs[["observed_part"]] > 0, ],
      dplyr::inner_join(
        given_rows[given_rows[["type"]] == "catch", ], given_shares,
        by = "timing", suffix = c("", "_part"), relationship = "many-to-many"
      )
    )
    part_pairs[["part"]] <- sub("_proportion$", "", part_pairs[["type_part"]])
    overlaps <- Reduce(`&`, lapply(axes, function(axis) {
      level <- part_pairs[[axis]]
      part_level <- part_pairs[[paste0(axis, "_part")]]
      is.na(level) | is.na(part_level) | level == part_level
    }), rep(TRUE, nrow(part_pairs)))
    part_pairs <- part_pairs[part_pairs[["observed"]] > 0 & overlaps, ]
    # 1 row per catch row: its year and its levels on the axes.
    fit_parts <- dplyr::summarize(
      part_pairs,
      has_retained = any(.data[["part"]] == "catch_retained"),
      has_discarded = any(.data[["part"]] == "catch_discarded"),
      .by = dplyr::all_of(c("timing", axes))
    )
    years_with <- function(is_year) {
      years <- unique(fit_parts[["timing"]][is_year])
      years[order(years)]
    }
    all_years <- years_with(
      fit_parts[["has_retained"]] & fit_parts[["has_discarded"]]
    )
    if (length(all_years) > 0) {
      cli::cli_warn(c(
        "!" = "Fleet {.val {fleet}} has catch, retained catch and discarded
        catch, or shares of them, for {cli::qty(length(all_years))}year{?s}
        {year_ranges(all_years)}.",
        "i" = "Catch is retained plus discarded catch, and a share is a part
        over the catch. If the discards are the catch minus the retained
        catch, the catch is counted twice in the likelihood.",
        "i" = "If so, leave out 1 of the 3 in those years.",
        "i" = find_data_rows
      ))
    }
    # Years in which a catch row overlaps exactly 1 of its parts, and the
    # data that give the part then, such as "retained catch" or "share
    # retained".
    retained_years <- years_with(
      fit_parts[["has_retained"]] & !fit_parts[["has_discarded"]]
    )
    discarded_years <- years_with(
      !fit_parts[["has_retained"]] & fit_parts[["has_discarded"]]
    )
    part_words <- function(part, years) {
      types <- part_pairs[["type_part"]][
        part_pairs[["part"]] == part & part_pairs[["timing"]] %in% years
      ]
      c(catch_amount_words, catch_share_words)[unique(types)]
    }
    retained_words <- part_words("catch_retained", retained_years)
    discarded_words <- part_words("catch_discarded", discarded_years)
    # A share fit with dbeta has a precision, not an SD.
    beta_shares <- unique(share_rows[["type"]][
      grepl("dbeta(", share_rows[["uncertainty"]], fixed = TRUE)
    ])
    precision_hint <- function(words) {
      if (any(names(words) %in% beta_shares)) {
        cli::format_inline(", or a smaller {.code precision} for {.code dbeta}")
      } else {
        ""
      }
    }
    retained_hint <- precision_hint(retained_words)
    discarded_hint <- precision_hint(discarded_words)
    if (length(retained_years) > 0 || length(discarded_years) > 0) {
      cli::cli_inform(c(
        "i" = if (length(retained_years) > 0) {
          "Fleet {.val {fleet}} fits its total catch with its
          {.or {retained_words}} in {cli::qty(length(retained_years))}year{?s}
          {year_ranges(retained_years)}."
        },
        "i" = if (length(retained_years) > 0) {
          "The total catch includes the retained catch, so the 2 are not
          independent. To down-weight one, give it a larger SD in its
          {.var uncertainty} formula{retained_hint}."
        },
        "i" = if (length(discarded_years) > 0) {
          "Fleet {.val {fleet}} fits its total catch with its
          {.or {discarded_words}} in
          {cli::qty(length(discarded_years))}year{?s}
          {year_ranges(discarded_years)}."
        },
        "i" = if (length(discarded_years) > 0) {
          "The total catch includes the discarded catch, so the 2 are not
          independent. To down-weight one, give it a larger SD in its
          {.var uncertainty} formula{discarded_hint}."
        }
      ))
    }
    discard_mortality <- retention_rows[["value"]][
      retention_rows[["fleet"]] %in% retention_fleet &
        retention_rows[["label"]] %in% "discard_mortality" &
        is.na(retention_rows[["target_label"]])
    ]
    has_discard_values <- any(
      given_rows[["type"]] == "catch_discarded" & given_rows[["observed"]] > 0
    )
    has_share_values <- nrow(given_shares) > 0
    if ((has_discard_values || has_share_values) &&
      all(discard_mortality %in% 1)) {
      fit_words <- c(
        if (has_discard_values) "discarded catch",
        if (has_share_values) "shares of its catch retained or discarded"
      )
      cli::cli_inform(c(
        "i" = "Fleet {.val {fleet}} fits {.and {fit_words}} with
        {.val discard_mortality} 1, which means every discarded fish dies.",
        "i" = "Expected discarded catch and expected shares of the catch count
        every discarded fish, alive or dead, so the data do not tell how many
        die. Set
        {.val discard_mortality} below 1, from a study of discard survival,
        when some discards live. Keep it at 1 when the discarded catch counts
        only the discards that die.",
        "i" = "Find the rows with {.code dplyr::filter(parameters,
        module_name == \"Retention\", fleet == \"{fleet}\",
        label == \"discard_mortality\")}."
      ))
    }
  }
  invisible(TRUE)
}

#' Check the compositions of the retained and discarded catch of each fleet
#'
#' Compositions with the `disposition` "retained" or "discarded" are of those
#' parts of the catch, and compositions with no disposition of all of it.
#' Each composition type, age, length or conditional age-at-length, is
#' checked on its own. Rows of -999 are missing, so they do not count, apart
#' from the stop for discarded compositions, as in check_discard_data().
#'
#' A fleet with no retention keeps every fish, so it has no discards, and
#' data that imply discards cannot be fit. This stops for:
#' - discarded compositions, whose expected discards would be 0.
#' - compositions of all of the catch and of the retained catch of 1 type
#'   in the same year. Like the stop in check_discard_data(), it is by fleet
#'   and year, whatever the axis levels of the rows.
#' Retained compositions alone are compared with its catch, as its retained
#' catch is (retained_and_discarded_compositions()).
#'
#' A fleet with Retention rows and compositions of 1 type of all of the
#' catch, the retained and the discarded catch in the same year gets a
#' warning: the same fish may be counted twice in the likelihood. With
#' compositions of 1 type of all of the catch and of exactly 1 of its parts
#' in a year, it gets a message instead: the part is in the catch, so the 2
#' are not independent. As in check_discard_data(), the warning and the
#' message count a part only where its levels overlap those of the
#' composition of all of the catch, the same level or NA on every axis.
#' Compositions of all of the catch of females and of the retained catch of
#' males are independent. A fleet with Retention rows whose only catch
#' given is retained catch, and that has compositions with no disposition,
#' gets a message: those are compared with all of its catch, which its
#' catch data do not give, while samples of landings are of the retained
#' catch.
#'
#' @param parameters The parameter tibble.
#' @param data A FIMSFrame.
#' @param shared_modules The links of add_shared_module()
#'   (read_shared_modules()). A fleet that reads the retention of another
#'   fleet has retention.
#' @noRd
check_discard_compositions <- function(parameters, data,
                                       shared_modules = no_shared_modules) {
  # The rows of a year are compared by year, not their time within it.
  data_rows <- dplyr::mutate(get_data(data), timing = .data[["year"]])
  if (!"disposition" %in% names(data_rows)) {
    return(invisible(TRUE))
  }
  retention_fleets <- module_fleets(parameters, shared_modules, "Retention")
  composition_rows <- data_rows[
    data_rows[["type"]] %in% data_types_with("composition"),
  ]
  # The types and years of some rows, such as "age composition in years
  # 1-10", 1 bullet per type.
  in_years <- function(rows) {
    types <- unique(rows[["type"]])
    bullets <- vapply(types[order(types)], function(type) {
      years <- unique(rows[["timing"]][rows[["type"]] == type])
      years <- years[order(years)]
      cli::format_inline(
        "{composition_words[[type]]} in {cli::qty(length(years))}year{?s}
        {year_ranges(years)}"
      )
    }, character(1))
    stats::setNames(bullets, rep("*", length(bullets)))
  }
  for (fleet in unique(composition_rows[["fleet"]])) {
    find_rows <- "Find the rows with {.code dplyr::filter(get_data(data),
      fleet == \"{fleet}\", type %in% c(\"age_comp\", \"length_comp\",
      \"conditional_age_at_length\"))}."
    fleet_rows <- composition_rows[composition_rows[["fleet"]] %in% fleet, ]
    given_rows <- fleet_rows[fleet_rows[["observed"]] != -999, ]
    if (!fleet %in% retention_fleets) {
      discarded <- fleet_rows[fleet_rows[["disposition"]] %in% "discarded", ]
      # Compositions of all of the catch and of the retained catch of 1 type
      # in 1 year, at any axis levels.
      # TODO: To check by axis level, group by year and overlapping levels: the
      # same level, or a level and NA, which sums over the axis.
      both <- given_rows |>
        dplyr::filter(
          is.na(.data[["disposition"]]) | .data[["disposition"]] == "retained"
        ) |>
        dplyr::filter(
          dplyr::n_distinct(.data[["disposition"]]) == 2,
          .by = c("type", "timing")
        )
      if (nrow(discarded) > 0 || nrow(both) > 0) {
        cli::cli_abort(c(
          "x" = "Fleet {.val {fleet}} has data that imply discards, but no
          Retention parameters (rows from {.fn setup_default_Retention}).",
          "i" = "Retention parameters set the share of the catch a fleet
          keeps. Without them, it keeps every fish.",
          "i" = if (nrow(discarded) > 0) {
            "It has
            {.and {composition_words[unique(data_set_type(discarded))]}}
            data, rows with the {.var disposition} {.val discarded}."
          },
          "i" = if (nrow(both) > 0) {
            "It has compositions of all of its catch and of its retained catch
            of 1 type in the same year, at any axis levels:"
          },
          if (nrow(both) > 0) in_years(both),
          "i" = "To fit discards, add Retention parameters:
          {.code parameters <- dplyr::bind_rows(parameters,
          setup_default_Retention(data, \"{fleet}\"))}, or read another
          fleet's with {.fn add_shared_module}.",
          "i" = if (nrow(both) > 0) {
            "Or give compositions of all of the catch or of the retained catch
            in each year, not both."
          },
          "i" = find_rows
        ))
      }
      next
    }
    # The axes with a level in the fleet's composition rows.
    axes <- Filter(function(column) {
      any(!is.na(fleet_rows[[column]]))
    }, setdiff(names(fleet_rows), data_columns))
    # Each composition of all of the catch, by type, year and axis levels,
    # with the parts of its type and year whose levels overlap it. On every
    # axis, the 2 have the same level or 1 of them has NA, the sum over the
    # axis. A part is fit on its own and again inside the catch it overlaps.
    composition_sets <- dplyr::distinct(
      given_rows,
      dplyr::across(dplyr::all_of(c("type", "timing", "disposition", axes)))
    )
    pairs <- dplyr::inner_join(
      composition_sets[is.na(composition_sets[["disposition"]]), ],
      composition_sets[!is.na(composition_sets[["disposition"]]), ],
      by = c("type", "timing"), suffix = c("", "_part"),
      relationship = "many-to-many"
    )
    overlaps <- Reduce(`&`, lapply(axes, function(axis) {
      level <- pairs[[axis]]
      part_level <- pairs[[paste0(axis, "_part")]]
      is.na(level) | is.na(part_level) | level == part_level
    }), rep(TRUE, nrow(pairs)))
    fit_parts <- pairs[overlaps, ] |>
      dplyr::summarize(
        has_retained = any(.data[["disposition_part"]] == "retained"),
        has_discarded = any(.data[["disposition_part"]] == "discarded"),
        .by = dplyr::all_of(c("type", "timing", axes))
      )
    all_three <- fit_parts[
      fit_parts[["has_retained"]] & fit_parts[["has_discarded"]],
    ]
    if (nrow(all_three) > 0) {
      cli::cli_warn(c(
        "!" = "Fleet {.val {fleet}} has compositions of its catch, retained
        catch and discarded catch of 1 type in 1 year:",
        in_years(all_three),
        "i" = "Catch is retained plus discarded catch. If the samples of all
        of the catch hold the retained or discarded samples, the same fish
        are counted twice in the likelihood.",
        "i" = "If so, leave out 1 of the 3 in those years.",
        "i" = find_rows
      ))
    }
    # The part in each type and year where a composition of all of the catch
    # overlaps exactly 1 of its parts.
    one_part <- dplyr::bind_rows(
      dplyr::mutate(
        fit_parts[fit_parts[["has_retained"]] & !fit_parts[["has_discarded"]], ],
        disposition = "retained"
      ),
      dplyr::mutate(
        fit_parts[!fit_parts[["has_retained"]] & fit_parts[["has_discarded"]], ],
        disposition = "discarded"
      )
    )
    one_part_sets <- dplyr::distinct(
      one_part, .data[["type"]], .data[["disposition"]]
    )
    for (row in seq_len(nrow(one_part_sets))) {
      type <- one_part_sets[["type"]][row]
      part <- one_part_sets[["disposition"]][row]
      years <- unique(one_part[["timing"]][
        one_part[["type"]] == type & one_part[["disposition"]] == part
      ])
      years <- years[order(years)]
      cli::cli_inform(c(
        "i" = "Fleet {.val {fleet}} fits its {composition_words[[type]]} data
        of the total catch with those of the {part} catch in
        {cli::qty(length(years))}year{?s} {year_ranges(years)}.",
        "i" = "The {part} catch is part of the total catch, so the 2 are not
        independent. To down-weight one, give it a smaller {.code size} in its
        {.var uncertainty} formula. {.code size} applies to compositions given
        as proportions."
      ))
    }
    catch_dispositions <- data_rows[["disposition"]][
      data_rows[["fleet"]] %in% fleet & data_rows[["type"]] %in% "catch" &
        data_rows[["observed"]] != -999
    ]
    all_catch_types <- unique(
      given_rows[["type"]][is.na(given_rows[["disposition"]])]
    )
    if (length(catch_dispositions) > 0 &&
      all(catch_dispositions %in% "retained") &&
      length(all_catch_types) > 0) {
      words <- composition_words[all_catch_types]
      cli::cli_inform(c(
        "i" = "Fleet {.val {fleet}} gives only retained catch, but its
        {.and {words}} data with no {.var disposition} are compared with all
        of its catch, kept and discarded.",
        "i" = "For samples of the catch kept, such as from landings, give
        those rows the {.var disposition} {.val retained}, and compare them
        with the retained quantity, such as
        {.val agecomp_retained_proportion}.",
        "i" = "Find the rows with {.code dplyr::filter(get_data(data),
        fleet == \"{fleet}\", type %in% c(\"age_comp\", \"length_comp\",
        \"conditional_age_at_length\"), is.na(disposition))}."
      ))
    }
  }
  invisible(TRUE)
}

# The rules of the Retention labels that are not labels of a form. The
# columns are described in "Module declarations" in R/module_registry.R.
# Retention is not required, because a fleet with no retention keeps every
# fish. discard_mortality has 1 row for all ages or 1 per age, in every year or
# in each year. asymptote has 1 value or 1 per year, between 0 and 1, which
# check_fleet_parameter_sizes() checks. The form's labels follow the rules of
# the selectivity forms, such as 1 row per age for AgeSpecific.
retention_declaration <- list(
  forms = "selectivity_forms",
  owner = "fleet",
  required = FALSE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower, ~upper,
    ~is_input, ~process_mean, ~process_structures,
    "asymptote", NA, NA, FALSE, "logit", 0, 1, FALSE, NA, NA,
    "discard_mortality", "each_or_all", NA, FALSE, "identity", -Inf, Inf, FALSE,
    NA, NA
  )
)
