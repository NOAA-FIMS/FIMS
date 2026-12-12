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
    end_year = "integer"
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
#' specified fleet(s).
#'
#' ## `model_index()`
#' Returns a numeric vector of index data (type `"index"`) for the specified
#' fleet(s).
#'
#' ## `model_age_comp()`
#' Returns a numeric vector of age-composition data (type `"age_comp"`) for the
#' specified fleet(s).
#'
#' ## `model_length_comp()`
#' Returns a numeric vector of length-composition data (type `"length_comp"`)
#' for the specified fleet(s). This accessor requires that age-to-length
#' conversion data are present in the `FIMSFrame` object.
#'
#' ## `model_weight_at_age()`
#' Returns a numeric vector of weight at age (type `"weight_at_age"`), ordered
#' by year and then age. Rows with `timing = NA` apply to every year and rows
#' with a `timing` replace that default for that year. With the default `fleet
#' = NA`, the function returns the population weight at age from `fleet = NA`
#' rows, including the year after the last modeled year. For the population,
#' this additional year is needed to calculate biomass after all fishing for
#' the terminal year has occurred. When users specify `fleet = NA` but no
#' population-level information exists and information is only supplied for a
#' single fleet, then this fleet-level information will be used for both the
#' population and the fleet. The function will error though if population-level
#' information is absent and information for more than one fleet exists. When a
#' fleet name is specified, the function returns that fleet's weight at age for
#' the model years if available. For years without fleet- and year-specific
#' information, then the fleet-specific information without any timing attached
#' to it is returned. If no fleet-specific information is available for the
#' missing years, then the population's rows for that year will be returned;
#' and, finally population-level information with `timing = NA` rows is
#' returned for all other missing rows.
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
      .data[["type"]] == "catch",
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
      .data[["type"]] == "age_comp",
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
      .data[["type"]] == "length_comp",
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
      dplyr::mutate( # Change a unique fleet to NA for population info
        fleet = if (
          is_population && dplyr::n_distinct(.data[["fleet"]]) == 1L &
            !anyNA(.data[["fleet"]])
        ) {
          NA_character_
        } else {
          .data[["fleet"]]
        }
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
        "x" = "The data have no {.code type = \"weight_at_age\"} rows.",
        "i" = "Add weight at age for each model age, either 1 set for all
        years or 1 set per year plus the year after the last model year.",
        "i" = "Types in the data: {.val {unique(x@data[['type']])}}."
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

    dplyr::bind_rows(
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
      ) |>
      dplyr::pull(.data[["observed"]])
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
    dat_types <- unique(object@data[[which(colnames(object@data) == "type")]])
    message("with the following 'types': ", paste0(dat_types, collapse = ", "))
    snames <- slotNames(object)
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
    # the sample size ("proportion"), so any other unit would be read as a
    # proportion without a message.
    comp_units <- object@data |>
      dplyr::filter(.data$type %in% grep("_comp", present_types, value = TRUE)) |>
      dplyr::pull(.data$unit) |>
      unique()
    unknown_comp_units <- setdiff(comp_units, c("number", "proportion"))
    if (length(unknown_comp_units) > 0) {
      cli::cli_abort(c(
        "x" = "Composition data have the following units that FIMS does not
        use: {.val {unknown_comp_units}}.",
        "i" = "The {.var unit} of age and length composition data must be
        {.val number} for counts or {.val proportion} for proportions.",
        "i" = "Use {.code dplyr::count(dplyr::filter(data, grepl('_comp',
        type)), fleet, type, unit)} to find the rows with each unit."
      ))
    }

    # Ensure composition data sum to 1.0 per group if units are proportions
    for (present_type in grep("_comp", present_types, value = TRUE)) {
      test <- object@data |>
        dplyr::filter(.data$type == present_type, .data$observed != -999) |>
        dplyr::group_by(.data$fleet, .data$timing, .drop = FALSE) |>
        dplyr::group_map(.keep = TRUE, \(.x, .y) {
          validate_composition_data(.x)
        })
      if (sum(unlist(test)) > 0) {
        cli::cli_abort(
          "The above errors were found in your {present_type}."
        )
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

# The uncertainty column is optional. For catch, index, age-composition, and
# length-composition rows it must hold the distribution formula that the data
# are fit to. A numeric column is easy to create by accident and would
# otherwise only fail when the model is initialized.
validate_uncertainty <- function(data) {
  if (!"uncertainty" %in% colnames(data)) {
    return(invisible(TRUE))
  }
  distribution_rows <- data[["type"]] %in%
    c("catch", "index", "age_comp", "length_comp")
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
      {.code \"~dlnorm(meanlog = catch_expected, sdlog = 0.1)\"}."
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
      {.code \"~dlnorm(meanlog = catch_expected, sdlog = 0.1)\"}."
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
  observation_types <- c("age_comp", "catch", "index", "length_comp")
  observed_fleets <- data |>
    dplyr::filter(.data[["type"]] %in% observation_types) |>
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

# A year without its own rows reads the rows chosen by find_table_sources().
# Before the first or after the last dated year, that is how a timing = NA
# default with overrides is meant to work. A year between 2 dated years of the
# same fleet, or of the fleet = NA rows, may instead mean rows were left out by
# mistake, so it is reported. It is a message, not a warning, because a
# default with overrides in several years is also valid.
inform_filled_years <- function(data, type) {
  type_data <- dplyr::filter(data, .data[["type"]] == .env[["type"]])
  gaps <- type_data |>
    dplyr::filter(!is.na(.data[["timing"]])) |>
    dplyr::distinct(.data[["fleet"]], previous_year = .data[["timing"]]) |>
    dplyr::arrange(.data[["previous_year"]]) |>
    dplyr::mutate(
      next_year = dplyr::lead(.data[["previous_year"]]),
      .by = "fleet"
    ) |>
    dplyr::filter(.data[["next_year"]] > .data[["previous_year"]] + 1)
  if (NROW(gaps) == 0) {
    return(invisible(TRUE))
  }
  gap_years <- dplyr::reframe(
    gaps,
    year = (.data[["previous_year"]] + 1):(.data[["next_year"]] - 1),
    .by = dplyr::all_of(c("fleet", "previous_year", "next_year"))
  )
  # Within a gap every year reads the same fleet's rows. A gap with a year
  # that reads nothing is left to the checks for missing years.
  filled_gaps <- find_table_sources(
    type_data,
    fleets = unique(gap_years[["fleet"]]),
    years = unique(gap_years[["year"]])
  ) |>
    dplyr::inner_join(gap_years, by = c("fleet", "year"), na_matches = "na") |>
    dplyr::summarize(
      has_source = all(.data[["has_source"]]),
      .by = dplyr::all_of(
        c("fleet", "previous_year", "next_year", "source_fleet")
      )
    ) |>
    dplyr::filter(.data[["has_source"]])
  if (NROW(filled_gaps) == 0) {
    return(invisible(TRUE))
  }
  fleet_label <- dplyr::if_else(
    is.na(filled_gaps[["fleet"]]),
    "fleet = NA",
    paste0("fleet \"", filled_gaps[["fleet"]], "\"")
  )
  first_year <- filled_gaps[["previous_year"]] + 1
  last_year <- filled_gaps[["next_year"]] - 1
  year_label <- dplyr::if_else(
    first_year == last_year,
    paste("year", first_year, "has no rows and reads"),
    paste0("years ", first_year, "-", last_year, " have no rows and read")
  )
  source_label <- dplyr::if_else(
    is.na(filled_gaps[["source_fleet"]]) & !is.na(filled_gaps[["fleet"]]),
    "the fleet = NA rows",
    "its timing = NA rows"
  )
  gap_messages <- glue::glue(
    "{fleet_label}: {year_label} {source_label}, between its dated years ",
    "{filled_gaps[['previous_year']]} and {filled_gaps[['next_year']]}."
  )
  # cli_inform() reads braces as code, so braces in fleet names are doubled
  # to print as written.
  gap_messages <- gsub("([{}])", "\\1\\1", gap_messages)
  names(gap_messages) <- rep("*", length(gap_messages))
  cli::cli_inform(c(
    "i" = "{.var {type}} has years between dated rows that are filled from
    other rows:",
    gap_messages,
    "i" = "Add rows for these years if they were left out by mistake.",
    "i" = "Use {.code dplyr::distinct(dplyr::filter(data, type == '{type}'),
    fleet, timing)} to see the years with rows."
  ))
  invisible(TRUE)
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
        fleets that use it."
      ))
    }

    # A length bin that every age has 0 in gives an expected length
    # composition of 0, which the model cannot fit to a value above 0. Lengths
    # outside the fleet's bins are added to the first and last bins first, as
    # when the model is built. A bin with no length compositions above 0 is
    # allowed.
    zero_bins <- resolve_age_to_length_conversion(all_data, years, fleet) |>
      dplyr::mutate(
        length = pmin(pmax(.data[["length"]], min(bins)), max(bins))
      ) |>
      dplyr::filter(.data[["length"]] %in% bins) |>
      dplyr::summarize(
        total = sum(.data[["value"]]),
        .by = c("timing", "length")
      ) |>
      dplyr::filter(.data[["total"]] == 0)
    if (NROW(zero_bins) == 0) {
      next
    }
    is_positive_comp <- all_data[["type"]] == "length_comp" &
      all_data[["fleet"]] %in% fleet &
      !is.na(all_data[["observed"]]) &
      all_data[["observed"]] > 0
    # A table with timing NA is used in every year.
    fitted_zero_bins <- all_data[is_positive_comp, ] |>
      dplyr::distinct(year = .data[["timing"]], .data[["length"]]) |>
      dplyr::inner_join(
        zero_bins,
        by = "length",
        relationship = "many-to-many"
      ) |>
      dplyr::filter(
        is.na(.data[["timing"]]) | .data[["timing"]] == .data[["year"]]
      )
    if (NROW(fitted_zero_bins) == 0) {
      next
    }
    fitted_zero_bins <- fitted_zero_bins |>
      dplyr::summarize(
        n_years = dplyr::n_distinct(.data[["year"]]),
        first_year = min(.data[["year"]]),
        .by = "length"
      )
    zero_messages <- glue::glue(
      "Length {fitted_zero_bins[['length']]} is all 0, and fleet ",
      "\"{fleet}\" has length compositions above 0 there in ",
      "{fitted_zero_bins[['n_years']]} year(s), starting in year ",
      "{fitted_zero_bins[['first_year']]}."
    )
    names(zero_messages) <- rep("*", length(zero_messages))
    cli::cli_abort(c(
      "{.var age_to_length_conversion} values cannot all be 0 for a length
      bin with length compositions above 0.",
      zero_messages,
      "i" = "Give at least 1 age a value above 0 in each of these bins."
    ))
  }
  inform_filled_years(data, "age_to_length_conversion")
  invisible(TRUE)
}

