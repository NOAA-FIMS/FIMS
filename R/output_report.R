# Reporting
#
# report_model() reports each quantity as a list with 1 element per
# population (population quantities) or per fleet (fleet quantities). The
# schedule core adds 1 element per category after the population's pooled
# value, and 1 per data component with axis levels after the fleets.
# Matrices are flattened by year, then age or length, the layout
# get_estimates() reads. A fleet without a quantity (for example no length
# data) has an empty element. Standard errors (ADREPORT) are on the same
# quantities, with the fleets' values stacked into 1 vector per quantity.
#
# RTMB's REPORT() and ADREPORT() name each quantity after the variable passed
# to them, so report_list() creates a variable with the right name for each
# list element.

# The dimensions of each quantity in the get_estimates() table, which labels
# every value with its year, age and length bin. Matrices are flattened by
# year (flatten_by_year()).
# - "year": 1 value per year.
# - "year_bin": years by the population's bins, the ages or, in a
#   length-structured model, the population length bins. get_estimates()
#   gives each value its `age` or `length` (value_dimensions()). A
#   length-structured model names these quantities by length bin
#   (by_length_bin()).
# - "year_age": years by ages, for the age compositions.
# - "year_length": years by the fleet's length bins.
# - "conditional_age_at_length": 1 row per year and length bin with
#   conditional age-at-length data, by ages. The retained and discarded
#   quantities have the rows of their own data, such as
#   conditional_age_at_length_retained.
# - "observations": 1 value per observation of a data set. Only a data type's
#   own quantities have it (`quantities` in its entry).
# Population quantities cover the model years, some with 1 more year for the
# start of the year after the last model year. Fleet quantities cover the
# model years. A reported quantity left out of the table is listed in `skip`
# in derived_quantity_rows() (R/output_estimates.R).
quantity_dimensions <- c(
  # Population quantities
  biomass = "year",
  expected_recruitment = "year",
  mortality_F = "year_bin",
  mortality_F_capture = "year_bin",
  mortality_M = "year_bin",
  mortality_Z = "year_bin",
  numbers_at_age = "year_bin",
  proportion_mature_at_age = "year_bin",
  spawning_biomass = "year",
  sum_selectivity = "year_bin",
  total_catch_numbers = "year",
  total_catch_weight = "year",
  unfished_biomass = "year",
  unfished_numbers_at_age = "year_bin",
  unfished_spawning_biomass = "year",
  spawning_biomass_ratio = "year",
  # Fleet quantities
  catch_numbers_at_age = "year_bin",
  catch_weight_at_age = "year_bin",
  index_numbers_at_age = "year_bin",
  index_weight_at_age = "year_bin",
  catch_numbers = "year",
  catch_weight = "year",
  index_numbers = "year",
  index_weight = "year",
  catch_expected = "year",
  index_expected = "year",
  log_catch_expected = "year",
  log_index_expected = "year",
  catch_retained_numbers_at_age = "year_bin",
  catch_retained_weight_at_age = "year_bin",
  catch_discarded_numbers_at_age = "year_bin",
  catch_discarded_weight_at_age = "year_bin",
  catch_discarded_dead_numbers_at_age = "year_bin",
  catch_discarded_dead_weight_at_age = "year_bin",
  catch_retained_numbers = "year",
  catch_retained_weight = "year",
  catch_discarded_numbers = "year",
  catch_discarded_weight = "year",
  catch_discarded_dead_numbers = "year",
  catch_discarded_dead_weight = "year",
  catch_retained_expected = "year",
  log_catch_retained_expected = "year",
  catch_discarded_expected = "year",
  log_catch_discarded_expected = "year",
  catch_retained_proportion_expected = "year",
  catch_discarded_proportion_expected = "year",
  agecomp_expected = "year_age",
  agecomp_proportion = "year_age",
  lengthcomp_expected = "year_length",
  lengthcomp_proportion = "year_length",
  catch_numbers_at_length = "year_length",
  index_numbers_at_length = "year_length",
  conditional_age_at_length_proportion = "conditional_age_at_length",
  agecomp_retained_expected = "year_age",
  agecomp_retained_proportion = "year_age",
  lengthcomp_retained_expected = "year_length",
  lengthcomp_retained_proportion = "year_length",
  conditional_age_at_length_retained_proportion = "conditional_age_at_length",
  agecomp_discarded_expected = "year_age",
  agecomp_discarded_proportion = "year_age",
  lengthcomp_discarded_expected = "year_length",
  lengthcomp_discarded_proportion = "year_length",
  conditional_age_at_length_discarded_proportion = "conditional_age_at_length"
)

