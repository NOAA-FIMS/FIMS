# Experimental sourceable module API. Constructors define structure; numeric
# validation runs before taping, and parameters are passed separately at runtime.
rtmb_biology_vb <- function(parameters, reproductive = TRUE, first_mature_age = NULL) {
  list(
    type = "vb_length", parameters = parameters, reproductive = reproductive,
    first_mature_age = first_mature_age
  )
}

rtmb_biology_empirical <- function(weight, maturity, fecundity_per_weight = 1,
                                   reproductive = TRUE, first_mature_age = NULL) {
  list(
    type = "empirical_age", parameters = list(
      weight = weight, maturity = maturity,
      fecundity_per_weight = fecundity_per_weight
    ), reproductive = reproductive,
    first_mature_age = first_mature_age
  )
}

rtmb_group <- function(biology, mortality) list(biology = biology, mortality = mortality)

# One nonlethal biomass survey, with biology and survival at its observation time.
rtmb_survey <- function(selectivity, q = 1, fraction = .5) {
  list(selectivity = selectivity, fraction = fraction,
    parameters = list(q = q, selectivity = selectivity$parameters))
}

rtmb_recruitment_bh <- function(r0, steepness, fractions, sigma_r = 0,
                                deviations = 0, bias_adjustment = 0, spawning_offset = 0) {
  list(type = "beverton_holt", parameters = list(
    r0 = r0, steepness = steepness,
    fractions = fractions, sigma_r = sigma_r, deviations = deviations,
    bias_adjustment = bias_adjustment, spawning_offset = spawning_offset
  ))
}

rtmb_selectivity <- function(type = c("age_logistic", "length_logistic", "age_supplied"),
                             location = NULL, slope = NULL, values = NULL) {
  type <- match.arg(type)
  list(type = type, parameters = if (type == "age_supplied") {
    list(values = values)
  } else {
    list(location = location, slope = slope)
  })
}

rtmb_fleet <- function(selectivity, values, mode = c("prescribed_f", "bounded_root", "ss_hybrid"),
                       q = 1, max_f = 2.95, iterations = NULL) {
  mode <- match.arg(mode)
  if (is.null(iterations)) iterations <- if (mode == "ss_hybrid") 4L else 40L
  list(
    mode = mode, selectivity = selectivity, max_f = max_f, iterations = iterations,
    parameters = list(values = values, q = q, selectivity = selectivity$parameters)
  )
}

rtmb_timing <- function(recruitment = c("previous_year", "same_year"),
                        spawning_fraction = .5, fleet_biology_fraction = .5,
                        survey_fraction = .5) {
  list(
    recruitment = match.arg(recruitment), spawning_fraction = spawning_fraction,
    fleet_biology_fraction = fleet_biology_fraction, survey_fraction = survey_fraction
  )
}

rtmb_expand <- function(value, size, label) {
  if (length(value) == 1L) {
    return(rep(value, size))
  }
  if (length(value) != size) stop(label, " must be scalar or length ", size)
  value
}

rtmb_population_model <- function(context, years, groups, recruitment, fleet,
                                  timing = rtmb_timing(), units = list(
                                    length = "cm", weight = "kg", abundance = "fish",
                                    reproductive_output = "eggs"
                                  ), validate = TRUE, survey = NULL) {
  parameters <- list(
    biology = lapply(groups, function(g) g$biology$parameters),
    mortality = lapply(groups, `[[`, "mortality"),
    recruitment = recruitment$parameters, fleet = fleet$parameters
  )
  if (!is.null(survey)) parameters$survey <- survey$parameters
  model <- structure(list(
    context = context, years = years, groups = groups,
    recruitment = recruitment, fleet = fleet, timing = timing,
    units = units, parameters = parameters, survey = survey
  ), class = "rtmb_population_model")
  if (validate) rtmb_validate_model(model)
  model
}

rtmb_numeric <- function(x, label, lower = -Inf, upper = Inf, scalar = FALSE) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) || (scalar && length(x) != 1L) ||
    any(!is.finite(x)) || any(x < lower | x > upper)) {
    stop("Invalid ", label)
  }
  invisible(TRUE)
}

