.fims_binomial_logit_nll <- function(mature, examined, eta) {
  softplus <- function(x) pmax(x, 0) + log1p(exp(-abs(x)))
  -lchoose(examined, mature) + mature * softplus(-eta) + (examined - mature) * softplus(eta)
}

# Registered scientific equations for the first closed model variant. Strings
# describe mathematics, not executable R expressions or backend callbacks.
.fims_scientific_equations <- function() {
  definitions <- list(
    list("initial.unfished", "initialization", "fish", "N[a]=R0*exp(-M*a); N[A]/=(1-exp(-M))", character()),
    list("reference.B0", "reference", "kg", "B0=sum(N_unfished[a]*exp(-tau_spawn*M)*weight[a]*maturity[a])", "initial.unfished"),
    list("mortality.total", "annual", "1/year", "Z[y,a]=M+F[y]*selection[a]", character()),
    list("catch.baranov", "annual", "kg", "C[y]=sum(N[y,a]*F[y]*selection[a]/Z[y,a]*(1-exp(-Z[y,a]))*weight[a])", "mortality.total"),
    list("spawning.biomass", "annual", "kg", "B[y]=sum(N[y,a]*exp(-tau_spawn*Z[y,a])*weight[a]*maturity[a])", "mortality.total"),
    list("survey.biomass", "annual", "relative", "I[y]=q*sum(N[y,a]*exp(-tau_survey*Z[y,a])*weight[a]*survey_selection[a])", "mortality.total"),
    list("survival.advance", "transition", "fish", "S[y,a]=N[y,a]*exp(-Z[y,a]); N[y+1,a]=S[y,a-1] (1<=a<A); N[y+1,A]=S[y,A-1]+S[y,A]", "mortality.total"),
    list("recruitment.bh", "transition", "fish", "R[y]=4*h*R0*B[y-1]/(B0*(1-h)+(5*h-1)*B[y-1])*exp(u[y]-sigma^2/2); N[y,0]=R[y]", c("reference.B0", "spawning.biomass"))
  )
  output_axes <- list(
    initial.unfished = "age", reference.B0 = character(),
    mortality.total = c("year", "age"), catch.baranov = "year",
    spawning.biomass = "year", survey.biomass = "year",
    survival.advance = c("year", "age"), recruitment.bh = "entry_year"
  )
  lapply(definitions, function(x) {
    list(
      id = x[[1]], version = "0.1.0", event = x[[2]],
      units = x[[3]], output_axes = output_axes[[x[[1]]]],
      expression = x[[4]], depends_on = x[[5]]
    )
  })
}

