.fims_rtmb_biology <- function(spec, natural_parameters, ids) {
  b <- spec$biology
  value <- function(id) {
    index <- match(id, ids)
    if (is.na(index)) spec$parameters[[id]]$value else natural_parameters[index]
  }
  # Use explicit exp here: installed RTMB 1.7 gives a wrong k derivative
  # through vector expm1; the analytic-gradient regression covers this path.
  mean <- value(b$growth$linf) * (1 - exp(-value(b$growth$k) * (spec$dimensions$ages + b$evaluation_fraction - value(b$growth$t0))))
  sd <- mean * value(b$growth$cv)
  edges <- b$length_edges
  centers <- (utils::head(edges, -1) + utils::tail(edges, -1)) / 2
  na <- length(mean)
  nl <- length(centers)
  probability <- RTMB::AD(matrix(0, na, nl))
  reference_length <- if (is.null(b$length_weight$reference_length)) 1 else b$length_weight$reference_length
  weight <- value(b$length_weight$alpha) * (centers / reference_length)^value(b$length_weight$beta)
  maturity <- RTMB::plogis(value(b$maturity$slope) * (centers - value(b$maturity$l50)))
  mean_weight <- mature <- reproductive <- RTMB::AD(numeric(na))
  for (i in seq_len(na)) {
    previous <- 0
    for (j in seq_len(nl)) {
      cumulative <- if (j == nl) 1 else RTMB::pnorm((edges[j + 1] - mean[i]) / sd[i])
      probability[i, j] <- cumulative - previous
      previous <- cumulative
    }
    mean_weight[i] <- sum(probability[i, ] * weight)
    mature[i] <- sum(probability[i, ] * maturity)
    reproductive[i] <- sum(probability[i, ] * weight * maturity)
  }
  list(
    mean_length = mean, sd_length = sd, probability_length = probability,
    mean_weight = mean_weight, mature_fraction = mature, reproductive_output = reproductive
  )
}

