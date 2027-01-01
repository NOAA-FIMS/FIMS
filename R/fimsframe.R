# Developers: ----

# This file defines the parent class FIMSFrame and its potential children. The
# class is an S4 class with accessors and validators but no setters.
#
# The top of this file contains the declaration of the FIMSFrame class, which
# is the controller of everything. Then the function FIMSFrame() is how objects
# of that class are created, i.e., the constructor, and how users will interact
# with the class the most. When the returned object from that constructor are
# changed, the call to methods::setClass() that defines the class must also be
# changed. The remainder of the file is set up to help you easily augment this
# class. Follow the step-by-step instructions in order or at least know that
# the functions are present in this order:
#
# 1. Add or remove the slot of interest in the call to `methods::setClass()`,
#    e.g., if you are adding a new slot you must declare the slot and the type
#    of object that should be expected in that slot; to remove an object from
#    the FIMSFrame class you must remove the slot here.
# 2. Add an accessor function, e.g., get_*(), to allow users to access the
#    object stored in the new slot; or, remove the accessor function if you
#    remove a slot. Some accessors are also available for data types, e.g.,
#    model_*(), that provide vectorized data to use in a module.
# 3. If we had setter functions for FIMSFrame, you would add or delete the
#    appropriate setter functions next but we do not. Instead, we want users to
#    re-run FIMSFrame() when they make any changes to their data, that way all
#    of the slots will be updated simultaneously. Nathan mentioned
#    during Code club 2024-12-17 that this may be a problem for future use of
#    FIMSFrame objects, especially when doing MSE or simulation when there is a
#    large overhead in running FIMSFrame and you just want to change a small,
#    simple thing in your data and re-run the model. We will cross that bridge
#    later. Matthew also informed us about the ability to lock an R object
#    so it cannot be altered. See https://rdrr.io/r/base/bindenv.html.
# 4. Augment the validator functions to ensure that users do not pass
#    incompatible information to FIMSFrame().
# 5. Augment FIMSFrame() to ensure that the slot is created if you are adding a
#    new object or remove the object from the returned object if you are
#    removing a slot.

# TODO: ----

# TODO: make date_formats a local variable
# TODO: test implement addition of -999
# TODO: validate that all length-age combinations exist in the conversion matrix

# methods::setClass: ----

# Classes are not currently exported, and therefore, do not need documentation.
# See the following link if we do want to document them in the future:
# https://stackoverflow.com/questions/7368262/how-to-properly-document-s4-class-slots-using-roxygen2

methods::setClass(
  Class = "FIMSFrame",
  slots = c(
    data = "tbl_df",
    fleets = "character",
    n_years = "integer",
    ages = "numeric",
    n_ages = "integer",
    lengths = "numeric",
    n_lengths = "integer",
    start_year = "integer",
    end_year = "integer",
    dimensions_given = "logical",
    model_type = "character"
  )
)

# methods::setMethod: accessors ----

# Methods for accessing info in the slots using get_*() or model_*()

#' Get a slot in a FIMSFrame object
#'
#' There is an accessor function for each slot in the S4 class `FIMSFrame`,
#' where the function is named `get_*()` and the star can be replaced with the
#' slot name, e.g., [get_data()]. These accessor functions are the preferred
#' way to access objects stored in the available slots.
#'
#' @param x An object returned from [FIMSFrame()].
#' @name get_FIMSFrame
#' @keywords FIMSFrame
NULL

#' @return
#' [get_data()] returns a data frame of the class `tbl_df` containing data for
#' a FIMS model in a long format. The tibble will potentially have the
#' following columns depending if it fits to ages and lengths or just one of
#' them:
#' `r glue::glue_collapse(colnames(data_big), sep = ", ", last = ", and ")`.
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric("get_data", function(x) standardGeneric("get_data"))
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod("get_data", "FIMSFrame", function(x) x@data)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_data",
  "data.frame",
  function(x) FIMSFrame(x)@data
)

#' @return
#' [get_fleets()] returns a vector of strings containing the fleet names in the
#' order in which they are sorted in the `data` slot (alphabetical order, with
#' capital letters before lowercase letters).
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric("get_fleets", function(x) standardGeneric("get_fleets"))
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod("get_fleets", "FIMSFrame", function(x) x@fleets)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_fleets",
  "data.frame",
  function(x) FIMSFrame(x)@fleets
)

#' @return
#' [get_n_fleets()] returns an integer specifying the number of fleets in the
#' model, where fleets is inclusive of both fishing fleets and survey vessels.
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric("get_n_fleets", function(x) standardGeneric("get_n_fleets"))
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod("get_n_fleets", "FIMSFrame", function(x) length(x@fleets))
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_n_fleets",
  "data.frame",
  function(x) length(FIMSFrame(x)@fleets)
)

#' @return
#' [get_n_years()] returns an integer specifying the number of years in the
#' model.
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric("get_n_years", function(x) standardGeneric("get_n_years"))
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod("get_n_years", "FIMSFrame", function(x) x@n_years)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_n_years",
  "data.frame",
  function(x) FIMSFrame(x)@n_years
)

#' @return
#' [get_start_year()] returns an integer specifying the start year of the
#' model.
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric(
  "get_start_year",
  function(x) standardGeneric("get_start_year")
)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod("get_start_year", "FIMSFrame", function(x) x@start_year)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_start_year",
  "data.frame",
  function(x) FIMSFrame(x)@start_year
)

#' @return
#' [get_end_year()] returns an integer specifying the end year of the
#' model.
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric("get_end_year", function(x) standardGeneric("get_end_year"))
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod("get_end_year", "FIMSFrame", function(x) x@end_year)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_end_year",
  "data.frame",
  function(x) FIMSFrame(x)@end_year
)

#' @return
#' [get_ages()] returns a vector of age bins used in the model.
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric("get_ages", function(x) standardGeneric("get_ages"))
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod("get_ages", "FIMSFrame", function(x) x@ages)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_ages",
  "data.frame",
  function(x) FIMSFrame(x)@ages
)

#' @return
#' [get_n_ages()] returns an integer specifying the number of age bins used in
#' the model.
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric("get_n_ages", function(x) standardGeneric("get_n_ages"))
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod("get_n_ages", "FIMSFrame", function(x) x@n_ages)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_n_ages",
  "data.frame",
  function(x) FIMSFrame(x)@n_ages
)

#' @return
#' [get_lengths()] returns a vector of the lower edges of the fleet length bins
#' used in the model. Population length bins are not included.
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric("get_lengths", function(x) standardGeneric("get_lengths"))
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod("get_lengths", "FIMSFrame", function(x) x@lengths)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_lengths",
  "data.frame",
  function(x) FIMSFrame(x)@lengths
)

#' @return
#' [get_model_type()] returns the model type given to [FIMSFrame()]:
#' `"AgeStructured"`, whose population is counted by age, or
#' `"LengthStructured"`, whose population is counted by length bin.
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric(
  "get_model_type",
  function(x) standardGeneric("get_model_type")
)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod("get_model_type", "FIMSFrame", function(x) {
  # A FIMSFrame saved by an older version of FIMS has no model type, and
  # those versions had only age-structured models.
  if (methods::.hasSlot(x, "model_type") && length(x@model_type) == 1) {
    x@model_type
  } else {
    "AgeStructured"
  }
})
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_model_type",
  "data.frame",
  function(x) FIMSFrame(x)@model_type
)

#' @return
#' [get_n_lengths()] returns an integer specifying the number of fleet length
#' bins used in the model.
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric(
  "get_n_lengths",
  function(x) standardGeneric("get_n_lengths")
)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod("get_n_lengths", "FIMSFrame", function(x) x@n_lengths)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_n_lengths",
  "data.frame",
  function(x) FIMSFrame(x)@n_lengths
)

#' Get a vector of data to be passed to a FIMS module from a FIMSFrame object
#'
#' There is an accessor function for each data type needed to run a FIMS model.
#' A FIMS model accepts vectors of data and thus each of the `model_*()`
#' functions, where the star can be replaced with the data type separated by
#' underscores, e.g., weight_at_age. These accessor functions are the preferred
#' way to pass data to a FIMS module because the data will have the appropriate
#' indexing.
#'
#' @details
#' `Age_to_length_conversion` data, i.e., the proportion of age "a" that are
#' length "l", are used to convert lengths (input data) to ages (modeled) as
#' a way to fit length data without estimating growth.
#'
#' @inheritParams get_data
#' @param fleet A string, or vector of strings, specifying the name of the
#'   fleet(s) of interest that you want data for. The strings must
#'   exactly match strings in the `"fleet"` column of `get_data(x)`.
#' @return
#' All of the `model_*()` functions return vectors of data. Currently, the
#' order of the data is the same order as the data frame because no arranging
#' is done in [FIMSFrame()] and the function just extracts the appropriate
#' column.
#' @name model_
#' @keywords FIMSFrame
NULL

#' @details
#' ## `model_catch()`
#' Returns a numeric vector of catch data (type `"catch"`) for the
#' specified fleet(s): all of the catch, the rows with no `disposition`.
#'
#' ## `model_index()`
#' Returns a numeric vector of index data (type `"index"`) for the specified
#' fleet(s).
#'
#' ## `model_age_comp()`
#' Returns a numeric vector of age-composition data (type `"age_comp"`) for the
#' specified fleet(s): of all of the catch, the rows with no `disposition`.
#'
#' ## `model_length_comp()`
#' Returns a numeric vector of length-composition data (type `"length_comp"`)
#' for the specified fleet(s): of all of the catch, the rows with no
#' `disposition`. This accessor requires that age-to-length conversion data
#' are present in the `FIMSFrame` object.
#'
#' ## `model_weight_at_age()`
#' Returns a numeric vector of weight at age (type `"weight_at_age"`), ordered
#' by year and then age. Rows with `timing = NA` apply to every year and rows
#' with a `timing` replace that default for that year. With the default `fleet
#' = NA`, the function returns the population weight at age from `fleet = NA`
#' rows, including the year after the last modeled year. For the population,
#' this additional year is needed to calculate biomass after all fishing for
#' the terminal year has occurred. Rows with a fleet name are that fleet's
#' weight at age and are never used for the population. For the population,
#' the function stops when there are no `fleet = NA` rows. For a fleet, the
#' function returns weight at age for the model years only. Each model year
#' uses the fleet's rows for that year, then its `timing = NA` rows, then the
#' population rows for that year, then the population `timing = NA` rows. The
#' function stops when a model year has none of these. It reads the data only:
#' with a growth form that models length, the model takes a fleet's years
#' without its own rows from growth, not from the population rows.
#'
#' ## `model_age_to_length_conversion()`
#' Returns a numeric vector of age-to-length conversion observations for 1
#' `fleet`, or for the shared rows (`fleet = NA`) by default. For each year, a
#' fleet uses its own rows for that year, then its own rows with
#' `timing = NA`, then the shared rows for that year, then the shared rows with
#' `timing = NA`. If every year uses the same rows, 1 table ordered by age and
#' length is returned. Otherwise 1 table per year is returned, ordered by year,
#' age, and length. The values for each age are rescaled to sum to 1 over all
#' conversion lengths. For each fleet, the model adds probability for lengths
#' below the first and above the last of the fleet's length bins to those bins,
#' with a warning. Length is conditional on age, so length probabilities can be
#' added together, but rows for ages outside the model ages are dropped by
#' [FIMSFrame()] with a warning.
#'
#' @export
#' @rdname model_
#' @keywords FIMSFrame
methods::setGeneric(
  "model_catch",
  function(x, fleet) standardGeneric("model_catch")
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_catch", "FIMSFrame",
  function(x, fleet) {
    dplyr::filter(
      .data = x@data,
      data_set_type(x@data) == "catch",
      .data[["fleet"]] %in% .env$fleet
    ) |>
      dplyr::pull(.data[["observed"]])
  }
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_catch",
  "data.frame",
  function(x, fleet) model_catch(FIMSFrame(x), fleet)
)

#' @export
#' @rdname model_
#' @keywords FIMSFrame
methods::setGeneric(
  "model_index",
  function(x, fleet) standardGeneric("model_index")
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_index", "FIMSFrame",
  function(x, fleet) {
    dplyr::filter(
      .data = x@data,
      .data[["type"]] == "index",
      .data[["fleet"]] %in% .env$fleet
    ) |>
      dplyr::pull(.data[["observed"]])
  }
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_index",
  "data.frame",
  function(x, fleet) model_index(FIMSFrame(x), fleet)
)

#' @export
#' @rdname model_
#' @keywords FIMSFrame
methods::setGeneric(
  "model_age_comp",
  function(x, fleet) standardGeneric("model_age_comp")
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_age_comp", "FIMSFrame",
  function(x, fleet) {
    dplyr::filter(
      .data = x@data,
      data_set_type(x@data) == "age_comp",
      .data[["fleet"]] %in% .env$fleet
    ) |>
      dplyr::mutate(
        sample_size = ifelse(
          .data$observed == -999,
          1,
          unlist(
            parse_data_distribution(.data$uncertainty)$size,
            use.names = FALSE
          )
        ),
        probabilities = ifelse(
          .data$unit == "number",
          .data$observed,
          .data$observed * .data$sample_size
        )
      ) |>
      dplyr::pull(.data[["probabilities"]])
  }
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_age_comp",
  "data.frame",
  function(x, fleet) model_age_comp(FIMSFrame(x), fleet)
)

#' @export
#' @rdname model_
#' @keywords FIMSFrame
methods::setGeneric(
  "model_length_comp",
  function(x, fleet) standardGeneric("model_length_comp")
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_length_comp",
  "FIMSFrame",
  function(x, fleet) {
    dplyr::filter(
      .data = x@data,
      data_set_type(x@data) == "length_comp",
      .data[["fleet"]] %in% .env$fleet
    ) |>
      dplyr::mutate(
        sample_size = ifelse(
          .data$observed == -999,
          1,
          unlist(
            parse_data_distribution(.data$uncertainty)$size,
            use.names = FALSE
          )
        ),
        probabilities = ifelse(
          .data$unit == "number",
          .data$observed,
          .data$observed * .data$sample_size
        )
      ) |>
      dplyr::pull(.data[["probabilities"]])
  }
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_length_comp",
  "data.frame",
  function(x, fleet) model_length_comp(FIMSFrame(x), fleet)
)

#' @export
#' @rdname model_
#' @keywords FIMSFrame
methods::setGeneric(
  "model_weight_at_age",
  function(x, fleet = NA_character_) standardGeneric("model_weight_at_age")
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_weight_at_age",
  "FIMSFrame",
  function(x, fleet = NA_character_) {
    is_population <- length(fleet) == 1 && is.na(fleet)
    if (!is_population) {
      assert_presence_of_fleet(x, fleet)
    }
    n_ages <- get_n_ages(x)
    weight_data <- dplyr::filter(
      .data = as.data.frame(x@data),
      .data[["type"]] == "weight_at_age"
    ) |>
      dplyr::filter(.data[["fleet"]] %in% c(NA_character_, .env[["fleet"]])) |>
      dplyr::mutate(
        source_priority = dplyr::case_when(
          is.na(.data[["fleet"]]) & is.na(.data[["timing"]]) ~ 4L,
          is.na(.data[["fleet"]]) & !is.na(.data[["timing"]]) ~ 3L,
          .data[["fleet"]] == .env[["fleet"]] &
            is.na(.data[["timing"]]) ~ 2L,
          .data[["fleet"]] == .env[["fleet"]] &
            !is.na(.data[["timing"]]) ~ 1L
        )
      )
    if (NROW(weight_data) == 0) {
      cli::cli_abort(c(
        "x" = if (is_population) {
          "The data have no {.code type = \"weight_at_age\"} rows with
          {.code fleet = NA}."
        } else {
          "The data have no {.code type = \"weight_at_age\"} rows for fleet
          {.val {fleet}} or with {.code fleet = NA}."
        },
        "i" = "Rows with {.code fleet = NA} are the population weight at age,
        which gives biomass and spawning biomass. Rows with a fleet name are
        that fleet's, for its catch and index weight.",
        "i" = "Add weight at age for each model age, either 1 set for all
        years or 1 set per year plus the year after the last model year.",
        "i" = "Use {.code dplyr::count(dplyr::filter(data, type ==
        'weight_at_age'), fleet)} to see the rows for each fleet."
      ))
    }
    # Check if looking for non-time-varying population and return early
    if (is_population && NROW(weight_data) == n_ages) {
      dplyr::pull(weight_data, .data[["observed"]])
    }
    # Check if looking for non-time-varying fleet and return early
    if (!is_population) {
      weight_data_fleet <- dplyr::filter(
        weight_data,
        .data[["fleet"]] == .env[["fleet"]]
      )
      if (all(is.na(weight_data_fleet[["timing"]])) &&
        NROW(weight_data_fleet) == n_ages) {
        dplyr::pull(weight_data_fleet, .data[["observed"]])
      }
    }
    # The population needs the year after the last model year for spawning
    # biomass at the start of that year, after the last catches are removed.
    # A fleet's catch and index weight are only needed in the model years.
    years <- if (is_population) {
      get_start_year(x):(get_end_year(x) + 1)
    } else {
      get_start_year(x):get_end_year(x)
    }

    weight_by_year <- dplyr::bind_rows(
      dplyr::filter(weight_data, !is.na(.data[["timing"]])),
      weight_data |>
        dplyr::filter(is.na(.data[["timing"]])) |>
        dplyr::select(-"timing") |>
        dplyr::cross_join(tibble::tibble(timing = years))
    ) |>
      dplyr::filter(.data[["timing"]] %in% .env[["years"]]) |>
      dplyr::arrange(
        .data[["timing"]],
        .data[["age"]],
        .data[["source_priority"]]
      ) |>
      dplyr::distinct(
        .data[["timing"]],
        .data[["age"]],
        .keep_all = TRUE
      )
    # FIMSFrame() accepts a fleet's rows that leave out years when there are
    # no population rows, as the model takes those years from growth. This
    # function has no weight to return for them.
    missing_years <- setdiff(years, weight_by_year[["timing"]])
    if (length(missing_years) > 0) {
      cli::cli_abort(c(
        "x" = "Fleet {.val {fleet}} has no weight at age in
        {length(missing_years)} model year{?s}
        ({year_runs(missing_years)}), and the data have no
        {.code fleet = NA} rows.",
        "i" = "Growth gives the population weight at age in those years. See
        {.code growth_mean_WAA} in {.fn get_report}.",
        "i" = "Use {.code dplyr::count(dplyr::filter(data, type ==
        'weight_at_age'), fleet, timing)} to see the rows for each fleet."
      ))
    }
    dplyr::pull(weight_by_year, .data[["observed"]])
  }
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_weight_at_age",
  "data.frame",
  function(x, fleet = NA_character_) {
    model_weight_at_age(FIMSFrame(x), fleet)
  }
)