.fims_compile_scientific <- function(s) {
  roles <- list(
    R0 = s$recruitment$R0, steepness = s$recruitment$steepness,
    mortality = s$biology$natural_mortality, process_sd = s$recruitment$process$sd,
    catchability = s$observations$index$catchability
  )
  paths <- list(
    R0 = c("$.recruitment.R0", "$.initialization.recruitment"),
    steepness = "$.recruitment.steepness", mortality = "$.biology.natural_mortality",
    process_sd = "$.recruitment.process.sd", catchability = "$.observations.index.catchability"
  )
  units <- c(
    R0 = "fish", steepness = "dimensionless", mortality = "1/year",
    process_sd = "dimensionless", catchability = "relative/kg"
  )
  if (s$biology$type == "vb_normal_length") {
    biological_units <- list(
      growth = c(linf = "cm", k = "1/year", t0 = "year", cv = "dimensionless"),
      length_weight = c(alpha = "kg/fish/cm^beta", beta = "dimensionless"), maturity = c(l50 = "cm", slope = "1/cm")
    )
    if (!is.null(s$biology$length_weight$reference_length)) biological_units$length_weight["alpha"] <- "kg/fish"
    for (component in names(biological_units)) {
      for (key in names(biological_units[[component]])) {
        alias <- paste(component, key, sep = "_")
        roles[[alias]] <- s$biology[[component]][[key]]
        paths[[alias]] <- paste0("$.biology.", component, ".", key)
        units[alias] <- biological_units[[component]][[key]]
      }
    }
  }
  parameters <- lapply(names(s$parameters), function(id) {
    role <- names(roles)[vapply(roles, identical, logical(1), id)]
    list(
      id = id, declaration = s$parameters[[id]], units = unname(units[role]),
      source_paths = c(paste0("$.parameters.", id), paths[[role]])
    )
  })
  factors <- list()
  for (stream in c("catch", "index")) {
    samples <- s$observations[[stream]]$samples
    for (i in seq_along(samples)) {
      datum <- samples[[i]]
      factors[[length(factors) + 1L]] <- list(
        id = datum$sample_id,
        kind = "observation", distribution = "lognormal", distribution_version = "0.1.0", year = datum$year,
        observed = datum$value, prediction = if (stream == "catch") "catch.baranov" else "survey.biomass",
        sd_log = s$observations[[stream]]$sd_log, mean = "arithmetic",
        measure = if (stream == "catch") "d catch_biomass (kg)" else "d index (relative)",
        constants = "included", source_path = sprintf("$.observations.%s.samples[%d]", stream, i)
      )
    }
  }
  if (!is.null(s$observations$length_at_age)) {
    for (i in seq_along(s$observations$length_at_age$samples)) {
      sample <- s$observations$length_at_age$samples[[i]]
      factors[[length(factors) + 1L]] <- list(
        id = sample$sample_id, kind = "observation", distribution = "multinomial", distribution_version = "0.4.0",
        year = sample$year, age = sample$age, counts = sample$counts, prediction = "biology.length.normal",
        measure = "counting measure on length-bin counts conditional on age and sample size", constants = "included",
        source_path = sprintf("$.observations.length_at_age.samples[%d]", i)
      )
    }
  }
  if (!is.null(s$observations$length_weight)) {
    for (i in seq_along(s$observations$length_weight$samples)) {
      sample <- s$observations$length_weight$samples[[i]]
      factors[[length(factors) + 1L]] <- list(
        id = sample$sample_id, kind = "observation", distribution = "lognormal", distribution_version = "0.6.0",
        year = sample$year, length = sample$length, observed = sample$weight, prediction = "biology.weight.power",
        sd_log = s$observations$length_weight$sd_log, mean = "arithmetic", measure = "d individual weight (kg/fish) conditional on exact length",
        constants = "included", source_path = sprintf("$.observations.length_weight.samples[%d]", i)
      )
    }
  }
  if (!is.null(s$observations$maturity)) {
    for (i in seq_along(s$observations$maturity$samples)) {
      sample <- s$observations$maturity$samples[[i]]
      factors[[length(factors) + 1L]] <- list(
        id = sample$sample_id, kind = "observation", distribution = "binomial", distribution_version = "0.7.0",
        year = sample$year, length = sample$length, observed = sample$mature, examined = sample$examined, prediction = "biology.maturity.logistic",
        measure = "counting measure on mature count conditional on examined count and exact length", constants = "included",
        source_path = sprintf("$.observations.maturity.samples[%d]", i)
      )
    }
  }
  process <- s$recruitment$process
  for (i in seq_along(process$entry_years)) {
    year <- process$entry_years[i]
    factors[[length(factors) + 1L]] <- list(
      id = paste0(process$id, ".y", year),
      kind = "process", distribution = "normal", distribution_version = "0.1.0", year = year, process_id = process$id,
      mean = 0, sd_parameter = process$sd, measure = "d native log recruitment deviation",
      constants = "included", source_path = sprintf("$.recruitment.process.entry_years[%d]", i)
    )
  }
  # Factor IDs share a namespace: otherwise report/trace lookups are ambiguous.
  ids <- vapply(factors, function(x) x$id, character(1))
  if (anyDuplicated(ids)) {
    collision <- ids[anyDuplicated(ids)]
    path <- factors[[match(collision, ids)]]$source_path
    .fims_spec_error(paste0(path, ".sample_id"), "sample ID collides with a generated process-factor ID")
  }
  biology <- .fims_biology_products(s, use_initial = TRUE)
  equations <- .fims_scientific_equations()
  if (s$biology$type == "vb_normal_length") {
    definitions <- list(
      list("biology.growth.vb", "cm", "age", "L[a]=Linf*(1-exp(-k*(a+t_eval-t0))); SD[a]=CV*L[a]"),
      list("biology.length.normal", "probability", c("age", "length"), "P[a,l]=Phi((cut_hi-L[a])/SD[a])-Phi((cut_lo-L[a])/SD[a]); terminal bins absorb tails"),
      list("biology.weight.power", "kg/fish", "length", "W[l]=alpha*length[l]^beta"),
      list("biology.maturity.logistic", "fraction", "length", "m[l]=logistic(slope*(length[l]-l50))"),
      list("biology.integrate.products", "kg/fish", "age", "Wbar[a]=sum(P[a,l]*W[l]); reproductive[a]=sum(P[a,l]*W[l]*m[l])")
    )
    biological_nodes <- lapply(definitions, function(d) list(id = d[[1]], version = "0.3.0", event = if (s$schema_version %in% c("0.4.0", "0.5.0", "0.6.0", "0.7.0")) "parameter_dependent_biology_snapshot" else "fixed_biology_snapshot", units = d[[2]], output_axes = d[[3]], expression = d[[4]], depends_on = character()))
    if (!is.null(s$biology$length_weight$reference_length)) {
      biological_nodes[[3]]$expression <- "W[l]=weight_ref*(length[l]/reference_length)^beta"
      biological_nodes[[3]]$version <- "0.6.0"
    }
    biological_nodes[[2]]$depends_on <- "biology.growth.vb"
    biological_nodes[[5]]$depends_on <- c("biology.length.normal", "biology.weight.power", "biology.maturity.logistic")
    equations <- lapply(equations, function(e) {
      if (e$id %in% c("reference.B0", "spawning.biomass")) {
        e$expression <- gsub("weight[a]*maturity[a]", "reproductive[a]", e$expression, fixed = TRUE)
        e$version <- "0.3.0"
      }
      if (e$id %in% c("reference.B0", "spawning.biomass", "catch.baranov", "survey.biomass")) e$depends_on <- c(e$depends_on, "biology.integrate.products")
      e
    })
    equations <- c(biological_nodes, equations)
  }
  biology_paths <- if (s$biology$type == "vb_normal_length") setNames(lapply(biological_nodes, function(e) "$.biology"), vapply(biological_nodes, function(e) e$id, character(1))) else list()
  structure(
    list(
      graph_version = s$schema_version, variant = "annual_catch_at_age_iid",
      model_id = s$model_id, axes = c(list(
        year = s$dimensions$years, age = s$dimensions$ages,
        area = s$dimensions$area, sex = s$dimensions$sex, entry_year = process$entry_years
      ), if (s$biology$type == "vb_normal_length") list(length = biology$length_centers) else list()), units = s$units,
      model = s, parameter_roles = roles, parameters = parameters,
      symbol_bindings = list(
        R0 = roles$R0, M = roles$mortality,
        h = roles$steepness, sigma = roles$process_sd, q = roles$catchability,
        weight = "biology_products.mean_weight", maturity = "biology_products.mature_fraction",
        reproductive = "biology_products.reproductive_output",
        biological_parameters = roles[setdiff(names(roles), c("R0", "mortality", "steepness", "process_sd", "catchability"))],
        F = "$.fleet.annual_fishing_mortality", selection = "$.fleet.selectivity",
        survey_selection = "$.observations.index.selectivity",
        tau_spawn = "$.timing.spawning_fraction", tau_survey = "$.timing.survey_fraction",
        u = process$id, N = "numbers", A = "terminal age coordinate"
      ),
      states = list(list(
        id = "numbers", axes = c("year", "age"), units = "fish",
        boundary = "first year unfished equilibrium; terminal age plus group"
      )),
      latent_process = list(
        id = process$id, coordinates = process$entry_years,
        distribution = "iid_normal", mean = 0, sd_parameter = process$sd,
        measure = "Lebesgue on native log recruitment deviations"
      ),
      derived_quantities = list(
        list(id = "unfished_spawning_biomass", axes = character(), units = "kg", equation = "reference.B0"),
        list(id = "spawning_biomass", axes = "year", units = "kg", equation = "spawning.biomass"),
        list(id = "recruitment", axes = "year", units = "fish", equation = "recruitment.bh"),
        list(id = "catch_biomass", axes = "year", units = "kg", equation = "catch.baranov"),
        list(id = "index", axes = "year", units = "relative", equation = "survey.biomass")
      ),
      biology_products = biology,
      biology_products_at = if (any(vapply(s$parameters[unlist(roles[setdiff(names(roles), c("R0", "mortality", "steepness", "process_sd", "catchability"))])], function(p) p$role == "estimated", logical(1)))) "initial_estimated_coefficients" else "fixed_coefficients",
      equations = equations,
      temporal_edges = list(
        list(from = "spawning.biomass", to = "recruitment.bh", year_lag = 1),
        list(from = "survival.advance", to = "numbers", year_lag = 1),
        list(from = "recruitment.bh", to = "numbers", year_lag = 0)
      ),
      factors = factors, priors = list(),
      equation_source_paths = c(biology_paths, list(
        initial.unfished = c("$.initialization", "$.biology.natural_mortality"),
        reference.B0 = c("$.initialization", "$.biology", "$.timing.spawning_fraction"),
        mortality.total = c("$.biology.natural_mortality", "$.fleet"),
        catch.baranov = c("$.fleet", "$.biology"),
        spawning.biomass = c("$.biology", "$.timing.spawning_fraction"),
        survey.biomass = c("$.observations.index", "$.timing.survey_fraction"),
        survival.advance = c("$.initialization.terminal_age", "$.timing.ageing"),
        recruitment.bh = c("$.recruitment", "$.timing.recruitment_entry")
      )),
      target_boundary = "joint sampling/process density only; no integration or optimization"
    ),
    class = c("fims_scientific_model", "list")
  )
}

