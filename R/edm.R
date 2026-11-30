# EDM User-Facing R Interface
# This file defines the EDMFit S4 class and high-level R wrapper functions
# for fitting and forecasting with Empirical Dynamic Modeling (EDM) in FIMS.
# These interfaces simplify interaction with the underlying C++ prediction
# framework implemented in previous phases (#1528, #1561, #1620).

# EDMFit S4 class --------------------------------------------------------

# methods::setClass: ----

# Register S3 classes used as slots (mirrors fimsfit.R pattern)
methods::setOldClass("package_version")

#' The EDMFit class
#'
#' @description
#' An S4 class storing the results of a fitted Empirical Dynamic Modeling (EDM)
#' model. Objects of this class are returned by [fit_edm()] and are the primary
#' input to [edm_forecast()].
#'
#' Slots are accessed using `get_*()` accessor functions rather than the `@`
#' operator directly.
#'
#' @slot method Character. The EDM prediction method used. One of
#'   `"simplex"`, `"smap"`, or `"gp"`.
#' @slot predictions Numeric vector. In-library (fitted) one-step-ahead
#'   predictions for each row of the delay embedding library.
#' @slot embedding_name Character. Name of the delay embedding used, as stored
#'   in the source `FIMSFrame`.
#' @slot embedding_dimension Integer. The embedding dimension \eqn{E} used.
#' @slot time_lag Integer. The time lag \eqn{\tau} used.
#' @slot forecast_horizon Integer. The distance in the future to predict.
#' @slot n_library Integer. Number of library points (rows) in the embedding.
#' @slot parameters List. Method-specific hyperparameters:
#'   \describe{
#'     \item{simplex}{\code{n_neighbors} — number of nearest neighbours used.}
#'     \item{smap}{\code{theta} — nonlinearity weighting parameter.}
#'     \item{gp}{\code{phi}, \code{sigma2}, \code{ve} — ARD length-scales,
#'       signal variance, and process noise variance, plus `scaling` containing
#'       the training scaling used for predictions.}
#'   }
#' @slot version A \code{package_version}. The version of FIMS used.
#'
#' @seealso [fit_edm()], [edm_forecast()], [get_EDMFit]
#' @export
methods::setClass(
  Class = "EDMFit",
  slots = c(
    method = "character",
    predictions = "numeric",
    embedding_name = "character",
    embedding_dimension = "integer",
    time_lag = "integer",
    forecast_horizon = "integer",
    n_library = "integer",
    parameters = "list",
    version = "package_version"
  )
)

# methods::setValidity: ----

methods::setValidity("EDMFit", function(object) {
  errors <- character(0)

  valid_methods <- c("simplex", "smap", "gp")
  if (!object@method %in% valid_methods) {
    errors <- c(
      errors,
      paste0(
        "Invalid method '", object@method, "'. ",
        "Must be one of: ", paste(valid_methods, collapse = ", "), "."
      )
    )
  }

  if (length(object@predictions) == 0) {
    errors <- c(errors, "predictions slot must not be empty.")
  }

  if (object@embedding_dimension < 1L) {
    errors <- c(errors, "embedding_dimension must be >= 1.")
  }

  if (object@time_lag < 1L) {
    errors <- c(errors, "time_lag must be >= 1.")
  }

  if (object@n_library < 2L) {
    errors <- c(errors, "n_library must be >= 2.")
  }

  if (length(errors) == 0) TRUE else errors
})

# methods::setMethod: show ----

methods::setMethod(
  f = "show",
  signature = "EDMFit",
  definition = function(object) {
    cli::cli_inform(c(
      "i" = "An {.cls EDMFit} object (FIMS v.{object@version})",
      "i" = "Access slots with {.fn get_*} functions, e.g.,",
      "*" = "{.fn get_method}",
      "*" = "{.fn get_predictions}",
      "*" = "{.fn get_parameters}",
      "i" = "Use {.fn print} for a formatted summary."
    ))
  }
)

# methods::setMethod: print ----

methods::setMethod(
  f = "print",
  signature = "EDMFit",
  definition = function(x, ...) {
    n_pred <- length(x@predictions)
    rho <- if (n_pred > 1) {
      stats::cor(
        x@predictions[-n_pred],
        x@predictions[-1],
        use = "complete.obs"
      )
    } else {
      NA_real_
    }

    # Format method-specific parameter string
    param_str <- switch(x@method,
      simplex = paste0(
        "n_neighbors = ", x@parameters[["n_neighbors"]]
      ),
      smap = paste0(
        "theta = ", x@parameters[["theta"]]
      ),
      gp = paste0(
        "sigma2 = ", round(x@parameters[["sigma2"]], 4),
        ", ve = ", round(x@parameters[["ve"]], 4)
      )
    )

    cli::cli_inform(c(
      "i" = "EDM Fit Summary (FIMS v.{x@version})",
      "-" = "Method         : {.strong {toupper(x@method)}}",
      "-" = "Embedding      : {x@embedding_name}",
      "-" = "Dimension (E)  : {x@embedding_dimension}",
      "-" = "Time lag (tau) : {x@time_lag}",
      "-" = "Library size   : {x@n_library}",
      "-" = "Parameters     : {param_str}",
      "-" = "Predictions    : {n_pred} fitted values"
    ))
    invisible(x)
  }
)

# methods::setMethod: accessors ----

#' Get a slot from an EDMFit object
#'
#' Accessor functions for each slot of the [EDMFit-class] S4 class returned
#' by [fit_edm()]. These are the preferred way to access stored results.
#'
#' @param x An [EDMFit-class] object returned by [fit_edm()].
#' @name get_EDMFit
#' @seealso [fit_edm()], [edm_forecast()], [EDMFit-class]
NULL

#' @return
#' [get_method()] returns a character string: one of `"simplex"`,
#' `"smap"`, or `"gp"`.
#' @export
#' @rdname get_EDMFit
#' @keywords fit_edm
methods::setGeneric("get_method", function(x) standardGeneric("get_method"))

#' @rdname get_EDMFit
#' @keywords fit_edm
methods::setMethod("get_method", "EDMFit", function(x) x@method)

#' @return
#' [get_predictions()] returns a numeric vector of in-library one-step-ahead
#' predictions, one per library row of the delay embedding.
#' @export
#' @rdname get_EDMFit
#' @keywords fit_edm
methods::setGeneric(
  "get_predictions",
  function(x) standardGeneric("get_predictions")
)

#' @rdname get_EDMFit
#' @keywords fit_edm
methods::setMethod("get_predictions", "EDMFit", function(x) x@predictions)

#' @return
#' [get_parameters()] returns a named list of method-specific
#' hyperparameters used during fitting.
#' @export
#' @rdname get_EDMFit
#' @keywords fit_edm
methods::setGeneric(
  "get_parameters",
  function(x) standardGeneric("get_parameters")
)

#' @rdname get_EDMFit
#' @keywords fit_edm
methods::setMethod("get_parameters", "EDMFit", function(x) x@parameters)

#' @return
#' [get_embedding_name()] returns the character name of the delay
#' embedding used.
#' @export
#' @rdname get_EDMFit
#' @keywords fit_edm
methods::setGeneric(
  "get_embedding_name",
  function(x) standardGeneric("get_embedding_name")
)

#' @rdname get_EDMFit
#' @keywords fit_edm
methods::setMethod(
  "get_embedding_name",
  "EDMFit",
  function(x) x@embedding_name
)

# is.EDMFit ----------------------------------------------------------------

#' Test whether an object is an EDMFit
#'
#' @param x Any R object.
#' @return Logical. `TRUE` if `x` is an [EDMFit-class] object.
#' @export
#' @keywords fit_edm
is.EDMFit <- function(x) methods::is(x, "EDMFit")

# create_multivariate_edm_embedding --------------------------------------

