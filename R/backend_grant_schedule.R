# Experimental lowering to Grant's year-step interface. This is intentionally
# separate from scientific compilation and from package/optimizer initialization.
.fims_lower_grant_schedule <- function(plan, schema = NULL) {
  .fims_validate_target(plan, schema)
  s <- plan$graph$model
  reject <- function(path, reason) .fims_spec_error(path, paste("grant_schedule:", reason))
  if (s$biology$type != "empirical_age") reject("$.biology.type", "first slice requires empirical_age")
  roles <- plan$graph$parameter_roles
  ids <- vapply(plan$coordinates, `[[`, character(1), "scientific_id")
  if (!setequal(ids, unlist(roles[c("R0", "catchability")], use.names = FALSE))) {
    reject("$request.free_parameters", "first slice estimates only R0 and catchability")
  }
  if (s$timing$spawning_fraction >= 1) reject("$.timing.spawning_fraction", "endpoint 1 is not supported")
  h <- s$parameters[[roles$steepness]]$value
  if (h <= .2 || h >= 1) reject("$.recruitment.steepness", "backend steepness coordinate requires 0.2 < h < 1")
  event <- function(run, fraction, ...) c(list(run = run, fraction = fraction, categories = 1L), list(...))
  events <- list(
    event("mortality", 0), event("spawning_output", s$timing$spawning_fraction),
    event("survey", s$timing$survey_fraction, fleet = "survey"),
    event("catch", 1, fleet = "fishery"), event("ageing", 1), event("recruitment", 1)
  )
  # Stable ordering preserves rates before observations and ageing before recruits.
  events <- events[order(vapply(events, `[[`, numeric(1), "fraction"), seq_along(events))]
  factors <- lapply(plan$graph$factors, function(f) {
    f$backend_prediction <- if (f$kind == "process") "native_u" else if (f$prediction == "catch.baranov") "catch_biomass" else "survey_biomass"
    f$meanlog_offset <- if (f$kind == "observation") -f$sd_log^2 / 2 else 0
    f$backend_log_sd <- if (f$kind == "observation") log(f$sd_log) else NULL
    f
  })
  structure(list(
    plan = plan, schedule = list(
      events = rep(list(events), length(s$dimensions$years)),
      survey_reads = data.frame(fleet = "survey", fraction = s$timing$survey_fraction)
    ),
    factors = factors,
    manifest = list(
      adapter_version = "0.1.0", interface = "Grant year-step kernels (experimental)",
      backend_revision = "dea5216f25ff8c4650df4bd2e5b38e3e5d797e61",
      core = "schedule", graph_fingerprint = plan$manifest$graph_fingerprint,
      target_fingerprint = .fims_target_fingerprint(plan),
      reproductive_measure = "all mature biomass (kg); no female-fraction multiplier",
      recruitment_curve = "arithmetic mean; native u; full lognormal correction",
      state_years = s$dimensions$years, backend_terminal_year = "excluded from scientific reports",
      coordinates = plan$coordinates,
      factor_sources = lapply(factors, function(f) {
        list(
          id = f$id, source_path = f$source_path,
          backend_prediction = f$backend_prediction, measure = f$measure
        )
      }),
      native_initialization = "not yet connected to initialize_fims/fit_fims"
    )
  ), class = c("fims_grant_schedule_lowering", "list"))
}

# An explicit reproductive operator, rather than repurposing a sex proportion.
.fims_grant_all_mature_output <- function(state, event, biology) {
  "[<-" <- RTMB::ADoverload("[<-")
  year <- state$year
  value <- sum(state$numbers * biology$reproductive_output)
  state$records$spawning_biomass[year] <- value
  state$records$spawning_output[year] <- value
  state$records$spawning_biomass_by_category[[1]][year] <- value
  state
}