#' Compile an experimental scientific model graph
#'
#' The v0.1.0 through v0.7.0 graphs contain data only: normalized scientific inputs, registered
#' equation versions, explicit year-lag edges, parameter identities/units/source
#' paths, and one factor per observed sample or latent coordinate. It retains
#' the normalized model to avoid duplicating biological arrays. It has no backend
#' objects and does not compile or select an inference target.
#' @param spec A nested model specification list.
#' @param schema Optional schema path; NULL resolves the declared installed version.
#' @return A `fims_scientific_model` list. Recompile after changing the model;
#'   editing compiled graph nodes directly is unsupported.
#' @export
compile_scientific_model <- function(spec, schema = NULL) {
  .fims_compile_scientific(normalize_model_specification(spec, schema))
}

.fims_validate_scientific <- function(graph, schema) {
  if (!inherits(graph, "fims_scientific_model")) stop("graph: use compile_scientific_model()", call. = FALSE)
  expected <- compile_scientific_model(graph$model, schema)
  if (!identical(graph, expected)) stop("graph: compiled fields were changed; recompile the scientific model", call. = FALSE)
  invisible(TRUE)
}

#' Evaluate an experimental scientific model in double precision
#'
#' This evaluator follows the registered v0.1.0 equations. It is not an AD
#' objective or a marginal likelihood. Density constants and observation
#' change-of-measure terms are included. Native deviations must be supplied for
#' every latent entry year; they have no implicit zero default.
#' @param graph A graph returned by `compile_scientific_model()`.
#' @param parameters Named numeric vector of all estimated scientific parameters.
#'   Fixed parameters cannot be overridden; scientific units apply.
#' @param deviations Numeric vector named by latent entry year.
#' @param schema Optional schema path; NULL resolves the declared installed version.
#' @return Named states, predictions, density factors and joint negative log density.
#' @export
evaluate_scientific_model <- function(graph, parameters, deviations, schema = NULL) {
  .fims_validate_scientific(graph, schema)
  s <- graph$model
  free <- names(Filter(function(p) p$role == "estimated", s$parameters))
  check_vector <- function(x, keys, path, positive = FALSE) {
    if (!is.numeric(x) || is.null(names(x)) || anyDuplicated(names(x)) ||
      !setequal(names(x), keys) || length(x) != length(keys) || any(!is.finite(x)) ||
      (positive && any(x <= 0))) {
      stop(paste0(
        path, ": supply exactly the named finite ",
        if (positive) "positive " else "", "coordinates"
      ), call. = FALSE)
    }
    x[keys]
  }
  parameters <- check_vector(parameters, free, "parameters", TRUE)
  deviations <- check_vector(deviations, as.character(graph$latent_process$coordinates), "deviations")
  values <- vapply(s$parameters, function(p) if (p$role == "fixed") p$value else 0, numeric(1))
  values[free] <- parameters
  r <- graph$parameter_roles
  R0 <- values[[r$R0]]
  M <- values[[r$mortality]]
  h <- values[[r$steepness]]
  sigma <- values[[r$process_sd]]
  q <- values[[r$catchability]]
  years <- s$dimensions$years
  ages <- s$dimensions$ages
  biology <- .fims_biology_products(s, values)
  w <- biology$mean_weight
  reproductive <- biology$reproductive_output
  N <- matrix(0, length(years), length(ages), dimnames = list(year = as.character(years), age = as.character(ages)))
  N[1, ] <- R0 * exp(-M * ages)
  A <- length(ages)
  N[1, A] <- N[1, A] / (-expm1(-M))
  B0 <- sum(N[1, ] * exp(-s$timing$spawning_fraction * M) * reproductive)
  B <- C <- I <- setNames(numeric(length(years)), years)
  for (i in seq_along(years)) {
    f <- s$fleet$annual_fishing_mortality[i] * s$fleet$selectivity
    z <- M + f
    C[i] <- sum(N[i, ] * f / z * (-expm1(-z)) * w)
    B[i] <- sum(N[i, ] * exp(-s$timing$spawning_fraction * z) * reproductive)
    I[i] <- q * sum(N[i, ] * exp(-s$timing$survey_fraction * z) * w * s$observations$index$selectivity)
    if (i < length(years)) {
      survivors <- N[i, ] * exp(-z)
      N[i + 1, 2:A] <- survivors[1:(A - 1)]
      N[i + 1, A] <- N[i + 1, A] + survivors[A]
      expected <- 4 * h * R0 * B[i] / (B0 * (1 - h) + (5 * h - 1) * B[i])
      N[i + 1, 1] <- expected * exp(deviations[as.character(years[i + 1])] - sigma^2 / 2)
    }
  }
  if (!all(is.finite(c(N, B0, B, C, I))) || B0 <= 0 || any(B <= 0)) stop("evaluation: nonfinite or degenerate state trajectory", call. = FALSE)
  factors <- lapply(graph$factors, function(factor) {
    year <- as.character(factor$year)
    if (factor$distribution == "binomial") {
      b <- s$biology$maturity
      eta <- values[[b$slope]] * (factor$length - values[[b$l50]])
      nll <- .fims_binomial_logit_nll(factor$observed, factor$examined, eta)
    } else if (factor$distribution == "multinomial") {
      probability <- biology$probability_length[match(factor$age, ages), ]
      nll <- -stats::dmultinom(factor$counts, prob = probability, log = TRUE)
    } else if (identical(factor$prediction, "biology.weight.power")) {
      b <- s$biology$length_weight
      mu <- values[[b$alpha]] * (factor$length / b$reference_length)^values[[b$beta]]
      nll <- -stats::dlnorm(factor$observed, log(mu) - factor$sd_log^2 / 2, factor$sd_log, log = TRUE)
    } else if (factor$kind == "process") {
      nll <- -stats::dnorm(deviations[[year]], 0, sigma, log = TRUE)
    } else {
      mu <- if (factor$prediction == "catch.baranov") C[[year]] else I[[year]]
      if (mu <= 0) stop(paste0(factor$source_path, ": nonpositive observation prediction"), call. = FALSE)
      nll <- -stats::dlnorm(factor$observed, log(mu) - factor$sd_log^2 / 2, factor$sd_log, log = TRUE)
    }
    list(id = factor$id, negative_log_density = unname(nll))
  })
  joint <- sum(vapply(factors, function(f) f$negative_log_density, numeric(1)))
  if (!is.finite(joint)) stop("evaluation: nonfinite joint density", call. = FALSE)
  list(
    numbers_start = N, unfished_spawning_biomass = B0, spawning_biomass = B,
    catch_biomass = C, index = I, recruitment = setNames(N[, 1], years),
    biology = biology, factors = factors, joint_negative_log_density = joint
  )
}