#' Build a multivariate delay embedding from multiple time series
#'
#' @description
#' Constructs a joint delay-embedding matrix from two or more time series
#' stored in a [FIMSFrame()] object and appends the result to the
#' `edm_embeddings` slot under `embedding_name`.
#'
#' Each series contributes `E` lagged columns, so the total embedding width
#' is `n_series * E`. For `k` series `x_1, ..., x_k`, row `t` of the matrix
#' is:
#' \deqn{[x_1(t),\, x_2(t),\, \ldots,\, x_k(t),\, x_1(t-\tau),\, \ldots,\,
#'        x_k(t-(E-1)\tau)]}
#'
#' The target vector is taken from the series identified by `target_series`.
#'
#' @details
#' **Fitting limitation**: The resulting embedding is stored as a pure R
#' numeric matrix. Full multivariate predictor support (passing this matrix
#' to the C++ Simplex / S-Map / GP functors) requires a
#' `construct_multivariate()` Rcpp method not yet exposed in the current
#' C++ layer. Calling [fit_edm()] on a multivariate embedding will raise an
#' informative error until that extension is merged. The matrix is immediately
#' useful for diagnostics, visualisation, and Convergent Cross Mapping (CCM)
#' via `model_edm_matrix_multivariate()`.
#'
#' @param x A [FIMSFrame()] object.
#' @param series_specs A named list of series specifications. Each element
#'   must be a list with two character strings: `series_type` and
#'   `series_name`, e.g.
#'   `list(catch = list(series_type = "catch", series_name = "fleet1"),
#'         index = list(series_type = "index",    series_name = "survey1"))`.
#'   All series must have the same number of observations after filtering.
#' @param E Positive integer. Number of time lags per series.
#' @param tau Positive integer. Time lag step.
#' @param target_series A single string matching one of the names in
#'   `series_specs`. Identifies which series provides the target (one-step
#'   ahead) values. Defaults to the first series.
#' @param drop_missing Logical. When `TRUE`, rows containing the FIMS
#'   missing-value sentinel `-999` in any series are dropped. Default `TRUE`.
#' @param embedding_name A single string used as the storage key in
#'   `edm_embeddings`. Defaults to
#'   `paste0("mv_E", E, "_tau", tau, "_", paste(names(series_specs), collapse = "_"))`.
#'
#' @return A [FIMSFrame()] object identical to `x` with the new multivariate
#'   embedding appended to the `edm_embeddings` slot.
#'
#' @seealso [create_edm_embedding()], [model_edm_matrix_multivariate()],
#'   [fit_edm()]
#' @export
#' @examples
#' \dontrun{
#' data("data_big")
#' ff <- FIMSFrame(data_big)
#' ff <- create_multivariate_edm_embedding(
#'   ff,
#'   series_specs = list(
#'     catch  = list(series_type = "catch", series_name = "fleet1"),
#'     index  = list(series_type = "index",    series_name = "survey1")
#'   ),
#'   E = 3L, tau = 1L,
#'   target_series = "catch"
#' )
#' mat <- model_edm_matrix_multivariate(ff, "mv_E3_tau1_catch_index")
#' }
create_multivariate_edm_embedding <- function(
    x,
    series_specs,
    E,
    tau,
    target_series = names(series_specs)[[1L]],
    drop_missing  = TRUE,
    embedding_name = NULL) {

  # --- Input validation ---------------------------------------------------
  if (!methods::is(x, "FIMSFrame")) {
    cli::cli_abort("{.arg x} must be a {.cls FIMSFrame} object.")
  }
  if (!is.list(series_specs) || length(series_specs) < 2L) {
    cli::cli_abort(
      "{.arg series_specs} must be a named list of at least 2 series specs."
    )
  }
  if (is.null(names(series_specs)) || any(names(series_specs) == "")) {
    cli::cli_abort("Every element of {.arg series_specs} must be named.")
  }
  if (!is.numeric(E) || length(E) != 1L || E < 1L || E %% 1 != 0) {
    cli::cli_abort("{.arg E} must be a positive integer.")
  }
  if (!is.numeric(tau) || length(tau) != 1L || tau < 1L || tau %% 1 != 0) {
    cli::cli_abort("{.arg tau} must be a positive integer.")
  }
  if (!target_series %in% names(series_specs)) {
    cli::cli_abort(c(
      "{.arg target_series} {.val {target_series}} not found in {.arg series_specs}.",
      "i" = "Available series: {.val {names(series_specs)}}."
    ))
  }

  E   <- as.integer(E)
  tau <- as.integer(tau)
  k   <- length(series_specs)

  # --- Extract and align all series ---------------------------------------
  data_tbl <- get_data(x)
  val_col  <- if ("observed" %in% names(data_tbl)) "observed" else "value"

  series_list <- lapply(series_specs, function(spec) {
    dplyr::filter(
      data_tbl,
      .data[["type"]]  == spec$series_type,
      .data[["fleet"]] == spec$series_name
    ) |>
      dplyr::arrange(.data[["timing"]]) |>
      dplyr::pull(.data[[val_col]])
  })

  lengths <- vapply(series_list, length, integer(1L))
  if (length(unique(lengths)) != 1L) {
    cli::cli_abort(c(
      "All series must have the same length after filtering.",
      "i" = "Lengths found: {paste(names(series_specs), lengths, sep = '=', collapse = ', ')}."
    ))
  }
  if (lengths[[1L]] == 0L) {
    cli::cli_abort("No data found for at least one series in {.arg series_specs}.")
  }

  n <- lengths[[1L]]

  # --- Optionally drop rows containing -999 in any series ----------------
  mat_full <- do.call(cbind, series_list)   # n × k numeric matrix
  if (isTRUE(drop_missing)) {
    keep <- apply(mat_full, 1L, function(row) !any(row == -999))
    mat_full <- mat_full[keep, , drop = FALSE]
    n <- nrow(mat_full)
  }

  # --- Build joint delay-embedding matrix --------------------------------
  # n_rows_out = n - (E-1)*tau - 1  (need one extra for the target)
  n_rows_out <- n - as.integer((E - 1L) * tau) - 1L
  if (n_rows_out < 1L) {
    cli::cli_abort(c(
      "Series too short to build even one embedding row.",
      "i" = "Need at least {(E - 1L) * tau + 2L} observations, have {n}."
    ))
  }
  n_cols_out <- k * E

  emb_matrix     <- matrix(NA_real_, nrow = n_rows_out, ncol = n_cols_out)
  target_vec     <- numeric(n_rows_out)
  target_idx_r   <- which(names(series_specs) == target_series)

  # Column naming: s1_lag0, s2_lag0, ..., s1_lag1, ...
  col_names <- character(n_cols_out)
  for (lag in seq_len(E) - 1L) {
    for (s in seq_len(k)) {
      col_names[[lag * k + s]] <- paste0(names(series_specs)[[s]], "_lag", lag)
    }
  }
  colnames(emb_matrix) <- col_names

  # t_row indexes the row of mat_full corresponding to the "current" time
  # t_row ranges from (E-1)*tau + 1 to n - 1 (0-indexed internally)
  start_t <- as.integer((E - 1L) * tau) + 1L   # 1-indexed in R
  for (row_i in seq_len(n_rows_out)) {
    t_now <- start_t + row_i - 1L
    col_i <- 0L
    for (lag in seq_len(E) - 1L) {
      t_lag <- t_now - as.integer(lag * tau)
      for (s in seq_len(k)) {
        col_i <- col_i + 1L
        emb_matrix[row_i, col_i] <- mat_full[t_lag, s]
      }
    }
    target_vec[[row_i]] <- mat_full[t_now + 1L, target_idx_r]
  }

  # --- Default embedding name --------------------------------------------
  if (is.null(embedding_name)) {
    embedding_name <- paste0(
      "mv_E", E, "_tau", tau, "_",
      paste(names(series_specs), collapse = "_")
    )
  }

  # --- Package and store result ------------------------------------------
  embedding_result <- list(
    multivariate   = TRUE,
    n_series       = k,
    series_specs   = series_specs,
    target_series  = target_series,
    E              = E,
    tau            = tau,
    drop_missing   = isTRUE(drop_missing),
    n_rows         = as.integer(n_rows_out),
    n_cols         = as.integer(n_cols_out),
    embedded_matrix = emb_matrix,
    target_values  = target_vec
  )

  existing <- get_edm_embeddings(x)
  existing[[embedding_name]] <- embedding_result
  x@edm_embeddings <- existing
  methods::validObject(x)
  x
}

