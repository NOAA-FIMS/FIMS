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
# TODO: document sorting of information in terms of alphabetized fleet order
# TODO: test implement addition of -999
# TODO: validate that all length-age combinations exist in the conversion matrix

# methods::setClass: ----

# Classes are not currently exported, and therefore, do not need documentation.
# See the following link if we do want to document them in the future:
# https://stackoverflow.com/questions/7368262/how-to-properly-document-s4-class-slots-using-roxygen2

methods::setOldClass(c("tbl_df", "tbl", "data.frame"))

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
    # Slot holding a named list of delay-embedding results produced
    # by create_edm_embedding(). Each element is itself a named list with
    # fields: series_name, E, tau, drop_missing, n_rows, n_cols, values
    # (row-major numeric vector), and target_values (numeric vector of x_t per row).
    edm_embeddings = "list"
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
#' [get_fleets()] returns a vector of strings containing the fleet names.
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
#' [get_lengths()] returns a vector of length bins used in the model.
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
#' [get_n_lengths()] returns an integer specifying the number of length bins
#' used in the model.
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

#' @return
#' [get_edm_embeddings()] returns a named list of delay-embedding results
#' stored in the FIMSFrame object. Each element is itself a named list with
#' fields `series_name`, `E` (embedding dimension), `tau` (time lag),
#' `drop_missing` (logical), `n_rows`, `n_cols`, `embedded_values` (a numeric
#' vector of the flattened row-major matrix), and `target_values` (a numeric
#' vector of the target time-point values x_t for each row).
#' Returns an empty list when [create_edm_embedding()] has not yet been called.
#' @export
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setGeneric(
  "get_edm_embeddings",
  function(x) standardGeneric("get_edm_embeddings")
)
#' @rdname get_FIMSFrame
#' @keywords FIMSFrame
methods::setMethod(
  "get_edm_embeddings", "FIMSFrame", function(x) x@edm_embeddings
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
#' Returns a numeric vector of weight-at-age observations (type
#' `"weight_at_age"`), ordered by age and year (plus one additional year) and
#' using `-999` to indicate missing observations When multiple fleets are
#' present, values are averaged across fleets.
#'
#' ## `model_age_to_length_conversion()`
#' Returns a numeric vector of age-to-length conversion observations.
#' Observations are ordered by age and length in the order defined by
#' [FIMSFrame()]. When multiple observations are present across a single age
#' and length, they are averaged because `age_to_length_conversion` data cannot
#' vary across fleets or time.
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
    conversion_data <- dplyr::filter(
      .data = x@data,
      .data[["type"]] == "age_to_length_conversion"
    )
    if (NROW(conversion_data) == 0) {
      cli::cli_abort(c(
        "There are no {.var age_to_length_conversion} data present, therefore
        you cannot fit to {.var length_comp} data."
      ))
    }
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
  function(x) standardGeneric("model_weight_at_age")
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_weight_at_age",
  "FIMSFrame",
  function(x) {
    model_data <- dplyr::filter(
      .data = as.data.frame(x@data),
      .data[["type"]] == "weight_at_age"
    )
    if (NROW(model_data) == 0) {
      cli::cli_abort(
        message = "No weight_at_age data found in FIMSFrame object."
      )
    }
    all_fleets <- unique(model_data[["fleet"]])
    if (length(all_fleets) > 1) {
      cli::cli_warn(c(
        "x" = "Multiple fleets found in weight_at_age data.",
        "i" = "{.fn model_weight_at_age} averages observations across fleets."
      ))
      model_data <- dplyr::group_by(
        .data = model_data,
        .data[["timing"]],
        .data[["age"]]
      ) |>
        dplyr::mutate(
          observed = ifelse(.data[["observed"]] == -999, NA, .data[["observed"]])
        ) |>
        dplyr::summarize(
          observed = mean(.data[["observed"]], na.rm = TRUE)
        ) |>
        dplyr::mutate(
          observed = ifelse(is.nan(.data[["observed"]]), -999, .data[["observed"]])
        )
    }
    # Create time-series vector if only available by age
    n_rows <- NROW(dplyr::filter(model_data, .data$observed != -999))
    n_rows_needed <- get_n_ages(x) * (get_n_years(x) + 1)
    if (n_rows < n_rows_needed) {
      if (n_rows == get_n_ages(x)) {
        model_data <- dplyr::bind_rows(
          replicate(
            # Adds a year for terminal year + 1 because to calculate
            # spawning biomass after fishing in terminal year
            get_n_years(x) + 1,
            dplyr::filter(model_data, .data$observed != -999),
            simplify = FALSE
          )
        )
      } else {
        cli::cli_abort(
          "Too few rows of weight_at_age data found, you need at least
          {n_rows_needed}, one for every year and age combination."
        )
      }
    }
    model_data |>
      dplyr::pull(.data[["observed"]])
  }
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_weight_at_age",
  "data.frame",
  function(x) {
    model_weight_at_age(FIMSFrame(x))
  }
)