# Ageing error rows: `age` is the observed age, `uncertainty` the true age, and
# `observed` the probability of reading that true age as that age. The
# input-data vignette describes which rows apply to each fleet and year.

# Checked on the raw data, before the formatted-data filter drops early years.
validate_ageing_error <- function(data, ages, years) {
  # Allows for values stored to about 3 decimal places, as for compositions.
  rounding_tolerance <- 1e-3
  age_comp_fleets <- data |>
    dplyr::filter(.data[["type"]] == "age_comp") |>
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
  unused_fleets <- setdiff(stats::na.omit(data[["fleet"]]), age_comp_fleets)
  if (length(unused_fleets) > 0) {
    cli::cli_warn(c(
      "!" = "{.var ageing_error} rows are not used for fleets without
      {.var age_comp} data: {.val {unused_fleets}}.",
      "i" = "Use {.code fleet = NA} for rows that apply to every fleet with
      age-composition data."
    ))
  }
  if (any(is.na(data[["fleet"]])) && length(age_comp_fleets) == 0) {
    cli::cli_warn(c(
      "!" = "{.var ageing_error} rows are not used because no fleet has
      {.var age_comp} data."
    ))
  }
  # Rows that are not used cannot change the model, so the checks below that
  # compare rows within a fleet and timing skip them.
  data <- dplyr::filter(
    data,
    .data[["fleet"]] %in% age_comp_fleets |
      (is.na(.data[["fleet"]]) & length(age_comp_fleets) > 0)
  )
  if (NROW(data) == 0) {
    return(invisible(TRUE))
  }
  bad_timings <- setdiff(stats::na.omit(data[["timing"]]), years)
  if (length(bad_timings) > 0) {
    cli::cli_abort(c(
      "x" = "{.var ageing_error} has timings outside the model years
      ({min(years)}-{max(years)}): {.val {bad_timings}}.",
      "i" = "Ageing error applies to expected age compositions, which exist
      only in the model years. Use {.code timing = NA} rows as the default for
      every year.",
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

  # An expected proportion of 0 makes the multinomial likelihood NaN in TMB,
  # even where nothing was observed, because 0 * log(0) is NaN.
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
      because an expected proportion of 0 makes the multinomial likelihood
      NaN.",
      "i" = "Use {.code dplyr::summarize(dplyr::filter(data, type ==
      'ageing_error'), total = sum(observed), .by = c(fleet, timing, age))} to
      see the totals."
    ))
  }

  missing_years <- find_ageing_error_sources(data, age_comp_fleets, years) |>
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
  inform_filled_years(data, "ageing_error")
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