# model_edm_matrix_multivariate ------------------------------------------

#' Retrieve a multivariate delay-embedding matrix from a FIMSFrame
#'
#' @description
#' Returns the joint embedding matrix stored by
#' [create_multivariate_edm_embedding()] as a named numeric matrix, with
#' an additional `target` column appended for convenience.
#'
#' @param x A [FIMSFrame()] object containing a multivariate delay embedding.
#' @param embedding_name A single string matching a multivariate embedding in
#'   `x`. If `NULL`, the first multivariate embedding is used.
#' @param include_target Logical. When `TRUE` (default), a `target` column
#'   containing the one-step-ahead target values is appended to the matrix.
#'
#' @return A numeric matrix with `n_rows` rows and `n_series * E` (or
#'   `n_series * E + 1`) columns. Row and column names are set.
#'
#' @seealso [create_multivariate_edm_embedding()]
#' @export
#' @examples
#' \dontrun{
#' mat <- model_edm_matrix_multivariate(ff, "mv_E3_tau1_catch_index")
#' head(mat)
#' }
model_edm_matrix_multivariate <- function(x,
                                          embedding_name = NULL,
                                          include_target = TRUE) {
  if (!methods::is(x, "FIMSFrame")) {
    cli::cli_abort("{.arg x} must be a {.cls FIMSFrame} object.")
  }

  embeddings <- get_edm_embeddings(x)
  mv_names   <- Filter(function(nm) isTRUE(embeddings[[nm]][["multivariate"]]),
                       names(embeddings))

  if (length(mv_names) == 0L) {
    cli::cli_abort(c(
      "No multivariate embeddings found in {.arg x}.",
      "i" = "Use {.fn create_multivariate_edm_embedding} to build one first."
    ))
  }

  if (is.null(embedding_name)) {
    embedding_name <- mv_names[[1L]]
  }
  if (!embedding_name %in% names(embeddings)) {
    cli::cli_abort(c(
      "Embedding {.val {embedding_name}} not found.",
      "i" = "Available multivariate embeddings: {.val {mv_names}}."
    ))
  }
  if (!isTRUE(embeddings[[embedding_name]][["multivariate"]])) {
    cli::cli_abort(c(
      "{.val {embedding_name}} is a univariate embedding.",
      "i" = "Use {.fn model_edm_matrix} for univariate embeddings."
    ))
  }

  emb <- embeddings[[embedding_name]]
  mat <- emb$embedded_matrix

  if (isTRUE(include_target)) {
    mat <- cbind(mat, target = emb$target_values)
  }
  mat
}

# select_embedding_dimension ---------------------------------------------

#' Select the optimal embedding dimension for Simplex Projection
#'
#' @description
#' Evaluates Simplex Projection prediction skill across a range of embedding
#' dimensions `E` using in-library (self-prediction) assessment. For each
#' candidate `E` value a delay embedding is constructed and Simplex Projection
#' is run with `n_neighbors = E + 1`. The Pearson correlation (\eqn{\rho})
#' and RMSE are computed between predictions and target values, and the `E`
#' that maximises \eqn{\rho} is flagged as optimal.
#'
#' This function is typically the **first step** in a univariate EDM workflow,
#' run before [create_edm_embedding()] and [select_n_neighbors()].
#'
#' @param data A [FIMSFrame()] object.
#' @param series_type A single string giving the `type` column value to filter
#'   on, e.g. `"catch"` or `"index"`.
#' @param series_name A single string giving the `fleet` column value to filter
#'   on, e.g. `"fleet1"` or `"survey1"`.
#' @param tau Positive integer. Time lag between successive coordinates.
#'   Default is `1`.
#' @param E_min Positive integer. Minimum embedding dimension to evaluate.
#'   Default is `1`.
#' @param E_max Positive integer. Maximum embedding dimension to evaluate.
#'   Default is `10`.
#' @param time_exclusion_radius Exclude any points closer than or equal in time
#'   to the point in integer time. This is forward and backward in time.
#' @param drop_missing Logical. When `TRUE` (default), rows containing the FIMS
#'   missing-value sentinel `-999` are dropped before constructing the
#'   embedding.
#'
#' @return A [tibble::tibble()] with one row per candidate `E` value and
#'   columns:
#'   \describe{
#'     \item{E}{Candidate embedding dimension.}
#'     \item{rho}{Pearson correlation between in-library predictions and
#'       targets.}
#'     \item{rmse}{Root-mean-square prediction error.}
#'     \item{optimal}{Logical. `TRUE` for the `E` that maximises `rho`.}
#'   }
#'
#' @seealso [select_n_neighbors()], [create_edm_embedding()], [fit_edm()]
#' @export
#' @examples
#' \dontrun{
#' data("data_big")
#' ff  <- FIMSFrame(data_big)
#' edim <- select_embedding_dimension(ff, series_type = "catch",
#'                                     series_name = "fleet1")
#' print(edim)
#' optimal_E <- edim$E[edim$optimal]
#' ff <- create_edm_embedding(ff, series_type = "catch",
#'                            series_name = "fleet1",
#'                            E = optimal_E, tau = 1L)
#' }
select_embedding_dimension <- function(data,
                                       series_type,
                                       series_name,
                                       tau       = 1L,
                                       forecast_horizon = 1L,
                                       E_min     = 1L,
                                       E_max     = 10L,
                                       time_exclusion_radius = 0L,
                                       drop_missing = TRUE) {

  # --- Input validation ---------------------------------------------------
  if (!methods::is(data, "FIMSFrame")) {
    cli::cli_abort("{.arg data} must be a {.cls FIMSFrame} object.")
  }
  if (!is.character(series_type) || length(series_type) != 1L) {
    cli::cli_abort("{.arg series_type} must be a single string.")
  }
  if (!is.character(series_name) || length(series_name) != 1L) {
    cli::cli_abort("{.arg series_name} must be a single string.")
  }
  tau   <- as.integer(tau)
  E_min <- as.integer(E_min)
  E_max <- as.integer(E_max)
  if (E_min < 1L) cli::cli_abort("{.arg E_min} must be >= 1.")
  if (E_max < E_min) cli::cli_abort("{.arg E_max} must be >= {.arg E_min}.")

  # --- Extract the time series once ---------------------------------------
  data_tbl <- get_data(data)
  val_col  <- if ("observed" %in% names(data_tbl)) "observed" else "value"

  series_data <- dplyr::filter(
    data_tbl,
    .data[["type"]]  == series_type,
    .data[["fleet"]] == series_name
  ) |>
    dplyr::arrange(.data[["timing"]]) |>
    dplyr::pull(.data[[val_col]])

  if (length(series_data) == 0L) {
    cli::cli_abort(c(
      "No data found for type {.val {series_type}} and fleet {.val {series_name}}.",
      "i" = "Available types: {.val {unique(get_data(data)[[\"type\"]])}}."
    ))
  }

  E_seq    <- seq.int(E_min, E_max)
  rho_vec  <- numeric(length(E_seq))
  rmse_vec <- numeric(length(E_seq))

  for (i in seq_along(E_seq)) {
    E_try <- E_seq[[i]]

    # Build DelayEmbedding for this E
    de <- methods::new(DelayEmbedding)
    tryCatch(
      {
        if (isTRUE(drop_missing)) {
          de$construct_drop_missing(
            as.numeric(series_data),
            as.integer(E_try),
            as.integer(tau),
            as.integer(forecast_horizon),
            -999.0
          )
        } else {
          de$construct(
            as.numeric(series_data), as.integer(E_try), as.integer(tau)
          )
        }
      },
      error = function(e) {
        cli::cli_abort(c(
          "Failed to build embedding for E={E_try}.",
          "i" = conditionMessage(e)
        ))
      }
    )

    if (de$n_rows < 2L) {
      # Not enough rows to predict — skip with NA
      rho_vec[[i]]  <- NA_real_
      rmse_vec[[i]] <- NA_real_
      next
    }

    target_vals <- de$target_values$get_values()
    lib_id      <- de$get_id()

    sp <- methods::new(SimplexProjection)
    sp$embedding_dimension <- as.integer(E_try)
    sp$n_neighbors         <- as.integer(E_try + 1L)
    sp$time_exclusion_radius <- as.integer(time_exclusion_radius)
    preds <- sp$predict(lib_id, lib_id)

    rho_vec[[i]]  <- stats::cor(preds, target_vals, use = "complete.obs")
    rmse_vec[[i]] <- sqrt(mean((preds - target_vals)^2, na.rm = TRUE))
  }

  # Ignore NA rows when finding the best E
  best_idx <- which.max(ifelse(is.na(rho_vec), -Inf, rho_vec))

  tibble::tibble(
    E       = E_seq,
    rho     = rho_vec,
    rmse    = rmse_vec,
    optimal = seq_along(E_seq) == best_idx
  )
}