.fims_rtmb_target_function <- function(plan) {
  s <- plan$graph$model
  roles <- plan$graph$parameter_roles
  ids <- vapply(plan$coordinates, function(x) x$scientific_id, character(1))
  r0_slot <- match(roles$R0, ids)
  q_slot <- match(roles$catchability, ids)
  M <- s$parameters[[roles$mortality]]$value
  h <- s$parameters[[roles$steepness]]$value
  sigma_fixed <- s$parameters[[roles$process_sd]]$value
  sigma_slot <- match(roles$process_sd, ids)
  ny <- length(s$dimensions$years)
  na <- length(s$dimensions$ages)
  ages <- s$dimensions$ages
  biological_products <- plan$graph$biology_products
  dynamic_biology <- plan$graph$biology_products_at == "initial_estimated_coefficients"
  # Only mortality/prescribed-F survival factors are cached here. Biological
  # products are recomputed on tape whenever their coefficients are estimated.
  f <- lapply(s$fleet$annual_fishing_mortality, function(F) F * s$fleet$selectivity)
  z <- lapply(f, function(F) M + F)
  survival <- lapply(z, function(Z) exp(-Z))
  catch_weight <- lapply(seq_len(ny), function(i) f[[i]] / z[[i]] * (-expm1(-z[[i]])))
  spawn_weight <- lapply(z, function(Z) exp(-s$timing$spawning_fraction * Z))
  survey_weight <- lapply(z, function(Z) exp(-s$timing$survey_fraction * Z) * s$observations$index$selectivity)
  factors <- plan$graph$factors
  factor_year <- vapply(factors, function(f) match(f$year, s$dimensions$years), integer(1))
  force(plan)
  function(p) {
    natural_parameters <- exp(p$alpha)
    R0 <- natural_parameters[r0_slot]
    q <- natural_parameters[q_slot]
    sigma <- if (is.na(sigma_slot)) sigma_fixed else natural_parameters[sigma_slot]
    biology <- if (dynamic_biology) .fims_rtmb_biology(s, natural_parameters, ids) else biological_products
    w <- biology$mean_weight
    reproductive <- biology$reproductive_output
    n <- R0 * exp(-M * ages)
    n[na] <- n[na] / (-expm1(-M))
    unfished_spawning_biomass <- sum(n * exp(-s$timing$spawning_fraction * M) * reproductive)
    numbers_start <- RTMB::AD(matrix(0, ny, na))
    spawning_biomass <- catch_biomass <- index <- R0 * numeric(ny)
    for (i in seq_len(ny)) {
      numbers_start[i, ] <- n
      catch_biomass[i] <- sum(n * catch_weight[[i]] * w)
      spawning_biomass[i] <- sum(n * spawn_weight[[i]] * reproductive)
      index[i] <- q * sum(n * survey_weight[[i]] * w)
      if (i < ny) {
        B <- spawning_biomass[i]
        expected <- 4 * h * R0 * B / (unfished_spawning_biomass * (1 - h) + (5 * h - 1) * B)
        survivors <- n * survival[[i]]
        n[2:na] <- survivors[1:(na - 1)]
        n[na] <- n[na] + survivors[na]
        n[1] <- expected * exp(p$u[i] - sigma^2 / 2)
      }
    }
    factor_nll <- R0 * numeric(length(factors))
    for (j in seq_along(factors)) {
      factor <- factors[[j]]
      i <- factor_year[j]
      if (factor$distribution == "binomial") {
        b <- s$biology$maturity
        coefficient <- function(id) if (id %in% ids) natural_parameters[match(id, ids)] else s$parameters[[id]]$value
        eta <- coefficient(b$slope) * (factor$length - coefficient(b$l50))
        factor_nll[j] <- -RTMB::dbinom_robust(factor$observed, factor$examined, eta, log = TRUE)
      } else if (factor$distribution == "multinomial") {
        positive <- which(factor$counts > 0)
        age <- match(factor$age, ages)
        factor_nll[j] <- sum(lgamma(factor$counts + 1)) - lgamma(sum(factor$counts) + 1) - sum(factor$counts[positive] * log(biology$probability_length[age, positive]))
      } else if (identical(factor$prediction, "biology.weight.power")) {
        b <- s$biology$length_weight
        coefficient <- function(id) if (id %in% ids) natural_parameters[match(id, ids)] else s$parameters[[id]]$value
        mu <- coefficient(b$alpha) * (factor$length / b$reference_length)^coefficient(b$beta)
        factor_nll[j] <- -RTMB::dlnorm(factor$observed, log(mu) - factor$sd_log^2 / 2, factor$sd_log, log = TRUE)
      } else if (factor$kind == "process") {
        factor_nll[j] <- -RTMB::dnorm(p$u[i - 1], 0, sigma, log = TRUE)
      } else {
        mu <- if (factor$prediction == "catch.baranov") catch_biomass[i] else index[i]
        factor_nll[j] <- -RTMB::dlnorm(factor$observed, log(mu) - factor$sd_log^2 / 2, factor$sd_log, log = TRUE)
      }
    }
    mean_weight_at_age <- biology$mean_weight
    mature_fraction_at_age <- biology$mature_fraction
    reproductive_output_at_age <- biology$reproductive_output
    RTMB::REPORT(mean_weight_at_age)
    RTMB::REPORT(mature_fraction_at_age)
    RTMB::REPORT(reproductive_output_at_age)
    if (s$biology$type == "vb_normal_length") {
      probability_length <- biology$probability_length
      mean_length_at_age <- biology$mean_length
      sd_length_at_age <- biology$sd_length
      RTMB::REPORT(probability_length)
      RTMB::REPORT(mean_length_at_age)
      RTMB::REPORT(sd_length_at_age)
    }
    recruitment <- numbers_start[, 1]
    RTMB::ADREPORT(unfished_spawning_biomass)
    RTMB::ADREPORT(spawning_biomass)
    RTMB::ADREPORT(recruitment)
    RTMB::ADREPORT(catch_biomass)
    RTMB::ADREPORT(index)
    RTMB::REPORT(recruitment)
    latent_deviations <- p$u
    RTMB::REPORT(numbers_start)
    RTMB::REPORT(unfished_spawning_biomass)
    RTMB::REPORT(spawning_biomass)
    RTMB::REPORT(catch_biomass)
    RTMB::REPORT(index)
    RTMB::REPORT(factor_nll)
    RTMB::REPORT(latent_deviations)
    RTMB::REPORT(natural_parameters)
    sum(factor_nll)
  }
}