rtmb_validate_model <- function(model, parameters = model$parameters) {
  if (!inherits(model, "rtmb_population_model")) stop("Expected an rtmb_population_model")
  context <- model$context
  # Validate the shared age/grid context, preserving optional CDF configuration.
  rtmb_numeric(context$ages, "ages", 0)
  if (is.unsorted(context$ages, strictly = TRUE) ||
    any(abs(diff(context$ages) - 1) > 1e-10)) {
    stop("ages must be consecutive annual classes")
  }
  rtmb_numeric(model$years, "years")
  if (is.unsorted(model$years, strictly = TRUE) || any(diff(model$years) != 1)) {
    stop("years must be consecutive annual values")
  }
  names_group <- names(model$groups)
  if (!length(model$groups) || is.null(names_group) || anyNA(names_group) ||
    any(!nzchar(names_group)) || anyDuplicated(names_group)) {
    stop("groups need unique nonempty names")
  }
  if (!identical(names(parameters$biology), names_group) ||
    !identical(names(parameters$mortality), names_group)) {
    stop("parameter group names/order differ")
  }
  if (!identical(names(parameters$recruitment$fractions), names_group)) {
    stop("recruitment fractions must name groups in model order")
  }
  timing <- model$timing
  if (!timing$recruitment %in% c("same_year", "previous_year")) stop("Unknown recruitment timing")
  for (name in c("spawning_fraction", "fleet_biology_fraction", "survey_fraction")) {
    rtmb_numeric(timing[[name]], name, 0, 1, scalar = TRUE)
  }
  if (timing$recruitment == "same_year" &&
    (timing$spawning_fraction != 0 || context$ages[1] != 0)) {
    stop("same_year recruitment requires age zero and start-of-year spawning")
  }
  if (!is.null(context$normal_cdf) && !is.function(context$normal_cdf)) stop("normal_cdf must be a function")
  if (length(context$length_centers) != length(context$length_cuts) + 1L ||
    any(!is.finite(context$length_centers)) || any(context$length_centers <= 0) ||
    is.unsorted(context$length_centers, strictly = TRUE) ||
    any(!is.finite(context$length_cuts)) || is.unsorted(context$length_cuts, strictly = TRUE)) {
    stop("Invalid length grid")
  }
  r <- parameters$recruitment
  if (!identical(model$recruitment$type, "beverton_holt")) stop("Unknown recruitment module")
  rtmb_numeric(r$r0, "R0", .Machine$double.xmin, scalar = TRUE)
  rtmb_numeric(r$steepness, "steepness", scalar = TRUE)
  if (r$steepness <= .2 || r$steepness >= 1) stop("steepness must be between .2 and 1")
  rtmb_numeric(r$fractions, "recruitment fractions", 0, 1)
  if (abs(sum(r$fractions) - 1) > 1e-10) stop("recruitment fractions must sum to one")
  rtmb_numeric(r$sigma_r, "sigma_r", 0, scalar = TRUE)
  rtmb_numeric(r$spawning_offset, "spawning_offset", 0, scalar = TRUE)
  rtmb_numeric(rtmb_expand(r$deviations, length(model$years), "deviations"), "deviations")
  rtmb_numeric(
    rtmb_expand(r$bias_adjustment, length(model$years), "bias_adjustment"),
    "bias_adjustment", 0, 1
  )
  for (g in seq_along(model$groups)) {
    module <- model$groups[[g]]$biology
    if (!is.logical(module$reproductive) || length(module$reproductive) != 1L ||
      is.na(module$reproductive)) {
      stop("reproductive must be TRUE or FALSE")
    }
    if (!is.null(module$first_mature_age)) rtmb_numeric(module$first_mature_age, "first_mature_age", 0, scalar = TRUE)
    if (module$type == "vb_length") {
      at_start <- context
      at_start$spawning_fraction <- 0
      biology_validate_parameters(at_start, parameters$biology[[g]])
    } else if (module$type == "empirical_age") {
      p <- parameters$biology[[g]]
      rtmb_numeric(rtmb_expand(p$weight, length(context$ages), "weight"), "weight", .Machine$double.xmin)
      rtmb_numeric(rtmb_expand(p$maturity, length(context$ages), "maturity"), "maturity", 0, 1)
      rtmb_numeric(p$fecundity_per_weight, "fecundity_per_weight", .Machine$double.xmin, scalar = TRUE)
    } else {
      stop("Unknown biology module")
    }
    mortality <- rtmb_expand(parameters$mortality[[g]], length(context$ages), "mortality")
    rtmb_numeric(mortality, "mortality", .Machine$double.xmin)
  }
  f <- model$fleet
  if (!f$mode %in% c("prescribed_f", "bounded_root", "ss_hybrid")) stop("Unknown fleet mode")
  rtmb_numeric(f$max_f, "max_f", .Machine$double.xmin, scalar = TRUE)
  rtmb_numeric(f$iterations, "iterations", 1, scalar = TRUE)
  if (f$iterations != as.integer(f$iterations)) stop("iterations must be an integer")
  rtmb_numeric(rtmb_expand(parameters$fleet$values, length(model$years), "fleet values"), "fleet values", 0)
  rtmb_numeric(parameters$fleet$q, "q", .Machine$double.xmin, scalar = TRUE)
  type <- f$selectivity$type
  if (type == "age_supplied") {
    rtmb_numeric(
      rtmb_expand(parameters$fleet$selectivity$values, length(context$ages), "selectivity"),
      "selectivity", 0, 1
    )
  } else if (type %in% c("age_logistic", "length_logistic")) {
    rtmb_numeric(parameters$fleet$selectivity$location, "selectivity location", scalar = TRUE)
    rtmb_numeric(parameters$fleet$selectivity$slope, "selectivity slope", .Machine$double.xmin, scalar = TRUE)
  } else {
    stop("Unknown selectivity module")
  }
  if (type == "length_logistic" && any(vapply(
    model$groups,
    function(g) g$biology$type != "vb_length", logical(1)
  ))) {
    stop("length selectivity requires length distributions for every group")
  }
  if (!is.null(model$survey)) {
    s <- model$survey
    rtmb_numeric(s$fraction, "survey fraction", 0, 1, scalar = TRUE)
    rtmb_numeric(parameters$survey$q, "survey q", .Machine$double.xmin, scalar = TRUE)
    st <- s$selectivity$type
    if (identical(st, "age_supplied")) {
      rtmb_numeric(rtmb_expand(parameters$survey$selectivity$values,
        length(context$ages), "survey selectivity"), "survey selectivity", 0, 1)
    } else if (st %in% c("age_logistic", "length_logistic")) {
      rtmb_numeric(parameters$survey$selectivity$location, "survey selectivity location", scalar = TRUE)
      rtmb_numeric(parameters$survey$selectivity$slope, "survey selectivity slope", .Machine$double.xmin, scalar = TRUE)
    } else {
      stop("Unknown survey selectivity module")
    }
    if (st == "length_logistic" && any(vapply(model$groups,
      function(g) g$biology$type != "vb_length", logical(1)))) {
      stop("length survey selectivity requires length distributions for every group")
    }
  }
  required_units <- c("length", "weight", "abundance", "reproductive_output")
  if (!all(required_units %in% names(model$units)) ||
    any(!vapply(model$units[required_units], function(x) {
      is.character(x) &&
        length(x) == 1L && !is.na(x) && nzchar(x)
    }, logical(1)))) {
    stop("Declare all model units")
  }
  # Positive reproductive output and noncircular same-year recruitment are
  # numeric constructor checks, not branches on estimated values inside tapes.
  products <- rtmb_prepare_products(model, parameters)
  if (timing$recruitment == "same_year" && any(vapply(
    products,
    function(p) p$spawning$reproductive_output[1] != 0, logical(1)
  ))) {
    stop("same_year recruitment requires nonreproductive age-zero fish")
  }
  for (group_products in products) {
    rtmb_numeric(group_products$selectivity, "prepared selectivity", 0, 1)
    rtmb_numeric(group_products$selected_weight, "prepared selected weight", .Machine$double.xmin)
    biology_times <- list(group_products$spawning, group_products$fleet)
    if (!is.null(model$survey)) {
      rtmb_numeric(group_products$survey$selectivity, "prepared survey selectivity", 0, 1)
      rtmb_numeric(group_products$survey$vulnerable_weight, "prepared survey vulnerable weight", 0)
      biology_times <- c(biology_times, list(group_products$survey$biology))
    }
    for (p in biology_times) {
      if (!is.null(p$probability_length) &&
        (any(!is.finite(p$probability_length)) || any(p$probability_length < 0) ||
          any(abs(rowSums(p$probability_length) - 1) > 1e-10))) {
        stop("Invalid length probabilities")
      }
    }
  }
  equilibrium <- rtmb_equilibrium(model, parameters, products)
  if (!is.finite(equilibrium$b0) || equilibrium$b0 <= 0) stop("Model requires positive unfished spawning output")
  if (f$mode == "ss_hybrid") {
    vulnerability <- sum(vapply(seq_along(products), function(g) {
      sum(equilibrium$groups[[g]]$numbers * products[[g]]$selectivity * products[[g]]$selected_weight)
    }, numeric(1)))
    if (vulnerability <= 0) stop("SS hybrid mode requires positive vulnerable biomass")
  }
  invisible(TRUE)
}