#' @export
#' @rdname model_
#' @keywords FIMSFrame
methods::setGeneric(
  "model_age_to_length_conversion",
  function(x) standardGeneric("model_age_to_length_conversion")
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_age_to_length_conversion",
  "FIMSFrame",
  function(x) {
    model_data <- dplyr::filter(
      .data = as.data.frame(x@data),
      .data[["type"]] == "age_to_length_conversion"
    )
    if (NROW(model_data) > get_n_ages(x) * get_n_lengths(x)) {
      cli::cli_warn(
        "`age_to_length_conversion` data is time- and fleet-invariant and
        should consist of {get_n_ages(x) * get_n_lengths(x)} rows not
        {NROW(model_data)} rows like what is provided. Data passed to the
        model will be averaged over timing and name."
      )
    }
    model_data |>
      dplyr::group_by(.data[["age"]], .data[["length"]]) |>
      dplyr::summarize(
        mean_observed = mean(as.numeric(.data[["observed"]]), na.rm = TRUE)
      ) |>
      dplyr::pull(as.numeric(.data[["mean_observed"]]))
  }
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_age_to_length_conversion",
  "data.frame",
  function(x) {
    model_age_to_length_conversion(FIMSFrame(x))
  }
)

# methods::setMethod: EDM accessors ----

#' @details
#' ## `model_edm_matrix()`
#' Returns a numeric matrix (n_rows × E) for a named delay embedding stored
#' inside the FIMSFrame object. The matrix can be passed directly to an EDM
#' prediction module. Rows correspond to embedded time points and columns
#' correspond to the lagged coordinates `x_t, x_{t-tau}, ..., x_{t-(E-1)tau}`.
#'
#' @param embedding_name A single string matching one of the names in
#'   [get_edm_embeddings()].
#' @export
#' @rdname model_
#' @keywords FIMSFrame
methods::setGeneric(
  "model_edm_matrix",
  function(x, embedding_name) standardGeneric("model_edm_matrix")
)
#' @rdname model_
#' @keywords FIMSFrame
methods::setMethod(
  "model_edm_matrix",
  "FIMSFrame",
  function(x, embedding_name) {
    embeddings <- get_edm_embeddings(x)
    if (!embedding_name %in% names(embeddings)) {
      cli::cli_abort(c(
        "No embedding named {.val {embedding_name}} found in this FIMSFrame.",
        "i" = "Available embeddings: {.val {names(embeddings)}}.",
        "i" = "Use {.fn create_edm_embedding} to build one first."
      ))
    }
    emb <- embeddings[[embedding_name]]
    matrix(emb[["embedded_values"]], nrow = emb[["n_rows"]], ncol = emb[["n_cols"]],
           byrow = TRUE)
  }
)