#' @export
#' @rdname model_
#' @keywords FIMSFrame
methods::setGeneric(
  "model_age_to_length_conversion",
  function(x, fleet = NA) standardGeneric("model_age_to_length_conversion")
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_age_to_length_conversion",
  "FIMSFrame",
  function(x, fleet = NA) {
    # fleet = NA asks for the shared rows. Anything else must be 1 fleet in
    # the data, or a misspelled name would fall back to the shared rows.
    if (length(fleet) != 1 || !is.na(fleet)) {
      assert_presence_of_fleet(x, fleet)
    }
    resolve_age_to_length_conversion(
      as.data.frame(x@data),
      years = get_start_year(x):get_end_year(x),
      fleet = fleet
    ) |>
      dplyr::pull(.data[["value"]])
  }
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_age_to_length_conversion",
  "data.frame",
  function(x, fleet = NA) {
    model_age_to_length_conversion(FIMSFrame(x), fleet)
  }
)

# methods::setMethod: initialize ----

# Not currently using methods::setMethod(f = "initialize")
# because @kellijohnson-NOAA did not quite understand how they actually work.

# methods::setMethod: plot ----
#' Plot a `FIMSFrame` object
#'
#' Plot data availability for a `FIMSFrame` object using
#' [stockplotr::plot_data_availability()].
#'
#' @param x A `FIMSFrame` object.
#' @param y Unused (inherited from R base).
#' @param ... Unused (inherited from R base).
#'
#' @return
#' The result of [stockplotr::plot_data_availability()].
#' @examples
#' \dontrun{
#' data("data_big", package = "FIMS")
#' data_4_model <- FIMSFrame(data_big)
#' plot(data_4_model)
#' }
#'
#' @importFrom graphics plot
#' @method plot FIMSFrame
#' @rdname plot
#' @aliases plot,FIMSFrame,missing-method
# Export the method so installed-package calls to `plot(FIMSFrame(...))`
# dispatch correctly in user code and vignettes.
#' @exportMethod plot
methods::setMethod(
  f = "plot",
  signature = c(x = "FIMSFrame", y = "missing"),
  definition = function(x, y, ...) {
    stockplotr::plot_data_availability(x)
  }
)

# methods::setMethod: show ----

methods::setMethod(
  f = "show",
  signature = "FIMSFrame",
  definition = function(object) {
    message("tbl_df of class '", class(object), "'")
    message(paste(dimension_summary(object), collapse = "\n"))
    dat_types <- unique(object@data[[which(colnames(object@data) == "type")]])
    message("with the following 'types': ", paste0(dat_types, collapse = ", "))
    # A FIMSFrame saved by an older version of FIMS can lack newer slots.
    snames <- Filter(
      function(name) methods::.hasSlot(object, name),
      slotNames(object)
    )
    ordinnames <- !snames %in% c(
      "data",
      ".S3Class",
      "row.names",
      "names"
    )
    print(utils::head(object@data))
    cat("additional slots include the following:")
    for (nm in snames[ordinnames]) {
      cat(nm, ":\n", sep = "")
      print(slot(object, nm))
    }
  }
)

is.FIMSFrame <- function(x) {
  # Check if x is a FIMSFrame object
  if (!inherits(x, "FIMSFrame")) {
    cli::cli_abort(c(
      "i" = "{.var x} should be a {.cls FIMSFrame} object.",
      "x" = "{.var x} is a {.cls {class(x)}} object."
    ))
  }
  # returns TRUE if x is a FIMSFrame object
  invisible(TRUE)
}

# Validate fleet input and confirm it exists in the data.
assert_presence_of_fleet <- function(data, fleet) {
  if (!is.character(fleet) || length(fleet) != 1 || is.na(fleet)) {
    cli::cli_abort(c(
      "x" = "{.var fleet} must be a single non-missing character string.",
      "i" = "{.var fleet} is of class {.cls {class(fleet)}} and has length {length(fleet)}."
    ))
  }

  fleets <- get_fleets(data)
  if (!fleet %in% fleets) {
    cli::cli_abort(c(
      "x" = "{.var fleet} {.val {fleet}} is not present in {.var data}.",
      "i" = "Available fleet names are: {.val {fleets}}."
    ))
  }

  invisible(TRUE)
}

# methods::setValidity ----

methods::setValidity(
  Class = "FIMSFrame",
  method = function(object) {
    errors <- character()

    # TODO: Add checks for other slots
    # Add validity check for types
    present_types <- unique(object@data[["type"]])

    # Issues warning if there are any unrecognized types
    unknown_types <- sort(setdiff(present_types, FIMS::fims_input_types))
    if (length(unknown_types) > 0) {
      cli::cli_warn(c(
        "!" = "Data contains unexpected type{?s}: {.var {unknown_types}}.",
        "i" = "Allowed types are: {.var {FIMS::fims_input_types}}.",
        "i" = "Model will run but check that data types are correct."
      ))
    }

    # Composition data are counts ("number") or proportions that are scaled by
    # the sample size ("proportion"), so any other unit would be read as one
    # of them without a message. The composition types are marked in their
    # entries (R/data_types.R).
    composition_types <- data_types_with("composition")
    comp_units <- object@data |>
      dplyr::filter(.data$type %in% composition_types) |>
      dplyr::pull(.data$unit) |>
      unique()
    unknown_comp_units <- setdiff(comp_units, c("number", "proportion"))
    if (length(unknown_comp_units) > 0) {
      cli::cli_abort(c(
        "x" = "Composition data have the following units that FIMS does not
        use: {.val {unknown_comp_units}}.",
        "i" = "The {.var unit} of age composition, length composition and
        conditional age-at-length data must be {.val number} for counts or
        {.val proportion} for proportions.",
        "i" = "Use {.code dplyr::count(data, fleet, type, unit)} to find the
        rows with each unit."
      ))
    }

    # Ensure composition data sum to 1.0 per group if units are proportions.
    # A composition is the rows that share fleet, timing, disposition and
    # every column FIMS does not read itself, such as an axis of a partition
    # (R/setup_partition.R), so a female and a male composition each sum to 1,
    # and so do a retained and a discarded composition. Conditional
    # age-at-length proportions sum to 1 within each length bin, so they are
    # not checked here.
    composition_columns <- c(
      "fleet", "timing", intersect("disposition", names(object@data)),
      setdiff(names(object@data), data_columns)
    )
    by_year_compositions <- intersect(
      composition_types, data_types_with("layout", c("year_age", "year_length"))
    )
    for (present_type in intersect(by_year_compositions, present_types)) {
      test <- object@data |>
        dplyr::filter(.data$type == present_type, .data$observed != -999) |>
        dplyr::group_by(
          dplyr::across(dplyr::all_of(composition_columns)),
          .drop = FALSE
        ) |>
        dplyr::group_map(.keep = TRUE, \(.x, .y) {
          validate_composition_data(.x)
        })
      if (sum(unlist(test)) > 0) {
        # A column that is not an axis, such as notes with a value for each
        # row, splits the composition of 1 fleet and year into parts that do
        # not each sum to 1, so the columns that split it are named.
        type_rows <- dplyr::filter(
          object@data,
          .data$type == present_type, .data$observed != -999
        )
        # The disposition is NULL, and left out, when the data have no
        # such column.
        fleet_year <- paste(
          type_rows[["fleet"]], type_rows[["timing"]],
          type_rows[["disposition"]]
        )
        split_columns <- Filter(function(column) {
          any(tapply(type_rows[[column]], fleet_year, dplyr::n_distinct) > 1)
        }, setdiff(composition_columns, c("fleet", "timing", "disposition")))
        cli::cli_abort(c(
          "x" = "The above errors were found in your {present_type}.",
          "i" = if (length(split_columns) > 0) {
            "The rows of 1 fleet and year differ in {.val {split_columns}},
            so they form more than 1 composition. FIMS treats every data
            column it does not use as an axis, with 1 composition per level.
            If 1 of these columns is not an axis, remove it from the data."
          }
        ))
      }
    }
    if (length(errors) > 0) {
      return(errors)
    } else {
      return(TRUE)
    }
  }
)

validate_data_colnames <- function(data) {
  the_column_names <- colnames(data)
  errors <- character()
  if (!"type" %in% the_column_names) {
    errors <- c(errors, "data must contain 'type'")
  }
  if (!"fleet" %in% the_column_names) {
    errors <- c(errors, "data must contain 'fleet'")
  }
  if (!"timing" %in% the_column_names) {
    errors <- c(errors, "data must contain 'timing'")
  }
  if (!"observed" %in% the_column_names) {
    errors <- c(errors, "data must contain 'observed'")
  }
  if (!"unit" %in% the_column_names) {
    errors <- c(errors, "data must contain 'unit'")
  }
  if (!any(c("age", "length") %in% the_column_names)) {
    errors <- c(errors, "data must contain 'ages' and/or 'lengths'")
  }
  return(errors)
}

# Checks the rules of `timing` and `timing_end` (inst/architecture/inputs.md).
validate_timing <- function(data) {
  if ("fraction" %in% names(data)) {
    cli::cli_abort(c(
      "x" = "The data have a {.var fraction} column. The time within the year
      is part of {.var timing}.",
      "i" = "A survey read halfway through 2020 has {.code timing = 2020.5},
      and {.code as_timing(\"2020-07-01\")} gives the decimal year of a
      date. Add each fraction to its {.var timing} and remove the
      {.var fraction} column."
    ))
  }
  timing <- data[["timing"]]
  year <- floor(timing)
  timing_end <- if (utils::hasName(data, "timing_end")) {
    data[["timing_end"]]
  } else {
    rep(NA_real_, NROW(data))
  }
  if (!is.numeric(timing_end) && !all(is.na(timing_end))) {
    cli::cli_abort("{.var timing_end} must be in numeric format.")
  }
  # FIMSFrame() writes `year`, so the data of a FIMSFrame can make another.
  given_year <- data[["year"]]
  if (!is.null(given_year) && !identical(as.numeric(given_year), year)) {
    cli::cli_abort(c(
      "x" = "The data have a {.var year} column that is not the year of
      {.var timing}.",
      "i" = "{.fn FIMSFrame} writes {.var year}, the whole year of each
      {.var timing}. Remove the {.var year} column."
    ))
  }
  is_observation <- data[["type"]] %in% names(observation_types())
  is_within <- !is.na(timing) & timing != year
  has_end <- !is.na(timing_end)
  not_by_year <- !is_observation & (is_within | has_end)
  if (any(not_by_year)) {
    first <- which(not_by_year)[1]
    example <- "{.var timing} {.val {timing[first]}}"
    if (has_end[first]) {
      example <- paste(
        example, "with {.var timing_end} {.val {timing_end[first]}}"
      )
    }
    end_filter <- if (any(has_end)) " | !is.na(timing_end)" else ""
    cli::cli_abort(c(
      "x" = paste0(
        "{.val {unique(data[['type']][not_by_year])}} rows have a time within
        a year or a {.var timing_end}, such as ", example, "."
      ),
      "i" = "These rows are by year, so they take a whole year in
      {.var timing}, or {.code NA} for every year, and no
      {.var timing_end}.",
      "i" = "Find the rows with {.code dplyr::filter(data, type ==
      \"{data[['type']][first]}\", timing !=
      floor(timing){end_filter})}."
    ))
  }
  # A row with no timing and a timing_end has no year for its window.
  is_outside_year <- has_end & dplyr::coalesce(
    timing_end < timing | timing_end > year + 1, TRUE
  )
  if (any(is_outside_year)) {
    cli::cli_abort(c(
      "x" = "{sum(is_outside_year)} row{?s} {?has/have} a {.var timing_end}
      before {?its/their} {.var timing} or after the end of {?its/their}
      year, such as {.var timing} {.val {timing[is_outside_year][1]}} with
      {.var timing_end} {.val {timing_end[is_outside_year][1]}}.",
      "i" = "A fishing window runs from {.var timing} up to
      {.var timing_end}, within 1 year. The end of 2020 is
      {.code timing_end = 2021}. Give a window that crosses a year boundary
      as 1 catch row in each year.",
      "i" = "Find the rows with {.code dplyr::filter(data, timing_end <
      timing | timing_end > floor(timing) + 1)}."
    ))
  }
  sources <- row_sources(data, data)
  is_survey_end <- sources %in% "survey" & has_end
  if (any(is_survey_end)) {
    cli::cli_abort(c(
      "x" = "{.val {unique(data[['type']][is_survey_end])}} rows of
      {.val {unique(data[['fleet']][is_survey_end])}} have a
      {.var timing_end}.",
      "i" = "An index, or a composition of a fleet with no catch rows, is
      read at 1 time, its {.var timing}, so it takes no {.var timing_end}.",
      "i" = "Find the rows with {.code dplyr::filter(data, fleet ==
      \"{data[['fleet']][is_survey_end][1]}\", type ==
      \"{data[['type']][is_survey_end][1]}\", !is.na(timing_end))}."
    ))
  }
  is_amount <- data_set_type(data) %in% catch_amount_types
  no_end <- is_amount & is_within & !has_end
  if (any(no_end)) {
    cli::cli_abort(c(
      "x" = "Catch rows of {.val {unique(data[['fleet']][no_end])}} have a
      {.var timing} within the year and no {.var timing_end}, such as
      {.val {timing[no_end][1]}}.",
      "i" = "A catch row covers its fleet's fishing window, from
      {.var timing} up to {.var timing_end}. Give the end of the window in
      {.var timing_end}, or give a whole year in {.var timing} for catch over
      the whole year. For a pulse, give {.var timing_end} equal to
      {.var timing}.",
      "i" = "Find the rows with {.code dplyr::filter(data, fleet ==
      \"{data[['fleet']][no_end][1]}\", type == \"catch\", timing !=
      floor(timing))}."
    ))
  }
  rows <- data
  rows[["year"]] <- year
  rows[["timing_end"]] <- timing_end
  repeated <- catch_window_rows(rows) |>
    dplyr::distinct(dplyr::across(dplyr::all_of(
      c("fleet", "year", "start", "end")
    ))) |>
    dplyr::filter(dplyr::n() > 1, .by = c("fleet", "year"))
  if (nrow(repeated) > 0) {
    first <- dplyr::filter(
      repeated,
      .data[["fleet"]] == repeated[["fleet"]][1],
      .data[["year"]] == repeated[["year"]][1]
    )
    cli::cli_abort(c(
      "x" = "Fleet {.val {first[['fleet']][1]}} has {nrow(first)} fishing
      windows in {first[['year']][1]}, from the {.var timing} and
      {.var timing_end} of its catch rows:
      {.val {window_labels(first[['year']][1], first)}}.",
      "i" = "A fleet fishes in 1 window a year, and its catch rows of any
      disposition and level in that year share it. Give each window its own
      fleet name, such as {.val {paste0(first[['fleet']][1], '_spring')}}.",
      "i" = "A -999 catch row gives a window only when it has a
      {.var timing} within the year or a {.var timing_end}, as a missing
      catch says nothing about when the fleet fished.",
      "i" = "Find the rows with {.code dplyr::filter(data, fleet ==
      \"{first[['fleet']][1]}\", type == \"catch\", floor(timing) ==
      {first[['year']][1]})}."
    ))
  }
  # A share or composition of the catch, and any other data of a fleet's
  # catch, is of the catch in the window, so a time it gives must be the
  # window. A bare year, with no timing_end, takes the window.
  window_of_year <- catch_windows(rows)
  is_catch_part <- sources %in% "catch" & !is_amount & (is_within | has_end)
  if (any(is_catch_part)) {
    parts <- rows[is_catch_part, ]
    parts[["start"]] <- fraction_of_year(parts[["timing"]], parts[["year"]])
    parts[["end"]] <- dplyr::coalesce(
      fraction_of_year(parts[["timing_end"]], parts[["year"]]), 1
    )
    matched <- dplyr::left_join(
      parts, window_of_year,
      by = c("fleet", "year"), suffix = c("", "_window")
    )
    differs <- is.na(matched[["start_window"]]) |
      matched[["start"]] != matched[["start_window"]] |
      matched[["end"]] != matched[["end_window"]]
    if (any(differs)) {
      first <- matched[differs, ][1, ]
      cli::cli_abort(c(
        "x" = "{.val {data_set_type(first)}} rows of fleet
        {.val {first[['fleet']]}} in {first[['year']]} have a time that is
        not the fishing window of its catch.",
        "i" = "Compositions and shares of a fleet's catch are of its catch in
        its fishing window. Give them a whole year in {.var timing} and no
        {.var timing_end}, and they take the window of the catch rows.",
        "i" = "Find the rows with {.code dplyr::filter(data, fleet ==
        \"{first[['fleet']]}\", floor(timing) == {first[['year']]})}."
      ))
    }
  }
  # Each survey data set has 1 time a year: an index or a survey composition
  # is read at 1 time each year, which may differ by year. Data of the catch
  # take its window, checked above.
  set_columns <- c("fleet", "year", setdiff(names(data), data_columns))
  times <- rows[sources %in% "survey", ] |>
    dplyr::mutate(data_set = data_set_type(dplyr::pick(dplyr::any_of(
      c("type", "disposition", "unit")
    )))) |>
    dplyr::summarize(
      n_times = dplyr::n_distinct(.data[["timing"]], .data[["timing_end"]]),
      .by = dplyr::all_of(c("data_set", set_columns))
    ) |>
    dplyr::filter(.data[["n_times"]] > 1)
  if (nrow(times) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {times[['data_set']][1]}} rows of fleet
      {.val {times[['fleet']][1]}} have {times[['n_times']][1]} times in
      {times[['year']][1]}.",
      "i" = "A survey data set is read at 1 time in each year, so its rows
      in a year share 1 {.var timing}. The time can differ by year.",
      "i" = "Use {.code dplyr::distinct(dplyr::filter(data, fleet ==
      \"{times[['fleet']][1]}\", floor(timing) == {times[['year']][1]}),
      type, timing)} to see the times."
    ))
  }
  invisible(TRUE)
}

# The model year of each data row, `year`, and `timing_end`, NA where a row
# has none. Observation rows can fall within a year, so code that reads the
# year of a data row reads `year`. Other rows take whole years, so their
# `timing` is their year too.
add_timing_columns <- function(data) {
  if (!utils::hasName(data, "timing_end")) {
    data[["timing_end"]] <- NA_real_
  }
  data[["timing_end"]] <- as.numeric(data[["timing_end"]])
  data[["year"]] <- floor(data[["timing"]])
  dplyr::relocate(
    data, dplyr::all_of(c("timing_end", "year")),
    .after = "timing"
  )
}

# Fishing windows as text, such as "2020.25 to 2020.5" or "a pulse at
# 2020.62", for messages.
window_labels <- function(year, windows) {
  start <- year + windows[["start"]]
  end <- year + windows[["end"]]
  dplyr::if_else(
    windows[["start"]] == windows[["end"]],
    paste("a pulse at", start),
    paste(start, "to", end)
  )
}

