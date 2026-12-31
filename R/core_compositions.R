# Expected composition data
#
# Matrices have 1 row per model year. Age compositions have 1 column per
# age, length compositions 1 column per length bin.
#
# Each function returns `proportion` (rows sum to 1, and this is what the
# multinomial uses) and `expected`, reported as agecomp_expected and
# lengthcomp_expected. When the fleet has that data, `expected` is the
# proportions times the observed sample size in each year. Otherwise it is
# the expected numbers at age for an age composition, and the expected
# proportions at age converted to length for a length composition.
#
# Age-to-length keys and ageing-error matrices are either 1 matrix used in
# every year or a list with 1 matrix per model year.

#' Expected age composition
#'
#' Proportions at age come from the fleet's expected numbers at age: catch
#' numbers if the fleet has catch data, otherwise index numbers. The
#' proportions are also scaled to the observed sample size in each year. This
#' only matters for reporting, because the multinomial uses the proportions.
#'
#' @param numbers_at_age Expected numbers at age for the fleet, years by ages.
#' @param observed Observed age composition counts, or NULL if the fleet has
#'   none.
#' @return A list with `proportion` and `expected`.
#' @noRd
evaluate_age_comp <- function(numbers_at_age, observed = NULL) {
  proportion <- numbers_at_age / RTMB::rowSums(numbers_at_age)
  if (is.null(observed)) {
    return(list(proportion = proportion, expected = numbers_at_age))
  }
  sample_size <- rowSums(observed, na.rm = TRUE)
  list(proportion = proportion, expected = proportion * sample_size)
}

#' Move an age composition from true age to observed (read) age
#'
#' at observed age = at true age `%*%` A, where `A[true, observed]` is the
#' probability a fish of the true age is read as the observed age. Rows of A
#' sum to 1, so totals do not change.
#'
#' @param at_true_age Matrix, 1 row per year (or CAAL row), by true age.
#' @param ageing_error 1 matrix, or a list with 1 matrix per model year.
#' @param year Model year of each row of `at_true_age`.
#' @noRd
apply_ageing_error <- function(at_true_age, ageing_error,
                               year = seq_len(nrow(at_true_age))) {
  by_row(at_true_age, ageing_error, year)
}

#' Convert numbers or proportions at age to length with an age-to-length key
#'
#' at length = at age `%*%` K, where `K[age, l]` = P(length bin l | age).
#'
#' @param at_age Matrix, 1 row per year, by age.
#' @param age_to_length 1 key, or a list with 1 key per model year.
#' @noRd
apply_age_to_length_conversion <- function(at_age, age_to_length, year = seq_len(nrow(at_age))) {
  by_row(at_age, age_to_length, year)
}

# Multiply each row by the matrix for its year (or by 1 matrix for all rows).
# Each row is its own product, even with 1 matrix. fit_fims() records each
# matrix product as 1 atomic operation, and RTMB takes every output of an
# atomic operation to depend on every input. 1 product over all years would
# then link the random effects of every pair of years in the Hessian of the
# random effects and make it dense.
by_row <- function(rows, matrices, year) {
  do.call(rbind, lapply(seq_along(year), function(i) {
    year_matrix <- if (is.matrix(matrices)) matrices else matrices[[year[i]]]
    rows[i, , drop = FALSE] %*% year_matrix
  }))
}