#' Create a delay embedding and store it inside a FIMSFrame object
#'
#' Pulls a univariate time series from the `data` slot of a [FIMSFrame()]
#' object, constructs the delay embedding matrix using the Rcpp
#' `DelayEmbedding` module, and returns a **new** FIMSFrame with the result
#' stored in the `edm_embeddings` slot under `embedding_name`.
#'
#' @details
#' The time series is extracted by filtering `get_data(x)` on `type` and
#' `fleet` (fleet / survey name). Values encoded as `-999` are treated as the
#' FIMS missing-data sentinel. When `drop_missing = TRUE`,
#' `construct_drop_missing()` is called so that rows containing `-999` are
#' removed from the embedding matrix; when `FALSE`, `construct()` is called
#' and those sentinel values remain in the matrix.
#'
#' Uncertainty propagation follows the same pointer-based pattern as the value
#' fields. When `uncertainty_name` is supplied, the function extracts a
#' matching time series (filtered on the same `series_type` and ordered by
#' `timing`) and passes it to the Rcpp module. The resulting embedding list
#' will include `embedded_uncertainty` and `target_uncertainty` numeric
#' vectors laid out identically to `embedded_values` and `target_values`
#' respectively. When `uncertainty_name` is `NULL` (the default) those fields
#' are absent from the stored list.
#'
#' The returned FIMSFrame is identical to `x` except that `edm_embeddings`
#' contains one additional element named `embedding_name`.
#'
#' @param x A [FIMSFrame()] object.
#' @param series_type A single string giving the `type` value to filter on,
#'   e.g. `"index"` or `"catch"`.
#' @param series_name A single string giving the `fleet` (fleet / survey) value
#'   to filter on, e.g. `"survey1"`.
#' @param E A positive integer — the embedding dimension (number of lagged
#'   coordinates per row).
#' @param tau A positive integer — the time lag between successive coordinates.
#' @param forecast_horizon A positive integer giving the number of time steps
#'   between each embedded point and its target. Defaults to `tau`.
#' @param drop_missing Logical (default `TRUE`). When `TRUE`, rows containing
#'   the FIMS missing-value sentinel `-999` are dropped from the embedding
#'   matrix.
#' @param uncertainty_name A single string giving the `fleet` column value for
#'   an uncertainty series in the data slot (e.g. `"survey1_sd"`), or `NULL`
#'   (default) to skip uncertainty propagation. The uncertainty series must
#'   have the same length as the value series after filtering on
#'   `series_type` and arranging by `timing`.
#' @param embedding_name A single string used as the key under which the
#'   result is stored in `edm_embeddings`. Defaults to
#'   `paste0(series_type, "_", series_name, "_E", E, "_tau", tau)`.
#'
#' @return A [FIMSFrame()] object identical to `x` with the new embedding
#'   appended to the `edm_embeddings` slot.
#'
#' @export
#' @keywords FIMSFrame
create_edm_embedding <- function(
    x,
    series_type,
    series_name,
    E,
    tau,
    forecast_horizon = tau,
    drop_missing = TRUE,
    uncertainty_name = NULL,
    embedding_name = paste0(series_type, "_", series_name,
                            "_E", E, "_tau", tau)) {
  if (!methods::is(x, "FIMSFrame")) {
    cli::cli_abort("{.var x} must be a {.cls FIMSFrame} object.")
  }
  if (!is.character(series_type) || length(series_type) != 1) {
    cli::cli_abort("{.var series_type} must be a single string.")
  }
  if (!is.character(series_name) || length(series_name) != 1) {
    cli::cli_abort("{.var series_name} must be a single string.")
  }
  if (!is.numeric(forecast_horizon) || length(forecast_horizon) != 1 ||
    forecast_horizon < 1 || forecast_horizon %% 1 != 0) {
    cli::cli_abort("{.var forecast_horizon} must be a positive integer.")
  }
  if (!is.numeric(E) || length(E) != 1 || E < 1 || E %% 1 != 0) {
    cli::cli_abort("{.var E} must be a positive integer.")
  }
  if (!is.null(uncertainty_name) &&
        (!is.character(uncertainty_name) || length(uncertainty_name) != 1)) {
    cli::cli_abort("{.var uncertainty_name} must be a single string or NULL.")
  }
  if (!is.numeric(tau) || length(tau) != 1 || tau < 1 || tau %% 1 != 0) {
    cli::cli_abort("{.var tau} must be a positive integer.")
  }

  data_tbl <- get_data(x)
  val_col <- if ("observed" %in% names(data_tbl)) "observed" else "value"

  # Extract the univariate time series from the data slot
  series_data <- dplyr::filter(
    data_tbl,
    .data[["type"]] == series_type,
    .data[["fleet"]] == series_name
  ) |>
    dplyr::arrange(.data[["timing"]]) |>
    dplyr::pull(.data[[val_col]])

  # Extract the optional uncertainty series
  uncertainty_data <- numeric(0)
  if (!is.null(uncertainty_name)) {
    uncertainty_data <- dplyr::filter(
      data_tbl,
      .data[["type"]] == series_type,
      .data[["fleet"]] == uncertainty_name
    ) |>
      dplyr::arrange(.data[["timing"]]) |>
      dplyr::pull(.data[[val_col]])

    if (length(uncertainty_data) == 0) {
      cli::cli_abort(c(
        "No uncertainty data found for type {.val {series_type}} and fleet {.val {uncertainty_name}}.",
        "i" = "Available fleets: {.val {unique(get_data(x)[[\"fleet\"]])}}."
      ))
    }
    if (length(uncertainty_data) != length(series_data)) {
      cli::cli_abort(c(
        "Uncertainty series length ({length(uncertainty_data)}) does not match ",
        "value series length ({length(series_data)}) for name {.val {uncertainty_name}}."
      ))
    }
  }

  if (length(series_data) == 0) {
    cli::cli_abort(c(
      "No data found for type {.val {series_type}} and name {.val {series_name}}.",
      "i" = "Available types: {.val {unique(get_data(x)[[\"type\"]])}}.",
      "i" = "Available names: {.val {unique(get_data(x)[[\"name\"]])}}."
    ))
  }

  # Call the Rcpp DelayEmbedding module
  edm_obj <- methods::new(DelayEmbedding)
  tryCatch(
    {
      if (drop_missing) {
        if (!is.null(uncertainty_name)) {
          edm_obj$construct_drop_missing_with_uncertainty(
            as.numeric(series_data),
            as.integer(E),
            as.integer(tau),
            as.integer(forecast_horizon),
            -999.0,
            as.numeric(uncertainty_data)
          )
        } else {
          edm_obj$construct_drop_missing(
            as.numeric(series_data),
            as.integer(E),
            as.integer(tau),
            as.integer(forecast_horizon),
            -999.0
          )
        }
      } else {
        if (!is.null(uncertainty_name)) {
          edm_obj$construct_with_uncertainty(
            as.numeric(series_data),
            as.integer(E),
            as.integer(tau),
            as.integer(forecast_horizon),
            as.numeric(uncertainty_data)
          )
        } else {
          edm_obj$construct(
            as.numeric(series_data),
            as.integer(E),
            as.integer(tau),
            as.integer(forecast_horizon)
          )
        }
      }
    },
    error = function(e) {
      cli::cli_abort(c(
        "Failed to construct delay embedding.",
        "i" = conditionMessage(e)
      ))
    }
  )

  # Package the result as a named list
  embedding_result <- list(
    series_name = series_name,
    series_type = series_type,
    E = as.integer(E),
    tau = as.integer(tau),
    forecast_horizon = forecast_horizon,
    drop_missing = drop_missing,
    n_rows = as.integer(edm_obj$n_rows),
    n_cols = as.integer(edm_obj$n_cols),
    embedded_values = edm_obj$embedded_values$get_values(),
    target_values = edm_obj$target_values$get_values()
  )

  # Append uncertainty fields only when an uncertainty series was provided
  if (!is.null(uncertainty_name)) {
    embedding_result[["embedded_uncertainty"]] <-
      edm_obj$embedded_uncertainty$get_values()
    embedding_result[["target_uncertainty"]] <-
      edm_obj$target_uncertainty$get_values()
  }

  # Store in the edm_embeddings slot and return a new FIMSFrame
  existing <- get_edm_embeddings(x)
  existing[[embedding_name]] <- embedding_result
  x@edm_embeddings <- existing
  methods::validObject(x)
  x
}