# The uncertainty column is optional. For the rows of each data type the
# model fits (observation_types() in R/data_types.R) it must hold the
# distribution formula that the data are fit to. A numeric column is easy to
# create by accident and would otherwise only fail when the model is
# initialized.
validate_uncertainty <- function(data) {
  if (!"uncertainty" %in% colnames(data)) {
    return(invisible(TRUE))
  }
  distribution_rows <- data[["type"]] %in% names(observation_types())
  supplied <- data[["uncertainty"]][distribution_rows]
  supplied <- supplied[!is.na(supplied)]
  if (length(supplied) == 0) {
    return(invisible(TRUE))
  }
  if (!is.character(supplied)) {
    cli::cli_abort(c(
      "x" = "{.var uncertainty} must be a character column of distribution
      formulas, not {.cls {class(supplied)}}.",
      "i" = "Use a one-sided formula for each row, for example
      {.code \"~dlnorm(meanlog = log_catch_expected, sdlog = 0.1)\"}."
    ))
  }
  formulas <- unique(supplied)
  invalid <- vapply(
    formulas,
    function(formula) {
      tryCatch(
        {
          parse_data_distribution(formula)
          NA_character_
        },
        error = function(e) conditionMessage(e)
      )
    },
    character(1)
  )
  invalid <- invalid[!is.na(invalid)]
  if (length(invalid) > 0) {
    cli::cli_abort(c(
      "x" = "{.var uncertainty} has values that are not valid distribution
      formulas: {.val {names(invalid)}}.",
      "i" = "The parser reports: {invalid[[1]]}",
      "i" = "Use a one-sided formula for each row, for example
      {.code \"~dlnorm(meanlog = log_catch_expected, sdlog = 0.1)\"}."
    ))
  }
  invisible(TRUE)
}

validate_composition_data <- function(data) {
  composition_type <- pretty_type(unique(data[["type"]]))
  if (all(data[["observed"]] == -999)) {
    return(0)
  }
  groupings <- names(data)[
    sapply(
      data,
      function(x) dplyr::n_distinct(x, na.rm = FALSE) == 1 & !all(is.na(x))
    )
  ]
  grouping_message <- glue::glue("{groupings} = {data[1, groupings]}")
  names(grouping_message) <- rep("*", length(grouping_message))
  units <- unique(data[["unit"]])
  errors <- vector()
  if (length(units) != 1) {
    errors <- c(
      errors,
      "x" = "There should only be one unit per grouping, units are {units}."
    )
  }
  sum_of_observed <- sum(data[["observed"]])
  if (all(units == "proportion") && abs(sum_of_observed - 1.0) > 1e-3) {
    errors <- c(
      errors,
      "x" = "The sum is equal to {sum_of_observed}, not 1.0."
    )
  }
  if (length(errors) > 0) {
    cli::cli_bullets(c(
      " " = "Group-level information for {composition_type} errors",
      grouping_message,
      "!" = "Errors are as follows:",
      errors
    ))
    return(1)
  } else {
    return(0)
  }
}

validate_dimension_of_conversion <- function(data, n_groups, n_timings) {
  good_data <- dplyr::filter(data, .data$observed != -999)
  good_type <- unique(data[["type"]])
  if (length(good_type) > 1) {
    cli::cli_abort(c(
      "x" = "Only 1 type of data can be checked at a time.",
      "i" = "{.var data} has {.val {good_type}}."
    ))
  }
  n_rows <- NROW(good_data)
  n_timings <- dplyr::if_else(
    length(unique(good_data[["timing"]])) == 1,
    1,
    n_timings
  )
  if (n_timings == 1) {
    if (n_rows < n_groups) {
      cli::cli_abort(
        "You are missing combinations of {good_type}, where your {.var data}
        has {n_rows} row{?s} but should have at least {n_groups} rows."
      )
    } else {
      return(TRUE)
    }
  }
  if (n_timings * n_groups > n_rows) {
    cli::cli_abort(
      "You are missing combinations of timing and {good_type}, where your
      {.var data} has {n_rows} row{?s} but should have at least
      {n_groups * n_timings} rows."
    )
  } else {
    return(TRUE)
  }
}

# FIMSFrame() takes fleets from every row. A fleet named only in rows such as
# weight_at_age would be added to the model with default parameters, so every
# fleet must have observations.
validate_fleets_have_observations <- function(data) {
  observed_fleets <- data |>
    dplyr::filter(.data[["type"]] %in% names(observation_types())) |>
    dplyr::pull(.data[["fleet"]])
  fleets_without_observations <- setdiff(
    stats::na.omit(data[["fleet"]]),
    observed_fleets
  )
  if (length(fleets_without_observations) > 0) {
    cli::cli_abort(c(
      "x" = "The following fleets have no catch, index, or composition data:
      {.val {fleets_without_observations}}.",
      "i" = "Every fleet present in your data must have at least catch, index,
      or composition data, e.g., a fleet with just age_to_length_conversion data
      is not allowed.",
      "i" = "Check the {.var fleet} and {.var type} values in the rows for
      the following fleets: {.val {fleets_without_observations}}, where
      {.code dplyr::count(data, fleet, type)} is helpful for investigating data
      types by fleet."
    ))
  }
  invisible(TRUE)
}

# Finds the rows each fleet uses in each year of a fleet- and year-specific
# input. A fleet uses the first rows it finds in this order: its own rows for
# that year, its own rows with timing = NA, the shared rows (fleet = NA) for
# that year, and the shared rows with timing = NA. `has_source` is FALSE when
# there are none, and the caller decides whether that is an error.
find_table_sources <- function(data, fleets, years) {
  # is.na() keeps fleet = NA apart from a fleet named "NA".
  # as.numeric() prints integer and double years the same way.
  table_key <- function(fleet, timing) {
    paste(is.na(fleet), fleet, as.numeric(timing))
  }
  supplied <- unique(table_key(data[["fleet"]], data[["timing"]]))
  tidyr::expand_grid(
    fleet = as.character(fleets),
    year = years
  ) |>
    dplyr::mutate(
      source_fleet = dplyr::if_else(
        table_key(.data[["fleet"]], .data[["year"]]) %in% supplied |
          table_key(.data[["fleet"]], NA) %in% supplied,
        .data[["fleet"]],
        NA_character_
      ),
      source_timing = dplyr::if_else(
        table_key(.data[["source_fleet"]], .data[["year"]]) %in% supplied,
        as.numeric(.data[["year"]]),
        NA_real_
      ),
      has_source = table_key(
        .data[["source_fleet"]],
        .data[["source_timing"]]
      ) %in% supplied
    )
}

# Returns the age_to_length_conversion table a fleet uses in each model year,
# chosen by find_table_sources(). When every year uses the same rows, 1 table
# is returned (timing = NA) for all years.
# Each age is rescaled to sum to 1 so values can be entered as proportions or
# counts. An age that does not sum to 1 would otherwise get more or less weight
# in the expected length compositions. Given a fleet's length bins in
# `lengths`, probability for lengths below the first bin is added to the first
# bin and above the last bin to the last bin, so the end bins hold the minus
# and plus groups, as observed ages are folded for ageing_error. Lengths
# between bins are an error because assigning them depends on whether bins
# are lower edges or centers.
resolve_age_to_length_conversion <- function(data, years, fleet = NA,
                                             lengths = NULL) {
  owner <- if (is.na(fleet)) {
    "the shared rows (fleet = NA)"
  } else {
    paste0("fleet \"", fleet, "\"")
  }
  missing_message <- if (is.na(fleet)) {
    "No shared (fleet = NA) {.var age_to_length_conversion} rows cover these
    years: {missing_years}."
  } else {
    "No {.var age_to_length_conversion} rows cover fleet {.val {fleet}} in
    these years: {missing_years}."
  }
  conversion_data <- dplyr::filter(
    data,
    .data[["type"]] == "age_to_length_conversion"
  )
  sources <- find_table_sources(conversion_data, fleet, years) |>
    dplyr::select(
      timing = "year", "source_fleet", "source_timing", "has_source"
    )
  if (!all(sources[["has_source"]])) {
    missing_years <- sources[["timing"]][!sources[["has_source"]]]
    cli::cli_abort(missing_message)
  }
  n_sources <- dplyr::n_distinct(
    sources[["source_fleet"]],
    sources[["source_timing"]]
  )
  if (n_sources == 1) {
    sources <- dplyr::mutate(sources[1, ], timing = NA_real_)
  }
  conversion <- sources |>
    dplyr::inner_join(
      dplyr::select(
        conversion_data,
        source_fleet = "fleet",
        source_timing = "timing",
        "age",
        "length",
        "observed"
      ),
      by = c("source_fleet", "source_timing"),
      na_matches = "na",
      relationship = "many-to-many"
    ) |>
    dplyr::mutate(
      value = .data[["observed"]] / sum(.data[["observed"]]),
      .by = c("timing", "age")
    )
  if (!is.null(lengths)) {
    first_bin <- min(lengths)
    last_bin <- max(lengths)
    conversion_lengths <- unique(conversion[["length"]])
    between_bins <- conversion_lengths[
      conversion_lengths > first_bin & conversion_lengths < last_bin &
        !conversion_lengths %in% lengths
    ]
    if (length(between_bins) > 0) {
      cli::cli_abort(c(
        "{.var age_to_length_conversion} for {owner} has lengths between the
        fleet's length bins: {sort(between_bins)}.",
        "i" = "Give the conversion on the fleet's length bins."
      ))
    }
    conversion <- dplyr::mutate(
      conversion,
      outside = .data[["length"]] < first_bin | .data[["length"]] > last_bin,
      length = pmin(pmax(.data[["length"]], first_bin), last_bin)
    )
    # 1 line per age for each table used, not for each year that uses it.
    moved <- conversion |>
      dplyr::filter(.data[["outside"]]) |>
      dplyr::distinct(dplyr::across(dplyr::all_of(
        c("source_fleet", "source_timing", "age", "length", "value")
      ))) |>
      dplyr::summarize(
        moved = sum(.data[["value"]]),
        .by = c("source_fleet", "source_timing", "age")
      ) |>
      dplyr::mutate(
        year = ifelse(
          is.na(.data[["source_timing"]]),
          "",
          paste0(" (", .data[["source_timing"]], ")")
        ),
        label = paste0("Age ", .data[["age"]], .data[["year"]])
      ) |>
      # Matches the tolerance for composition data.
      dplyr::filter(.data[["moved"]] > 1e-3)
    if (NROW(moved) > 0) {
      shares <- signif(moved[["moved"]], 4)
      age_messages <- glue::glue("{moved[['label']]}: {shares} moved.")
      names(age_messages) <- rep("*", length(age_messages))
      cli::cli_warn(c(
        "{.var age_to_length_conversion} for {owner} has lengths outside the
        fleet's length bins ({first_bin}-{last_bin}).",
        "i" = "Their probabilities are added to the first and last bins.",
        age_messages
      ))
    }
    conversion <- dplyr::summarize(
      conversion,
      value = sum(.data[["value"]]),
      .by = c("timing", "age", "length")
    )
  }
  conversion |>
    dplyr::select(dplyr::all_of(c("timing", "age", "length", "value"))) |>
    dplyr::arrange(.data[["timing"]], .data[["age"]], .data[["length"]])
}

# Length is conditional on age, so rows for ages outside the model ages cannot
# be added to other ages. The numbers at age needed to combine them are not in
# the model, so the rows are dropped.
drop_age_to_length_conversion_ages <- function(data, ages) {
  if (length(ages) == 0) {
    return(data)
  }
  outside <- data[["type"]] == "age_to_length_conversion" &
    !data[["age"]] %in% ages
  if (!any(outside)) {
    return(data)
  }
  dropped_ages <- sort(unique(data[["age"]][outside]))
  cli::cli_warn(
    "{.var age_to_length_conversion} rows for ages outside the model ages
    ({min(ages)}-{max(ages)}) are not used: {dropped_ages}."
  )
  data[!outside, ]
}

validate_age_to_length_conversion <- function(data, ages, years,
                                              fleet_length_bins) {
  all_data <- data
  data <- dplyr::filter(data, .data[["type"]] == "age_to_length_conversion")
  observed <- data[["observed"]]
  if (any(is.na(observed) | observed < 0)) {
    cli::cli_abort(c(
      "{.var age_to_length_conversion} values in {.var observed} must be 0 or
      greater.",
      "i" = "Missing values, including -999, are not allowed."
    ))
  }
  bad_timings <- setdiff(stats::na.omit(data[["timing"]]), years)
  if (length(bad_timings) > 0) {
    cli::cli_abort(c(
      "{.var age_to_length_conversion} has timings outside the model years
      ({min(years)}-{max(years)}): {bad_timings}.",
      "i" = "Use {.code timing = NA} rows as the default for every year."
    ))
  }
  # Nothing is averaged, so each fleet, timing, age, and length needs 1 row.
  n_duplicates <- data |>
    dplyr::count(
      .data[["fleet"]], .data[["timing"]], .data[["age"]], .data[["length"]]
    ) |>
    dplyr::filter(.data[["n"]] > 1) |>
    NROW()
  if (n_duplicates > 0) {
    cli::cli_abort(
      "{.var age_to_length_conversion} has more than 1 row for
      {n_duplicates} combination{?s} of fleet, timing, age, and length."
    )
  }
  # Each table (fleet and timing, where NA is the shared or default table) is
  # checked on its own. Fleet names are quoted so they cannot look like a
  # timing.
  table_label <- function(fleet, timing) {
    dplyr::case_when(
      is.na(fleet) & is.na(timing) ~ "",
      is.na(timing) ~ paste0(" (\"", fleet, "\")"),
      is.na(fleet) ~ paste0(" (", timing, ")"),
      .default = paste0(" (\"", fleet, "\", ", timing, ")")
    )
  }
  age_sums <- data |>
    dplyr::summarize(
      sum_observed = sum(.data[["observed"]]),
      is_number = all(.data[["unit"]] %in% "number"),
      .by = c("fleet", "timing", "age")
    ) |>
    dplyr::mutate(
      label = paste0(
        "Age ", .data[["age"]],
        table_label(.data[["fleet"]], .data[["timing"]])
      )
    )
  zero_ages <- dplyr::filter(age_sums, .data[["sum_observed"]] == 0)
  if (NROW(zero_ages) > 0) {
    zero_messages <- glue::glue("{zero_ages[['label']]} is all 0.")
    names(zero_messages) <- rep("*", length(zero_messages))
    cli::cli_abort(c(
      "{.var age_to_length_conversion} values cannot all be 0 for an age.",
      zero_messages
    ))
  }
  # A length that no age can reach has an expected proportion of 0, so a fish
  # measured at that length has a likelihood at or near 0, and the expected
  # ages of that length bin are 0 divided by 0.
  zero_lengths <- data |>
    dplyr::summarize(
      total = sum(.data[["observed"]]),
      .by = c("fleet", "timing", "length")
    ) |>
    dplyr::filter(.data[["total"]] == 0)
  if (NROW(zero_lengths) > 0) {
    zero_messages <- glue::glue(
      "Length {zero_lengths[['length']]}",
      "{table_label(zero_lengths[['fleet']], zero_lengths[['timing']])}",
      " is all 0."
    )
    names(zero_messages) <- rep("*", length(zero_messages))
    cli::cli_abort(c(
      "{.var age_to_length_conversion} values cannot all be 0 for a length.",
      zero_messages
    ))
  }
  # Counts (unit = "number") are rescaled without a warning. Any other unit is
  # read as proportions, which may be an input error if they do not sum to 1.
  # The 1e-3 tolerance matches composition data.
  rescaled_ages <- dplyr::filter(
    age_sums,
    !.data[["is_number"]],
    abs(.data[["sum_observed"]] - 1) > 1e-3
  )
  if (NROW(rescaled_ages) > 0) {
    sums <- signif(rescaled_ages[["sum_observed"]], 4)
    age_messages <- glue::glue("{rescaled_ages[['label']]} sums to {sums}.")
    names(age_messages) <- rep("*", length(age_messages))
    cli::cli_warn(c(
      "{.var age_to_length_conversion} values are rescaled to sum to 1 for
      each age.",
      age_messages
    ))
  }
  # Check the table each fleet with length data uses, so missing years, ages,
  # or lengths are found here rather than when the model is built.
  for (fleet in names(fleet_length_bins)) {
    bins <- fleet_length_bins[[fleet]]
    if (length(bins) == 0) {
      next
    }
    fleet_table <- resolve_age_to_length_conversion(all_data, years, fleet) |>
      dplyr::filter(.data[["length"]] %in% bins)
    missing_cells <- tidyr::expand_grid(
      timing = unique(fleet_table[["timing"]]),
      age = ages,
      length = bins
    ) |>
      dplyr::anti_join(
        fleet_table,
        by = c("timing", "age", "length"),
        na_matches = "na"
      )
    if (NROW(missing_cells) > 0) {
      cli::cli_abort(c(
        "The {.var age_to_length_conversion} table for fleet {.val {fleet}} is
        missing {NROW(missing_cells)} age and length combination{?s} in the
        fleet's length bins.",
        "i" = "Each table needs every model age and every length bin of the
        fleets that use it. The model ages come from {.arg ages} in
        {.fn FIMSFrame}, or else from the age compositions and the population
        weight at age."
      ))
    }
  }
  invisible(TRUE)
}

# Ageing error rows: `age` is the observed age, `uncertainty` the true age, and
# `observed` the probability of reading that true age as that age. The
# input-data vignette describes which rows apply to each fleet and year.

# Checked on the raw data, before the formatted-data filter drops early years.
validate_ageing_error <- function(data, ages, years) {
  # Allows for values stored to about 3 decimal places, as for compositions.
  rounding_tolerance <- 1e-3
  # Age compositions and conditional age-at-length give read ages, so their
  # fleets use ageing error (initialize_fleet()).
  read_age_fleets <- data |>
    dplyr::filter(
      .data[["type"]] %in% c("age_comp", "conditional_age_at_length"),
      !is.na(.data[["fleet"]])
    ) |>
    dplyr::pull(.data[["fleet"]]) |>
    unique()
  data <- dplyr::filter(data, .data[["type"]] == "ageing_error")
  if (NROW(data) == 0) {
    return(invisible(TRUE))
  }
  if (!"age" %in% colnames(data) || any(is.na(data[["age"]])) ||
    any(data[["age"]] != round(data[["age"]]))) {
    cli::cli_abort(c(
      "x" = "{.var ageing_error} has observed ages in {.var age} that are
      missing or not whole numbers.",
      "i" = "Each {.var ageing_error} row needs the observed age, a whole
      number, in {.var age}.",
      "i" = "Use {.code dplyr::filter(data, type == 'ageing_error', is.na(age)
      | age != round(age))} to find the rows."
    ))
  }
  if (!"uncertainty" %in% colnames(data) ||
    any(!grepl("^[0-9]+$", trimws(as.character(data[["uncertainty"]]))))) {
    cli::cli_abort(c(
      "x" = "{.var ageing_error} has true ages in {.var uncertainty} that are
      missing or not whole numbers.",
      "i" = "Each {.var ageing_error} row needs the true age, a whole number,
      in {.var uncertainty}. For example, use
      {.code uncertainty = as.character(true_age)}.",
      "i" = "Use {.code dplyr::distinct(dplyr::filter(data, type ==
      'ageing_error'), uncertainty)} to see the values."
    ))
  }
  observed <- data[["observed"]]
  invalid_values <- observed[
    is.na(observed) | observed < 0 | observed > 1 + rounding_tolerance
  ]
  if (length(invalid_values) > 0) {
    cli::cli_abort(c(
      "x" = "{.var ageing_error} has values in {.var observed} that are
      missing or are not probabilities: {.val {unique(invalid_values)}}.",
      "i" = "Each value is the probability of reading a true age as an
      observed age, so it must be between 0 and 1. Missing values, including
      -999, are not allowed.",
      "i" = "Use {.code dplyr::filter(data, type == 'ageing_error',
      is.na(observed) | observed < 0 | observed > 1)} to find the rows."
    ))
  }
  invalid_units <- data[["unit"]][
    is.na(data[["unit"]]) | data[["unit"]] != "proportion"
  ]
  if (length(invalid_units) > 0) {
    cli::cli_abort(c(
      "x" = "{.var ageing_error} has units other than {.val proportion}:
      {.val {unique(invalid_units)}}.",
      "i" = "Ageing error values are probabilities, so every row needs
      {.code unit = \"proportion\"}.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type ==
      'ageing_error'), unit)} to see the units."
    ))
  }
  unused_fleets <- setdiff(stats::na.omit(data[["fleet"]]), read_age_fleets)
  if (length(unused_fleets) > 0) {
    cli::cli_warn(c(
      "!" = "{.var ageing_error} rows are not used for fleets without
      {.var age_comp} or {.var conditional_age_at_length} data:
      {.val {unused_fleets}}.",
      "i" = "Use {.code fleet = NA} for rows that apply to every fleet with
      age-composition or conditional age-at-length data."
    ))
  }
  if (any(is.na(data[["fleet"]])) && length(read_age_fleets) == 0) {
    cli::cli_warn(c(
      "!" = "{.var ageing_error} rows are not used because no fleet has
      {.var age_comp} or {.var conditional_age_at_length} data."
    ))
  }
  # Rows that are not used cannot change the model, so the checks below that
  # compare rows within a fleet and timing skip them.
  data <- dplyr::filter(
    data,
    .data[["fleet"]] %in% read_age_fleets |
      (is.na(.data[["fleet"]]) & length(read_age_fleets) > 0)
  )
  if (NROW(data) == 0) {
    return(invisible(TRUE))
  }
  bad_timings <- setdiff(stats::na.omit(data[["timing"]]), years)
  if (length(bad_timings) > 0) {
    cli::cli_abort(c(
      "x" = "{.var ageing_error} has timings outside the model years
      ({min(years)}-{max(years)}): {.val {bad_timings}}.",
      "i" = "Ageing error applies to expected age compositions and
      conditional age-at-length, which exist only in the model years. Use
      {.code timing = NA} rows as the default for every year.",
      "i" = "Use {.code dplyr::distinct(dplyr::filter(data, type ==
      'ageing_error'), timing)} to see the timings."
    ))
  }

  data <- dplyr::mutate(
    data,
    true_age = as.integer(as.character(.data[["uncertainty"]])),
    group = ageing_error_group_label(.data[["fleet"]], .data[["timing"]])
  )
  duplicated_groups <- data |>
    dplyr::count(
      .data[["group"]], .data[["true_age"]], .data[["age"]],
      name = "n_rows"
    ) |>
    dplyr::filter(.data[["n_rows"]] > 1) |>
    dplyr::pull(.data[["group"]]) |>
    unique()
  if (length(duplicated_groups) > 0) {
    cli::cli_abort(c(
      "x" = "{.var ageing_error} has more than 1 row for the same true age and
      observed age in: {duplicated_groups}.",
      "i" = "Each fleet and timing needs 1 row for each true age and observed
      age.",
      "i" = "Use {.code dplyr::filter(dplyr::count(dplyr::filter(data, type ==
      'ageing_error'), fleet, timing, uncertainty, age), n > 1)} to find the
      rows."
    ))
  }
  # Each row is the probability of an observed age given a true age.
  # Combining rows for different true ages needs the numbers of fish at those
  # ages, which are unknown, so rows outside the model ages are not used.
  outside_true_ages <- sort(setdiff(data[["true_age"]], ages))
  if (length(outside_true_ages) > 0) {
    cli::cli_warn(c(
      "!" = "{.var ageing_error} rows for true ages outside the model ages
      ({min(ages)}-{max(ages)}) are not used: {.val {outside_true_ages}}."
    ))
  }
  # Check every supplied group before filtering, including groups containing
  # only true ages outside the model ages.
  groups_missing_true_ages <- data |>
    dplyr::summarize(
      complete = all(ages %in% .data[["true_age"]]),
      .by = dplyr::all_of("group")
    ) |>
    dplyr::filter(!.data[["complete"]]) |>
    dplyr::pull(.data[["group"]])
  if (length(groups_missing_true_ages) > 0) {
    cli::cli_abort(c(
      "x" = "{.var ageing_error} is missing true ages for:
      {groups_missing_true_ages}.",
      "i" = "{.var ageing_error} must span the model ages
      ({min(ages)}-{max(ages)}). Every model age needs rows as a true age in
      {.var uncertainty}.",
      "i" = "Use {.code dplyr::distinct(dplyr::filter(data, type ==
      'ageing_error'), fleet, timing, uncertainty)} to see the true ages."
    ))
  }
  data <- dplyr::filter(data, .data[["true_age"]] %in% ages)
  groups_missing_observed_ages <- data |>
    dplyr::summarize(
      complete = all(ages %in% .data[["age"]]),
      .by = dplyr::all_of(c("group", "true_age"))
    ) |>
    dplyr::filter(!.data[["complete"]]) |>
    dplyr::pull(.data[["group"]]) |>
    unique()
  if (length(groups_missing_observed_ages) > 0) {
    cli::cli_abort(c(
      "x" = "{.var ageing_error} is missing observed ages for:
      {groups_missing_observed_ages}.",
      "i" = "{.var ageing_error} must span the model ages
      ({min(ages)}-{max(ages)}). Each true age needs a row for every model age
      as an observed age.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type ==
      'ageing_error'), fleet, timing, uncertainty)} to see the number of
      observed ages for each true age."
    ))
  }
  outside_observed <- data[["age"]] < min(ages) | data[["age"]] > max(ages)
  if (any(outside_observed)) {
    moved <- data[outside_observed, ] |>
      dplyr::summarize(
        moved = sum(.data[["observed"]]),
        .by = dplyr::all_of(c("group", "true_age"))
      ) |>
      dplyr::filter(.data[["moved"]] > 1e-3)
    moved_messages <- glue::glue(
      "{moved[['group']]} true age {moved[['true_age']]}: ",
      "{signif(moved[['moved']], 4)} moved."
    )
    names(moved_messages) <- rep("*", length(moved_messages))
    cli::cli_warn(c(
      "!" = "{.var ageing_error} has observed ages outside the model ages
      ({min(ages)}-{max(ages)}).",
      "i" = "Their probabilities are added to the youngest and oldest model
      ages.",
      moved_messages
    ))
  }
  row_sums <- data |>
    dplyr::summarize(
      total = sum(.data[["observed"]]),
      .by = dplyr::all_of(c("group", "true_age"))
    )
  bad_sums <- dplyr::filter(
    row_sums,
    abs(.data[["total"]] - 1) > rounding_tolerance
  )
  if (NROW(bad_sums) > 0) {
    bad_rows <- unique(
      paste(bad_sums[["group"]], "true age", bad_sums[["true_age"]])
    )
    cli::cli_abort(c(
      "x" = "{.var ageing_error} probabilities across observed ages do not sum
      to 1 for: {bad_rows}.",
      "i" = "For each true age, the probabilities across observed ages must sum
      to 1 within {rounding_tolerance}. Check that {.var uncertainty} holds the
      true age and {.var age} the observed age. If the values were rounded,
      divide each true age's probabilities by their total.",
      "i" = "Use {.code dplyr::summarize(dplyr::filter(data, type ==
      'ageing_error'), total = sum(observed), .by = c(fleet, timing,
      uncertainty))} to see the sums."
    ))
  }
  # fold_ageing_error() rescales sums within the tolerance to exactly 1. Sums
  # that differ from 1 only by floating-point error are not reported.
  rescaled_sums <- dplyr::filter(row_sums, abs(.data[["total"]] - 1) > 1e-8)
  if (NROW(rescaled_sums) > 0) {
    sum_messages <- glue::glue(
      "{rescaled_sums[['group']]} true age {rescaled_sums[['true_age']]} ",
      "sums to {format(rescaled_sums[['total']], digits = 8)}."
    )
    names(sum_messages) <- rep("*", length(sum_messages))
    cli::cli_warn(c(
      "!" = "{.var ageing_error} values are rescaled to sum to 1 for each true
      age.",
      sum_messages
    ))
  }

  # An observed age that no true age is read as has an expected proportion of
  # 0, so a fish read at that age has a likelihood at or near 0.
  zero_columns <- fold_ageing_error(data, ages) |>
    dplyr::summarize(
      total = sum(.data[["observed"]]),
      .by = dplyr::all_of(c("fleet", "timing", "age"))
    ) |>
    dplyr::filter(.data[["total"]] < rounding_tolerance)
  if (NROW(zero_columns) > 0) {
    bad_rows <- unique(paste(
      ageing_error_group_label(
        zero_columns[["fleet"]],
        zero_columns[["timing"]]
      ),
      "observed age",
      zero_columns[["age"]]
    ))
    minimum_total <- format(rounding_tolerance, scientific = FALSE)
    cli::cli_abort(c(
      "x" = "{.var ageing_error} gives these observed ages a total probability
      below {minimum_total} across true ages: {bad_rows}.",
      "i" = "Every observed age needs a total of at least {minimum_total},
      because a fish read at an age with an expected proportion of 0 has a
      likelihood at or near 0.",
      "i" = "Use {.code dplyr::summarize(dplyr::filter(data, type ==
      'ageing_error'), total = sum(observed), .by = c(fleet, timing, age))} to
      see the totals."
    ))
  }

  missing_years <- find_ageing_error_sources(data, read_age_fleets, years) |>
    dplyr::filter(!.data[["has_source"]]) |>
    dplyr::summarize(
      years = paste(.data[["year"]], collapse = ", "),
      .by = dplyr::all_of("fleet")
    )
  if (NROW(missing_years) > 0) {
    fleet_years <- paste0(
      missing_years[["fleet"]], " (", missing_years[["years"]], ")"
    )
    cli::cli_abort(c(
      "x" = "{.var ageing_error} is missing years for these fleets:
      {fleet_years}.",
      "i" = "Add rows for the missing years, or add {.code timing = NA} rows
      to use as the default for any year without its own rows.",
      "i" = "Use {.code dplyr::distinct(dplyr::filter(data, type ==
      'ageing_error'), fleet, timing)} to see the timings with rows."
    ))
  }
  invisible(TRUE)
}