# Each fleet fits catch and index to expected weight (mt) or expected numbers,
# chosen from `unit`, and the model holds one unit per fleet for catch and one
# for index.
validate_catch_and_index_units <- function(data) {
  fleet_units <- data |>
    dplyr::filter(.data[["type"]] %in% c("catch", "index")) |>
    dplyr::select(dplyr::all_of(c("type", "fleet", "unit"))) |>
    dplyr::distinct()
  unknown_units <- setdiff(fleet_units[["unit"]], c("mt", "number"))
  if (length(unknown_units) > 0) {
    cli::cli_abort(c(
      "x" = "Catch and index data have the following units that FIMS does not
      use: {.val {unknown_units}}.",
      "i" = "The {.var unit} of catch and index data must be {.val mt} for
      weight or {.val number} for numbers.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type %in% c('catch',
      'index')), fleet, type, unit)} to find the rows with each unit."
    ))
  }
  mixed_units <- fleet_units |>
    dplyr::filter(dplyr::n() > 1, .by = dplyr::all_of(c("type", "fleet"))) |>
    dplyr::distinct(.data[["type"]], .data[["fleet"]])
  if (NROW(mixed_units) > 0) {
    mixed_labels <- paste(mixed_units[["fleet"]], mixed_units[["type"]])
    cli::cli_abort(c(
      "x" = "The following fleet and data types have more than one unit:
      {.val {mixed_labels}}.",
      "i" = "Use 1 unit for all catch rows of a fleet and 1 unit for all index
      rows of a fleet.",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type %in% c('catch',
      'index')), fleet, type, unit)} to find the rows with each unit."
    ))
  }
  invisible(TRUE)
}