# methods::setMethod: initialize ----

# Not currently using methods::setMethod(f = "initialize")
# because @kellijohnson-NOAA did not quite understand how they actually work.

# methods::setMethod: plot ----
#' Plot a `FIMSFrame` object
#'
#' Use `ggplot2::geom_point()` to plot summary information stored in the data
#' slot of the `FIMSFrame` class.
#'
#' @param x A `FIMSFrame` object.
#' @param y Unused (inherited from R base).
#' @param ... Unused (inherited from R base).
#'
#' @return
#' A \pkg{ggplot2} object is returned that uses [stockplotr::theme_noaa()].
#' There will be one panel per input type with fleet-specific information
#' denoted using colors.
#' @examples
#' \dontrun{
#' data("data_big", package = "FIMS")
#' data_4_model <- FIMSFrame(data_big)
#' plot(data_4_model)
#' }
#'
#' @importFrom graphics plot
#' @importFrom stockplotr theme_noaa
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
    data_for_plot <- get_data(x) |>
      dplyr::mutate(
        type = gsub("_", " ", .data$type)
      ) |>
      dplyr::group_by(dplyr::across(
        dplyr::all_of(c("fleet", "timing", "type"))
      )) |>
      dplyr::filter(.data$observed != -999) |>
      dplyr::summarize(
        no = dplyr::n()
      ) |>
      dplyr::filter(.data$no > 0)
    ggplot2::ggplot(
      data = data_for_plot,
      mapping = ggplot2::aes(
        x = .data$timing,
        y = .data$fleet,
        col = .data$fleet
      )
    ) +
      ggplot2::facet_wrap(
        "type",
        scales = "free_y",
        ncol = 1
      ) +
      ggplot2::geom_point(alpha = 0.8) +
      ggplot2::xlab("Timing") +
      ggplot2::ylab("") +
      stockplotr::theme_noaa() +
      ggplot2::theme(
        axis.text.x = ggplot2::element_text(angle = 15),
        axis.ticks.y = ggplot2::element_blank()
      ) +
      ggplot2::labs(col = "Fleet") +
      ggplot2::guides(color = "none")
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
      "x" = "{.var fleet} is not present in the {.var data}.",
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
    unknown_types <- sort(setdiff(present_types, fims_input_types))
    if (length(unknown_types) > 0) {
      cli::cli_warn(c(
        "!" = "Data contains unexpected type{?s}: {.var {unknown_types}}.",
        "i" = "Allowed types are: {.var {fims_input_types}}.",
        "i" = "Model will run but check that data types are correct."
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
    cli::cli_abort("Only one type of data can exist in {.var data}.")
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
#' them in the data slot.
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
#' names and argument names match the names used in R. Use [args()], e.g.,
#' `args(dnorm)`, to get information on the argument names that are required
#' for your distribution. And, use `?distributions` to get a list of
#' distributions that have density functions in base R. To get information on
#' available derived quantities to set the central tendency of the distribution
#' to, you can create a fleet object and inspect the available names, e.g.,
#' `names(methods::new(Fleet))`, or you can navigate to the Public Attributes
#' section of the doxygen documentation for Fleet by running `?Fleet`.
#' ### Sorting
#' It is important that the order of the rows in the data are correct but it is
#' not expected that the user will do this. Instead, the returned data are
#' sorted using [dplyr::arrange()] before placing them in the data slot. Data
#' are first sorted by data type, placing all `weight_at_age` data next to
#' other `weight_at_age` data and all catch data next to catch data.
#' Thus, `age_comp` data will come first because their type is "age" and "a" is
#' first in the alphabet. All other types will follow according to their order
#' in the alphabet.
#' Next, within each type, data are organized by fleet. So, `age_comp`
#' information for fleet1 will come before survey1. Next, all data within type
#' and fleet are arranged by timing, e.g., by year. That is the end of the
#' sorting for time series data like catch and indices. The biological data
#' are further sorted by bin. Thus, `age_comp` information will be arranged as
#' follows:
#'
#' | type     | name     | timing  | age  | observed  |
#' |:-------- |:--------:|:-------:|:----:|-------:|
#' | age_comp | fleet1   | 2022    | 1    | 0.3    |
#' | age_comp | fleet1   | 2022    | 2    | 0.7    |
#' | age_comp | fleet1   | 2023    | 1    | 0.5    |
#'
#' `length_comp` data are sorted the same way but by length bin instead of
#' by age bin. It becomes more complicated for the `age_to_length_conversion`
#' data, which are sorted by type, name, timing, age, and then length. So, a
#' full set of length, e.g., length 10, length 20, length 30, etc., is placed
#' together for a given age. After that age, another entire set of length
#' information will be provided for that next age. Once the year is complete
#' for a given fleet then the next year will begin.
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
  # TODO: Change this check when internal estimation of growth is possible
  if (NROW(dplyr::filter(data, .data$type == "weight_at_age")) == 0) {
    cli::cli_abort("{.var data} must contain {.var weight_at_age} data.")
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
    !.data$type %in% c("age_to_length_conversion", "weight_at_age")
  ) |>
    dplyr::pull(.data$timing)
  start_year <- as.integer(floor(min(data_to_use_4_timing, na.rm = TRUE)))
  end_year <- as.integer(floor(max(data_to_use_4_timing, na.rm = TRUE)))
  n_years <- as.integer(end_year - start_year + 1)
  years <- start_year:end_year

  # Get the fleets represented in the data
  fleets <- unique(na.omit(data[["fleet"]]))
  n_fleets <- length(fleets)

  if ("age" %in% colnames(data)) {
    if (all(is.na(data[["age"]]))) {
      cli::cli_abort(
        message = "The `age` column exists in `data` but they are all `NA`."
      )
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
      data_for_age_calculations <- dplyr::filter(
        data, .data$type %in% c("age_comp", "weight_at_age")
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

  if ("length" %in% colnames(data)) {
    if (all(is.na(data[["length"]]))) {
      lengths <- numeric()
    } else {
      data_for_length_calculations <- dplyr::filter(data, .data$type == "length_comp")
      lengths <- sort(na.omit(
        unique(data_for_length_calculations[["length"]])
      ))
      # Check that the age column exists b/c conversion data depends on it
      if (!"age" %in% colnames(data)) {
        cli::cli_abort(
          "You have length-composition data, which requires having an age column
          because you have to convert lengths to ages using the
          {.var age_to_length_conversion} type."
        )
      }
      # Check that age_to_length_conversion data exist once
      validate_dimension_of_conversion(
        dplyr::filter(data, .data$type == "age_to_length_conversion"),
        n_groups = n_ages * length(lengths),
        n_timings = 1
      )
    }
  } else {
    lengths <- numeric()
  }
  n_lengths <- length(lengths)

  # Check that full dimension information is available for weight_at_age
  dplyr::group_by(
    dplyr::filter(data, .data$type == "weight_at_age"),
    .data[["fleet"]]
  ) |>
    dplyr::group_split() |>
    purrr::walk(
      validate_dimension_of_conversion,
      n_groups = n_ages,
      n_timings = n_years
    )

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
      types = c("weight_at_age", "age_comp")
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
    missing_lengths <- create_missing_data(
      data = formatted_data,
      bins = lengths,
      timings = years,
      column = "length",
      types = "length_comp"
    )
    summary_by_name <- dplyr::count(
      missing_lengths,
      .data$fleet,
      .data$timing
    ) |>
      dplyr::filter(.data$n != n_lengths) |>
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
    # edm_embeddings is populated lazily via create_edm_embedding().
    edm_embeddings = list()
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