# Labels rows in messages and groups. Fleet names are quoted so no name can
# match the label for fleet = NA.
ageing_error_group_label <- function(fleet, timing) {
  paste0(
    "fleet ",
    ifelse(is.na(fleet), "NA (all fleets)", paste0("\"", fleet, "\"")),
    " timing ", dplyr::coalesce(as.character(timing), "NA")
  )
}

# Drops true ages outside the model ages, adds observed ages outside the model
# ages to the youngest age or the plus group, then divides each true age by
# its total so it sums to exactly 1.
fold_ageing_error <- function(data, ages) {
  data |>
    dplyr::mutate(
      true_age = as.integer(as.character(.data[["uncertainty"]])),
      age = pmin(pmax(.data[["age"]], min(ages)), max(ages))
    ) |>
    dplyr::filter(.data[["true_age"]] %in% ages) |>
    dplyr::summarize(
      observed = sum(.data[["observed"]]),
      .by = dplyr::all_of(c("fleet", "timing", "true_age", "age"))
    ) |>
    dplyr::mutate(
      observed = .data[["observed"]] / sum(.data[["observed"]]),
      .by = dplyr::all_of(c("fleet", "timing", "true_age"))
    )
}

# Finds the rows each fleet uses in each year with find_table_sources().
# Without fleet = NA rows, fleets with no rows of their own are left out, so
# they have no ageing error.
find_ageing_error_sources <- function(data, fleets, years) {
  if (!any(is.na(data[["fleet"]]))) {
    fleets <- intersect(fleets, data[["fleet"]])
  }
  find_table_sources(data, fleets, years)
}

# Returns each fleet's matrices, 1 with timing = NA if the same in every year,
# otherwise 1 per year. Assumes validate_ageing_error() has passed.
resolve_ageing_error <- function(data, fleets, ages, years) {
  data <- dplyr::filter(data, .data[["type"]] == "ageing_error")
  if (NROW(data) == 0) {
    return(NULL)
  }
  matrices <- fold_ageing_error(data, ages)
  find_ageing_error_sources(data, fleets, years) |>
    dplyr::mutate(
      timing = if (all(is.na(.data[["source_timing"]]))) {
        NA_real_
      } else {
        as.numeric(.data[["year"]])
      },
      .by = dplyr::all_of("fleet")
    ) |>
    dplyr::distinct(
      .data[["fleet"]], .data[["timing"]],
      .data[["source_fleet"]], .data[["source_timing"]]
    ) |>
    dplyr::inner_join(
      dplyr::rename(matrices, source_fleet = "fleet", source_timing = "timing"),
      by = c("source_fleet", "source_timing"),
      relationship = "many-to-many"
    ) |>
    dplyr::select(
      dplyr::all_of(c("fleet", "timing", "true_age", "age", "observed"))
    ) |>
    dplyr::arrange(
      .data[["fleet"]], .data[["timing"]], .data[["true_age"]], .data[["age"]]
    )
}

# Each conditional age-at-length row is fit to the expected proportion at its
# age, so its age must be a model age.
validate_conditional_age_at_length <- function(data, ages) {
  # Without ages there is no age for these rows to match
  if (!"age" %in% colnames(data)) {
    return(invisible(TRUE))
  }
  outside_rows <- dplyr::filter(
    data,
    .data[["type"]] == "conditional_age_at_length",
    !.data[["age"]] %in% ages
  )
  if (NROW(outside_rows) == 0) {
    return(invisible(TRUE))
  }
  outside_fleets <- unique(outside_rows[["fleet"]])
  outside_ages <- sort(unique(outside_rows[["age"]]), na.last = TRUE)
  cli::cli_abort(c(
    "x" = "{.var conditional_age_at_length} rows for
    {cli::qty(length(outside_fleets))}fleet{?s} {.val {outside_fleets}} have
    ages that are missing or outside the model ages ({min(ages)}-{max(ages)}):
    {.val {outside_ages}}.",
    "i" = "The model ages come from {.arg ages} in {.fn FIMSFrame}, or else
    from the age compositions ({.var age_comp}) and the weight at age
    ({.var weight_at_age}). Each conditional age-at-length row needs a model
    age.",
    "i" = "Use {.code dplyr::filter(data, type == 'conditional_age_at_length',
    !age %in% {min(ages)}:{max(ages)})} to find the rows."
  ))
}

# Each fleet fits catch and index to expected weight (mt) or expected numbers,
# chosen from `unit`, and the model holds 1 unit per fleet for index and 1
# for each disposition of catch, so retained catch can be in weight and
# discarded catch in numbers. A share of the catch retained or discarded is
# a data set of its own (data_set_type()), with its own unit, so a fleet can
# give its discards in mt and the share discarded by numbers.
validate_catch_and_index_units <- function(data) {
  by_columns <- intersect(c("fleet", "type", "disposition"), names(data))
  fleet_units <- data |>
    dplyr::filter(.data[["type"]] %in% c("catch", "index")) |>
    dplyr::select(dplyr::all_of(c(by_columns, "unit"))) |>
    dplyr::distinct()
  fleet_units[["data_set"]] <- data_set_type(fleet_units)
  count_columns <- paste(c(by_columns, "unit"), collapse = ", ")
  unknown_units <- setdiff(
    fleet_units[["unit"]], c("mt", "number", share_units)
  )
  if (length(unknown_units) > 0) {
    cli::cli_abort(c(
      "x" = "Catch and index data have the following units that FIMS does not
      use: {.val {unknown_units}}.",
      "i" = "The {.var unit} of catch and index data must be {.val mt} for
      weight or {.val number} for numbers. A share of the catch retained or
      discarded takes {.or {.val {share_units}}}.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type %in% c('catch',
      'index')), fleet, type, unit)} to find the rows with each unit."
    ))
  }
  # A share is of the part of the catch its disposition names, so an index
  # row or a catch row with no disposition cannot be one.
  shares_of_nothing <- fleet_units |>
    dplyr::filter(
      .data[["unit"]] %in% share_units,
      !.data[["data_set"]] %in% catch_share_types
    )
  if (NROW(shares_of_nothing) > 0) {
    share_fleets <- unique(shares_of_nothing[["fleet"]])
    share_types <- unique(shares_of_nothing[["type"]])
    cli::cli_abort(c(
      "x" = "Some {.val {share_types}} rows of
      {cli::qty(length(share_fleets))}fleet{?s} {.val {share_fleets}} have the
      unit {.or {.val {share_units}}}, but they are not shares of the catch.",
      "i" = "These units are for the share of a fleet's catch that is
      retained or discarded: {.val catch} rows with the {.var disposition}
      {.val retained} or {.val discarded}. Index rows, and catch rows with no
      {.var disposition}, take {.val mt} or {.val number}.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type %in% c('catch',
      'index')), {count_columns})} to find the rows with each unit."
    ))
  }
  mixed_units <- fleet_units |>
    dplyr::filter(dplyr::n() > 1, .by = c("fleet", "data_set")) |>
    dplyr::distinct(.data[["fleet"]], .data[["data_set"]])
  if (NROW(mixed_units) > 0) {
    # Such as "fleet1 catch retained", or "fleet1 catch" with no disposition.
    mixed_labels <- paste(
      mixed_units[["fleet"]],
      gsub("_", " ", mixed_units[["data_set"]], fixed = TRUE)
    )
    cli::cli_abort(c(
      "x" = "The following fleet and data types have more than one unit:
      {.val {mixed_labels}}.",
      "i" = "Use 1 unit for all catch rows of a fleet and disposition, and 1
      unit for all index rows of a fleet. Shares of the catch retained or
      discarded take 1 unit of their own, {.or {.val {share_units}}}.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type %in% c('catch',
      'index')), {count_columns})} to find the rows with each unit."
    ))
  }
  invisible(TRUE)
}

