#' One-step-ahead (OSA) residuals of index and catch data
#'
#' Not exported. Its public name and output are to be decided in
#' NOAA-FIMS/FIMS issue #546.
#'
#' The model marks the index and catch observations with RTMB::OBS()
#' (osa_observations()). RTMB::oneStepPredict() gives each one's residual
#' given the observations before it in the marked vector, which runs data set
#' by data set, then by year. Lognormal data are marked on the log scale. In
#' a model with no random effects, the residual of a lognormal observation is
#' (log(observed) - log_expected) / sd. With random effects, use an optimized
#' fit: far from the optimum, the fullGaussian and oneStepGaussian methods can
#' give very different residuals.
#'
#' The function takes no `subset` or `conditional`, because the table has 1
#' row per marked observation. Call RTMB::oneStepPredict() on get_obj(fit)
#' for those.
#'
#' @param fit A FIMSFit from fit_fims().
#' @param method Passed to RTMB::oneStepPredict(). "fullGaussian" assumes the
#'   data and random effects are jointly normal. With no random effects, that
#'   holds exactly for data that are normal on the marked scale.
#' @return A tibble with 1 row per marked observation: fleet, 1 column per
#'   axis in a model with a partition, type, disposition when the data have
#'   that column, year, observed (on the natural scale) and residual.
#' @noRd
osa_residuals <- function(fit, method = "fullGaussian") {
  model_data <- get_input(fit)[["model_data"]]
  likelihoods <- model_data[["likelihoods"]]
  osa <- osa_observations(likelihoods)
  if (length(osa[["values"]]) == 0) {
    # The densities whose observations can be marked (their `osa` function).
    osa_families <- names(Filter(
      function(entry) !is.null(entry[["osa"]]), data_families()
    ))
    cli::cli_abort(c(
      "x" = "{.arg fit} has no index or catch data with a
      {.or {.code {osa_families}}} uncertainty, so there are no OSA
      residuals.",
      "i" = "Check the families in the data given to {.fn FIMSFrame} with
      {.code dplyr::distinct(data, fleet, type, uncertainty)}."
    ))
  }
  obj <- get_obj(fit)
  # get_obj() records a fit read from a file again with the current model,
  # which marks the observations. An obj that fit_fims() did not make may
  # have none, and RTMB's own error for that does not say so.
  if (!utils::hasName(obj[["env"]][["obs"]], "osa_observed")) {
    cli::cli_abort(c(
      "x" = "{.arg fit} has no observations marked for OSA residuals.",
      "i" = "{.fn fit_fims} marks the index and catch observations. A model
      made another way may not.",
      "i" = "Refit the model with {.fn fit_fims}."
    ))
  }
  # The table's fleet, year and observed columns come from the fit's input,
  # and the residuals from the model's marked observations. An input edited
  # after the fit would pair them with other observations.
  marked_values <- as.numeric(obj[["env"]][["obs"]][["osa_observed"]])
  if (!isTRUE(all.equal(marked_values, osa[["values"]]))) {
    cli::cli_abort(c(
      "x" = "The fit's input has other index or catch observations than the
      model that made the fit.",
      "i" = "The input may have been edited after the fit was made. Refit
      the model."
    ))
  }
  # With axes, 1 fleet can have several index or catch data sets, such as an
  # index by sex. Each data set's levels tell its rows apart, as in
  # get_estimates().
  components <- if (utils::hasName(model_data, "schedule")) {
    model_data[["schedule"]][["components"]]
  }
  # Index and catch observations have 1 value per model year.
  observation_rows <- lapply(seq_along(likelihoods), function(i) {
    if (is.null(osa[["positions"]][[i]])) {
      return(NULL)
    }
    component <- likelihoods[[i]]
    is_observed <- !is.na(component[["observed"]])
    n_observed <- sum(is_observed)
    axis_levels <- if (!is.null(components)) {
      key <- components[[names(likelihoods)[i]]][["key"]]
      key[rep(1, n_observed), , drop = FALSE]
    }
    # The type and disposition of its rows, such as "catch" and "retained",
    # not its data set type, "catch_retained" (data_set_type()).
    data_set <- dplyr::select(
      component[["rows"]][rep(1, n_observed), ],
      dplyr::any_of(c("type", "disposition"))
    )
    dplyr::bind_cols(
      tibble::tibble(fleet = component[["fleet"]], .rows = n_observed),
      axis_levels,
      data_set,
      tibble::tibble(
        year = model_data[["start_year"]] + which(is_observed) - 1L,
        observed = component[["observed"]][is_observed]
      )
    )
  })
  # oneStepPredict() tapes the model again. As in fit_fims(), atomic matrix
  # products keep that tape small.
  user_tape_config <- RTMB::TapeConfig()
  on.exit(RTMB::TapeConfig(user_tape_config), add = TRUE)
  RTMB::TapeConfig(atomic = "enable")
  # The marked data are continuous. Saying so keeps oneStepPredict() from
  # stopping with an error when values repeat, such as 2 equal catches.
  prediction <- RTMB::oneStepPredict(
    obj,
    method = method, discrete = FALSE, trace = FALSE
  )
  dplyr::bind_rows(observation_rows) |>
    dplyr::mutate(residual = prediction[["residual"]])
}