#' Build an experimental RTMB marginal-likelihood objective
#'
#' No default FIMS backend is changed. This is a closed-variant adapter for the
#' first scientific graph and inference target, not a general graph interpreter.
#' @param plan A compiled inference target.
#' @param marginal Use the requested Laplace target. FALSE constructs a joint
#'   diagnostic objective with all coordinates free; it is not the requested fit.
#' @param schema Optional schema path; NULL resolves the declared installed version.
#' @return An RTMB objective with manifest and execution mode attached. Joint
#'   coordinates are alpha followed by u; marginal coordinates contain alpha only.
#' @export
make_rtmb_objective <- function(plan, marginal = TRUE, schema = NULL) {
  .fims_validate_target(plan, schema)
  if (!is.logical(marginal) || length(marginal) != 1L || is.na(marginal)) stop("marginal: supply TRUE or FALSE", call. = FALSE)
  if (!requireNamespace("RTMB", quietly = TRUE) || utils::packageVersion("RTMB") < "1.7") stop("RTMB >= 1.7 is required for this experimental adapter", call. = FALSE)
  obj <- RTMB::MakeADFun(.fims_rtmb_target_function(plan), plan$initial,
    random = if (marginal) "u" else NULL, silent = TRUE
  )
  if (marginal) do.call(TMB::newtonOption, c(list(obj = obj), plan$manifest$numerical_profile$inner_newton))
  obj$manifest <- plan$manifest
  obj$execution_mode <- if (marginal) "laplace_marginal_likelihood" else "joint_diagnostic"
  obj$backend_versions <- c(RTMB = as.character(utils::packageVersion("RTMB")), TMB = as.character(utils::packageVersion("TMB")))
  obj
}