#' Describe an experimental scientific graph
#' @param graph A compiled scientific model graph.
#' @param schema Optional schema path; NULL resolves the declared installed version.
#' @return Character lines for inspection or `writeLines()`. No file is written.
#' @export
scientific_model_report <- function(graph, schema = NULL) {
  .fims_validate_scientific(graph, schema)
  c(
    paste("Scientific model:", graph$model_id), paste("Graph version:", graph$graph_version),
    paste("Years:", paste(range(graph$axes$year), collapse = " to ")),
    paste("Ages:", paste(range(graph$axes$age), collapse = " to "), "(terminal plus group)"),
    "Parameters:", unlist(lapply(graph$parameters, function(p) {
      c(
        paste(
          p$id, p$declaration$role, p$units,
          if (p$declaration$role == "fixed") {
            paste("value", p$declaration$value)
          } else {
            paste("support", p$declaration$support, "initial", p$declaration$initial)
          }
        ),
        paste("  source:", paste(p$source_paths, collapse = ", "))
      )
    })),
    "Scientific inputs and biological products (array order follows named axes):",
    paste("Biological products evaluated at:", graph$biology_products_at),
    if (graph$model$biology$type == "vb_normal_length") {
      c(
        paste("Biological evaluation fraction:", graph$model$biology$evaluation_fraction),
        paste("Nominal length edges (cm):", paste(graph$model$biology$length_edges, collapse = ", ")),
        "Normal tails folded into first/last bins; bin midpoints define representative lengths."
      )
    } else {
      character()
    },
    if (!is.null(graph$model$biology$length_weight$reference_length)) paste("Weight reference length (cm):", graph$model$biology$length_weight$reference_length) else character(),
    paste("Weight (kg/fish):", paste(graph$biology_products$mean_weight, collapse = ", ")),
    paste("Maturity:", paste(graph$biology_products$mature_fraction, collapse = ", ")),
    paste("Reproductive kg/fish (joint expectation):", paste(graph$biology_products$reproductive_output, collapse = ", ")),
    paste("Annual apical F (1/year):", paste(graph$model$fleet$annual_fishing_mortality, collapse = ", ")),
    paste("Fleet selection:", paste(graph$model$fleet$selectivity, collapse = ", ")),
    paste("Survey selection:", paste(graph$model$observations$index$selectivity, collapse = ", ")),
    paste(
      "Spawning fraction:", graph$model$timing$spawning_fraction,
      "survey fraction:", graph$model$timing$survey_fraction
    ),
    "Full retention; biology constant within year; recruitment at year start; ageing at year end.",
    "Equations (registered mathematical descriptions):", unlist(lapply(graph$equations, function(e) {
      c(
        paste(e$id, e$version, e$event, e$units), paste(" ", e$expression),
        paste("  source:", paste(graph$equation_source_paths[[e$id]], collapse = ", "))
      )
    })),
    "Temporal edges:", vapply(graph$temporal_edges, function(e) paste(e$from, "->", e$to, "year lag", e$year_lag), character(1)),
    "Probability factors:", vapply(graph$factors, function(f) {
      details <- if (f$distribution == "binomial") {
        paste("length cm", f$length, "mature", f$observed, "examined", f$examined)
      } else if (f$distribution == "multinomial") {
        paste("age", f$age, "N", sum(f$counts), "counts", paste(f$counts, collapse = ","))
      } else if (f$kind == "observation") {
        paste(
          "observed", format(f$observed, digits = 17),
          "prediction", f$prediction, "log SD", f$sd_log, "arithmetic mean"
        )
      } else {
        paste("mean", f$mean, "SD parameter", f$sd_parameter)
      }
      paste(
        f$id, "year", f$year, f$distribution, details, f$measure,
        "constants included; source:", f$source_path
      )
    }, character(1)),
    paste("Latent measure:", graph$latent_process$measure),
    "Observation lognormal predictions are arithmetic means; native process mean is zero.",
    "Recruitment bias adjustment: exp(u - sigma^2/2); no first-year deviation.",
    "Priors: none. Initialization: unfished equilibrium. No spawning-biomass offset.",
    if (!is.null(graph$model$observations$maturity)) paste("Maturity sampling:", graph$model$observations$maturity$sampling, "classification:", graph$model$observations$maturity$classification) else character(),
    paste("Scientific contract:", graph$model$provenance$scientific_contract),
    graph$target_boundary
  )
}