# kernels is a private environment of pinned Grant function definitions. The
# validation harness supplies it; no source loading or Git access occurs here.
# Rebinding is local: neither Grant's namespace nor its native semantics change.
.fims_grant_schedule_function <- function(lowered, kernels) {
  stopifnot(
    inherits(lowered, "fims_grant_schedule_lowering"), is.environment(kernels),
    identical(attr(kernels, "revision"), lowered$manifest$backend_revision)
  )
  s <- lowered$plan$graph$model
  roles <- lowered$plan$graph$parameter_roles
  ids <- vapply(lowered$plan$coordinates, `[[`, character(1), "scientific_id")
  ny <- length(s$dimensions$years)
  na <- length(s$dimensions$ages)
  M <- s$parameters[[roles$mortality]]$value
  h <- s$parameters[[roles$steepness]]$value
  sigma <- s$parameters[[roles$process_sd]]$value
  matrix_age <- function(x) matrix(x, 1, na)
  w <- s$biology$weight
  reproductive <- w * s$biology$maturity
  function(p) {
    "[<-" <- RTMB::ADoverload("[<-")
    R0 <- exp(p$alpha[match(roles$R0, ids)])
    q <- exp(p$alpha[match(roles$catchability, ids)])
    # Private bindings also carry the explicit scientific process variant.
    runtime <- new.env(parent = kernels)
    for (name in c("run_history", "step_year", "event_recruitment")) {
      fn <- kernels[[name]]
      environment(fn) <- runtime
      runtime[[name]] <- fn
    }
    runtime$event_functions <- list(
      mortality = kernels$event_mortality, spawning_output = .fims_grant_all_mature_output,
      survey = kernels$event_survey, catch = kernels$event_catch,
      ageing = kernels$event_ageing, recruitment = runtime$event_recruitment
    )
    runtime$recruitment_forms <- list(BevertonHolt = list(evaluate = kernels$beverton_holt_recruitment))
    runtime$recruitment_process_functions <- list(MeanCorrected = function(log_expected_recruitment, process_value) {
      log_expected_recruitment + process_value - sigma^2 / 2
    })
    npr <- kernels$numbers_per_recruit(rep(M, na))
    initial <- R0 * matrix_age(npr)
    B0 <- sum(initial * exp(-s$timing$spawning_fraction * M) * matrix_age(reproductive))
    by_year <- lapply(seq_len(ny + 1L), function(i) {
      F <- matrix_age(s$fleet$annual_fishing_mortality[min(i, ny)] * s$fleet$selectivity)
      list(
        mortality_M = matrix_age(rep(M, na)), mortality_Z = M + F,
        fishing_mortality_at_age = list(fishery = F),
        selectivity = list(survey = matrix_age(s$observations$index$selectivity)),
        catchability = list(survey = q * matrix_age(rep(1, na)))
      )
    })
    biology <- list(
      n_years = ny, n_ages = na, categories = list(list(recruitment_proportion = 1)),
      fleets = list(fishery = list(reach = 1L)), numbers = initial, unfished_numbers = initial,
      reproductive_output = matrix_age(reproductive), by_year = by_year,
      recruitment = list(
        rzero = R0, lag = 1L, phi_0 = B0 / R0, type = "BevertonHolt",
        stock_recruit_parameters = list(log_rzero = log(R0), logit_steep = log((h - .2) / (1 - h))),
        process = "MeanCorrected", process_values = p$u
      )
    )
    records <- runtime$run_history(biology, lowered$schedule, FALSE)$records
    numbers_start <- records$numbers_at_age[[1]][seq_len(ny), , drop = FALSE]
    spawning_biomass <- records$spawning_biomass[seq_len(ny)]
    catch_biomass <- as.vector(records$catch_numbers_at_age$fishery[[1]] %*% w)
    survey_label <- kernels$survey_read_label("survey", s$timing$survey_fraction)
    index <- as.vector(records$survey[[survey_label]][[1]] %*% w)
    factor_nll <- R0 * numeric(length(lowered$factors))
    for (j in seq_along(lowered$factors)) {
      f <- lowered$factors[[j]]
      i <- match(f$year, s$dimensions$years)
      if (f$kind == "process") {
        factor_nll[j] <- -RTMB::dnorm(p$u[i - 1L], 0, sigma, log = TRUE)
      } else {
        prediction <- if (f$backend_prediction == "catch_biomass") catch_biomass[i] else index[i]
        factor_nll[j] <- -kernels$lognormal_lpdf(f$observed, log(prediction) + f$meanlog_offset, f$backend_log_sd)
      }
    }
    unfished_spawning_biomass <- B0
    RTMB::REPORT(numbers_start)
    RTMB::REPORT(spawning_biomass)
    RTMB::REPORT(catch_biomass)
    RTMB::REPORT(index)
    RTMB::REPORT(factor_nll)
    RTMB::REPORT(unfished_spawning_biomass)
    sum(factor_nll)
  }
}
