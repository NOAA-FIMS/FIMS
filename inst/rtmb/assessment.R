# Use load.R/rtmb_load() or source the kernels, modules.R and engine.R first.
assessment_config <- function(context, biology, natural_mortality, steepness,
                              effort, a50, selectivity_slope,
                              survey_fraction = .5) {
  biology_validate_parameters(context, biology)
  population_validate(context, natural_mortality, 1, steepness)
  if (any(natural_mortality <= 0)) stop("assessment requires strictly positive M")
  if (!is.numeric(effort) || !length(effort) || any(!is.finite(effort)) ||
    any(effort < 0)) {
    stop("effort must be finite and nonnegative")
  }
  if (length(a50) != 1L || !is.finite(a50) ||
    length(selectivity_slope) != 1L || !is.finite(selectivity_slope) ||
    selectivity_slope <= 0) {
    stop("invalid selectivity parameters")
  }
  if (length(survey_fraction) != 1L || !is.finite(survey_fraction) ||
    survey_fraction < 0 || survey_fraction > 1) {
    stop("invalid survey_fraction")
  }
  if (context$ages[1] != 0) stop("assessment currently requires age-zero recruitment")
  model <- rtmb_population_model(
    context, seq_along(effort),
    list(stock = rtmb_group(rtmb_biology_vb(biology), natural_mortality)),
    rtmb_recruitment_bh(1, steepness, c(stock = 1)),
    rtmb_fleet(rtmb_selectivity("age_supplied",
      values =
        fleet_selectivity_logistic(context$ages, a50, selectivity_slope)
    ), effort),
    rtmb_timing(
      "previous_year", context$spawning_fraction,
      context$spawning_fraction, survey_fraction
    )
  )
  list(
    model = model,
    context = context, biology = biology, natural_mortality = natural_mortality,
    steepness = steepness, effort = effort, survey_fraction = survey_fraction,
    selectivity = fleet_selectivity_logistic(context$ages, a50, selectivity_slope)
  )
}

assessment_predict <- function(config, r0, f_scale, q) {
  model <- config$model
  model$context <- config$context
  model$years <- seq_along(config$effort)
  model$timing <- rtmb_timing(
    "previous_year", config$context$spawning_fraction,
    config$context$spawning_fraction, config$survey_fraction
  )
  parameters <- model$parameters
  parameters$biology$stock <- config$biology
  parameters$mortality$stock <- config$natural_mortality
  parameters$recruitment$r0 <- r0
  parameters$recruitment$steepness <- config$steepness
  parameters$fleet$values <- f_scale * config$effort
  parameters$fleet$q <- q
  parameters$fleet$selectivity$values <- config$selectivity
  prediction <- rtmb_population(model, parameters)
  numbers <- prediction$numbers_begin[, , 1, drop = FALSE]
  dim(numbers) <- c(length(config$effort), length(config$context$ages))
  dimnames(numbers) <- NULL
  catch_numbers <- prediction$catch_numbers_at_age[, , 1, drop = FALSE]
  dim(catch_numbers) <- c(length(config$effort), length(config$context$ages))
  dimnames(catch_numbers) <- list(
    year = as.character(model$years), age = as.character(config$context$ages)
  )
  list(
    catch = prediction$catch_weight, index = prediction$index,
    spawning = prediction$spawning, recruits = prediction$recruitment,
    numbers = numbers, catch_numbers_at_age = catch_numbers,
    final_numbers = unname(prediction$next_numbers[, 1]),
    equilibrium = prediction$equilibrium$groups$stock
  )
}

assessment_data <- function(config, catch, index, catch_log_sd, index_log_sd,
                            catch_age_counts = NULL) {
  n_year <- length(config$effort)
  validate <- function(values, sd, name) {
    if (!is.numeric(values) || length(values) != n_year ||
      any(!is.na(values) & (!is.finite(values) | values <= 0))) {
      stop(name, " observations must be positive finite values or NA, one per year")
    }
    if (!is.numeric(sd) || length(sd) != 1L || !is.finite(sd) || sd <= 0) {
      stop(name, " log SD must be a positive scalar")
    }
  }
  validate(catch, catch_log_sd, "catch")
  validate(index, index_log_sd, "index")
  if (any(config$effort == 0 & !is.na(catch))) {
    stop("zero-effort years must have missing catch observations")
  }
  age_years <- integer(0)
  age_positive <- list()
  age_log_coefficient <- numeric(0)
  if (!is.null(catch_age_counts)) {
    if (!is.matrix(catch_age_counts) || !is.numeric(catch_age_counts) ||
      !identical(dim(catch_age_counts), c(n_year, length(config$context$ages)))) {
      stop("catch_age_counts must be a year-by-age numeric matrix")
    }
    missing <- is.na(catch_age_counts)
    if (any(rowSums(missing) != 0 & rowSums(missing) != ncol(catch_age_counts))) {
      stop("catch_age_counts rows must be entirely observed or entirely NA")
    }
    age_years <- which(rowSums(missing) == 0)
    observed <- catch_age_counts[age_years, , drop = FALSE]
    if (any(!is.finite(observed)) || any(observed < 0) ||
      any(observed != floor(observed)) || any(!is.finite(rowSums(observed))) ||
      any(rowSums(observed) <= 0)) {
      stop("catch_age_counts must contain nonnegative integer counts with positive row totals")
    }
    if (any(config$effort[age_years] == 0)) {
      stop("zero-effort years must have missing catch age compositions")
    }
    if (length(age_years) && sum(config$selectivity) <= 0) {
      stop("catch age compositions require positive fleet vulnerability")
    }
    age_positive <- lapply(age_years, function(y) which(catch_age_counts[y, ] > 0))
    age_log_coefficient <- unname(lgamma(rowSums(observed) + 1) - rowSums(lgamma(observed + 1)))
  }
  if (all(is.na(catch)) && all(is.na(index)) && !length(age_years)) {
    stop("at least one observation is required")
  }
  list(
    catch = catch, index = index, catch_log_sd = catch_log_sd,
    index_log_sd = index_log_sd,
    catch_years = which(!is.na(catch)), index_years = which(!is.na(index)),
    catch_age_counts = catch_age_counts, catch_age_years = age_years,
    catch_age_positive = age_positive, catch_age_log_coefficient = age_log_coefficient
  )
}

assessment_objective <- function(config, data) {
  # Closure captures fixed configuration and observation masks outside taping.
  function(par) {
    prediction <- assessment_predict(
      config, exp(par$log_r0),
      exp(par$log_f_scale), exp(par$log_q)
    )
    cy <- data$catch_years
    iy <- data$index_years
    # Predictions are arithmetic means; apply the lognormal mean correction.
    nll <- -sum(RTMB::dlnorm(data$catch[cy],
      log(prediction$catch[cy]) - data$catch_log_sd^2 / 2,
      data$catch_log_sd,
      log = TRUE
    )) -
      sum(RTMB::dlnorm(data$index[iy],
        log(prediction$index[iy]) - data$index_log_sd^2 / 2,
        data$index_log_sd,
        log = TRUE
      ))
    for (i in seq_along(data$catch_age_years)) {
      year <- data$catch_age_years[i]
      ages <- data$catch_age_positive[[i]]
      caught <- prediction$catch_numbers_at_age[year, ]
      # Fixed positive-count masks avoid 0 * log(0) without flooring probabilities.
      # Sampled fish are weighted by catch numbers, never by biomass.
      nll <- nll - data$catch_age_log_coefficient[i] -
        sum(data$catch_age_counts[year, ages] * (log(caught[ages]) - log(sum(caught))))
    }
    nll
  }
}