#' Expected conditional age-at-length (CAAL)
#'
#' The age composition of fish within 1 length bin, in 1 year. Fish
#' caught at age a fall in length bin l with probability `K[a, l]`, so the
#' expected number at age a and length l is `E[y, a] * K[a, l]`. Dividing by the
#' total over ages in that bin gives P(age | length):
#'   `p(a | l, y) = E[y, a] K[a, l] / sum over a' of E[y, a'] K[a', l]`.
#' Selectivity at age is already inside E. Selectivity by length also
#' changes K, which is then the key of the fish the fleet selects
#' (fleet_length_curves()). With ageing error, the true ages are then moved
#' to observed (read) ages.
#'
#' @param numbers_at_age Expected numbers at age for the fleet, years by ages
#'   (the same numbers the age composition uses).
#' @param age_to_length The fleet's age-to-length key (1, or 1 per year).
#'   A key by year can hold AD values, when it comes from growth parameters.
#' @param year,length_bin Model-year index (1 = first model year) and
#'   length-bin index of each CAAL row.
#' @param ageing_error The fleet's ageing-error matrix or matrices, or NULL.
#' @return Matrix of P(age | length), 1 row per CAAL row.
#' @noRd
expected_conditional_age_at_length <- function(numbers_at_age, age_to_length,
                                               year, length_bin,
                                               ageing_error = NULL) {
  # RTMB: lets `x[i, ] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  numbers <- numbers_at_age[year, , drop = FALSE]
  probability_of_bin <- if (is.matrix(age_to_length)) {
    t(age_to_length[, length_bin, drop = FALSE])
  } else {
    # P(length bin | age) of each CAAL row, from the key of its year.
    rows <- matrix(0, length(year), nrow(age_to_length[[1]]))
    for (i in seq_along(year)) {
      rows[i, ] <- age_to_length[[year[i]]][, length_bin[i]]
    }
    rows
  }
  at_age_and_length <- numbers * probability_of_bin
  proportion <- at_age_and_length / RTMB::rowSums(at_age_and_length)
  if (is.null(ageing_error)) {
    return(proportion)
  }
  apply_ageing_error(proportion, ageing_error, year)
}

#' Expected length composition
#'
#' Expected proportions at age are converted to length with the age-to-length
#' key, P(length bin | age), then normalized again so each year sums to 1:
#'   `L[y, l] = sum over a of P[y, a] * K[a, l]`.
#'
#' @param age_proportion Expected proportions at (true) age, years by ages.
#' @param age_to_length Age-to-length key (1, or 1 per year).
#' @param observed Observed length composition counts, or NULL.
#' @return A list with `proportion` and `expected`.
#' @noRd
evaluate_length_comp <- function(age_proportion, age_to_length,
                                 observed = NULL) {
  at_length <- apply_age_to_length_conversion(age_proportion, age_to_length)
  proportion <- at_length / RTMB::rowSums(at_length)
  if (is.null(observed)) {
    return(list(proportion = proportion, expected = at_length))
  }
  sample_size <- rowSums(observed, na.rm = TRUE)
  list(proportion = proportion, expected = proportion * sample_size)
}

#' The age-to-length key of 1 fleet
#'
#' The age-to-length key, P(length bin | age), is either a fixed key from the
#' data (1, or 1 per year), the key from the population length bins of a
#' length-structured model (population_to_fleet_key()), or, when
#' initialize_fims() stored the fleet's `derived_key_edges`, normal length at
#' age from growth integrated over the fleet's own length bins, 1 per model
#' year when growth varies by year.
#'
#' @param fleet_data The fleet's element of `model_data[["fleets"]]`.
#' @param growth The population's growth at the time the key is read.
#' @param n_years The number of model years.
#' @return The key, or NULL when the fleet has no length data.
#' @noRd
age_to_length_key <- function(fleet_data, growth, n_years) {
  # A length-structured model sums its population bins into the fleet's.
  if (utils::hasName(fleet_data, "population_to_fleet_key")) {
    return(fleet_data[["population_to_fleet_key"]])
  }
  if (!utils::hasName(fleet_data, "derived_key_edges")) {
    if (utils::hasName(fleet_data, "age_to_length_conversion")) {
      return(fleet_data[["age_to_length_conversion"]])
    }
    return(NULL)
  }
  mean_length <- growth[["mean_length_at_age"]]
  sd_length <- growth[["sd_length_at_age"]]
  edges <- fleet_data[["derived_key_edges"]]
  if (!is.matrix(mean_length)) {
    return(length_distribution(mean_length, sd_length, edges))
  }
  # Growth by year has 1 row per year, and 1 more for the year after the
  # last model year, which has no fleet predictions.
  lapply(seq_len(n_years), function(year) {
    length_distribution(mean_length[year, ], sd_length[year, ], edges)
  })
}