# A share of the catch retained or discarded (data_set_type()) is from 0 to
# 1. A share outside 0 to 1 warns rather than stops: dnorm can score it, and
# simulate_fims() draws such shares from dnorm, which a refit must read.
# dbeta cannot score a share at or outside 0 and 1, so beta_check() stops on
# one (validate_observation_support()). A share is not an amount, so it sets
# no F: a fleet with shares needs catch in mt or numbers too, of any
# disposition. Without it, the fleet does not fish, and a share of a catch of
# 0 is not defined.
validate_catch_shares <- function(data) {
  data_sets <- data_set_type(data)
  share_rows <- data[data_sets %in% catch_share_types, ]
  if (NROW(share_rows) == 0) {
    return(invisible(TRUE))
  }
  observed <- share_rows[["observed"]]
  is_outside <- observed != -999 & (observed < 0 | observed > 1)
  if (any(is_outside %in% TRUE)) {
    outside_fleets <- unique(share_rows[["fleet"]][is_outside %in% TRUE])
    cli::cli_warn(c(
      "!" = "{cli::qty(length(outside_fleets))}Fleet{?s} {.val {outside_fleets}}
      {?has/have} shares of the catch retained or discarded outside 0 to 1:
      {.val {unique(observed[is_outside %in% TRUE])}}.",
      "i" = "A {.val catch} row with a {.var disposition} and the unit
      {.or {.val {share_units}}} is the share of the catch kept or
      discarded, from 0 to 1. Use -999 for a share that is not known.",
      "i" = "Find the rows with {.code dplyr::filter(data, type == \"catch\",
      unit %in% c(\"proportion_mt\", \"proportion_number\"), observed != -999,
      observed < 0 | observed > 1)}."
    ))
  }
  no_amount_fleets <- setdiff(
    share_rows[["fleet"]], data[["fleet"]][data_sets %in% catch_amount_types]
  )
  if (length(no_amount_fleets) > 0) {
    cli::cli_abort(c(
      "x" = "{cli::qty(length(no_amount_fleets))}Fleet{?s}
      {.val {no_amount_fleets}} {?has/have} shares of the catch retained or
      discarded, but no catch in {.val mt} or {.val number}.",
      "i" = "A share sets no F. F follows the catch, retained catch or
      discarded catch, so without them the fleet does not fish, and a share
      of a catch of 0 is not defined.",
      "i" = "Give the fleet's catch, retained catch or discarded catch in at
      least 1 year, or remove its shares.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type == \"catch\"),
      fleet, disposition, unit)} to find each fleet's catch rows."
    ))
  }
  invisible(TRUE)
}

# A repeated row gives a data set more observations than the model predicts,
# and simulate_fims() would put 1 draw on both rows. Rows that differ in a
# column FIMS does not read, such as catch by area for a partition, are
# separate observations, as are catch rows of different dispositions. So
# rows of a data type count as repeated when they match in fleet, timing,
# disposition, the age or length its layout reads, and every column FIMS
# does not read. A share of the catch and an amount of 1 disposition differ
# in unit (data_set_type()), so with shares the unit is matched too.
validate_observation_duplicates <- function(data) {
  layout_columns <- list(
    year = NULL, year_age = "age", year_length = "length",
    keyed = c("age", "length")
  )
  types <- observation_types()
  duplicated_labels <- character(0)
  for (data_type in intersect(names(types), unique(data[["type"]]))) {
    read_columns <- layout_columns[[types[[data_type]][["layout"]]]]
    # Without the age or length its layout reads, a type's rows cannot be
    # told apart.
    if (length(read_columns) > 0 && !any(read_columns %in% names(data))) {
      next
    }
    type_rows <- dplyr::filter(data, .data[["type"]] == data_type)
    is_share <- data_set_type(type_rows) %in% catch_share_types
    unit_column <- if (any(is_share)) "unit"
    key_columns <- c(
      "type", "fleet", "timing",
      intersect(c("disposition", unit_column, read_columns), names(data)),
      setdiff(names(data), data_columns)
    )
    duplicated_rows <- type_rows |>
      dplyr::count(
        dplyr::across(dplyr::all_of(key_columns)),
        name = "number_of_rows"
      ) |>
      dplyr::filter(.data[["number_of_rows"]] > 1)
    if (NROW(duplicated_rows) == 0) {
      next
    }
    # The hint finds the rows of the first repeated data type. deparse1()
    # writes the call as R code, so a column name with a space gets
    # backticks and the hint still runs.
    if (length(duplicated_labels) == 0) {
      count_call <- deparse1(rlang::expr(dplyr::filter(
        dplyr::count(data, !!!rlang::syms(key_columns)),
        type == !!data_type, n > 1
      )))
    }
    # Each label names its columns, such as "area = west", and leaves out
    # those that are NA.
    duplicated_labels <- c(
      duplicated_labels,
      duplicated_rows |>
        dplyr::select(dplyr::all_of(key_columns)) |>
        purrr::pmap_chr(\(...) {
          values <- vapply(list(...), as.character, character(1))
          values <- values[!is.na(values)]
          paste(names(values), values, sep = " = ", collapse = ", ")
        })
    )
  }
  if (length(duplicated_labels) > 0) {
    cli::cli_abort(c(
      "x" = "The following observations have more than 1 row:
      {.val {duplicated_labels}}.",
      "i" = "Each fleet can have only 1 row of a data type for each
      {.var timing} and each {.var age} or {.var length} the type reads.
      Conditional age-at-length reads both. Rows that differ in an axis
      level, such as an area, or in a data type key, such as a birth year,
      are separate observations.",
      "i" = "Use {.code {count_call}} to find the rows."
    ))
  }
  invisible(TRUE)
}

# Weight and maturity at age are not fit to data, so a missing age or year
# would change biomass or spawning biomass instead of adding a -999
# observation. Rows with timing = NA are the default for every year, and rows
# with a timing replace that default for that year. Nothing is averaged.
validate_at_age_input <- function(data, type, ages, years) {
  # Without ages there is no age dimension to fill
  if (!"age" %in% colnames(data)) {
    return(invisible(TRUE))
  }
  input_rows <- dplyr::filter(data, .data[["type"]] == .env[["type"]])
  if (NROW(input_rows) == 0) {
    return(invisible(TRUE))
  }
  # e.g., "weight-at-age", for messages
  type_label <- gsub("_", "-", type)
  is_weight <- type == "weight_at_age"

  outside_timings <- setdiff(
    stats::na.omit(unique(input_rows[["timing"]])),
    years
  )
  if (length(outside_timings) > 0) {
    cli::cli_abort(c(
      "x" = "The {.var {type}} type in your input data contains
      information for years outside {min(years)}-{max(years)}, the model
      years and the year after the last model year.",
      "i" = "The invalid {type_label} data occurs in the following timings:
      {outside_timings}.",
      "i" = "Remove these rows of {type_label} data, or extend the model
      years with the {.arg years} argument of {.fn FIMSFrame}.",
      "i" = "Only the model years and the year after the last model year are
      allowed."
    ))
  }

  invalid_values <- input_rows[["observed"]][
    is.na(input_rows[["observed"]]) | input_rows[["observed"]] < 0
  ]
  if (length(invalid_values) > 0) {
    cli::cli_abort(c(
      "x" = "{.var {type}} has values that are missing or negative:
      {.val {unique(invalid_values)}}.",
      "i" = if (is_weight) {
        "Weight at age is used to calculate biomass, so every row needs a
        weight of 0 or more. Missing values, including -999, are not allowed."
      } else {
        "Maturity at age is used to calculate spawning biomass, so every row
        needs a value from 0 to 1. Missing values, including -999, are not
        allowed."
      },
      "i" = "Use {.code dplyr::filter(data, type == '{type}',
      is.na(observed) | observed < 0)} to find the rows."
    ))
  }

  duplicated_timings <- input_rows |>
    dplyr::count(.data[["fleet"]], .data[["timing"]], .data[["age"]]) |>
    dplyr::filter(.data[["n"]] > 1) |>
    dplyr::pull(.data[["timing"]]) |>
    unique()
  if (length(duplicated_timings) > 0) {
    # Columns that FIMS does not read as data can be axes, such as sex. Rows
    # that differ only in them are most likely 1 set per category.
    axis_columns <- setdiff(names(input_rows), data_columns)
    repeated_within_axes <- input_rows |>
      dplyr::count(dplyr::across(dplyr::all_of(
        c("fleet", "timing", "age", axis_columns)
      ))) |>
      dplyr::filter(.data[["n"]] > 1)
    differ_by_axis <- length(axis_columns) > 0 &&
      NROW(repeated_within_axes) == 0
    cli::cli_abort(c(
      "x" = "{.var {type}} has more than 1 row for the same fleet, timing,
      and age.",
      "i" = "The following timings have more than 1 row of {type_label}
      data: {dplyr::coalesce(as.character(duplicated_timings),
      \"all years (NA)\")}.",
      "i" = if (differ_by_axis) {
        "Weight and maturity at age are the same in every category, such as
        each sex, so the rows need {.code NA} in {.var {axis_columns}}."
      },
      "i" = "Use {.code dplyr::filter(dplyr::count(data, type, timing, fleet,
      age), type == '{type}', n > 1)} to investigate the problem."
    ))
  }

  input_fleets <- unique(stats::na.omit(input_rows[["fleet"]]))
  if (!is_weight && length(input_fleets) > 0) {
    cli::cli_abort(c(
      "x" = "{.var {type}} has rows for
      {cli::qty(length(input_fleets))}fleet{?s} {.val {input_fleets}}.",
      "i" = "{.var {type}} is an input for the population, so its rows need
      {.code fleet = NA}.",
      "i" = "Use {.code dplyr::filter(data, type == '{type}',
      !is.na(fleet))} to find the rows."
    ))
  }
  # Fleet rows are checked too, because a fleet uses its own weight at age for
  # its catch and index weight
  incomplete_timings <- input_rows |>
    dplyr::summarize(
      complete = length(.data[["age"]]) == length(ages) &&
        setequal(.data[["age"]], ages),
      .by = dplyr::all_of(c("fleet", "timing"))
    ) |>
    dplyr::filter(!.data[["complete"]]) |>
    dplyr::mutate(
      label = dplyr::if_else(
        is.na(.data[["fleet"]]),
        as.character(.data[["timing"]]),
        paste(.data[["fleet"]], .data[["timing"]])
      )
    ) |>
    dplyr::pull(.data[["label"]])
  if (length(incomplete_timings) > 0) {
    cli::cli_abort(c(
      "x" = "{.var {type}} rows do not match the model ages
      ({min(ages)}-{max(ages)}) for these timings:
      {.val {incomplete_timings}}.",
      "i" = "The model ages come from {.arg ages} in {.fn FIMSFrame}, or else
      from the age compositions ({.var age_comp}) and the population weight
      at age ({.var weight_at_age} with {.code fleet = NA}).",
      "i" = if (is_weight) {
        "Every timing that is used, for the population or a fleet, needs 1 row
        for each model age."
      } else {
        "Every timing that is used needs 1 row for each model age."
      },
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type ==
      '{type}'), fleet, timing)} to see the number of ages in each
      timing."
    ))
  }

  # Maturity only feeds spawning biomass, so a value of 0 at every age makes
  # spawning biomass 0 in that year, and then recruitment and the objective
  # function are undefined (NaN).
  all_zero_timings <- if (is_weight) {
    NULL
  } else {
    input_rows |>
      dplyr::summarize(
        all_zero = all(.data[["observed"]] == 0),
        .by = dplyr::all_of("timing")
      ) |>
      dplyr::filter(.data[["all_zero"]]) |>
      dplyr::pull(.data[["timing"]])
  }
  if (length(all_zero_timings) > 0) {
    cli::cli_abort(c(
      "x" = "{.var {type}} is 0 at every age for these timings:
      {.val {all_zero_timings}}.",
      "i" = "Spawning biomass would be 0, which makes recruitment and the
      objective function undefined.",
      "i" = "Use {.code dplyr::filter(data, type == '{type}', observed == 0)}
      to find the rows."
    ))
  }

  # Only the population needs every year, because a fleet without rows for a
  # year uses the population weight for that year. Without population rows,
  # growth gives the population weight, or initialize_fims() stops.
  population_rows <- dplyr::filter(input_rows, is.na(.data[["fleet"]]))
  if (NROW(population_rows) > 0 && !any(is.na(population_rows[["timing"]]))) {
    missing_years <- setdiff(years, population_rows[["timing"]])
    if (length(missing_years) > 0) {
      cli::cli_abort(c(
        "x" = "{.var {type}} is missing these years:
        {.val {missing_years}}.",
        "i" = "{.var {type}} is needed for every model year and the year after
        the last one. A {.var timing} applies to that year only. Add rows for
        the missing years, or set {.code timing = NA} for 1 set of values that
        is used for every year without its own rows.",
        "i" = "Use {.code dplyr::distinct(dplyr::filter(data, type ==
        '{type}'), timing)} to see the years with rows."
      ))
    }
  }
  invisible(TRUE)
}

# Maturity at age or length is a proportion mature, so it also needs values
# of 1 or less and unit = "proportion". validate_at_age_input() and
# validate_input_by_category() check everything else, and run first, so a
# missing value gets their message.
validate_proportion_mature <- function(data, type) {
  maturity_rows <- dplyr::filter(data, .data[["type"]] == .env[["type"]])
  if (NROW(maturity_rows) == 0) {
    return(invisible(TRUE))
  }
  above_one <- maturity_rows[["observed"]][maturity_rows[["observed"]] > 1]
  if (length(above_one) > 0) {
    cli::cli_abort(c(
      "x" = "{.var {type}} has values above 1:
      {.val {unique(above_one)}}.",
      "i" = "{.var {type}} is a proportion mature, so every value must be
      from 0 to 1.",
      "i" = "Use {.code dplyr::filter(data, type == '{type}',
      observed > 1)} to find the rows."
    ))
  }
  bad_units <- unique(maturity_rows[["unit"]])
  bad_units <- bad_units[is.na(bad_units) | bad_units != "proportion"]
  if (length(bad_units) > 0) {
    cli::cli_abort(c(
      "x" = "{.var {type}} has units other than {.val proportion}:
      {.val {bad_units}}.",
      "i" = "{.var {type}} is a proportion mature, so every row needs
      {.code unit = \"proportion\"}.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type ==
      '{type}'), unit)} to see the units."
    ))
  }
  invisible(TRUE)
}

# Fecundity at age, fecundity at length, and maturity at length can differ by
# category, such as sex, and FIMSFrame() does not know the categories. So
# these are the checks that need none. The model build checks that each
# category has 1 row for each bin in each year (read_category_input()). A
# type by length gives each population length bin's value at the bin's lower
# edge in `length`, as the length_bin rows do.
validate_input_by_category <- function(data, type, bins, years) {
  input_rows <- dplyr::filter(data, .data[["type"]] == .env[["type"]])
  if (NROW(input_rows) == 0) {
    return(invisible(TRUE))
  }
  by_length <- endsWith(type, "_at_length")
  bin_column <- if (by_length) "length" else "age"
  # The type in words for messages, such as "fecundity-at-length".
  type_label <- gsub("_", "-", type)
  if (!bin_column %in% colnames(data)) {
    cli::cli_abort(c(
      "x" = "The data have {.var {type}} rows but no {.var {bin_column}}
      column.",
      "i" = "Each row gives its bin in {.var {bin_column}}."
    ))
  }

  outside_timings <- setdiff(
    stats::na.omit(unique(input_rows[["timing"]])),
    years
  )
  if (length(outside_timings) > 0) {
    cli::cli_abort(c(
      "x" = "The {.var {type}} type in your input data contains
      information for years outside {min(years)}-{max(years)}, the model
      years and the year after the last model year.",
      "i" = "The invalid {type_label} data occurs in the following
      timings: {outside_timings}.",
      "i" = "Remove these rows of {type_label} data, or extend the model
      years with the {.arg years} argument of {.fn FIMSFrame}.",
      "i" = "Only the model years and the year after the last model year are
      allowed."
    ))
  }

  # These inputs are not fit to data, so -999 is not a missing observation.
  # The model would use it as a number in spawning output. An infinite value
  # would make spawning output, and the objective, not a number.
  invalid_values <- input_rows[["observed"]][
    !is.finite(input_rows[["observed"]]) | input_rows[["observed"]] < 0
  ]
  if (length(invalid_values) > 0) {
    cli::cli_abort(c(
      "x" = "{.var {type}} has values that are missing, negative, or
      infinite: {.val {unique(invalid_values)}}.",
      "i" = "{.var {type}} is used to calculate spawning output, so every
      row needs a finite value of 0 or more. Missing values, including -999,
      are not allowed.",
      "i" = "Use {.code dplyr::filter(data, type == '{type}',
      !is.finite(observed) | observed < 0)} to find the rows."
    ))
  }

  input_fleets <- unique(stats::na.omit(input_rows[["fleet"]]))
  if (length(input_fleets) > 0) {
    cli::cli_abort(c(
      "x" = "{.var {type}} has rows for
      {cli::qty(length(input_fleets))}fleet{?s} {.val {input_fleets}}.",
      "i" = "{.var {type}} is an input for the population, so its
      rows need {.code fleet = NA}.",
      "i" = "Use {.code dplyr::filter(data, type == '{type}',
      !is.na(fleet))} to find the rows."
    ))
  }

  # The rows do not set the model ages or length bins, so a row for another
  # bin would not be read.
  if (!by_length) {
    other_ages <- setdiff(input_rows[["age"]], bins)
    if (length(other_ages) > 0) {
      cli::cli_abort(c(
        "x" = "{.var {type}} has rows for ages that are not model ages
        ({min(bins)}-{max(bins)}): {.val {other_ages}}.",
        "i" = "The model ages come from {.arg ages} in {.fn FIMSFrame}, or
        else from the age compositions ({.var age_comp}) and the population
        weight at age ({.var weight_at_age} with {.code fleet = NA}).",
        "i" = "Use {.code dplyr::filter(data, type == '{type}',
        !age %in% {min(bins)}:{max(bins)})} to find the rows."
      ))
    }
    return(invisible(TRUE))
  }
  if (length(bins) == 0) {
    cli::cli_abort(c(
      "x" = "The data have {.var {type}} rows but no population length
      bins.",
      "i" = "Each row gives the value of 1 population length bin. Give their
      lower edges in {.arg length_bins} of {.fn FIMSFrame}, such as
      {.code seq(10, 80, by = 5)}."
    ))
  }
  if ("age" %in% colnames(data) && any(!is.na(input_rows[["age"]]))) {
    cli::cli_abort(c(
      "x" = "{.var {type}} has rows with an {.var age}.",
      "i" = "Each row gives its population length bin in {.var length}, with
      an {.var age} of {.code NA}.",
      "i" = "Use {.code dplyr::filter(data, type == '{type}', !is.na(age))}
      to find the rows."
    ))
  }
  # A missing length is not an edge, so the message lists it as NA.
  is_edge <- vapply(input_rows[["length"]], function(edge) {
    !is.na(edge) && any(dplyr::near(edge, bins))
  }, logical(1))
  if (!all(is_edge)) {
    other_lengths <- unique(input_rows[["length"]][!is_edge])
    cli::cli_abort(c(
      "x" = "{.var {type}} has rows for lengths that are not lower edges of
      the population length bins: {.val {other_lengths}}.",
      "i" = "Each row gives the value of the population length bin that
      starts at its {.var length}. The lower edges are {.val {bins}}.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type == '{type}'),
      length)} to see the lengths."
    ))
  }
  invisible(TRUE)
}