# select_n_neighbors ----------------------------------------------------

#' Select the optimal number of nearest neighbours for Simplex Projection
#'
#' @description
#' Evaluates Simplex Projection prediction skill across a range of
#' `n_neighbors` values using in-library (self-prediction) assessment.
#' For each candidate value the function computes the Pearson correlation
#' (\eqn{\rho}) and root-mean-square error (RMSE) between the in-library
#' predictions and the embedding target values, then flags the value that
#' maximises \eqn{\rho}.
#'
#' @param data A [FIMSFrame()] object with at least one delay embedding
#'   created by [create_edm_embedding()].
#' @param embedding_name A single string matching a named embedding in `data`.
#'   If `NULL`, the first available embedding is used.
#' @param k_min Positive integer. Minimum number of neighbours to evaluate.
#'   Defaults to `E + 1`.
#' @param k_max Positive integer. Maximum number of neighbours to evaluate.
#'   Defaults to `min(floor(n_library / 2), E + 10)`.
#' @param time_exclusion_radius Exclude any points closer than or equal in time
#'   to the point in integer time. This is forward and backward in time.
#'
#' @return A [tibble::tibble()] with one row per candidate value and columns:
#'   \describe{
#'     \item{n_neighbors}{Candidate neighbour count.}
#'     \item{rho}{Pearson correlation between predictions and targets.}
#'     \item{rmse}{Root-mean-square prediction error.}
#'     \item{optimal}{Logical. `TRUE` for the row that maximises `rho`.}
#'   }
#'
#' @seealso [fit_edm()], [create_edm_embedding()]
#' @export
#' @examples
#' \dontrun{
#' data("data_big")
#' ff <- FIMSFrame(data_big)
#' ff <- create_edm_embedding(ff, series_type = "catch", series_name = "fleet1",
#'                            E = 3L, tau = 1L)
#' skill <- select_n_neighbors(ff)
#' print(skill)
#' }
select_n_neighbors <- function(data,
                               embedding_name = NULL,
                               k_min = NULL,
                               k_max = NULL,
                               time_exclusion_radius = 0L) {

  # --- Input validation ---------------------------------------------------
  if (!methods::is(data, "FIMSFrame")) {
    cli::cli_abort("{.arg data} must be a {.cls FIMSFrame} object.")
  }

  embeddings <- get_edm_embeddings(data)
  if (length(embeddings) == 0L) {
    cli::cli_abort(c(
      "No delay embeddings found in {.arg data}.",
      "i" = "Use {.fn create_edm_embedding} to build one first."
    ))
  }

  if (is.null(embedding_name)) {
    embedding_name <- names(embeddings)[[1L]]
  }
  if (!embedding_name %in% names(embeddings)) {
    cli::cli_abort(c(
      "Embedding {.val {embedding_name}} not found.",
      "i" = "Available: {.val {names(embeddings)}}."
    ))
  }

  emb      <- embeddings[[embedding_name]]
  E_used   <- emb$E
  tau_used <- emb$tau
  forecast_horizon_used <- emb$forecast_horizon

  # --- Rebuild DelayEmbedding ---------------------------------------------
  data_tbl <- get_data(data)
  val_col  <- if ("observed" %in% names(data_tbl)) "observed" else "value"

  series_data <- dplyr::filter(
    data_tbl,
    .data[["type"]]  == emb$series_type,
    .data[["fleet"]] == emb$series_name
  ) |>
    dplyr::arrange(.data[["timing"]]) |>
    dplyr::pull(.data[[val_col]])

  lib_de <- methods::new(DelayEmbedding)
  if (isTRUE(emb$drop_missing)) {
    lib_de$construct_drop_missing(
      as.numeric(series_data),
      as.integer(E_used),
      as.integer(tau_used),
      as.integer(forecast_horizon_used),
      -999.0
    )
  } else {
    lib_de$construct(
      as.numeric(series_data), as.integer(E_used), as.integer(tau_used), as.integer(forecast_horizon_used)
    )
  }
  lib_id       <- lib_de$get_id()
  n_lib        <- lib_de$n_rows
  target_vals  <- lib_de$target_values$get_values()

  # --- Define search range ------------------------------------------------
  k_min_used <- if (is.null(k_min)) as.integer(E_used + 1L) else as.integer(k_min)
  k_max_used <- if (is.null(k_max)) {
    as.integer(min(floor(n_lib / 2L), E_used + 10L))
  } else {
    as.integer(k_max)
  }
  k_max_used <- max(k_max_used, k_min_used)  # guard against degenerate range

  k_seq <- seq.int(k_min_used, k_max_used)

  # --- Evaluate each candidate --------------------------------------------
  rho_vec  <- numeric(length(k_seq))
  rmse_vec <- numeric(length(k_seq))

  for (i in seq_along(k_seq)) {
    k  <- k_seq[[i]]
    sp <- methods::new(SimplexProjection)
    sp$embedding_dimension <- as.integer(E_used)
    sp$n_neighbors         <- as.integer(k)
    sp$time_exclusion_radius <- as.integer(time_exclusion_radius)
    preds <- sp$predict(lib_id, lib_id)

    rho_vec[[i]]  <- stats::cor(preds, target_vals, use = "complete.obs")
    rmse_vec[[i]] <- sqrt(mean((preds - target_vals)^2, na.rm = TRUE))
  }

  best_idx <- which.max(rho_vec)

  tibble::tibble(
    n_neighbors = k_seq,
    rho         = rho_vec,
    rmse        = rmse_vec,
    optimal     = seq_along(k_seq) == best_idx
  )
}

# GP scaling -------------------------------------------------------------

edm_gp_scaling <- function(series, E, tau, forecast_horizon, drop_missing) {
  if (drop_missing) {
    series[series == -999] <- NA_real_
  }
  lags <- forecast_horizon + (seq_len(E) - 1L) * tau
  predictors <- lapply(lags, function(lag) {
    series[seq_len(length(series) - lag)]
  })
  scaling <- list(
    method = "global",
    xmeans = vapply(predictors, mean, numeric(1), na.rm = TRUE),
    xsds = vapply(predictors, stats::sd, numeric(1), na.rm = TRUE),
    ymean = mean(series, na.rm = TRUE),
    ysd = stats::sd(series, na.rm = TRUE)
  )
  if (any(!is.finite(c(
    scaling[["xmeans"]], scaling[["xsds"]],
    scaling[["ymean"]], scaling[["ysd"]]
  ))) || any(c(scaling[["xsds"]], scaling[["ysd"]]) <= 0)) {
    cli::cli_abort(
      "GP scaling requires finite, nonzero standard deviations for the response and each predictor."
    )
  }
  scaling
}

scale_edm_gp_embedding <- function(embedding, scaling, scale_target = TRUE) {
  values <- matrix(
    embedding[["embedded_values"]]$get_values(),
    ncol = length(scaling[["xmeans"]]),
    byrow = TRUE
  )
  if (any(!is.finite(values)) || (scale_target &&
    any(!is.finite(embedding[["target_values"]]$get_values())))) {
    cli::cli_abort("GP embeddings must contain finite predictors and targets.")
  }
  values <- sweep(values, 2L, scaling[["xmeans"]], "-") |>
    sweep(2L, scaling[["xsds"]], "/")
  embedding[["embedded_values"]]$set_values(as.numeric(t(values)))
  if (scale_target) {
    targets <- embedding[["target_values"]]$get_values()
    embedding[["target_values"]]$set_values(
      (targets - scaling[["ymean"]]) / scaling[["ysd"]]
    )
  }
}