#' The age-to-length key and conditional age-at-length of 1 fleet
#'
#' @inheritParams age_to_length_key
#' @param biology A list with the population's `growth` at the time of the
#'   numbers the compositions come from.
#' @param numbers_for_composition The numbers at age the compositions come
#'   from, years by ages.
#' @param selected_key The key of the fish the fleet selects, for a fleet
#'   whose selectivity is by length (fleet_length_curves()), or NULL.
#' @return A list with the `key` the compositions read, `selected_key` or
#'   else age_to_length_key(), the `derived` key quantities that are
#'   reported, and `conditional_age_at_length`. The last 2 are empty lists
#'   when the fleet has none. The derived key is that of every fish of an
#'   age, and the selected key, reported for a fleet that has one, is that
#'   of the fish the fleet selects.
#' @noRd
age_to_length_predictions <- function(fleet_data, biology,
                                      numbers_for_composition, n_years,
                                      selected_key = NULL) {
  population_key <- age_to_length_key(fleet_data, biology[["growth"]], n_years)
  key <- selected_key %||% population_key
  derived <- list()
  if (utils::hasName(fleet_data, "derived_key_edges")) {
    derived <- list(age_to_length_conversion_derived = population_key)
  }
  if (!is.null(selected_key)) {
    derived[["age_to_length_conversion_selected"]] <- selected_key
  }

  conditional_age_at_length <- list()
  if (utils::hasName(fleet_data, "conditional_age_at_length")) {
    observed <- fleet_data[["conditional_age_at_length"]]
    conditional_age_at_length[["conditional_age_at_length_proportion"]] <-
      expected_conditional_age_at_length(
        numbers_for_composition, key,
        observed[["year"]], observed[["length_bin"]],
        ageing_error = if (utils::hasName(fleet_data, "ageing_error")) {
          fleet_data[["ageing_error"]]
        }
      )
  }
  list(
    key = key, derived = derived,
    conditional_age_at_length = conditional_age_at_length
  )
}

#' Expected age and length compositions of 1 fleet
#'
#' @inheritParams age_to_length_predictions
#' @param age_to_length The fleet's age-to-length key at the time of the
#'   numbers the compositions come from, or NULL. The catch at length reads
#'   it too. A fleet's compositions come from its catch when it has catch
#'   data, and its catch is 0 when it has none.
#' @param catch_and_index The fleet's catch and index (fleet_totals()).
#' @param index_age_to_length The key at the time of the fleet's index, for
#'   the index at length.
#' @return A list with the `age` composition quantities and the `length`
#'   composition quantities (an empty list when the fleet has no key).
#' @noRd
composition_predictions <- function(fleet_data, numbers_for_composition,
                                    age_to_length, catch_and_index,
                                    index_age_to_length) {
  has_age_comp <- utils::hasName(fleet_data, "age_comp")
  age_composition <- evaluate_age_comp(
    numbers_for_composition, if (has_age_comp) fleet_data[["age_comp"]]
  )
  age_quantities <- list(
    agecomp_expected = age_composition[["expected"]],
    agecomp_proportion = age_composition[["proportion"]]
  )
  # Ageing error moves the expected age composition from true to read ages.
  # The length composition below uses true ages.
  if (has_age_comp && utils::hasName(fleet_data, "ageing_error")) {
    ageing_error <- fleet_data[["ageing_error"]]
    age_quantities[["agecomp_expected"]] <- apply_ageing_error(
      age_quantities[["agecomp_expected"]], ageing_error
    )
    age_quantities[["agecomp_proportion"]] <- apply_ageing_error(
      age_quantities[["agecomp_proportion"]], ageing_error
    )
  }

  length_quantities <- list()
  if (!is.null(age_to_length)) {
    length_composition <- evaluate_length_comp(
      age_composition[["proportion"]], age_to_length,
      if (utils::hasName(fleet_data, "length_comp")) fleet_data[["length_comp"]]
    )
    length_quantities <- list(
      lengthcomp_expected = length_composition[["expected"]],
      lengthcomp_proportion = length_composition[["proportion"]],
      catch_numbers_at_length = apply_age_to_length_conversion(
        catch_and_index[["catch_numbers_at_age"]], age_to_length
      ),
      index_numbers_at_length = apply_age_to_length_conversion(
        catch_and_index[["index_numbers_at_age"]], index_age_to_length
      )
    )
  }
  list(age = age_quantities, length = length_quantities)
}

# Checks ------------------------------------------------------------------------