# Fecundity and maturity are read by age or by length. A model with both
# would have 2 values for the fish of 1 bin, so it stops. A length-structured
# model has no ages, so it reads only the rows by length.
validate_inputs_by_age_or_length <- function(data, model_type) {
  types <- unique(data[["type"]])
  for (input in c("fecundity", "maturity")) {
    by_age <- paste0(input, "_at_age")
    by_length <- paste0(input, "_at_length")
    if (all(c(by_age, by_length) %in% types)) {
      cli::cli_abort(c(
        "x" = "The data have both {.val {by_age}} and {.val {by_length}}
        rows.",
        "i" = "A model reads {input} by age or by length, not both. Keep the
        rows of 1 of them.",
        "i" = "Use {.code dplyr::count(data, type)} to see the types."
      ))
    }
    if (model_type == "LengthStructured" && by_age %in% types) {
      cli::cli_abort(c(
        "x" = "The data have {.val {by_age}} rows, but {.arg model_type} is
        {.val LengthStructured}.",
        "i" = "A length-structured model has no ages, so it reads {input} by
        length bin. Give the rows as {.val {by_length}}, with the lower edge
        of each population length bin in {.var length}.",
        "i" = "Use {.code dplyr::filter(data, type == '{by_age}')} to find the
        rows."
      ))
    }
  }
  invisible(TRUE)
}

# Each density checks the observations it scores (its `check` in
# density_functions), so a value it cannot score, such as an index of 0 fit
# with dlnorm, stops here rather than making the objective NaN. A catch of 0,
# of any disposition, is not checked: the catch reader leaves it out of the
# likelihood (read_catch() in R/data_type_catch.R). A share of 0 is data, so
# it is checked.
validate_observation_support <- function(data) {
  if (!"uncertainty" %in% colnames(data)) {
    return(invisible(TRUE))
  }
  is_amount <- data_set_type(data) %in% catch_amount_types
  rows <- data |>
    dplyr::filter(
      .data[["type"]] %in% names(observation_types()),
      !is.na(.data[["observed"]]),
      .data[["observed"]] != -999,
      !(.env[["is_amount"]] & .data[["observed"]] == 0)
    )
  if (NROW(rows) == 0) {
    return(invisible(TRUE))
  }
  uncertainty <- parse_data_distribution(rows[["uncertainty"]])
  problems <- rep(NA_character_, nrow(rows))
  families <- data_families()
  for (family in unique(stats::na.omit(uncertainty[["family"]]))) {
    check <- families[[family]][["check"]]
    if (is.null(check)) {
      next
    }
    is_family <- uncertainty[["family"]] %in% family
    parameter_names <- families[[family]][["formula"]][["parameters"]]
    parameters <- lapply(
      stats::setNames(nm = parameter_names),
      function(name) uncertainty[[name]][is_family]
    )
    problems[is_family] <- check(rows[["observed"]][is_family], parameters)
  }
  if (all(is.na(problems))) {
    return(invisible(TRUE))
  }
  # The rows with the first problem found, which share 1 message.
  rows[["family"]] <- uncertainty[["family"]]
  is_invalid <- !is.na(problems)
  family <- rows[["family"]][is_invalid][1]
  problem <- problems[is_invalid][1]
  invalid_rows <- rows[problems %in% problem & rows[["family"]] %in% family, ]
  invalid_labels <- paste(
    data_set_type(invalid_rows), invalid_rows[["fleet"]],
    invalid_rows[["timing"]]
  )
  cli::cli_abort(c(
    "x" = "The following {.var type}, {.var fleet}, and {.var timing}
    combinations are fit with {.code {family}} but have {problem}:
    {.val {invalid_labels}}.",
    "i" = if (family == "dbeta") {
      "{.code dbeta} scores values above 0 and below 1. Use -999 for a
      missing value, or fit these rows with a distribution that allows 0 or
      1, such as {.code dnorm}."
    } else {
      "Use -999 for a missing observation, or a distribution that allows
      these values, such as {.code dnorm}. A catch of 0 is allowed and means
      no fishing."
    },
    "i" = "Find the first row with {.code dplyr::filter(data,
    type == \"{invalid_rows[['type']][1]}\",
    fleet == \"{invalid_rows[['fleet']][1]}\",
    unit == \"{invalid_rows[['unit']][1]}\",
    timing == {invalid_rows[['timing']][1]})}."
  ))
}

# A data type can read columns of its own, its `keys` (R/data_types.R),
# such as the birth year of a kin pair. Every row of the type needs a value
# in each. Rows of other types can hold NA in them.
validate_data_type_keys <- function(data) {
  types <- observation_types()
  for (data_type in intersect(names(types), unique(data[["type"]]))) {
    is_type <- data[["type"]] == data_type
    for (key in types[[data_type]][["keys"]]) {
      if (!key %in% names(data)) {
        cli::cli_abort(c(
          "x" = "The data have {.val {data_type}} rows but no {.var {key}}
          column.",
          "i" = "Each {.val {data_type}} row needs a {.var {key}} value. Rows
          of other types can hold NA."
        ))
      }
      n_missing <- sum(is_type & is.na(data[[key]]))
      if (n_missing > 0) {
        cli::cli_abort(c(
          "x" = "{n_missing} {.val {data_type}} row{?s} {?has/have} no
          {.var {key}}.",
          "i" = "Each {.val {data_type}} row needs a {.var {key}} value. Rows
          of other types can hold NA.",
          "i" = "Use {.code dplyr::filter(data, type == \"{data_type}\",
          is.na({key}))} to find the rows."
        ))
      }
    }
  }
  invisible(TRUE)
}

# `disposition` is the part of the catch a catch or composition row
# measures: NA for all of it, or a value in `data_dispositions`
# (R/data_types.R), such as "retained". Other data types take NA only. The
# data set types, such as "catch_retained" or "catch_retained_proportion"
# (data_set_type()), have entries in observation_types() but are not user
# types: as a `type`, they would skip the checks of catch and compositions.
# A fleet's compositions are of its catch only when it has catch rows
# (new_component() in R/data_types.R). Otherwise they are of its index,
# which has no retained or discarded part, so a disposition there stops.
validate_disposition <- function(data) {
  set_types <- purrr::imap(data_dispositions, \(values, type) {
    tibble::tibble(
      type = type, disposition = values,
      set_type = paste(type, values, sep = "_")
    )
  }) |>
    dplyr::bind_rows()
  # Only catch rows give shares (share_units).
  set_types <- dplyr::bind_rows(
    set_types,
    dplyr::mutate(
      set_types[set_types[["type"]] %in% "catch", ],
      set_type = paste0(.data[["set_type"]], "_proportion")
    )
  )
  data_types <- unique(data[["type"]])
  wrong <- dplyr::filter(
    set_types, .data[["set_type"]] %in% .env[["data_types"]]
  )
  if (nrow(wrong) > 0) {
    cli::cli_abort(c(
      "x" = "Some rows have the type {.val {wrong[['set_type']]}}, which is
      not a FIMS data type.",
      "i" = "Give the part of the catch in the {.var disposition} column
      instead, such as {.code type = \"{wrong[['type']][1]}\"} and
      {.code disposition = \"{wrong[['disposition']][1]}\"}.",
      "i" = if (any(endsWith(wrong[["set_type"]], "_proportion"))) {
        "For a share of the catch, also give the {.var unit}
        {.or {.val {share_units}}}."
      },
      "i" = "Use {.code dplyr::count(data, type)} to find the rows."
    ))
  }
  if (!"disposition" %in% names(data)) {
    return(invisible(TRUE))
  }
  allowed <- data_dispositions[data[["type"]]]
  is_allowed <- is.na(data[["disposition"]]) |
    purrr::map2_lgl(data[["disposition"]], allowed, `%in%`)
  if (!all(is_allowed)) {
    wrong <- data |>
      dplyr::filter(!.env[["is_allowed"]]) |>
      dplyr::distinct(.data[["type"]], .data[["disposition"]])
    # Such as "catch: landed".
    wrong_labels <- paste(wrong[["type"]], wrong[["disposition"]], sep = ": ")
    cli::cli_abort(c(
      "x" = "Some rows have a {.var disposition} FIMS does not know, by type:
      {.val {wrong_labels}}.",
      "i" = "{.var disposition} is the part of the catch a row of
      {.or {.val {names(data_dispositions)}}} measures:
      {.or {.val {unique(unlist(data_dispositions))}}}, or {.code NA} for all
      of the catch. Rows of other types take {.code NA}.",
      "i" = "Use {.code dplyr::count(data, type, disposition)} to find the
      rows."
    ))
  }
  composition_fleets <- unique(data[["fleet"]][
    data[["type"]] %in% data_types_with("composition") &
      !is.na(data[["disposition"]])
  ])
  no_catch <- setdiff(
    composition_fleets, data[["fleet"]][data[["type"]] %in% "catch"]
  )
  if (length(no_catch) > 0) {
    cli::cli_abort(c(
      "x" = "{cli::qty(length(no_catch))}Fleet{?s} {.val {no_catch}}
      {?has/have} compositions with a {.var disposition} but no {.val catch}
      rows.",
      "i" = "The compositions of a fleet with no catch rows are of its index,
      which has no retained or discarded part.",
      "i" = "Give the fleet its catch, or leave {.var disposition} {.code NA}
      for compositions of its index.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data,
      !is.na(disposition)), fleet, type)} to find the rows."
    ))
  }
  invisible(TRUE)
}

# Keep fleet-bin resolution explicit by default. Fixed age-to-length rows are
# only treated as bin geometry when a caller intentionally opts into that path.
resolve_fleet_length_bins <- function(
  data,
  allow_global_conversion_fallback = FALSE
) {
  data_tbl <- tibble::as_tibble(data)

  if (!all(c("fleet", "type", "length") %in% colnames(data_tbl))) {
    return(list())
  }

  fleets <- sort(unique(stats::na.omit(data_tbl[["fleet"]])))
  if (length(fleets) == 0) {
    return(list())
  }

  global_conversion_bins <- if (allow_global_conversion_fallback) {
    data_tbl |>
      dplyr::filter(
        .data$type == "age_to_length_conversion",
        !is.na(.data$length)
      ) |>
      dplyr::pull(.data$length) |>
      unique() |>
      sort()
  } else {
    numeric()
  }

  out <- stats::setNames(vector("list", length(fleets)), fleets)

  for (fleet_i in fleets) {
    explicit_bins <- data_tbl |>
      dplyr::filter(
        .data$fleet == fleet_i,
        .data$type == "length_bin",
        !is.na(.data$length)
      ) |>
      dplyr::pull(.data$length) |>
      unique() |>
      sort()

    comp_bins <- data_tbl |>
      dplyr::filter(
        .data$fleet == fleet_i,
        .data$type %in% data_types_with("layout", "year_length"),
        !is.na(.data$length)
      ) |>
      dplyr::pull(.data$length) |>
      unique() |>
      sort()

    out[[fleet_i]] <- if (length(explicit_bins) > 0) {
      explicit_bins
    } else if (length(comp_bins) > 0) {
      comp_bins
    } else if (allow_global_conversion_fallback) {
      global_conversion_bins
    } else {
      numeric()
    }
  }

  out
}

# An empty vector means the data have no population length bins.
population_length_bins <- function(data) {
  if (!all(c("fleet", "type", "length") %in% colnames(data))) {
    return(numeric())
  }
  data |>
    dplyr::filter(.data[["type"]] == "length_bin", is.na(.data[["fleet"]])) |>
    dplyr::pull(.data[["length"]]) |>
    sort()
}

# The population length bins are the same in every year, and each row gives
# the lower edge of 1 bin. An age-structured model reads them only for
# maturity_at_length and fecundity_at_length rows, and otherwise
# initialize_fims() warns that they are not used.
validate_population_length_bins <- function(data) {
  population_rows <- dplyr::filter(
    data,
    .data[["type"]] == "length_bin",
    is.na(.data[["fleet"]])
  )
  if (NROW(population_rows) == 0) {
    return(invisible(TRUE))
  }

  if (any(!is.na(population_rows[["timing"]]))) {
    cli::cli_abort(c(
      "x" = "{.var length_bin} rows with {.code fleet = NA} have non-missing
      {.var timing} values:
      {.val {unique(stats::na.omit(population_rows[['timing']]))}}.",
      "i" = "These rows set the population length bins, which are the same in
      every year, so they need {.code timing = NA}.",
      "i" = "Use {.code dplyr::filter(data, type == 'length_bin', is.na(fleet),
      !is.na(timing))} to find the rows."
    ))
  }

  lengths <- population_rows[["length"]]
  # An infinite lower edge gives an infinite or NaN upper edge. The last bin
  # already holds all larger fish, so Inf is not needed.
  if (!all(is.finite(lengths)) || anyDuplicated(lengths) > 0 ||
    length(lengths) < 2) {
    cli::cli_abort(c(
      "x" = "{.var length_bin} rows with {.code fleet = NA} have these
      lengths: {.val {sort(lengths, na.last = TRUE)}}.",
      "i" = "These rows need at least 2 different lengths and no missing or
      infinite lengths. Each row gives the lower edge of 1 population length
      bin.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type == 'length_bin',
      is.na(fleet)), length)} to see the lengths."
    ))
  }

  invisible(TRUE)
}

# A length-structured model counts fish by population length bin, so it
# needs the bins, and no row can be read by age. Each fleet's length bins
# start at population bin edges, so each population bin falls in 1 fleet
# bin. The first and last fleet bins hold the population bins outside them.
validate_length_structured_data <- function(data, dimensions_given) {
  if (dimensions_given[["ages"]]) {
    cli::cli_abort(c(
      "x" = "{.arg ages} is given, but {.arg model_type} is
      {.val LengthStructured}.",
      "i" = "A length-structured model counts fish by length bin, so it has
      no ages. Give the lower edges of its bins in {.arg length_bins}."
    ))
  }
  if ("age" %in% colnames(data)) {
    age_rows <- dplyr::filter(data, !is.na(.data[["age"]]))
    if (NROW(age_rows) > 0) {
      cli::cli_abort(c(
        "x" = "{.val {unique(age_rows[['type']])}} rows have an
        {.var age}, but {.arg model_type} is {.val LengthStructured}.",
        "i" = "A length-structured model counts fish by length bin, so it
        cannot predict data by age.",
        "i" = "Drop the rows with {.code dplyr::filter(data, is.na(age))}."
      ))
    }
  }
  validate_population_length_bins(data)
  population_bins <- population_length_bins(data)
  if (length(population_bins) == 0) {
    cli::cli_abort(c(
      "x" = "{.arg model_type} is {.val LengthStructured}, but the data have
      no population length bins.",
      "i" = "Give their lower edges in {.arg length_bins}, such as
      {.code seq(10, 80, by = 5)}."
    ))
  }
  fleet_bins <- resolve_fleet_length_bins(data)
  for (fleet in names(fleet_bins)) {
    is_edge <- vapply(fleet_bins[[fleet]], function(edge) {
      any(dplyr::near(edge, population_bins))
    }, logical(1))
    if (!all(is_edge)) {
      cli::cli_abort(c(
        "x" = "Fleet {.val {fleet}} has the length bins
        {.val {fleet_bins[[fleet]][!is_edge]}}, which are not lower edges of
        the population length bins {.val {population_bins}}.",
        "i" = "Each fleet length bin starts at a population bin edge, so each
        population bin falls in 1 fleet bin.",
        "i" = "Use {.code dplyr::count(dplyr::filter(data, fleet ==
        \"{fleet}\"), type, length)} to see the fleet's lengths."
      ))
    }
  }
  invisible(TRUE)
}

# Given ages and years are whole numbers that each add 1 to the one before,
# as the model ages fish and steps through time 1 year at a time.
validate_whole_steps <- function(values, argument, example) {
  if (!is.numeric(values) || length(values) == 0 || anyNA(values) ||
    any(!is.finite(values)) || any(values != round(values)) ||
    any(diff(values) != 1)) {
    cli::cli_abort(c(
      "x" = "{.arg {argument}} is {.val {values}}.",
      "i" = "{.arg {argument}} takes whole numbers that each add 1 to the one
      before, such as {.code {example}}."
    ))
  }
  as.integer(values)
}

# The age_comp and population weight_at_age rows set the ages when `ages` is
# not given, so a given `ages` must hold all of their ages. A row outside it
# would otherwise move the plus group or be dropped with no message.
validate_ages_inside <- function(age_rows, ages) {
  outside_rows <- dplyr::filter(
    age_rows,
    !is.na(.data[["age"]]),
    !.data[["age"]] %in% ages
  )
  if (NROW(outside_rows) == 0) {
    return(invisible(TRUE))
  }
  outside_ages <- sort(unique(outside_rows[["age"]]))
  cli::cli_abort(c(
    "x" = "{.val {unique(outside_rows[['type']])}} rows have ages
    {.val {outside_ages}}, outside the model ages {ages[1]} to
    {ages[length(ages)]} given in {.arg ages}.",
    "i" = "The oldest model age is the plus group, which holds the fish of
    that age and older. Widen {.arg ages} or remove the rows.",
    "i" = "Use {.code dplyr::count(dplyr::filter(data, type %in% c('age_comp',
    'weight_at_age'), age %in% c({paste(outside_ages, collapse = ', ')})),
    type, fleet, age)} to find them."
  ))
}