#' Report the model's quantities
#'
#' Nothing here changes the likelihood. The dimensions of each quantity in
#' the get_estimates() table are in `quantity_dimensions` above.
#'
#' @param model_data The `model_data` element of initialize_fims().
#' @param model Output of model_predictions().
#' @param likelihood Output of model_likelihood().
#' @noRd
report_model <- function(model_data, model, likelihood) {
  # RTMB: lets c() keep AD values when the first fleet's value is empty, as
  # for a fleet without length data. Base c() would drop the AD class.
  "c" <- RTMB::ADoverload("c")
  # A plain list gives NULL for a misspelled name, which would leave a
  # quantity out of the report with no error. Strict lists stop instead.
  model <- strict_list(model)
  likelihood <- strict_list(likelihood)
  n_years <- model_data[["n_years"]]
  biology <- model[["biology"]]
  # The schedule core reports each fleet summed over categories, then each
  # data component with axis levels (its fleet groups).
  fleets <- if (utils::hasName(model, "report_fleets")) {
    model[["report_fleets"]]
  } else {
    model[["fleets"]]
  }

  population_values <- population_quantities(model)
  # Growth by year and age in the model years, empty unless growth models
  # length. Growth that does not change by year is reported for every year,
  # like the other at-age quantities.
  growth <- biology[["growth"]]
  by_year <- function(name) {
    if (!utils::hasName(growth, "mean_length_at_age")) {
      numeric(0)
    } else if (is.matrix(growth[[name]])) {
      flatten_by_year(growth[[name]][seq_len(n_years), , drop = FALSE])
    } else {
      rep(growth[[name]], n_years)
    }
  }
  growth_quantities <- list(
    growth_mean_LAA = by_year("mean_length_at_age"),
    growth_sd_LAA = by_year("sd_length_at_age"),
    growth_mean_WAA = by_year("weight_at_age")
  )

  fleet_quantity_names <- unique(unlist(lapply(fleets, names)))
  fleet_quantities <- lapply(
    stats::setNames(fleet_quantity_names, fleet_quantity_names),
    function(name) {
      lapply(unname(fleets), function(quantities) {
        if (!utils::hasName(quantities, name)) numeric(0) else flatten_by_year(quantities[[name]])
      })
    }
  )
  # The age-to-length keys. The full derived and selected keys, 1 copy per
  # year, are large, so they are reported only when asked for with
  # fit_fims()'s report_age_to_length_conversion_derived argument. 1 key per
  # model year when growth varies by year. A key that does not change is
  # already flattened by row above, so each year's key is flattened the same
  # way.
  key_by_year <- function(key) {
    if (!model_data[["report_age_to_length_conversion_derived_tensor"]]) {
      numeric(0)
    } else if (is.list(key)) {
      do.call(c, lapply(key, flatten_by_year))
    } else {
      rep(key, n_years)
    }
  }
  fleet_data <- unname(model_data[["fleets"]])
  derived_key <- fleet_quantities[["age_to_length_conversion_derived"]]
  if (is.null(derived_key)) {
    derived_key <- lapply(fleet_data, function(x) numeric(0))
  }
  key_quantities <- list(
    # A fleet with no fixed key reports NULL.
    age_to_length_conversion = lapply(fleet_data, function(fleet) {
      key <- if (utils::hasName(fleet, "age_to_length_conversion")) {
        fleet[["age_to_length_conversion"]]
      }
      if (is.matrix(key)) key <- list(key)
      unlist(lapply(key, flatten_by_year))
    }),
    age_to_length_conversion_derived = lapply(derived_key, key_by_year),
    age_to_length_conversion_derived_used = lapply(fleet_data, function(fleet) {
      as.numeric(utils::hasName(fleet, "derived_key_edges"))
    })
  )
  # Only a model with a fleet whose selectivity is by length has a selected
  # key, so the report of other models does not change.
  selected_key <- fleet_quantities[["age_to_length_conversion_selected"]]
  if (!is.null(selected_key)) {
    key_quantities[["age_to_length_conversion_selected"]] <- lapply(
      selected_key, key_by_year
    )
  }
  fleet_quantities[names(key_quantities)] <- key_quantities

  population_report <- lapply(c(population_values, growth_quantities), list)
  # With categories, each population quantity is pooled, then by category.
  if (utils::hasName(model, "population_by_category")) {
    by_category <- model[["population_by_category"]]
    for (name in names(by_category)) {
      population_report[[name]] <- c(
        population_report[[name]], by_category[[name]]
      )
    }
  }
  # In a length-structured model, each category's growth matrix in each
  # model year, flattened by row, where row i is the bin the fish grow from,
  # and its recruit size. They are by category only, with no pooled value
  # first, as growth is not pooled over categories.
  if (utils::hasName(biology, "growth_matrix")) {
    population_report[["growth_matrix"]] <- lapply(
      unname(biology[["growth_matrix"]]), function(growth_matrix) {
        by_year <- if (is.list(growth_matrix)) {
          growth_matrix[seq_len(n_years)]
        } else {
          rep(list(growth_matrix), n_years)
        }
        do.call(c, lapply(by_year, flatten_by_year))
      }
    )
    recruit_size <- biology[["recruit_size"]]
    population_report[["recruit_size"]] <- lapply(
      seq_len(nrow(recruit_size)),
      function(category) unname(recruit_size[category, ])
    )
  }
  # REPORT() or ADREPORT(), for quantities that get standard errors, each
  # element of a named list under its name. The variables are made in the
  # function's own frame, so a quantity cannot replace a variable here.
  report_list <- function(quantities, reporter = "REPORT") {
    for (name in names(quantities)) {
      assign(name, quantities[[name]])
      eval(call(reporter, as.name(name)))
    }
  }
  report_list(population_report)
  report_list(fleet_quantities)
  report_list(likelihood)
  report_list(list(
    log_expected_recruitment =
      model[["population"]][["log_expected_recruitment"]]
  ))
  if (model_data[["adreport"]]) {
    # Standard errors for the population and fleet quantities. The growth
    # quantities and the age-to-length keys are reported without them.
    report_list(population_values, reporter = "ADREPORT")
    report_list(
      lapply(
        fleet_quantities[setdiff(names(fleet_quantities), names(key_quantities))],
        function(by_fleet) do.call(c, by_fleet)
      ),
      reporter = "ADREPORT"
    )
  }
}