# model_catch() and model_index() return every row for a fleet, so a repeated
# timing gives a fleet more observations than model years.
validate_catch_and_index_duplicates <- function(data) {
  duplicated_rows <- data |>
    dplyr::filter(.data[["type"]] %in% c("catch", "index")) |>
    dplyr::count(.data[["type"]], .data[["fleet"]], .data[["timing"]]) |>
    dplyr::filter(.data[["n"]] > 1)
  if (NROW(duplicated_rows) > 0) {
    duplicated_labels <- paste(
      duplicated_rows[["type"]],
      duplicated_rows[["fleet"]],
      duplicated_rows[["timing"]]
    )
    cli::cli_abort(c(
      "x" = "The following {.var type}, {.var fleet}, and {.var timing}
      combinations have more than 1 row: {.val {duplicated_labels}}.",
      "i" = "Each fleet can have only 1 catch row and 1 index row for each
      {.var timing}.",
      "i" = "Use {.code dplyr::filter(dplyr::count(data, type, fleet, timing),
      type %in% c('catch', 'index'), n > 1)} to find the rows."
    ))
  }
  invisible(TRUE)
}

# Population weight at age comes from fleet = NA rows. Without them, the rows
# for 1 fleet are used so data with weights under a fleet still run.
population_weight_at_age_rows <- function(weight_data) {
  if (any(is.na(weight_data[["fleet"]]))) {
    dplyr::filter(weight_data, is.na(.data[["fleet"]]))
  } else {
    weight_data
  }
}