# Given population length bins become length_bin rows with fleet = NA, the
# rows the data use for them. If the data have those rows too, the 2 must
# agree, so the model has 1 set of population bins.
add_population_length_bins <- function(data, length_bins) {
  if (!is.numeric(length_bins) || length(length_bins) < 2 ||
    any(!is.finite(length_bins)) || any(diff(length_bins) <= 0)) {
    cli::cli_abort(c(
      "x" = "{.arg length_bins} is {.val {length_bins}}.",
      "i" = "{.arg length_bins} takes the lower edges of the population
      length bins, at least 2 finite lengths from smallest to largest, such
      as {.code seq(10, 80, by = 5)}. The last bin is as wide as the bin
      before it."
    ))
  }
  data_bins <- population_length_bins(data)
  if (length(data_bins) == 0) {
    return(dplyr::bind_rows(data, tibble::tibble(
      type = "length_bin",
      fleet = NA_character_,
      timing = NA_real_,
      length = length_bins,
      observed = NA_real_,
      unit = NA_character_
    )))
  }
  if (length(data_bins) != length(length_bins) ||
    !all(dplyr::near(data_bins, length_bins))) {
    cli::cli_abort(c(
      "x" = "{.arg length_bins} is {.val {length_bins}}, but the
      {.code length_bin} rows with {.code fleet = NA} have the lengths
      {.val {data_bins}}.",
      "i" = "Both set the population length bins. Give 1 of them, or make
      them the same."
    ))
  }
  data
}

# Constructors ----

# All constructors in this file are documented in 1 roxygen file via @rdname.

#' Class constructors for `FIMSFrame` and associated child classes
#'
#' All constructor functions take a single input and build an object specific
#' to the needs of each model type within \pkg{FIMS}. `FIMSFrame` is the parent
#' class. Future, associated child classes will have the additional slots
#' needed for different types of models.
#'
#' @details
#' ## data
#' The input data are both sorted (see the section below on sorting) and
#' expanded to include -999 observations for all missing rows before returning
#' them in the data slot. Weight-at-age, maturity-at-age and
#' fecundity-at-age rows are not expanded (see [model_weight_at_age()]).
#' Maturity-at-age and fecundity-at-age rows do not set the model ages, so
#' they need 1 row for each model age. Fecundity-at-age rows can differ by
#' sex or area, so the schedule core checks that each has 1 row for each age
#' in each year it gives.
#'
#' Fecundity and maturity can also be given by length, as
#' `fecundity_at_length` and `maturity_at_length` rows. Each gives the value
#' of 1 population length bin, with the bin's lower edge in `length`, and
#' follows the timing rules of the rows by age. Both can differ by sex or
#' area, so the schedule core checks that each has 1 row for each population
#' length bin in each year it gives.
#'
#' A model reads fecundity by age or by length, not both, and the same for
#' maturity. A length-structured model reads only the rows by length.
#' ### Ages
#' Ages must be whole numbers, so FIMS cannot model an age of 1.5. The
#' youngest model age is the age at which fish recruit to the population. So,
#' if `ages` is not given and age 2 is the youngest age of your age
#' compositions and weight at age, recruitment happens at age 2. Each year
#' of age compositions needs a row for every model age, so 1 bin cannot hold
#' fish of several ages. You must have age-2, age-3 and age-4 rows, not just
#' age-2 and age-4 rows.
#' ### Timing
#' `timing` is a bare year, such as `2020`, or a time within the year as a
#' decimal year, such as `2020.5` for halfway through 2020. [as_timing()]
#' gives the decimal year of a date. An index or a survey composition is
#' read at its `timing`, and a bare year is read at the start of the year.
#' Its time can differ by year. An index of a fishery is also read at its
#' `timing`, not over the fleet's window.
#'
#' A survey's data not split by sex, area, or another axis must share 1 time
#' each year, and that is the survey's time. In a year when they have no
#' data, the survey takes the time of its index split by an axis, from its
#' first level with data in partition order, such as female, when the levels
#' differ. Each data set split by an axis is read at its own time, and a
#' survey whose data are all split by an axis takes the times of its first
#' data set, its index first, such as the index of females.
#'
#' In a year with none of these data, the survey's time is that of its
#' missing index rows, -999 or `NA`, then of its other missing rows not split
#' by an axis. So a survey kept only for its expected index is read at the
#' time of its -999 rows. In a year with none of these rows, the survey takes
#' its time in the year before, or in the next year with a time when the gap
#' comes first.
#'
#' A -999 row that `FIMSFrame()` adds to a survey shows the survey's time in
#' its year. It can show another time when the rows that set the survey's
#' time have 2 times that year, or when the survey's rows have values in a
#' column that is not an axis, such as notes, which `FIMSFrame()` cannot
#' tell from one. The model reads the row at the survey's time, which is the
#' time the row shows in a year with no other survey rows.
#'
#' A catch row covers its fleet's fishing window, from `timing` up to, but
#' not including, `timing_end`, an optional column. A catch row with no
#' `timing_end` has a bare year and covers the whole year. A window with
#' `timing_end` equal to `timing` is a pulse, a catch taken at 1 time. The
#' end of 2020 is `timing_end = 2021`. A fleet fishes in 1 window a year, so
#' a fishery with a spring and a fall season is 2 fleets. A fleet's `Fmort`
#' in a year is its total F for that year, applied inside its window, so a
#' fleet with a short window fishes at a higher rate while it is open. A
#' year with only -999 catch takes the window of the year before.
#' Compositions and shares of a fleet's catch take the window of its catch,
#' so they need no time of their own.
#'
#' Other rows, such as weight at age, take a bare year or `NA` for every year.
#' `FIMSFrame()` adds a `year` column, the year of each `timing`, and a
#' `timing_end` column when the data have none.
#' ### Model dimensions
#' The model ages, years and population length bins come from the data unless
#' they are given in `ages`, `years` and `length_bins`. Printing the
#' `FIMSFrame` object shows each one and where it came from. Given dimensions
#' do not move when the data change. For example, weight at older ages would
#' otherwise move the plus group to an older age with no message.
#' ### Uncertainty
#' Uncertainty information for your data contains information for fitting the
#' model and for creating bootstrapped data sets. Right-handed formulas are
#' used to specify the distribution your data is assumed to follow, the derived
#' quantity in the model that the data is assumed to represent, and parameters
#' associated with the assumed distribution. For example, catch data can be
#' distributed using a normal or lognormal distribution and if you use a normal
#' distribution the observation is assumed to represent `catch_expected` but if
#' you use a lognormal distribution the observation is assumed to represent
#' `log_catch_expected`. Therefore, for the former you would specify
#' `"~dnorm(mean = catch_expected, sd = 0.01)"` and for the later you would
#' specify `"~dlnorm(meanlog = log_catch_expected, sdlog = 0.01)"`. Where, the
#' input value for sd or sdlog is the standard deviation of the mean or
#' standard deviation of the log of the mean, respectively. The distribution
#' names and argument names match the names used in R (see `args(dnorm)`),
#' except the `dmultinom()` offsets, which are described in
#' `vignette("fims-input-data", package = "FIMS")`. [fims_distributions] lists
#' the arguments FIMS takes for each distribution. And, use `?distributions` to
#' get a list of distributions that have density functions in base R. To get
#' information on available derived quantities to set the central tendency of
#' the distribution to, fit a model and inspect the names in its report, e.g.,
#' `names(get_report(fit))`, such as `log_catch_expected` or
#' `agecomp_proportion`.
#' ### Sorting
#' It is important that the order of the rows in the data are correct but it is
#' not expected that the user will do this. Instead, the returned data are
#' sorted using [dplyr::arrange()] before placing them in the data slot. Data
#' are first sorted by fleet in alphabetical order, with capital letters before
#' lowercase letters. So, all fleet1 data will come before survey1 data. Rows
#' without a fleet come last.
#' Next, within each fleet, data are sorted by type in alphabetical order. So,
#' `age_comp` information for fleet1 will come before `catch` for fleet1.
#' Rows of catch and compositions are then sorted by `disposition`, with `NA`
#' last. Next,
#' all data within fleet and type are arranged by timing, e.g., by year, and
#' rows without a timing come last. That is the end of the sorting for time
#' series data like catch and indices. The biological data are further sorted by
#' bin. Thus, `age_comp` information will be arranged as follows:
#'
#' | type     | fleet    | timing  | age  | observed  |
#' |:-------- |:--------:|:-------:|:----:|-------:|
#' | age_comp | fleet1   | 2022    | 1    | 0.3    |
#' | age_comp | fleet1   | 2022    | 2    | 0.7    |
#' | age_comp | fleet1   | 2023    | 1    | 0.5    |
#'
#' `length_comp` data are sorted the same way but by length bin instead of
#' by age bin. It becomes more complicated for the `age_to_length_conversion`
#' data, which are sorted by fleet, type, timing, age, and then length. So, a
#' full set of length, e.g., length 10, length 20, length 30, etc., is placed
#' together for a given age. After that age, another entire set of length
#' information will be provided for that next age. Once the year is complete
#' for a given fleet then the next year will begin.
#'
#' The `fleets` slot is ordered to match the sorted `data` slot (see [get_fleets()]).
#'
#' @rdname FIMSFrame
#'
#' @param data A `data.frame` that contains the necessary columns to construct
#'   a `FIMSFrame-class` object. Currently, those columns are
#'   `r glue::glue_collapse(colnames(data_big), sep = ", ", last = ", and ")`.
#'   See the `data_big` object in FIMS, e.g., `data(data_big, package = "FIMS")`.
#'   An optional `disposition` column says which part of the catch a `catch`,
#'   `age_comp`, `length_comp` or `conditional_age_at_length` row measures:
#'   `NA` for all of it, `"retained"` or `"discarded"`. With the unit
#'   `"proportion_mt"` or `"proportion_number"`, a `catch` row is the share
#'   of the catch retained or discarded, from 0 to 1 (see
#'   `vignette("fims-input-data", package = "FIMS")`). An optional
#'   `timing_end` column ends a catch row's fishing window (see Timing
#'   below).
#' @param ages The model ages, whole numbers that each add 1 to the age
#'   before, such as `0:12`. The oldest age is the plus group, which holds
#'   the fish of that age and older. `NULL`, the default, takes the ages
#'   from the youngest to the oldest age of the `age_comp` rows and the
#'   population `weight_at_age` rows. Given ages stop `FIMSFrame()` if these
#'   rows have an age outside them.
#' @param length_bins The lower edges of the population length bins, such as
#'   `seq(10, 80, by = 5)`. The last bin is as wide as the bin before it.
#'   A length-structured model counts its fish in these bins. An
#'   age-structured model reads them only for `fecundity_at_length` and
#'   `maturity_at_length` rows, and `initialize_fims()` warns when the model
#'   reads no such rows. `NULL`, the default, takes them from the
#'   `length_bin` rows with `fleet = NA`, if the data have any. Given bins are
#'   added to the data as those rows, and stop `FIMSFrame()` if the data have
#'   such rows with other lengths.
#' @param years The model years, whole numbers that each add 1 to the year
#'   before, such as `1990:2029`. `NULL`, the default, takes the years from
#'   the first to the last year of the catch, index and composition rows.
#'   Given years stop `FIMSFrame()` if these rows have a timing outside them.
#'   A year with no data, such as a year to project, gets -999 rows, as any
#'   missing year does.
#' @param model_type How the model counts its fish: `"AgeStructured"`, the
#'   default, counts them by age, and `"LengthStructured"` by population
#'   length bin. A length-structured model is experimental. It needs
#'   population length bins and growth that moves fish between them,
#'   `LinearGammaIncrement` (the default) or `LinearNormalIncrement`. It has
#'   no ages, so data rows with an `age` stop `FIMSFrame()`, and each edge of
#'   a fleet's length bins must be a population bin edge.
#'
#' @return
#' An object of the S4 class `FIMSFrame` class, or one of its child classes, is
#' validated and then returned. All objects will at a minimum have a slot
#' called `data` to store the input data frame. Additional slots are dependent
#' on the child class. Use [methods::showClass()] to see all available slots.
#' @seealso [plot,FIMSFrame,missing-method()] for plotting `FIMSFrame` objects.
#' @export
#' @keywords FIMSFrame
FIMSFrame <- function(data, ages = NULL, length_bins = NULL, years = NULL,
                      model_type = "AgeStructured") {
  model_type <- rlang::arg_match(
    model_type, c("AgeStructured", "LengthStructured")
  )
  dimensions_given <- c(
    ages = !is.null(ages),
    length_bins = !is.null(length_bins),
    years = !is.null(years)
  )
  # Validate input data before starting to create object
  errors <- validate_data_colnames(data)
  if (length(errors) > 0) {
    stop(
      "Check the columns of your data, the following are missing:\n",
      paste(errors, sep = "\n", collapse = "\n")
    )
  }
  if (NROW(data) == 0) {
    cli::cli_abort(
      "{.var data} has 0 rows of data and cannot be used to make a FIMSFrame."
    )
  }

  if (!all(is.numeric(data[["timing"]]))) {
    cli::cli_abort("{.var timing} must be in numeric format.")
  }
  # `timing` is read once here into the model year, `year`, so the rest of
  # FIMS never rounds a time. Only observations can fall within a year.
  validate_timing(data)
  data <- add_timing_columns(data)
  # Given bins become length_bin rows, so every check reads them as it reads
  # rows the user gives.
  if (!is.null(length_bins)) {
    data <- add_population_length_bins(data, length_bins)
  }

  # Get the earliest and latest year formatted as integers
  data_to_use_4_timing <- dplyr::filter(
    data,
    !.data$type %in% c(
      "age_to_length_conversion", "weight_at_age", "ageing_error",
      "fecundity_at_age", "fecundity_at_length", "maturity_at_age",
      "maturity_at_length"
    )
  ) |>
    dplyr::pull(.data[["year"]])
  if (is.null(years)) {
    start_year <- as.integer(min(data_to_use_4_timing, na.rm = TRUE))
    end_year <- as.integer(max(data_to_use_4_timing, na.rm = TRUE))
    years <- start_year:end_year
  } else {
    years <- validate_whole_steps(years, "years", "1990:2029")
    outside_timings <- setdiff(stats::na.omit(data_to_use_4_timing), years)
    if (length(outside_timings) > 0) {
      cli::cli_abort(c(
        "x" = "The data have catch, index or composition rows in
        {.val {sort(outside_timings)}}, outside the model years
        {years[1]} to {years[length(years)]} given in {.arg years}.",
        "i" = "Widen {.arg years} or remove the rows.",
        "i" = "Use {.code dplyr::count(dplyr::filter(data, floor(timing) %in%
        c({paste(sort(outside_timings), collapse = ', ')})), type)} to find
        them."
      ))
    }
    start_year <- years[1]
    end_year <- years[length(years)]
  }
  n_years <- length(years)

  validate_fleets_have_observations(data)
  validate_disposition(data)
  validate_catch_and_index_units(data)
  validate_catch_shares(data)
  validate_data_type_keys(data)
  validate_uncertainty(data)
  validate_observation_support(data)

  validate_inputs_by_age_or_length(data, model_type)
  if (model_type == "LengthStructured") {
    validate_length_structured_data(data, dimensions_given)
    ages <- integer()
  } else if ("age" %in% colnames(data)) {
    if (!dimensions_given[["ages"]] && all(is.na(data[["age"]]))) {
      cli::cli_abort(c(
        "x" = "The {.var age} column exists in {.var data} but they are all
        {.code NA}.",
        "i" = "FIMS takes the model ages from the {.code age_comp} and
        {.code weight_at_age} rows, so give those rows an {.var age}, or give
        {.arg ages} in {.fn FIMSFrame}.",
        "i" = "Without age-composition data, {.code weight_at_age} rows are
        the only source of model ages."
      ))
    } else {
      # Forced to use annual age bins because the model has an annual time step
      # FUTURE: allow for different age bins rather than 1 year increment
      which_ages_are_not_integers <- which(
        data[["age"]] != as.integer(data[["age"]])
      )
      n_bad_ages <- length(which_ages_are_not_integers)
      if (n_bad_ages > 0) {
        cli::cli_abort(
          "There are {.qty {n_bad_ages}} rows of non-integer ages in
          {.var data}. Please check the values in the {.var age} column of the
          following row{?s}: {which_ages_are_not_integers}."
        )
      }
      # Only age compositions and the population weight at age set the ages.
      # A fleet's weight rows are checked against them.
      data_for_age_calculations <- dplyr::bind_rows(
        dplyr::filter(data, .data$type == "age_comp"),
        dplyr::filter(
          data, .data[["type"]] == "weight_at_age", is.na(.data[["fleet"]])
        )
      )
      if (!dimensions_given[["ages"]] &&
        all(is.na(data_for_age_calculations[["age"]]))) {
        cli::cli_abort(c(
          "x" = "{.var data} has no {.code age_comp} or population
          {.code weight_at_age} rows with an {.var age}, so FIMS cannot set
          the model ages.",
          "i" = "FIMS takes the model ages from the age compositions or the
          weight at age, so the data need at least 1 of them, or give
          {.arg ages} in {.fn FIMSFrame}.",
          "i" = "Use {.code dplyr::count(data, type)} to see the data types."
        ))
      }
      if (!dimensions_given[["ages"]]) {
        ages <- min(
          data_for_age_calculations[["age"]],
          na.rm = TRUE
        ):max(
          data_for_age_calculations[["age"]],
          na.rm = TRUE
        )
      } else {
        ages <- validate_whole_steps(ages, "ages", "0:12")
        validate_ages_inside(data_for_age_calculations, ages)
      }
    }
  } else if (dimensions_given[["ages"]]) {
    cli::cli_abort(c(
      "x" = "{.arg ages} is given, but {.var data} has no {.var age} column.",
      "i" = "Add an {.var age} column, with {.code NA} in the rows that have
      no age."
    ))
  } else {
    ages <- integer()
  }
  n_ages <- length(ages)
  # After the age checks, as ages that are not integers can look repeated.
  validate_observation_duplicates(data)
  data <- drop_age_to_length_conversion_ages(data, ages)

  if ("length" %in% colnames(data)) {
    resolved_fleet_length_bins <- resolve_fleet_length_bins(data)
    # Check before the all-missing test. Otherwise population length bins with
    # only missing lengths are dropped without a message.
    validate_population_length_bins(data)

    if (all(is.na(data[["length"]]))) {
      lengths <- numeric()
    } else {
      lengths <- sort(unique(unlist(resolved_fleet_length_bins, use.names = FALSE)))

      # Check that the age column exists b/c conversion data depends on it.
      # A length-structured model reads its length data with no conversion.
      if (model_type == "AgeStructured" && !"age" %in% colnames(data)) {
        cli::cli_abort(
          "You have length-composition data, which requires having an age column
          because you have to convert lengths to ages using the
          {.var age_to_length_conversion} type."
        )
      }

      conversion_data <- dplyr::filter(data, .data$type == "age_to_length_conversion")
      if (NROW(conversion_data) > 0) {
        conversion_lengths <- sort(na.omit(unique(conversion_data[["length"]])))
        validate_age_to_length_conversion(
          data,
          ages = ages,
          years = years,
          fleet_length_bins = resolved_fleet_length_bins
        )
        validate_dimension_of_conversion(
          conversion_data,
          n_groups = n_ages * length(conversion_lengths),
          n_timings = 1
        )
      }
    }
  } else {
    lengths <- numeric()
  }
  n_lengths <- length(lengths)

  for (at_age_type in c("weight_at_age", "maturity_at_age")) {
    validate_at_age_input(
      data,
      type = at_age_type,
      ages = ages,
      years = start_year:(end_year + 1)
    )
  }
  validate_input_by_category(
    data, "fecundity_at_age",
    bins = ages, years = start_year:(end_year + 1)
  )
  for (by_length_type in c("fecundity_at_length", "maturity_at_length")) {
    validate_input_by_category(
      data, by_length_type,
      bins = population_length_bins(data), years = start_year:(end_year + 1)
    )
  }
  validate_proportion_mature(data, "maturity_at_age")
  validate_proportion_mature(data, "maturity_at_length")
  validate_ageing_error(data, ages = ages, years = years)
  validate_conditional_age_at_length(data, ages = ages)

  # Work on filling in missing data with -999 and arrange in the correct
  # order so that getting information out with model_*() are correct.
  formatted_data <- data |>
    dplyr::filter(
      .data[["year"]] >= start_year | is.na(.data[["year"]])
    ) |>
    tibble::as_tibble()
  # The fill follows the layout of each data type (R/data_types.R).
  missing_time_series <- create_missing_data(
    data = formatted_data,
    timings = years,
    types = data_types_with("layout", "year")
  )
  # The checks of missing ages and lengths run within each set of axis
  # levels, such as sex, so the rows of 1 level cannot hide the missing ages
  # or lengths of another. As in fishing_cells(), an axis is a column FIMS
  # does not read that has a level in the composition rows.
  composition_rows <- dplyr::filter(
    formatted_data,
    .data$type %in% data_types_with("layout", c("year_age", "year_length"))
  )
  composition_axes <- Filter(function(column) {
    any(!is.na(composition_rows[[column]]))
  }, setdiff(names(formatted_data), c(data_columns, partition_reserved_names)))
  # A column that is not an axis, such as notes with a value for each row,
  # also splits the compositions, so the stop says to remove it.
  axis_bullet <- if (length(composition_axes) > 0) {
    c("i" = "FIMS checks the ages and lengths within each level of
    {.val {composition_axes}}, as it treats every data column it does not use
    as an axis. If 1 of these columns is not an axis, remove it from the
    data.")
  }
  if ("age" %in% colnames(formatted_data)) {
    missing_ages <- create_missing_data(
      data = formatted_data,
      bins = ages,
      timings = years,
      column = "age",
      types = data_types_with("layout", "year_age")
    )
    summary_by_name <- create_missing_data(
      data = formatted_data,
      bins = ages,
      timings = years,
      column = "age",
      types = data_types_with("layout", "year_age"),
      axes = composition_axes
    ) |>
      dplyr::count(dplyr::across(dplyr::any_of(
        c("fleet", "disposition", composition_axes, "year")
      ))) |>
      dplyr::filter(.data$n != n_ages) |>
      dplyr::summarize(
        timings = paste(.data[["year"]], collapse = ", "),
        .by = dplyr::any_of(c("fleet", "disposition", composition_axes))
      )
    if (NROW(summary_by_name) > 0) {
      fleet_labels <- fleet_with_levels(summary_by_name, composition_axes)
      cli::cli_abort(c(
        "You cannot have missing age values for a given timing and fleet
        combination. Please check the age-composition data for missing
        ages in the following fleets, {fleet_labels},
        for the following timings, {summary_by_name$timings}, respectively.",
        axis_bullet,
        "i" = "The model ages come from {.arg ages} in {.fn FIMSFrame}, or else
        from the age compositions and the population weight at age."
      ))
    }
  } else {
    missing_ages <- missing_time_series[0, ]
  }
  if ("length" %in% colnames(formatted_data)) {
    fleet_length_bins <- resolve_fleet_length_bins(formatted_data)

    missing_length_rows <- function(axes) {
      purrr::imap_dfr(fleet_length_bins, \(bins, fleet_i) {
        fleet_length_data <- formatted_data |>
          dplyr::filter(
            .data$fleet == fleet_i,
            .data$type %in% data_types_with("layout", "year_length")
          )

        if (length(bins) == 0 || NROW(fleet_length_data) == 0) {
          return(formatted_data[0, ])
        }

        create_missing_data(
          data = fleet_length_data,
          bins = bins,
          timings = years,
          column = "length",
          types = data_types_with("layout", "year_length"),
          axes = axes
        )
      })
    }
    missing_lengths <- missing_length_rows(character(0))

    expected_length_counts <- tibble::tibble(
      fleet = names(fleet_length_bins),
      expected_n = purrr::map_int(fleet_length_bins, length)
    )

    summary_by_name <- missing_length_rows(composition_axes) |>
      dplyr::count(dplyr::across(dplyr::any_of(
        c("fleet", "disposition", composition_axes, "year")
      ))) |>
      dplyr::left_join(expected_length_counts, by = "fleet") |>
      dplyr::filter(.data$n != .data$expected_n) |>
      dplyr::summarize(
        timings = paste(.data[["year"]], collapse = ", "),
        .by = dplyr::any_of(c("fleet", "disposition", composition_axes))
      )
    if (NROW(summary_by_name) > 0) {
      fleet_labels <- fleet_with_levels(summary_by_name, composition_axes)
      cli::cli_abort(c(
        "You cannot have missing length values for a given timing and fleet
        combination. Please check the length-composition data for missing
        lengths in the following fleets, {fleet_labels},
        for the following timings, {summary_by_name$timings}, respectively.",
        axis_bullet
      ))
    }
  } else {
    missing_lengths <- missing_time_series[0, ]
  }
  if ("age_to_length_conversion" %in% formatted_data[["type"]]) {
    if (!"age" %in% colnames(data)) {
      cli::cli_abort(
        "age is a required column if you have age_to_length_conversion data."
      )
    }
    if (!"length" %in% colnames(data)) {
      cli::cli_abort(
        "length is a required column if you have age_to_length_conversion data."
      )
    }
  }
  missing_data <- dplyr::bind_rows(
    missing_time_series,
    missing_ages,
    missing_lengths
  ) |>
    time_survey_fill_rows(formatted_data)
  sort_order <- intersect(
    c("fleet", "type", "disposition", "timing", "age", "length"),
    colnames(formatted_data)
  )
  complete_data <- dplyr::full_join(
    formatted_data,
    missing_data,
    by = colnames(missing_data)
  ) |>
    dplyr::arrange(!!!rlang::parse_exprs(sort_order))

  # Get the fleets represented in the sorted data
  fleets <- unique(na.omit(complete_data[["fleet"]]))

  # Fill the empty data frames with data extracted from the data file
  methods::new("FIMSFrame",
    data = complete_data,
    fleets = fleets,
    n_years = n_years,
    start_year = start_year,
    end_year = end_year,
    ages = ages,
    n_ages = n_ages,
    lengths = lengths,
    n_lengths = n_lengths,
    dimensions_given = dimensions_given,
    model_type = model_type
  )
}