# The composition data set types (data_set_type() in R/data_types.R), in
# words, for messages, as `catch_amount_words` (R/data_type_catch.R) is for
# catch.
composition_words <- c(
  age_comp = "age composition",
  age_comp_retained = "retained age composition",
  age_comp_discarded = "discarded age composition",
  length_comp = "length composition",
  length_comp_retained = "retained length composition",
  length_comp_discarded = "discarded length composition",
  conditional_age_at_length = "conditional age-at-length",
  conditional_age_at_length_retained = "retained conditional age-at-length",
  conditional_age_at_length_discarded = "discarded conditional age-at-length"
)

#' Stop when compositions name a quantity of another part of the catch
#'
#' Compositions of each part of the catch have their own quantities, such as
#' `agecomp_retained_proportion` for age compositions of the retained catch,
#' and the `uncertainty` formula names 1. Retained compositions compared with
#' `agecomp_proportion`, the age composition of all of the catch, would be
#' fit to the wrong values, so it stops, as check_catch_link() does for
#' catch. So does a data set whose rows name more than 1 quantity.
#'
#' @param likelihood 1 entry of the model data's likelihoods.
#' @noRd
check_composition_link <- function(likelihood) {
  data_type <- likelihood[["data_type"]]
  links <- unique(likelihood[["link"]])
  if (!data_type %in% names(composition_words) || length(links) == 0) {
    return(invisible(TRUE))
  }
  fleet <- likelihood[["fleet"]]
  words <- composition_words[[data_type]]
  row_type <- unique(likelihood[["rows"]][["type"]])
  # The parts of the composition, by data set type and by the label that
  # starts the names of their quantities, such as "agecomp_retained".
  set_types <- c(
    row_type, paste(row_type, data_dispositions[[row_type]], sep = "_")
  )
  labels <- vapply(observation_types()[set_types], `[[`, character(1), "label")
  # The part, such as "retained", or "" for all of the catch.
  part <- sub(paste0("^", row_type, "_?"), "", data_type)
  find_rows <- if (nzchar(part)) {
    "Find the rows with {.code dplyr::filter(get_data(data),
    fleet == \"{fleet}\", type == \"{row_type}\",
    disposition == \"{part}\")}."
  } else if (utils::hasName(likelihood[["rows"]], "disposition")) {
    "Find the rows with {.code dplyr::filter(get_data(data),
    fleet == \"{fleet}\", type == \"{row_type}\", is.na(disposition))}."
  } else {
    "Find the rows with {.code dplyr::filter(get_data(data),
    fleet == \"{fleet}\", type == \"{row_type}\")}."
  }
  own_quantity <- paste0(labels[[data_type]], "_proportion")
  if (length(links) > 1) {
    cli::cli_abort(c(
      "x" = "Fleet {.val {fleet}} has {words} data compared with more than 1
      quantity: {.val {links}}.",
      "i" = "Compare every row of 1 fleet and part of the catch with the same
      quantity, such as {.val {own_quantity}}.",
      "i" = find_rows
    ))
  }
  # The link can name its fleet, such as "fleet1.agecomp_proportion".
  quantity <- sub("^.*\\.", "", links)
  # The part a quantity is of, from the longest label that starts its name,
  # so "agecomp_retained_proportion" is of the retained catch.
  starts <- names(labels)[startsWith(quantity, paste0(labels, "_"))]
  if (length(starts) == 0) {
    return(invisible(TRUE))
  }
  quantity_type <- starts[nchar(labels[starts]) == max(nchar(labels[starts]))]
  if (quantity_type == data_type) {
    return(invisible(TRUE))
  }
  # The part of the catch the quantity is of, such as "catch_retained" for
  # "age_comp_retained".
  quantity_part <- sub(row_type, "catch", quantity_type, fixed = TRUE)
  cli::cli_abort(c(
    "x" = "Fleet {.val {fleet}} has {words} data compared with
    {.val {links}}, a quantity of the {catch_amount_words[[quantity_part]]}.",
    "i" = "Compare them with {.val {own_quantity}} in the {.var uncertainty}
    formula, such as
    {.code ~ dmultinom(prob = {own_quantity}, size = 200)}.",
    "i" = find_rows
  ))
}