# Weight at age is not fit to data, so a missing age or year would change
# biomass instead of adding a -999 observation. Rows with timing = NA are the
# default for every year, and rows with a timing replace that default for that
# year. Nothing is averaged.
validate_weight_at_age <- function(data, ages, years) {
  # Without ages there is no age dimension for weight at age to fill
  if (!"age" %in% colnames(data)) {
    return(invisible(TRUE))
  }
  weight_data <- dplyr::filter(data, .data[["type"]] == "weight_at_age")
  if (NROW(weight_data) == 0) {
    return(invisible(TRUE))
  }

  outside_weight_timings <- setdiff(
    stats::na.omit(unique(weight_data[["timing"]])),
    years
  )
  if (length(outside_weight_timings) > 0) {
    cli::cli_abort(c(
      "x" = "The {.var weight_at_age} type in your input data contains
      information for years outside {min(years)}-{max(years)}, i.e., the model
      years and the year after the last model year, which is not allowed.",
      "i" = "The invalid weight-at-age data occurs in the following timings:
      {outside_weight_timings}.",
      "i" = "Remove these rows of weight-at-age data, or extend the modeled
      years by adding a row of catches row for invalid years.",
      "i" = "Remember that you only need additional weight-at-age data for
      one year beyond which you have other data so you can estimate the
      biomass on January 01 after all catches have been removed from the
      previous year."
    ))
  }

  invalid_weights <- weight_data[["observed"]][
    is.na(weight_data[["observed"]]) | weight_data[["observed"]] < 0
  ]
  if (length(invalid_weights) > 0) {
    cli::cli_abort(c(
      "x" = "{.var weight_at_age} has values that are missing or negative:
      {.val {unique(invalid_weights)}}.",
      "i" = "Weight at age is used to calculate biomass, so every row needs
      a weight of 0 or more. Missing values, including -999, are not allowed.",
      "i" = "Use {.code dplyr::filter(data, type == 'weight_at_age',
      is.na(observed) | observed < 0)} to find the rows."
    ))
  }

  duplicated_weight_timings <- weight_data |>
    dplyr::count(.data[["fleet"]], .data[["timing"]], .data[["age"]]) |>
    dplyr::filter(.data[["n"]] > 1) |>
    dplyr::pull(.data[["timing"]]) |>
    unique()
  if (length(duplicated_weight_timings) > 0) {
    cli::cli_abort(c(
      "x" = "Only one row of weight_at_age data per fleet, timing, and age
      are allowed in the input data for a FIMS model.",
      "i" = "The following timings have more than one row of
      weight-at-age data: {duplicated_weight_timings}.",
      "i" = "Use {.code dplyr::filter(dplyr::count(data, type, timing, fleet,
      age), type == 'weight_at_age', n > 1)} to investigate the problem."
    ))
  }

  weight_fleets <- unique(stats::na.omit(weight_data[["fleet"]]))
  if (!any(is.na(weight_data[["fleet"]]))) {
    if (length(weight_fleets) > 1) {
      cli::cli_abort(c(
        "x" = "{.var weight_at_age} has rows for more than 1 fleet,
        {.val {weight_fleets}}, and no rows with {.code fleet = NA}.",
        "i" = "The population weight at age, which is used for biomass, comes
        from rows with {.code fleet = NA}.",
        "i" = "Use {.code dplyr::count(dplyr::filter(data, type ==
        'weight_at_age'), fleet)} to see the rows for each fleet."
      ))
    }
    cli::cli_warn(c(
      "!" = "{.var weight_at_age} rows for fleet {.val {weight_fleets}} are
      used as the population weight at age because there are no rows with
      {.code fleet = NA}.",
      "i" = "Set {.code fleet = NA} for population weight at age."
    ))
  }

  # Fleet rows are checked too, because a fleet uses its own rows for its
  # catch and index weight
  incomplete_timings <- weight_data |>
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
      "x" = "{.var weight_at_age} is missing ages for these timings:
      {.val {incomplete_timings}}.",
      "i" = "Every timing that is used, for the population or a fleet, needs
      1 row for each model age ({min(ages)}-{max(ages)}).",
      "i" = "Use {.code dplyr::count(dplyr::filter(data, type ==
      'weight_at_age'), fleet, timing)} to see the number of ages in each
      timing."
    ))
  }

  # Only the population needs every year, because a fleet without rows for a
  # year uses the population weight for that year
  population_weight <- population_weight_at_age_rows(weight_data)
  if (!any(is.na(population_weight[["timing"]]))) {
    missing_years <- setdiff(years, population_weight[["timing"]])
    if (length(missing_years) > 0) {
      cli::cli_abort(c(
        "x" = "{.var weight_at_age} is missing these years:
        {.val {missing_years}}.",
        "i" = "Weight at age is needed for every model year and the year
        after the last one. A {.var timing} applies to that year only. Add
        rows for the missing years, or set {.code timing = NA} for 1 set of
        weights that is used for every year without its own rows.",
        "i" = "Use {.code dplyr::distinct(dplyr::filter(data, type ==
        'weight_at_age'), timing)} to see the years with rows."
      ))
    }
  }
  inform_filled_years(weight_data, "weight_at_age")
  invisible(TRUE)
}