# fit_edm ----------------------------------------------------------------

#' Fit an EDM model to a time series
#'
#' @description
#' High-level interface for fitting an Empirical Dynamic Modeling (EDM)
#' prediction model to a univariate or multivariate time series stored in a
#' [FIMSFrame()] object. Supports Simplex Projection, S-Map, and GP-EDM
#' methods.
#'
#' @param data A `FIMSFrame` object containing the time series data.
#' @param method Character string specifying the EDM method to use. One of
#'   `"simplex"`, `"smap"`, or `"gp"`. Default is `"simplex"`.
#' @param embedding_name A single string matching one of the named delay
#'   embeddings in `data` (created via [create_edm_embedding()]). If `NULL`,
#'   uses the first available embedding.
#' @param E Positive integer. Embedding dimension (number of lagged
#'   coordinates). Ignored if `embedding_name` is specified.
#' @param tau Positive integer. Time lag between successive coordinates.
#'   Ignored if `embedding_name` is specified.
#' @param theta Numeric. Nonlinearity parameter for S-Map. Larger values
#'   weight nearby library points more strongly. Only used when
#'   `method = "smap"`. Default is `1.0`.
#' @param n_neighbors Positive integer. Number of nearest neighbors for
#'   Simplex Projection. Defaults to `E + 1` when set to `0`.
#'   Only used when `method = "simplex"`. Ignored when `auto_select = TRUE`.
#'   Default is `0`.
#' @param time_exclusion_radius Exclude any points closer than or equal in time
#'   to the point in integer time. This is forward and backward in time.
#' @param auto_select Logical. When `TRUE` and `method = "simplex"`, calls
#'   [select_n_neighbors()] internally to choose the `n_neighbors` value that
#'   maximises in-library Pearson correlation (\eqn{\rho}). Default is `FALSE`.
#' @param gp_phi_init Numeric vector of length `E`. Initial ARD inverse
#'   length-scale values for GP-EDM. Defaults to `rep(0.1, E)`. Only used
#'   when `method = "gp"`.
#' @param gp_sigma2_init Positive numeric. Initial signal variance for GP-EDM.
#'   Default is `0.999`. Only used when `method = "gp"`.
#' @param gp_ve_init Positive numeric. Initial process noise variance for
#'   GP-EDM. Default is `0.001`. Only used when `method = "gp"`.
#' @param forecast_horizon Positive integer. Number of steps ahead to forecast.
#'   Default is `1`.
#' @param gp_scaling Scaling for GP-EDM: `"global"` (default) centers and
#'   scales the response and each lag separately using the training series,
#'   as in GPEDM, before incomplete embedding rows are excluded. Fitting
#'   requires nonzero finite standard deviations and no missing target values
#'   in the retained embedding. `"none"` retains the unscaled behavior.
#'   Predictions are returned on the original response scale. Only used when
#'   `method = "gp"`.
#' @details GP fitting follows GPEDM's Rprop update, which halves the phi
#'   likelihood gradient relative to the exact log-posterior gradient.
#' @param ... Additional arguments passed to the underlying EDM C++ interface.
#'
#' @return An object of class [EDMFit-class].
#'
#' @seealso [edm_forecast()], [select_n_neighbors()], [create_edm_embedding()],
#'   [FIMSFrame()]
#' @export
#' @examples
#' \dontrun{
#' data("data_big")
#' ff <- FIMSFrame(data_big)
#' ff <- create_edm_embedding(ff, series_type = "catch", series_name = "fleet1",
#'                            E = 3L, tau = 1L)
#' # Auto-select optimal n_neighbors via cross-validation
#' fit <- fit_edm(ff, method = "simplex", auto_select = TRUE)
#' # GP-EDM with custom initial hyperparameters
#' fit_gp <- fit_edm(ff, method = "gp", gp_sigma2_init = 2.0, gp_ve_init = 0.05)
#' print(fit)
#' }
fit_edm <- function(data,
                    method = c("simplex", "smap", "gp"),
                    embedding_name = NULL,
                    E = 3L,
                    tau = 1L,
                    theta = 1.0,
                    n_neighbors = 0L,
                    time_exclusion_radius = 0L,
                    auto_select = FALSE,
                    gp_phi_init = NULL,
                    gp_sigma2_init = 0.999,
                    gp_ve_init = 0.001,
                    forecast_horizon = 1L,
                    gp_scaling = c("global", "none"),
                    ...) {
  method <- match.arg(method)
  gp_scaling <- match.arg(gp_scaling)

  # --- Input validation ---------------------------------------------------
  if (!methods::is(data, "FIMSFrame")) {
    cli::cli_abort("{.arg data} must be a {.cls FIMSFrame} object.")
  }

  # --- Resolve embedding --------------------------------------------------
  embeddings <- get_edm_embeddings(data)
  if (length(embeddings) == 0L) {
    cli::cli_abort(c(
      "No delay embeddings found in {.arg data}.",
      "i" = "Use {.fn create_edm_embedding} to build one first."
    ))
  }

  if (is.null(embedding_name)) {
    embedding_name <- names(embeddings)[[1L]]
    cli::cli_inform(
      "Using first available embedding: {.val {embedding_name}}"
    )
  }

  if (!embedding_name %in% names(embeddings)) {
    cli::cli_abort(c(
      "Embedding {.val {embedding_name}} not found in {.arg data}.",
      "i" = "Available embeddings: {.val {names(embeddings)}}."
    ))
  }

  emb    <- embeddings[[embedding_name]]
  E_used   <- emb$E
  tau_used <- emb$tau
  forecast_horizon_used <- emb$forecast_horizon
  # Guard: multivariate embeddings require C++ construct_multivariate() support
  # which will be added in the next phase. Raise a clear, actionable error.
  if (isTRUE(emb$multivariate)) {
    cli::cli_abort(c(
      "Fitting EDM models on multivariate embeddings is not yet supported.",
      "i" = paste0(
        "{.val {embedding_name}} is a multivariate embedding ",
        "({emb$n_series} series \u00d7 E={emb$E})."
      ),
      "i" = "Use {.fn model_edm_matrix_multivariate} to access the embedding matrix for diagnostics.",
      "i" = "Full multivariate predictor support requires {.fn construct_multivariate} in the C++ layer (planned for the next phase)."
    ))
  }

  # --- Reconstruct Rcpp DelayEmbedding from the stored series -------------
  # Re-extract the original series so the Rcpp object holds live pointers.
  data_tbl <- get_data(data)
  val_col  <- if ("observed" %in% names(data_tbl)) "observed" else "value"

  series_data <- dplyr::filter(
    data_tbl,
    .data[["type"]]  == emb$series_type,
    .data[["fleet"]] == emb$series_name
  ) |>
    dplyr::arrange(.data[["timing"]]) |>
    dplyr::pull(.data[[val_col]])

  lib_de <- methods::new(DelayEmbedding)
  if (isTRUE(emb$drop_missing)) {
    lib_de$construct_drop_missing(
      as.numeric(series_data),
      as.integer(E_used),
      as.integer(tau_used),
      as.integer(forecast_horizon_used),
      -999.0
    )
  } else {
    lib_de$construct(
      as.numeric(series_data),
      as.integer(E_used),
      as.integer(tau_used),
      as.integer(forecast_horizon_used)
    )
  }

  n_lib <- lib_de$n_rows

  if (n_lib < 2L) {
    cli::cli_abort(c(
      "Library has fewer than 2 rows after constructing the delay embedding.",
      "i" = "Check that {.arg data} has enough observations for E={E_used}, tau={tau_used}."
    ))
  }

  # --- Dispatch to Rcpp predictor -----------------------------------------
  # In-library prediction: library == test (same DelayEmbedding id).
  lib_id <- lib_de$get_id()

  result <- switch(method,

    simplex = {
      k <- if (isTRUE(auto_select)) {
        # Use cross-validation to find optimal n_neighbors
        skill <- select_n_neighbors(data, embedding_name = embedding_name)
        best  <- skill$n_neighbors[skill$optimal]
        cli::cli_inform(
          "Auto-selected n_neighbors = {best} (rho = {round(skill$rho[skill$optimal], 3)})"
        )
        as.integer(best)
      } else if (as.integer(n_neighbors) == 0L) {
        as.integer(E_used + 1L)
      } else {
        as.integer(n_neighbors)
      }
      sp <- methods::new(SimplexProjection)
      sp$embedding_dimension <- as.integer(E_used)
      sp$n_neighbors         <- k
      sp$time_exclusion_radius <- as.integer(time_exclusion_radius)
      preds  <- sp$predict(lib_id, lib_id)
      params <- list(n_neighbors = k, auto_selected = isTRUE(auto_select))
      list(predictions = preds, parameters = params)
    },

    smap = {
      sm <- methods::new(SMapProjection)
      sm$embedding_dimension <- as.integer(E_used)
      sm$theta               <- as.numeric(theta)
      sm$kernel              <- "exponential"
      preds  <- sm$predict(lib_id, lib_id)
      params <- list(theta = as.numeric(theta), kernel = "exponential")
      list(predictions = preds, parameters = params)
    },

    gp = {
      scaling <- list(method = gp_scaling)
      if (gp_scaling == "global") {
        scaling <- edm_gp_scaling(
          series_data, E_used, tau_used, forecast_horizon_used,
          isTRUE(emb[["drop_missing"]])
        )
        if (isTRUE(emb[["drop_missing"]]) &&
          any(lib_de[["target_values"]]$get_values() == -999, na.rm = TRUE)) {
          cli::cli_abort(
            "GP scaling cannot fit an embedding with missing target values."
          )
        }
        scale_edm_gp_embedding(lib_de, scaling)
      }
      # Use user-supplied initial hyperparameters or fall back to defaults
      phi_init <- if (!is.null(gp_phi_init)) {
        as.numeric(gp_phi_init)
      } else {
        rep(0.1, E_used)
      }
      if (length(phi_init) != E_used) {
        cli::cli_abort(c(
          "{.arg gp_phi_init} must have length equal to E ({E_used}), ",
          "got length {length(phi_init)}."
        ))
      }
      gp <- methods::new(GPEdmProjection)
      gp$embedding_dimension <- as.integer(E_used)
      gp$phi                 <- phi_init
      gp$sigma2              <- as.numeric(gp_sigma2_init)
      gp$ve                  <- as.numeric(gp_ve_init)
      fitted <- gp$fit(lib_id)
      preds  <- gp$predict(lib_id, lib_id)
      if (gp_scaling == "global") {
        preds <- preds * scaling[["ysd"]] + scaling[["ymean"]]
      }
      params <- list(
        phi          = fitted$phi,
        sigma2       = fitted$sigma2,
        ve           = fitted$ve,
        phi_init     = phi_init,
        sigma2_init  = as.numeric(gp_sigma2_init),
        ve_init      = as.numeric(gp_ve_init),
        scaling      = scaling
      )
      list(predictions = preds, parameters = params)
    }
  )

  # --- Construct and return EDMFit ----------------------------------------
  methods::new(
    "EDMFit",
    method             = method,
    predictions        = as.numeric(result$predictions),
    embedding_name     = embedding_name,
    embedding_dimension = as.integer(E_used),
    time_lag           = as.integer(tau_used),
    forecast_horizon   = as.integer(forecast_horizon_used),
    n_library          = as.integer(n_lib),
    parameters         = result$parameters,
    version            = utils::packageVersion("FIMS")
  )
}