#' Fit the experimental RTMB reference target
#'
#' Uses nlminb and checks convergence, the marginal gradient, and positive
#' definite marginal/latent Hessians. Failed checks raise errors. Covariance is
#' for the marginal scientific parameters. Derived delta uncertainty includes
#' parameter and conditional latent variation; it excludes observation noise.
#' @param plan A compiled inference target.
#' @param control Control list passed to `stats::nlminb()`.
#' @param schema Optional schema path; NULL resolves the declared installed version.
#' @return Estimates, full marginal covariance on working/scientific scales,
#'   latent modes, conditional-mode predictions, diagnostics and target manifest.
#' @export
fit_rtmb_model <- function(plan, control = list(), schema = NULL) {
  obj <- make_rtmb_objective(plan, TRUE, schema)
  control <- utils::modifyList(plan$manifest$numerical_profile$nlminb, control)
  fit <- stats::nlminb(obj$par, obj$fn, obj$gr, control = control)
  gradient <- obj$gr(fit$par)
  # nlminb may satisfy its objective criterion while the AD gradient remains
  # above acceptance. Refine only successful, finite fits; retain all checks.
  refinement <- plan$manifest$numerical_profile$outer_refinement
  refinement_steps <- 0L
  if (fit$convergence == 0 && all(is.finite(c(fit$objective, gradient)))) {
    for (step in seq_len(refinement$max_steps)) {
      if (max(abs(gradient)) <= plan$manifest$numerical_profile$acceptance$max_outer_gradient) break
      curvature <- stats::optimHess(fit$par, obj$fn, obj$gr)
      direction <- tryCatch({
        chol(curvature)
        solve(curvature, as.numeric(gradient))
      }, error = function(e) NULL)
      if (is.null(direction) || any(!is.finite(direction))) break
      accepted <- FALSE
      for (scale in refinement$step_scales) {
        candidate <- fit$par - scale * direction
        value <- obj$fn(candidate)
        candidate_gradient <- obj$gr(candidate)
        if (all(is.finite(c(value, candidate_gradient))) &&
            value <= fit$objective + refinement$max_objective_roundoff &&
            max(abs(candidate_gradient)) < max(abs(gradient))) {
          fit$par <- candidate
          fit$objective <- value
          gradient <- candidate_gradient
          refinement_steps <- refinement_steps + 1L
          accepted <- TRUE
          break
        }
      }
      if (!accepted) break
    }
  }
  if (fit$convergence != 0 || any(!is.finite(c(fit$objective, gradient))) || max(abs(gradient)) > 1e-4) stop("fit: outer optimization or gradient check failed", call. = FALSE)
  H <- stats::optimHess(fit$par, obj$fn, obj$gr)
  covariance <- tryCatch(chol2inv(chol(H)), error = function(e) stop("fit: marginal Hessian is not positive definite; check identification and variance boundaries", call. = FALSE))
  if (!is.finite(rcond(H)) || rcond(H) < plan$manifest$numerical_profile$acceptance$min_marginal_hessian_rcond) stop("fit: marginal Hessian is poorly conditioned; check identification and variance boundaries", call. = FALSE)
  objective <- as.numeric(obj$fn(fit$par))
  full <- obj$env$last.par
  latent <- obj$env$parList(par = full)$u
  joint <- make_rtmb_objective(plan, FALSE, schema)
  joint_hessian <- joint$he(c(fit$par, latent))
  nu <- length(latent)
  ii <- length(fit$par) + seq_len(nu)
  latent_hessian <- joint_hessian[ii, ii, drop = FALSE]
  inner_gradient <- as.numeric(joint$gr(c(fit$par, latent)))[ii]
  if (any(!is.finite(inner_gradient)) || max(abs(inner_gradient)) > 1e-6) stop("fit: latent mode gradient check failed", call. = FALSE)
  tryCatch(chol(latent_hessian), error = function(e) stop("fit: latent Hessian is not positive definite", call. = FALSE))
  ids <- vapply(plan$coordinates, function(p) p$scientific_id, character(1))
  estimates <- setNames(exp(fit$par), ids)
  dimnames(covariance) <- list(ids, ids)
  natural_covariance <- outer(estimates, estimates) * covariance
  report <- joint$report(c(fit$par, latent))
  dimnames(report$numbers_start) <- list(year = as.character(plan$graph$axes$year), age = as.character(plan$graph$axes$age))
  for (name in c("spawning_biomass", "catch_biomass", "index")) names(report[[name]]) <- as.character(plan$graph$axes$year)
  names(report$factor_nll) <- plan$manifest$factor_ids
  names(latent) <- as.character(plan$graph$latent_process$coordinates)
  names(report$latent_deviations) <- names(latent)
  names(report$natural_parameters) <- ids
  sd <- RTMB::sdreport(obj,
    par.fixed = fit$par, hessian.fixed = H,
    getReportCovariance = TRUE
  )
  if (!isTRUE(sd$pdHess) || any(!is.finite(c(sd$value, sd$sd, sd$cov)))) stop("fit: derived uncertainty calculation failed", call. = FALSE)
  derived <- do.call(rbind, lapply(plan$graph$derived_quantities, function(q) {
    years <- if (length(q$axes)) plan$graph$axes$year else NA_real_
    data.frame(
      id = if (length(q$axes)) paste0(q$id, ".y", years) else q$id,
      quantity = q$id, year = years, units = q$units, stringsAsFactors = FALSE
    )
  }))
  if (nrow(derived) != length(sd$value)) stop("fit: derived report mapping mismatch", call. = FALSE)
  derived$estimate <- as.numeric(sd$value)
  derived$standard_error <- as.numeric(sd$sd)
  derived_covariance <- sd$cov
  dimnames(derived_covariance) <- list(derived$id, derived$id)
  list(
    derived_uncertainty = list(
      summary = derived, covariance = derived_covariance,
      method = "Laplace/delta: marginal parameter covariance plus conditional latent curvature; no observation noise"
    ),
    estimates = estimates, working_estimates = setNames(fit$par, ids),
    covariance = natural_covariance, working_covariance = covariance,
    latent_modes = latent, report = report, objective = objective,
    diagnostics = list(
      convergence = fit$convergence, message = fit$message,
      max_abs_gradient = max(abs(gradient)), max_abs_inner_gradient = max(abs(inner_gradient)),
      marginal_hessian = H, latent_hessian = latent_hessian, marginal_hessian_rcond = rcond(H),
      marginal_hessian_method = "stats::optimHess central differences of Laplace AD gradient",
      optimizer_control = control, outer_refinement_steps = refinement_steps, inner_control = plan$manifest$numerical_profile$inner_newton
    ),
    manifest = plan$manifest, backend_versions = obj$backend_versions
  )
}