# Shape/name checks are safe during AD evaluation: no parameter values branch.
rtmb_validate_shapes <- function(model, parameters) {
  groups <- names(model$groups)
  na <- length(model$context$ages)
  ny <- length(model$years)
  if (!is.list(parameters$biology) || !is.list(parameters$mortality) ||
    !identical(names(parameters$biology), groups) || !identical(names(parameters$mortality), groups)) {
    stop("parameter group names/order differ")
  }
  check <- function(x, sizes, label) {
    if (!is.null(dim(x)) || !length(x) %in% sizes) stop("Invalid parameter shape: ", label)
  }
  for (g in seq_along(groups)) {
    p <- parameters$biology[[g]]
    if (!setequal(names(p), names(model$groups[[g]]$biology$parameters))) stop("biology parameter names differ")
    for (name in names(p)) {
      check(
        p[[name]],
        if (model$groups[[g]]$biology$type == "empirical_age" && name %in% c("weight", "maturity")) c(1L, na) else 1L,
        paste(groups[g], name)
      )
    }
    check(parameters$mortality[[g]], c(1L, na), "mortality")
  }
  r <- parameters$recruitment
  for (name in c("r0", "steepness", "sigma_r", "spawning_offset")) check(r[[name]], 1L, name)
  check(r$fractions, length(groups), "fractions")
  if (!identical(names(r$fractions), groups)) stop("recruitment fractions must name groups in model order")
  for (name in c("deviations", "bias_adjustment")) check(r[[name]], c(1L, ny), name)
  check(parameters$fleet$values, c(1L, ny), "fleet values")
  check(parameters$fleet$q, 1L, "q")
  for (name in names(model$fleet$selectivity$parameters)) {
    check(
      parameters$fleet$selectivity[[name]],
      if (name == "values") c(1L, na) else 1L, paste("selectivity", name)
    )
  }
  if (!is.null(model$survey)) {
    if (!is.list(parameters$survey) ||
      !setequal(names(parameters$survey), c("q", "selectivity")) ||
      !is.list(parameters$survey$selectivity) ||
      !setequal(names(parameters$survey$selectivity), names(model$survey$selectivity$parameters))) {
      stop("survey parameter names differ")
    }
    check(parameters$survey$q, 1L, "survey q")
    for (name in names(model$survey$selectivity$parameters)) {
      check(parameters$survey$selectivity[[name]], if (name == "values") c(1L, na) else 1L,
        paste("survey selectivity", name))
    }
  }
  invisible(TRUE)
}