#' Generate forecasts from a fitted EDM model
#'
#' @description
#' Generates out-of-sample empirical forecasts from a fitted [EDMFit-class]
#' object returned by [fit_edm()]. For multi-step forecasting (`n_ahead > 1`),
#' each predicted value is iteratively appended to the series and used as the
#' query state for the next step.
#' GP fits with global scaling reuse the training scaling for the library and
#' query points, and forecasts are returned on the original response scale.
#'
#' @param fit An [EDMFit-class] object returned by [fit_edm()].
#' @param data The [FIMSFrame()] object that was passed to [fit_edm()].
#'   Required to reconstruct the time series for building forecast query points.
#' @param n_ahead Positive integer. Number of time steps to forecast ahead.
#'   Default is `1`.
#' @param time_exclusion_radius Exclude any points closer than or equal in time
#'   to the point in integer time. This is forward and backward in time.
#' @param ... Additional arguments (reserved for future use).
#'
#' @return A [tibble::tibble()] with columns:
#'   \describe{
#'     \item{step}{Integer forecast horizon (1 to `n_ahead`).}
#'     \item{time}{Forecast time index (last observed time + step).}
#'     \item{forecast}{Point forecast value.}
#'     \item{se}{Standard error. Currently `NA` for all methods; GP posterior
#'       variance will be added in a future release.}
#'   }
#'
#' @seealso [fit_edm()], [EDMFit-class]
#' @export
#' @examples
#' \dontrun{
#' data("data_big")
#' ff <- FIMSFrame(data_big)
#' ff <- create_edm_embedding(ff, series_type = "catch", series_name = "fleet1",
#'                            E = 3L, tau = 1L)
#' fit <- fit_edm(ff, method = "simplex")
#' forecasts <- edm_forecast(fit, ff, n_ahead = 5)
#' print(forecasts)
#' }
edm_forecast <- function(fit, 
                         data,
                         time_exclusion_radius = 0L, 
                         n_ahead = 1L, 
                         ...) {

  # --- Input validation ---------------------------------------------------
  if (!is.EDMFit(fit)) {
    cli::cli_abort(
      "{.arg fit} must be an {.cls EDMFit} object returned by {.fn fit_edm}."
    )
  }
  if (!methods::is(data, "FIMSFrame")) {
    cli::cli_abort("{.arg data} must be a {.cls FIMSFrame} object.")
  }
  n_ahead <- as.integer(n_ahead)
  if (n_ahead < 1L) {
    cli::cli_abort("{.arg n_ahead} must be a positive integer, got {n_ahead}.")
  }

  # --- Resolve embedding metadata -----------------------------------------
  embedding_name <- get_embedding_name(fit)
  embeddings     <- get_edm_embeddings(data)

  if (!embedding_name %in% names(embeddings)) {
    cli::cli_abort(c(
      "Embedding {.val {embedding_name}} not found in {.arg data}.",
      "i" = "Was {.arg data} the same {.cls FIMSFrame} passed to {.fn fit_edm}?"
    ))
  }

  emb      <- embeddings[[embedding_name]]
  E_used   <- fit@embedding_dimension
  tau_used <- fit@time_lag
  forecast_horizon_used <- fit@forecast_horizon
  method   <- get_method(fit)
  params   <- get_parameters(fit)

  # --- Re-extract the original time series --------------------------------
  series_tbl <- dplyr::filter(
    get_data(data),
    .data[["type"]]  == emb$series_type,
    .data[["fleet"]] == emb$series_name
  ) |>
    dplyr::arrange(.data[["timing"]])

  full_series <- if ("observed" %in% names(series_tbl)) series_tbl$observed else series_tbl$value
  last_time   <- max(series_tbl$timing)

  # --- Rebuild library DelayEmbedding -------------------------------------
  lib_de <- methods::new(DelayEmbedding)
  if (isTRUE(emb$drop_missing)) {
    lib_de$construct_drop_missing(
      as.numeric(full_series),
      as.integer(E_used),
      as.integer(tau_used),
      as.integer(forecast_horizon_used),
      -999.0
    )
  } else {
    lib_de$construct(
      as.numeric(full_series),
      as.integer(E_used),
      as.integer(tau_used),
      as.integer(forecast_horizon_used)
    )
  }
  lib_id <- lib_de$get_id()
  scaling <- params[["scaling"]]
  if (method == "gp" && !is.null(scaling) &&
    identical(scaling[["method"]], "global")) {
    scale_edm_gp_embedding(lib_de, scaling)
  }

  # Helper: predict one step ahead using the last row of test_de
  .predict_last <- function(test_series) {
    test_de <- methods::new(DelayEmbedding)
    test_de$construct(
      as.numeric(test_series),
      as.integer(E_used),
      as.integer(tau_used),
      as.integer(forecast_horizon_used)
    )
    if (test_de$n_rows == 0L) {
      cli::cli_abort(c(
        "Cannot build a test query from the extended series.",
        "i" = "Series length {length(test_series)} is too short for E={E_used}, tau={tau_used}."
      ))
    }
    test_id <- test_de$get_id()
    preds <- switch(method,
      simplex = {
        sp <- methods::new(SimplexProjection)
        sp$embedding_dimension <- as.integer(E_used)
        sp$n_neighbors         <- as.integer(params[["n_neighbors"]])
        sp$time_exclusion_radius <- as.integer(time_exclusion_radius)
        sp$predict(lib_id, test_id)
      },
      smap = {
        sm <- methods::new(SMapProjection)
        sm$embedding_dimension <- as.integer(E_used)
        sm$theta               <- as.numeric(params[["theta"]])
        sm$kernel              <- "exponential"
        sm$predict(lib_id, test_id)
      },
      gp = {
        if (!is.null(scaling) && identical(scaling[["method"]], "global")) {
          scale_edm_gp_embedding(test_de, scaling, scale_target = FALSE)
        }
        gp <- methods::new(GPEdmProjection)
        gp$embedding_dimension <- as.integer(E_used)
        gp$phi                 <- as.numeric(params[["phi"]])
        gp$sigma2              <- as.numeric(params[["sigma2"]])
        gp$ve                  <- as.numeric(params[["ve"]])
        predictions <- gp$predict(lib_id, test_id)
        if (!is.null(scaling) && identical(scaling[["method"]], "global")) {
          predictions <- predictions * scaling[["ysd"]] + scaling[["ymean"]]
        }
        predictions
      }
    )
    # Return the LAST prediction (the most recent query state)
    utils::tail(preds, 1L)
  }

  # --- Iterative multi-step forecasting -----------------------------------
  # Each step: take the last prediction, append it to the extended series,
  # rebuild the test embedding, and predict again.
  extended_series <- as.numeric(full_series)
  forecasts       <- numeric(n_ahead)

  for (h in seq_len(n_ahead)) {
    forecasts[h]    <- .predict_last(extended_series)
    extended_series <- c(extended_series, forecasts[h])
  }

  # --- Return tidy tibble -------------------------------------------------
  tibble::tibble(
    step     = seq_len(n_ahead),
    time     = last_time + seq_len(n_ahead),
    forecast = forecasts,
    se       = NA_real_
  )
}