#' The population quantities in the report
#'
#' 1 value per year, or per year and bin flattened by year. get_estimates()
#' reads the names to tell population quantities from fleet quantities.
#' Quantities by bin end in `_at_age`, or `_at_length` in a
#' length-structured model (by_length_bin()).
#'
#' @param model Output of model_predictions().
#' @return A named list of the population quantities.
#' @noRd
population_quantities <- function(model) {
  biology <- model[["biology"]]
  population <- model[["population"]]
  fleets <- model[["fleets"]]
  at_bin <- if (utils::hasName(population, "numbers_at_length")) {
    "_at_length"
  } else {
    "_at_age"
  }
  quantities <- list(
    biomass = population[["biomass"]],
    expected_recruitment = population[["expected_recruitment"]],
    mortality_F = flatten_by_year(biology[["mortality_F"]]),
    mortality_M = flatten_by_year(biology[["mortality_M"]]),
    mortality_Z = flatten_by_year(biology[["mortality_Z"]]),
    numbers_at_age = flatten_by_year(population[[paste0("numbers", at_bin)]]),
    proportion_mature_at_age = flatten_by_year(
      biology[[paste0("proportion_mature", at_bin)]]
    ),
    spawning_biomass = population[["spawning_biomass"]],
    sum_selectivity = flatten_by_year(biology[["sum_selectivity"]]),
    total_catch_numbers = Reduce(`+`, lapply(fleets, `[[`, "catch_numbers")),
    total_catch_weight = Reduce(`+`, lapply(fleets, `[[`, "catch_weight")),
    unfished_biomass = population[["unfished_biomass"]],
    unfished_numbers_at_age = flatten_by_year(
      population[[paste0("unfished_numbers", at_bin)]]
    ),
    unfished_spawning_biomass = population[["unfished_spawning_biomass"]],
    spawning_biomass_ratio = population[["spawning_biomass_ratio"]]
  )
  if (at_bin == "_at_length") {
    quantities <- by_length_bin(quantities)
  }
  # mortality_F is removal F. With retention, capture F is reported beside
  # it. With none, the 2 are equal (R/module_retention.R).
  if (utils::hasName(biology, "mortality_F_capture")) {
    capture <- flatten_by_year(biology[["mortality_F_capture"]])
    quantities <- append(
      quantities, list(mortality_F_capture = capture),
      after = match("mortality_F", names(quantities))
    )
  }
  quantities
}

#' Flatten a years-by-ages (or years-by-lengths) matrix by year
#'
#' The result is 1 vector ordered by year, then age. A vector is returned as
#' it is.
#' @noRd
flatten_by_year <- function(x) {
  if (is.matrix(x)) c(t(x)) else x
}