# dlnorm takes the log of each observation, so a negative catch or an index of
# 0 or less makes the objective NaN. A catch of 0 is allowed because it is
# treated as a year with no fishing (see setup_default_Fleet()).
validate_lognormal_observations <- function(data) {
  invalid_rows <- data |>
    dplyr::filter(
      .data[["type"]] %in% c("catch", "index"),
      .data[["observed"]] != -999,
      .data[["observed"]] < 0 |
        (.data[["type"]] == "index" & .data[["observed"]] == 0)
    )
  # Return before parsing so data without an uncertainty column still work.
  if (NROW(invalid_rows) == 0) {
    return(invisible(TRUE))
  }
  invalid_rows <- invalid_rows |>
    dplyr::filter(
      unlist(parse_data_distribution(.data[["uncertainty"]])[["family"]]) ==
        "dlnorm"
    )
  if (NROW(invalid_rows) > 0) {
    invalid_labels <- paste(
      invalid_rows[["type"]],
      invalid_rows[["fleet"]],
      invalid_rows[["timing"]]
    )
    cli::cli_abort(c(
      "x" = "The following {.var type}, {.var fleet}, and {.var timing}
      combinations are fit with {.code dlnorm} but have a negative catch or
      an index of 0 or less: {.val {invalid_labels}}.",
      "i" = "A lognormal distribution needs observations greater than 0. A
      catch of 0 is allowed and means no fishing. Use -999 for a missing
      observation, or a distribution that allows 0, e.g., {.code dnorm}.",
      "i" = "Use {.code dplyr::filter(data, type %in% c('catch', 'index'),
      observed != -999, observed <= 0)} to find the rows."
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
        .data$type == "length_comp",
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

# An empty vector means FIMS builds the population length bins from the fleet
# bins.
population_length_bins <- function(data) {
  if (!all(c("fleet", "type", "length") %in% colnames(data))) {
    return(numeric())
  }
  data |>
    dplyr::filter(.data[["type"]] == "length_bin", is.na(.data[["fleet"]])) |>
    dplyr::pull(.data[["length"]]) |>
    sort()
}

# Adds the upper edge of the last bin to a vector of lower edges. As in C++
# (SizeGridBuilder::BuildObservationEdgesFromLowerEdges()), the last bin is as
# wide as the bin before it.
length_bin_edges <- function(lower_edges) {
  n_bins <- length(lower_edges)
  c(
    lower_edges,
    lower_edges[n_bins] + (lower_edges[n_bins] - lower_edges[n_bins - 1])
  )
}

# Fish reach a fleet bin only through its overlap with the population length
# bins. A fleet bin outside them gets an expected proportion near 0, so
# observed fish there give a very large likelihood penalty. C++ also rejects a
# population bin that is wider than a fleet bin it overlaps, and this check
# gives the user a clearer message.
validate_population_length_bins <- function(data, fleet_length_bins) {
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
  # An infinite lower edge gives an infinite or NaN upper edge, which C++
  # rejects. The last bin already holds all larger fish, so Inf is not needed.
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

  population_edges <- length_bin_edges(sort(lengths))
  first_edge <- population_edges[1]
  last_edge <- population_edges[length(population_edges)]
  # Upper edges are computed, so a population edge can miss a fleet edge by
  # rounding. Coverage is checked with a tolerance for this reason.
  tolerance <- 1e-8 * max(1, last_edge - first_edge)
  fleet_edges <- fleet_length_bins |>
    purrr::keep(\(bins) length(bins) >= 2) |>
    purrr::map(length_bin_edges)

  uncovered_fleets <- fleet_edges |>
    purrr::keep(\(edges) {
      first_edge > edges[1] + tolerance ||
        last_edge < edges[length(edges)] - tolerance
    }) |>
    names()
  if (length(uncovered_fleets) > 0) {
    cli::cli_abort(c(
      "x" = "The population length bins span {.val {first_edge}} to
      {.val {last_edge}}. This does not cover the length bins of
      {cli::qty(length(uncovered_fleets))}fleet{?s}
      {.val {uncovered_fleets}}.",
      "i" = "The population length bins must span every fleet's length bins.
      The last bin of each set is as wide as the bin before it.",
      "i" = "Use {.code dplyr::distinct(dplyr::filter(data, type %in%
      c('length_bin', 'length_comp')), fleet, length)} to compare the
      population and fleet lengths."
    ))
  }

  # Same rule and tolerance as EnforcePopulationGridNotCoarserThanFleetBins()
  # in C++, which runs only with growth that gives length at age. R also checks
  # with EWAA growth, so invalid bins are caught before they are ignored.
  population_widths <- diff(population_edges)
  width_tolerance <- 1e-12 * pmax(population_widths, 1)
  coarser_fleets <- fleet_edges |>
    purrr::keep(\(edges) {
      n_population <- length(population_edges)
      n_fleet <- length(edges)
      overlap <- outer(population_edges[-1], edges[-1], pmin) -
        outer(population_edges[-n_population], edges[-n_fleet], pmax)
      wider <- outer(population_widths, diff(edges), "-")
      any(overlap > 0 & wider > width_tolerance)
    }) |>
    names()
  if (length(coarser_fleets) > 0) {
    cli::cli_abort(c(
      "x" = "Some population length bins are wider than a length bin they
      overlap for {cli::qty(length(coarser_fleets))}fleet{?s}
      {.val {coarser_fleets}}.",
      "i" = "Each population length bin must be no wider than any fleet length
      bin it overlaps.",
      "i" = "Use {.code dplyr::distinct(dplyr::filter(data, type %in%
      c('length_bin', 'length_comp')), fleet, length)} to compare the
      population and fleet lengths."
    ))
  }
  invisible(TRUE)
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
#' them in the data slot. Weight-at-age rows are not expanded. See
#' [model_weight_at_age()].
#' ### Ages
#' Currently, ages must be integers, i.e., FIMS cannot accommodate numeric ages
#' like age 1.5 but we hope that this is something that we will be able to
#' accommodate in the future. Additionally, the first age in your data set will
#' be the age at which fish recruit to the population. So, if you do not have
#' age-0 age compositions and age two is the first age you have in your
#' composition data, then recruitment will happen at age two. Furthermore, you
#' must have composition entries for every integer between your first and last
#' age in the model. For example, you cannot bin fish into bins that span
#' multiple years, you must have age-2, age-3, and age-4 not just age-2 and
#' age-4 fish in your composition data.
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
#' get a list of
#' distributions that have density functions in base R. To get information on
#' available derived quantities to set the central tendency of the distribution
#' to, you can create a fleet object and inspect the available names, e.g.,
#' `names(methods::new(Fleet))`, or you can navigate to the Public Attributes
#' section of the doxygen documentation for Fleet by running `?Fleet`.
#' ### Sorting
#' It is important that the order of the rows in the data are correct but it is
#' not expected that the user will do this. Instead, the returned data are
#' sorted using [dplyr::arrange()] before placing them in the data slot. Data
#' are first sorted by fleet in alphabetical order, with capital letters before
#' lowercase letters. So, all fleet1 data will come before survey1 data. Rows
#' without a fleet come last.
#' Next, within each fleet, data are sorted by type in alphabetical order. So,
#' `age_comp` information for fleet1 will come before `catch` for fleet1. Next,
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
#'
#' @return
#' An object of the S4 class `FIMSFrame` class, or one of its child classes, is
#' validated and then returned. All objects will at a minimum have a slot
#' called `data` to store the input data frame. Additional slots are dependent
#' on the child class. Use [methods::showClass()] to see all available slots.
#' @seealso [plot,FIMSFrame,missing-method()] for plotting `FIMSFrame` objects.
#' @export
#' @keywords FIMSFrame
FIMSFrame <- function(data) {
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
  if (!all(
    as.integer(data[["timing"]]) - data[["timing"]] == 0,
    na.rm = TRUE
  )) {
    cli::cli_abort("{.var timing} can only handle years right now.")
  }

  # Get the earliest and latest year formatted as integers
  data_to_use_4_timing <- dplyr::filter(
    data,
    !.data$type %in% c(
      "age_to_length_conversion", "weight_at_age", "ageing_error"
    )
  ) |>
    dplyr::pull(.data$timing)
  start_year <- as.integer(floor(min(data_to_use_4_timing, na.rm = TRUE)))
  end_year <- as.integer(floor(max(data_to_use_4_timing, na.rm = TRUE)))
  n_years <- as.integer(end_year - start_year + 1)
  years <- start_year:end_year

  validate_fleets_have_observations(data)
  validate_catch_and_index_units(data)
  validate_catch_and_index_duplicates(data)
  validate_uncertainty(data)
  validate_lognormal_observations(data)

  if ("age" %in% colnames(data)) {
    if (all(is.na(data[["age"]]))) {
      cli::cli_abort(c(
        "x" = "The {.var age} column exists in {.var data} but they are all
        {.code NA}.",
        "i" = "FIMS takes the model ages from the {.code age_comp} and
        {.code weight_at_age} rows, so give those rows an {.var age}.",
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
      # Weight rows that are not used, e.g., for a fleet, do not set ages
      data_for_age_calculations <- dplyr::bind_rows(
        dplyr::filter(data, .data$type == "age_comp"),
        population_weight_at_age_rows(
          dplyr::filter(data, .data$type == "weight_at_age")
        )
      )
      ages <- min(
        data_for_age_calculations[["age"]],
        na.rm = TRUE
      ):max(
        data_for_age_calculations[["age"]],
        na.rm = TRUE
      )
    }
  } else {
    ages <- integer()
  }
  n_ages <- length(ages)
  data <- drop_age_to_length_conversion_ages(data, ages)

  if ("length" %in% colnames(data)) {
    resolved_fleet_length_bins <- resolve_fleet_length_bins(data)
    # Check before the all-missing test. Otherwise population length bins with
    # only missing lengths are dropped without a message.
    validate_population_length_bins(data, resolved_fleet_length_bins)

    if (all(is.na(data[["length"]]))) {
      lengths <- numeric()
    } else {
      lengths <- sort(unique(unlist(resolved_fleet_length_bins, use.names = FALSE)))

      # Check that the age column exists b/c conversion data depends on it
      if (!"age" %in% colnames(data)) {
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

  validate_weight_at_age(
    data,
    ages = ages,
    years = start_year:(end_year + 1)
  )
  validate_ageing_error(data, ages = ages, years = years)

  # Work on filling in missing data with -999 and arrange in the correct
  # order so that getting information out with model_*() are correct.
  formatted_data <- data |>
    dplyr::filter(
      .data$timing >= start_year | is.na(.data$timing)
    ) |>
    tibble::as_tibble()
  missing_time_series <- create_missing_data(
    data = formatted_data,
    timings = years
  )
  if ("age" %in% colnames(formatted_data)) {
    missing_ages <- create_missing_data(
      data = formatted_data,
      bins = ages,
      timings = years,
      column = "age",
      types = "age_comp"
    )
    summary_by_name <- dplyr::count(missing_ages, .data$fleet, .data$timing) |>
      dplyr::filter(.data$n != n_ages) |>
      dplyr::summarize(
        timings = paste(.data$timing, collapse = ", "),
        .by = dplyr::all_of("fleet")
      )
    if (NROW(summary_by_name) > 0) {
      cli::cli_abort(
        "You cannot have missing age values for a given timing and fleet
        combination. Please check the age-composition data for missing
        ages in the following fleets, {summary_by_name$fleet},
        for the following timings, {summary_by_name$timings}, respectively."
      )
    }
  } else {
    missing_ages <- missing_time_series[0, ]
  }
  if ("length" %in% colnames(formatted_data)) {
    fleet_length_bins <- resolve_fleet_length_bins(formatted_data)

    missing_lengths <- purrr::imap_dfr(fleet_length_bins, \(bins, fleet_i) {
      fleet_length_data <- formatted_data |>
        dplyr::filter(
          .data$fleet == fleet_i,
          .data$type == "length_comp"
        )

      if (length(bins) == 0 || NROW(fleet_length_data) == 0) {
        return(formatted_data[0, ])
      }

      create_missing_data(
        data = fleet_length_data,
        bins = bins,
        timings = years,
        column = "length",
        types = "length_comp"
      )
    })

    expected_length_counts <- tibble::tibble(
      fleet = names(fleet_length_bins),
      expected_n = purrr::map_int(fleet_length_bins, length)
    )

    summary_by_name <- dplyr::count(
      missing_lengths,
      .data$fleet,
      .data$timing
    ) |>
      dplyr::left_join(expected_length_counts, by = "fleet") |>
      dplyr::filter(.data$n != .data$expected_n) |>
      dplyr::summarize(
        timings = paste(.data$timing, collapse = ", "),
        .by = dplyr::all_of("fleet")
      )

    if (NROW(summary_by_name) > 0) {
      cli::cli_abort(
        "You cannot have missing length values for a given timing and fleet
        combination. Please check the length-composition data for missing
        lengths in the following fleets, {summary_by_name$fleet},
        for the following timings, {summary_by_name$timings}, respectively."
      )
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
  )
  sort_order <- intersect(
    c("fleet", "type", "timing", "age", "length"),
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
    n_lengths = n_lengths
  )
}

# Unexported functions ----
create_missing_data <- function(
  data,
  bins,
  timings,
  column,
  types = c("catch", "index")
) {
  bin_column <- if (!missing(column)) {
    rlang::sym(column)
  }
  use_this_data <- data |>
    dplyr::group_by(.data$type, .data$fleet)
  out_data <- if (missing(bins)) {
    # This only pertains to annual data without bins
    use_this_data |>
      dplyr::filter(.data$type %in% types) |>
      tidyr::expand(
        !!rlang::sym("unit"),
        !!rlang::sym("timing") := timings
      ) |>
      dplyr::anti_join(
        y = dplyr::select(
          use_this_data,
          dplyr::all_of(c("type", "fleet", "unit", "timing"))
        ),
        by = c("type", "fleet", "unit", "timing")
      )
  } else {
    use_this_data |>
      dplyr::group_by(.data$type, .data$fleet) |>
      dplyr::filter(.data$type %in% types) |>
      tidyr::expand(
        !!rlang::sym("unit"),
        !!rlang::sym("timing") := timings,
        !!bin_column := bins
      ) |>
      dplyr::anti_join(
        y = dplyr::select(
          use_this_data,
          dplyr::all_of(
            c("type", "fleet", "unit", "timing", rlang::as_string(bin_column))
          )
        ),
        by = c("type", "fleet", "unit", "timing", rlang::as_string(bin_column))
      )
  }
  out_data |>
    dplyr::mutate(
      observed = -999
    ) |>
    dplyr::ungroup()
}

pretty_type <- function(x) {
  gsub("comp", "composition", x) |>
    gsub(pattern = "_", replacement = " ")
}