# edm_skill --------------------------------------------------------------

#' Compute in-library prediction skill for a fitted EDM model
#'
#' @description
#' Computes standard prediction skill metrics by comparing the in-library
#' predictions stored in an [EDMFit-class] object against the corresponding
#' observed target values retrieved from the originating [FIMSFrame()].
#'
#' Three metrics are returned:
#' * **rho** — Pearson correlation between predictions and observations.
#' * **rmse** — Root-mean-square error.
#' * **mae** — Mean absolute error.
#'
#' @param fit An [EDMFit-class] object returned by [fit_edm()].
#' @param data The [FIMSFrame()] object that was passed to [fit_edm()]. Must
#'   contain the named embedding referenced by `fit`.
#'
#' @return A [tibble::tibble()] with one row and columns `rho`, `rmse`,
#'   `mae`, `n` (number of prediction-observation pairs used), `method`,
#'   and `embedding_name`.
#'
#' @seealso [fit_edm()], [edm_forecast()], [select_n_neighbors()]
#' @export
#' @examples
#' \dontrun{
#' data("data_big")
#' ff  <- FIMSFrame(data_big)
#' ff  <- create_edm_embedding(ff, series_type = "catch",
#'                              series_name = "fleet1", E = 3L, tau = 1L)
#' fit <- fit_edm(ff, method = "simplex")
#' edm_skill(fit, ff)
#' }
edm_skill <- function(fit, data) {

  # --- Input validation ---------------------------------------------------
  if (!is.EDMFit(fit)) {
    cli::cli_abort(
      "{.arg fit} must be an {.cls EDMFit} object returned by {.fn fit_edm}."
    )
  }
  if (!methods::is(data, "FIMSFrame")) {
    cli::cli_abort("{.arg data} must be a {.cls FIMSFrame} object.")
  }

  # --- Retrieve target values from the stored embedding -------------------
  embedding_name <- get_embedding_name(fit)
  embeddings     <- get_edm_embeddings(data)

  if (!embedding_name %in% names(embeddings)) {
    cli::cli_abort(c(
      "Embedding {.val {embedding_name}} not found in {.arg data}.",
      "i" = "Was {.arg data} the same {.cls FIMSFrame} passed to {.fn fit_edm}?"
    ))
  }

  emb         <- embeddings[[embedding_name]]
  target_vals <- as.numeric(emb$target_values)
  predictions <- as.numeric(get_predictions(fit))

  n <- length(predictions)
  if (n != length(target_vals)) {
    cli::cli_abort(c(
      "Length mismatch: {n} predictions vs {length(target_vals)} target values.",
      "i" = "Was {.arg data} modified after {.fn fit_edm} was called?"
    ))
  }

  # --- Compute metrics ----------------------------------------------------
  rho  <- stats::cor(predictions, target_vals, use = "complete.obs")
  rmse <- sqrt(mean((predictions - target_vals)^2, na.rm = TRUE))
  mae  <- mean(abs(predictions - target_vals), na.rm = TRUE)

  tibble::tibble(
    rho            = rho,
    rmse           = rmse,
    mae            = mae,
    n              = n,
    method         = get_method(fit),
    embedding_name = embedding_name
  )
}

# autoplot.EDMFit --------------------------------------------------------

