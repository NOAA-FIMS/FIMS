# Use load.R/rtmb_load() or source the kernels, modules.R and engine.R first.
assessment_config <- function(context, biology, natural_mortality, steepness,
                              effort, a50, selectivity_slope,
                              survey_fraction = .5, survey = NULL) {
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
    ), survey = survey
  )
  list(
    model = model,
    context = context, biology = biology, natural_mortality = natural_mortality,
    steepness = steepness, effort = effort, survey_fraction = survey_fraction,
    selectivity = fleet_selectivity_logistic(context$ages, a50, selectivity_slope),
    survey = survey
  )
}

assessment_predict <- function(config, r0, f_scale, q) {
  model <- config$model
  model$context <- config$context
  model$survey <- config$survey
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
  if (is.null(model$survey)) {
    parameters$fleet$q <- q
  } else {
    parameters$survey <- model$survey$parameters
    parameters$survey$q <- q
  }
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
  # Selection is age-based in this adapter, so the fleet's length distribution
  # within each age is unchanged by selection. Use fleet-time, not spawning-time,
  # biology, and distribute numbers rather than biomass across the length bins.
  catch_lengths <- catch_numbers %*% prediction$products$stock$fleet$probability_length
  dimnames(catch_lengths) <- list(
    year = as.character(model$years), length = as.character(config$context$length_centers)
  )
  list(
    catch = prediction$catch_weight, index = prediction$index,
    spawning = prediction$spawning, recruits = prediction$recruitment,
    numbers = numbers, catch_numbers_at_age = catch_numbers,
    catch_numbers_at_length = catch_lengths,
    length_centers = config$context$length_centers, length_cuts = config$context$length_cuts,
    final_numbers = unname(prediction$next_numbers[, 1]),
    equilibrium = prediction$equilibrium$groups$stock
  )
}

assessment_composition_data <- function(config, counts, n_bins, axis) {
  years <- integer(0)
  positive <- list()
  log_coefficient <- numeric(0)
  label <- paste0("catch_", axis, "_counts")
  if (!is.null(counts)) {
    if (!is.matrix(counts) || !is.numeric(counts) ||
      !identical(dim(counts), c(length(config$effort), n_bins))) {
      stop(label, " must be a year-by-", axis, " numeric matrix")
    }
    missing <- rowSums(is.na(counts))
    if (any(missing != 0 & missing != ncol(counts))) {
      stop(label, " rows must be entirely observed or entirely NA")
    }
    years <- which(missing == 0)
    observed <- counts[years, , drop = FALSE]
    if (any(!is.finite(observed)) || any(observed < 0) ||
      any(observed != floor(observed)) || any(!is.finite(rowSums(observed))) ||
      any(rowSums(observed) <= 0)) {
      stop(label, " must contain nonnegative integer counts with positive row totals")
    }
    if (any(config$effort[years] == 0)) {
      stop("zero-effort years must have missing catch ", axis, " compositions")
    }
    if (length(years) && sum(config$selectivity) <= 0) {
      stop("catch ", axis, " compositions require positive fleet vulnerability")
    }
    positive <- lapply(years, function(y) which(counts[y, ] > 0))
    log_coefficient <- unname(lgamma(rowSums(observed) + 1) - rowSums(lgamma(observed + 1)))
  }
  list(years = years, positive = positive, log_coefficient = log_coefficient)
}

assessment_data <- function(config, catch, index, catch_log_sd, index_log_sd,
                            catch_age_counts = NULL, catch_length_counts = NULL) {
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
  age <- assessment_composition_data(config, catch_age_counts, length(config$context$ages), "age")
  length_data <- assessment_composition_data(config, catch_length_counts,
    length(config$context$length_centers), "length")
  if (all(is.na(catch)) && all(is.na(index)) && !length(age$years) && !length(length_data$years)) {
    stop("at least one observation is required")
  }
  list(
    catch = catch, index = index, catch_log_sd = catch_log_sd,
    index_log_sd = index_log_sd,
    catch_years = which(!is.na(catch)), index_years = which(!is.na(index)),
    catch_age_counts = catch_age_counts, catch_age_years = age$years,
    catch_age_positive = age$positive, catch_age_log_coefficient = age$log_coefficient,
    catch_length_counts = catch_length_counts, catch_length_years = length_data$years,
    catch_length_positive = length_data$positive, catch_length_log_coefficient = length_data$log_coefficient
  )
}

assessment_composition_nll <- function(predicted, counts, years, positive, log_coefficient) {
  nll <- 0
  for (i in seq_along(years)) {
    year <- years[i]
    bins <- positive[[i]]
    caught <- predicted[year, ]
    # Fixed positive-count masks avoid 0 * log(0) without probability floors.
    nll <- nll - log_coefficient[i] -
      sum(counts[year, bins] * (log(caught[bins]) - log(sum(caught))))
  }
  nll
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
    nll + assessment_composition_nll(prediction$catch_numbers_at_age,
      data$catch_age_counts, data$catch_age_years,
      data$catch_age_positive, data$catch_age_log_coefficient) +
      assessment_composition_nll(prediction$catch_numbers_at_length,
        data$catch_length_counts, data$catch_length_years,
        data$catch_length_positive, data$catch_length_log_coefficient)
  }
}