#' The timing of a date, as a decimal year
#'
#' @description
#' The `timing` column of the data of [FIMSFrame()] is a year, such as
#' `2020`, or a decimal year for a time within it, such as `2020.5`.
#' `as_timing()` gives the decimal year of a date: the year plus the days
#' before the date over the days in the year. So 1 July 2020, 182 days into
#' a year of 366 days, is 2020 + 182 / 366, about 2020.497. It counts from
#' 1 January. For a model year that starts on another date, such as 1 July,
#' give `timing` as the model year plus the fraction of the model year.
#'
#' @param date Dates, as [Date] objects or as text: "2020-07-15" for a day,
#'   "2020-07" for the 1st of a month, or "2020" for 1 January.
#' @return A numeric vector of decimal years, 1 per date.
#' @export
#' @keywords FIMSFrame
#' @examples
#' as_timing("2020-07-01")
#' as_timing(c("2020", "2020-04", "2020-12-31"))
#' as_timing(as.Date("2021-03-15"))
as_timing <- function(date) {
  if (!inherits(date, "Date")) {
    text <- as.character(date)
    # A year or a year and month starts on its first day.
    full_text <- dplyr::case_when(
      grepl("^[0-9]{4}$", text) ~ paste0(text, "-01-01"),
      grepl("^[0-9]{4}-[0-9]{2}$", text) ~ paste0(text, "-01"),
      .default = text
    )
    date <- as.Date(full_text, format = "%Y-%m-%d")
    is_unread <- is.na(date) & !is.na(text)
    if (any(is_unread)) {
      cli::cli_abort(c(
        "x" = "{.arg date} has {sum(is_unread)} value{?s} that {?is/are} not
        {?a date/dates}, such as {.val {text[is_unread][1]}}.",
        "i" = "Give dates as \"2020-07-15\", a month as \"2020-07\", or a
        year as \"2020\"."
      ))
    }
  }
  year <- as.numeric(format(date, "%Y"))
  start <- as.Date(paste0(year, "-01-01"))
  end <- as.Date(paste0(year + 1, "-01-01"))
  year + as.numeric(date - start) / as.numeric(end - start)
}

# Unexported functions ----
# Each data set, the rows of 1 type, fleet and disposition, gets a -999 row
# in each missing year, or year and bin. So a fleet that gives only retained
# catch gets missing retained catch, not missing catch. `axes` are columns,
# such as sex, to fill within each level of. FIMSFrame() fills over the axes,
# and checks within them. A year is missing when no row has that `year`,
# whatever its time within the year. A fill row's `timing` is the bare year,
# and FIMSFrame() moves a survey's fill rows to its time
# (time_survey_fill_rows()).
create_missing_data <- function(
  data,
  bins,
  timings,
  column,
  types = c("catch", "index"),
  axes = character(0)
) {
  bin_column <- if (!missing(column)) {
    rlang::sym(column)
  }
  groups <- c(intersect(c("type", "fleet", "disposition"), names(data)), axes)
  use_this_data <- data |>
    dplyr::group_by(dplyr::across(dplyr::all_of(groups)))
  out_data <- if (missing(bins)) {
    # This only pertains to annual data without bins
    use_this_data |>
      dplyr::filter(.data$type %in% types) |>
      tidyr::expand(
        !!rlang::sym("unit"),
        !!rlang::sym("year") := timings
      ) |>
      dplyr::anti_join(
        y = dplyr::select(
          use_this_data,
          dplyr::all_of(c(groups, "unit", "year"))
        ),
        by = c(groups, "unit", "year")
      )
  } else {
    use_this_data |>
      dplyr::filter(.data$type %in% types) |>
      tidyr::expand(
        !!rlang::sym("unit"),
        !!rlang::sym("year") := timings,
        !!bin_column := bins
      ) |>
      dplyr::anti_join(
        y = dplyr::select(
          use_this_data,
          dplyr::all_of(
            c(groups, "unit", "year", rlang::as_string(bin_column))
          )
        ),
        by = c(groups, "unit", "year", rlang::as_string(bin_column))
      )
  }
  out_data |>
    dplyr::mutate(
      timing = as.numeric(.data[["year"]]),
      timing_end = NA_real_,
      observed = -999
    ) |>
    dplyr::ungroup()
}

# A survey's -999 fill row has no levels, so where the schedule reads it,
# it is read at its fleet's time (time_years_without_rows()). The fill row
# takes that time where it can, so get_data() shows it. In its year, that is
# the time of the fleet's survey rows with data and no levels, else of its
# index rows with data, else of its missing index rows, else of its other
# missing rows with no levels, else the time in the year before, or in the
# next year with a time when the gap comes first.
#
# The axes are not known here, so rows with values in a column FIMS does
# not read count as split by an axis, and the read uses this time only in a
# year with no data. Fill rows of catch, and of the compositions of a
# fleet's catch, keep the bare year and take the fleet's window
# (catch_windows()).
time_survey_fill_rows <- function(fill_rows, data) {
  is_survey <- row_sources(fill_rows, data) %in% "survey"
  if (!any(is_survey)) {
    return(fill_rows)
  }
  # Columns that FIMS does not read, which add_partition() can make axes.
  axes <- setdiff(names(data), c(data_columns, data_type_keys()))
  survey_rows <- data[row_sources(data, data) %in% "survey", ]
  has_levels <- rowSums(!is.na(as.matrix(survey_rows[axes]))) > 0
  # 1 time in each fleet and year, or NA where the rows have 2.
  year_times <- function(rows) {
    rows |>
      dplyr::mutate(
        time = fraction_of_year(.data[["timing"]], .data[["year"]])
      ) |>
      dplyr::summarize(
        time = dplyr::if_else(
          dplyr::n_distinct(.data[["time"]]) == 1,
          .data[["time"]][1], NA_real_
        ),
        .by = c("fleet", "year")
      )
  }
  is_missing <- survey_rows[["observed"]] %in% c(-999, NA)
  is_index <- survey_rows[["type"]] %in% "index"
  tiers <- list(
    !has_levels & !is_missing, is_index & !is_missing,
    is_index & is_missing, !has_levels & is_missing
  )
  fleet_years <- dplyr::distinct(fill_rows[is_survey, c("fleet", "year")])
  times <- lapply(tiers, function(tier) year_times(survey_rows[tier, ])) |>
    purrr::reduce(
      function(times, tier_times) {
        dplyr::full_join(
          times, tier_times,
          by = c("fleet", "year"), suffix = c("", "_tier")
        ) |>
          dplyr::mutate(
            time = dplyr::coalesce(.data[["time"]], .data[["time_tier"]]),
            time_tier = NULL
          )
      },
      .init = dplyr::mutate(fleet_years, time = NA_real_)
    ) |>
    dplyr::group_by(dplyr::across(dplyr::all_of("fleet"))) |>
    dplyr::arrange(.data[["year"]], .by_group = TRUE) |>
    tidyr::fill("time", .direction = "downup") |>
    dplyr::ungroup()
  time <- dplyr::left_join(
    fill_rows[is_survey, c("fleet", "year")], times,
    by = c("fleet", "year")
  )[["time"]]
  fill_rows[["timing"]][is_survey] <- fill_rows[["year"]][is_survey] +
    dplyr::coalesce(time, 0)
  fill_rows
}

# Fleet names with the disposition and axis levels of each row, such as
# "fleet1 (retained)", "fleet1 (sex=male)" or "fleet1 (retained, sex=male)".
# A row of all of the catch, with no disposition, names only its levels.
fleet_with_levels <- function(rows, axes) {
  levels <- if (utils::hasName(rows, "disposition")) {
    rows[["disposition"]]
  } else {
    rep(NA_character_, NROW(rows))
  }
  if (length(axes) > 0) {
    axis_levels <- axis_key(rows, axes)
    levels <- dplyr::if_else(
      is.na(levels), axis_levels, paste0(levels, ", ", axis_levels)
    )
  }
  dplyr::if_else(
    is.na(levels), rows[["fleet"]], paste0(rows[["fleet"]], " (", levels, ")")
  )
}

pretty_type <- function(x) {
  gsub("comp", "composition", x) |>
    gsub(pattern = "_", replacement = " ")
}

# The model's bins as parameter rows name them: the ages, or, in a
# length-structured model, the lower edges of the population length bins.
model_bin_labels <- function(x) {
  if (get_model_type(x) == "LengthStructured") {
    population_length_bins(get_data(x))
  } else {
    get_ages(x)
  }
}

# The ages given to FIMSFrame(), or NULL when they came from the data or x is
# a data frame. Code that builds a FIMSFrame again from the data of another,
# such as a retrospective peel or a refit to simulated data, passes them on,
# because data with no age rows cannot give the ages again.
given_ages <- function(x) {
  is_given <- methods::is(x, "FIMSFrame") &&
    methods::.hasSlot(x, "dimensions_given") &&
    isTRUE(x@dimensions_given[["ages"]])
  if (is_given) get_ages(x) else NULL
}

# The years with at least 1 observation the model fits: a row of a type in
# observation_types() with a value that is not -999 or NA. A catch of 0 is
# left out of the likelihood (read_catch()), so it is not data either. A
# share of the catch of 0 is read (share_units). A year with only -999 rows,
# such as a year added with `years` to project, has no data. `data` are the
# data of a FIMSFrame, with its `year` column.
years_with_data <- function(data) {
  data |>
    dplyr::filter(
      .data[["type"]] %in% names(observation_types()),
      !.data[["observed"]] %in% c(-999, NA),
      !(.data[["type"]] == "catch" & .data[["observed"]] == 0 &
        !.data[["unit"]] %in% share_units)
    ) |>
    dplyr::pull(.data[["year"]]) |>
    unique()
}

# Lines that give each model dimension and where it came from, for show().
dimension_summary <- function(x) {
  # A FIMSFrame saved by an older version of FIMS has no dimensions_given
  # slot, and its dimensions came from the data.
  given <- if (methods::.hasSlot(x, "dimensions_given")) {
    x@dimensions_given
  } else {
    logical(0)
  }
  source_of <- function(dimension, rows) {
    if (isTRUE(given[dimension])) {
      paste0("given in `", dimension, "`")
    } else {
      paste("from", rows)
    }
  }
  ages <- x@ages
  population_bins <- population_length_bins(x@data)
  years_without_data <- setdiff(
    x@start_year:x@end_year, years_with_data(x@data)
  )
  c(
    if (get_model_type(x) == "LengthStructured") {
      "Length-structured model: fish are counted by population length bin."
    },
    if (length(ages) > 0) {
      paste0(
        "Ages ", ages[1], " to ", ages[length(ages)], ", ",
        source_of("ages", "the age_comp and weight_at_age rows"), "."
      )
    },
    paste0(
      "Years ", x@start_year, " to ", x@end_year, ", ",
      source_of("years", "the catch, index and composition rows"), "."
    ),
    if (length(years_without_data) > 0) {
      paste0(
        "No data in ", paste(year_runs(years_without_data), collapse = ", "),
        "."
      )
    },
    if (length(population_bins) > 0) {
      paste0(
        "Population length bins with lower edges ", population_bins[1],
        " to ", population_bins[length(population_bins)], ", ",
        length(population_bins), " bins, ",
        source_of("length_bins", "the length_bin rows with fleet = NA"), "."
      )
    }
  )
}

# Consecutive years written as ranges, such as c("1972 to 1976", "2025").
year_runs <- function(years) {
  runs <- split(years, cumsum(c(1, diff(years) != 1)))
  vapply(runs, function(run) {
    if (length(run) == 1) {
      as.character(run)
    } else {
      paste(run[1], "to", run[length(run)])
    }
  }, character(1), USE.NAMES = FALSE)
}