#' Create a ggplot2 diagnostic plot for a fitted EDM model
#'
#' @description
#' Produces a two-panel ggplot2 diagnostic for an [EDMFit-class] object:
#'
#' * **Left panel**: time-series overlay of in-library predictions
#'   (dashed) against observed target values (solid).
#' * **Right panel**: scatter plot of predicted vs observed values with a
#'   1:1 reference line and a linear fit. The Pearson correlation ρ is
#'   annotated in the panel title.
#'
#' @param object An [EDMFit-class] object returned by [fit_edm()].
#' @param data The [FIMSFrame()] object used to fit the model. Must contain
#'   the embedding referenced by `object`.
#' @param ... Additional arguments passed to [ggplot2::theme()].
#'
#' @return A `ggplot` object (patchwork layout with two panels). The plot
#'   can be further modified with ggplot2 functions.
#'
#' @seealso [fit_edm()], [edm_skill()]
#' @importFrom ggplot2 autoplot
#' @method autoplot EDMFit
#' @export
#' @examples
#' \dontrun{
#' data("data_big")
#' ff  <- FIMSFrame(data_big)
#' ff  <- create_edm_embedding(ff, "catch", "fleet1", E = 3L, tau = 1L)
#' fit <- fit_edm(ff, method = "simplex")
#' autoplot(fit, ff)
#' }
autoplot.EDMFit <- function(object, data, ...) {

  if (!is.EDMFit(object)) {
    cli::cli_abort(
      "{.arg object} must be an {.cls EDMFit} returned by {.fn fit_edm}."
    )
  }
  if (!methods::is(data, "FIMSFrame")) {
    cli::cli_abort("{.arg data} must be a {.cls FIMSFrame} object.")
  }

  # Retrieve target values and predictions
  embedding_name <- get_embedding_name(object)
  embeddings     <- get_edm_embeddings(data)

  if (!embedding_name %in% names(embeddings)) {
    cli::cli_abort(c(
      "Embedding {.val {embedding_name}} not found in {.arg data}.",
      "i" = "Was {.arg data} the same {.cls FIMSFrame} passed to {.fn fit_edm}?"
    ))
  }

  emb         <- embeddings[[embedding_name]]
  target_vals <- as.numeric(emb$target_values)
  preds       <- as.numeric(get_predictions(object))
  n_pts       <- length(preds)
  method_lbl  <- toupper(get_method(object))
  rho_val     <- round(stats::cor(preds, target_vals, use = "complete.obs"), 3)

  # Build a tidy data frame for plotting
  plot_df <- data.frame(
    index    = seq_len(n_pts),
    observed = target_vals,
    predicted = preds
  )

  # Panel 1: time-series overlay
  p1 <- ggplot2::ggplot(plot_df, ggplot2::aes(x = .data[["index"]])) +
    ggplot2::geom_line(
      ggplot2::aes(y = .data[["observed"]], colour = "Observed"),
      linewidth = 0.9
    ) +
    ggplot2::geom_line(
      ggplot2::aes(y = .data[["predicted"]], colour = "Predicted"),
      linetype = "dashed", linewidth = 0.9
    ) +
    ggplot2::scale_colour_manual(
      name   = NULL,
      values = c(Observed = "grey30", Predicted = "steelblue")
    ) +
    ggplot2::labs(
      title = paste0(method_lbl, " \u2014 in-library predictions vs observations"),
      x     = "Library index",
      y     = "Value"
    ) +
    ggplot2::theme_minimal() +
    ggplot2::theme(legend.position = "top", ...)

  # Panel 2: predicted vs observed scatter
  lims <- range(c(target_vals, preds), na.rm = TRUE)
  p2 <- ggplot2::ggplot(plot_df,
                        ggplot2::aes(x = .data[["observed"]],
                                     y = .data[["predicted"]])) +
    ggplot2::geom_abline(slope = 1, intercept = 0,
                         colour = "grey60", linetype = "dashed") +
    ggplot2::geom_point(colour = "steelblue", alpha = 0.7, size = 2) +
    ggplot2::geom_smooth(method = "lm", formula = y ~ x,
                         se = FALSE, colour = "firebrick",
                         linewidth = 0.8) +
    ggplot2::coord_fixed(xlim = lims, ylim = lims) +
    ggplot2::labs(
      title = paste0("Predicted vs observed  (\u03c1 = ", rho_val, ")"),
      x     = "Observed",
      y     = "Predicted"
    ) +
    ggplot2::theme_minimal() +
    ggplot2::theme(...)

  # Combine with patchwork if available, else print side-by-side message
  if (requireNamespace("patchwork", quietly = TRUE)) {
    p1 + p2
  } else {
    cli::cli_inform(c(
      "i" = "Install {.pkg patchwork} for a combined two-panel layout.",
      "i" = "Returning the time-series panel. Access scatter via {.code attr(p, 'scatter')}."
    ))
    attr(p1, "scatter") <- p2
    p1
  }
}

# edm_compare ------------------------------------------------------------

#' Fit and compare multiple EDM methods on the same embedding
#'
#' @description
#' Convenience wrapper that fits Simplex Projection, S-Map, and/or GP-EDM on
#' a shared delay embedding and returns a ranked comparison of in-library
#' prediction skill. Under the hood it calls [fit_edm()] and [edm_skill()]
#' for each requested method and binds the results into a single tibble,
#' sorted by descending Pearson correlation.
#'
#' @param data A [FIMSFrame()] object containing at least one delay embedding
#'   built with [create_edm_embedding()].
#' @param embedding_name A single string naming the embedding to use. If
#'   `NULL` (default), the first embedding in `data` is used.
#' @param methods Character vector of methods to compare. Any subset of
#'   `c("simplex", "smap", "gp")`. Default is all three.
#' @param simplex_args Named list of additional arguments forwarded to
#'   [fit_edm()] when `method = "simplex"`. Common options:
#'   `auto_select`, `n_neighbors`.
#' @param smap_args Named list of additional arguments forwarded to
#'   [fit_edm()] when `method = "smap"`. Common options: `theta`.
#' @param gp_args Named list of additional arguments forwarded to
#'   [fit_edm()] when `method = "gp"`. Common options: `gp_sigma2_init`,
#'   `gp_ve_init`, `gp_phi_init`.
#'
#' @return A [tibble::tibble()] with one row per method and columns:
#'   \describe{
#'     \item{method}{EDM algorithm name.}
#'     \item{rho}{Pearson correlation between in-library predictions and
#'       target values.}
#'     \item{rmse}{Root-mean-square error.}
#'     \item{mae}{Mean absolute error.}
#'     \item{n}{Number of library points.}
#'     \item{best}{Logical. `TRUE` for the method with the highest `rho`.}
#'     \item{embedding_name}{The embedding used.}
#'   }
#'   Rows are sorted by `rho` descending.
#'
#' @seealso [fit_edm()], [edm_skill()], [select_embedding_dimension()],
#'   [select_n_neighbors()]
#' @export
#' @examples
#' \dontrun{
#' data("data_big")
#' ff <- FIMSFrame(data_big)
#' ff <- create_edm_embedding(ff, series_type = "catch",
#'                            series_name = "fleet1", E = 3L, tau = 1L)
#'
#' edm_compare(ff)
#' edm_compare(ff, methods = c("simplex", "smap"),
#'             simplex_args = list(auto_select = TRUE),
#'             smap_args    = list(theta = 2.0))
#' }
edm_compare <- function(data,
                        embedding_name = NULL,
                        methods        = c("simplex", "smap", "gp"),
                        simplex_args   = list(),
                        smap_args      = list(),
                        gp_args        = list()) {

  # --- Input validation ---------------------------------------------------
  if (!methods::is(data, "FIMSFrame")) {
    cli::cli_abort("{.arg data} must be a {.cls FIMSFrame} object.")
  }

  valid_methods <- c("simplex", "smap", "gp")
  bad <- setdiff(methods, valid_methods)
  if (length(bad) > 0L) {
    cli::cli_abort(c(
      "Unknown method{?s}: {.val {bad}}.",
      "i" = "Valid methods: {.val {valid_methods}}."
    ))
  }
  if (length(methods) == 0L) {
    cli::cli_abort("{.arg methods} must contain at least one method.")
  }

  embeddings <- get_edm_embeddings(data)
  if (length(embeddings) == 0L) {
    cli::cli_abort(c(
      "No delay embeddings found in {.arg data}.",
      "i" = "Use {.fn create_edm_embedding} to build one first."
    ))
  }

  if (is.null(embedding_name)) {
    # Prefer the first univariate embedding
    uni_names <- Filter(
      function(nm) !isTRUE(embeddings[[nm]][["multivariate"]]),
      names(embeddings)
    )
    if (length(uni_names) == 0L) {
      cli::cli_abort(c(
        "No univariate embeddings found in {.arg data}.",
        "i" = "{.fn edm_compare} requires a univariate embedding from {.fn create_edm_embedding}."
      ))
    }
    embedding_name <- uni_names[[1L]]
  }

  if (!embedding_name %in% names(embeddings)) {
    cli::cli_abort(c(
      "Embedding {.val {embedding_name}} not found in {.arg data}.",
      "i" = "Available embeddings: {.val {names(embeddings)}}."
    ))
  }

  # --- Fit each method and collect skill ----------------------------------
  args_map <- list(simplex = simplex_args, smap = smap_args, gp = gp_args)

  skill_rows <- lapply(methods, function(m) {
    extra <- args_map[[m]]
    fit_call <- c(
      list(data = data, method = m, embedding_name = embedding_name),
      extra
    )
    fit <- tryCatch(
      do.call(fit_edm, fit_call),
      error = function(e) {
        cli::cli_warn(c(
          "Skipping method {.val {m}}: fit failed.",
          "i" = conditionMessage(e)
        ))
        return(NULL)
      }
    )
    if (is.null(fit)) return(NULL)
    edm_skill(fit, data)
  })

  # Drop any NULL rows (failed methods)
  skill_rows <- Filter(Negate(is.null), skill_rows)

  if (length(skill_rows) == 0L) {
    cli::cli_abort("All methods failed. Check your embedding and method arguments.")
  }

  result <- dplyr::bind_rows(skill_rows)

  # Flag the best method and sort
  result <- dplyr::mutate(
    result,
    best = .data[["rho"]] == max(.data[["rho"]], na.rm = TRUE)
  ) |>
    dplyr::arrange(dplyr::desc(.data[["rho"]]))

  result
}
