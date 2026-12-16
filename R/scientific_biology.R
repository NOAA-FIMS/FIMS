# Double-precision biological reference. Fixed products may be cached;
# v0.4 estimated coefficients must be supplied or explicitly use starting values.
.fims_biology_products <- function(spec, parameters = NULL, use_initial = FALSE) {
  b <- spec$biology
  if (b$type == "empirical_age") {
    return(list(
      mean_weight = b$weight, mature_fraction = b$maturity,
      reproductive_output = b$weight * b$maturity
    ))
  }
  value <- function(id) {
    p <- spec$parameters[[id]]
    if (p$role == "fixed") {
      return(p$value)
    }
    if (use_initial) {
      return(p$initial)
    }
    if (is.null(parameters) || !id %in% names(parameters)) stop("biology: missing estimated biological coordinate ", id, call. = FALSE)
    parameters[[id]]
  }
  age <- spec$dimensions$ages + b$evaluation_fraction
  mean <- value(b$growth$linf) * (-expm1(-value(b$growth$k) * (age - value(b$growth$t0))))
  sd <- mean * value(b$growth$cv)
  edges <- b$length_edges
  centers <- (utils::head(edges, -1) + utils::tail(edges, -1)) / 2
  cuts <- edges[2:(length(edges) - 1)]
  probability <- t(vapply(seq_along(mean), function(i) diff(c(0, stats::pnorm(cuts, mean[i], sd[i]), 1)), numeric(length(centers))))
  reference_length <- if (is.null(b$length_weight$reference_length)) 1 else b$length_weight$reference_length
  weight <- value(b$length_weight$alpha) * (centers / reference_length)^value(b$length_weight$beta)
  maturity <- stats::plogis(value(b$maturity$slope) * (centers - value(b$maturity$l50)))
  result <- list(
    mean_length = mean, sd_length = sd, length_centers = centers,
    probability_length = probability, weight_at_length = weight, maturity_at_length = maturity,
    mean_weight = drop(probability %*% weight), mature_fraction = drop(probability %*% maturity),
    reproductive_output = drop(probability %*% (weight * maturity))
  )
  if (any(!is.finite(unlist(result))) || any(mean <= 0) || any(sd <= 0) ||
    any(probability < 0) || max(abs(rowSums(probability) - 1)) > 1e-12 ||
    !any(result$reproductive_output > 0)) {
    stop("$.biology: degenerate or nonfinite biological products", call. = FALSE)
  }
  result
}

#' Inspect scientific biological products
#' @param graph A compiled scientific graph.
#' @param schema Optional schema path; NULL resolves the declared installed version.
#' @param parameters Named values of estimated biological coefficients; required
#'   for estimable biology. Fixed coefficients cannot be overridden.
#' @return Double-precision biological products with named age/length axes.
#'   Reproductive output is the joint expectation of weight times maturity.
#' @export
scientific_biology_products <- function(graph, schema = NULL, parameters = NULL) {
  .fims_validate_scientific(graph, schema)
  roles <- graph$parameter_roles
  bio_ids <- unlist(roles[setdiff(names(roles), c("R0", "mortality", "steepness", "process_sd", "catchability"))])
  free <- bio_ids[vapply(graph$model$parameters[bio_ids], function(p) p$role == "estimated", logical(1))]
  if (length(free) && (!is.numeric(parameters) || any(!is.finite(parameters)) || any(parameters <= 0) ||
    is.null(names(parameters)) || anyDuplicated(names(parameters)) || !setequal(names(parameters), free))) {
    stop("parameters: supply the named positive estimated biological coordinates", call. = FALSE)
  }
  if (!length(free) && !is.null(parameters)) stop("parameters: fixed biological coefficients cannot be overridden", call. = FALSE)
  result <- .fims_biology_products(graph$model, parameters)
  for (key in c("mean_weight", "mature_fraction", "reproductive_output", "mean_length", "sd_length")) {
    if (!is.null(result[[key]])) names(result[[key]]) <- as.character(graph$axes$age)
  }
  if (!is.null(result$probability_length)) dimnames(result$probability_length) <- list(age = as.character(graph$axes$age), length = as.character(result$length_centers))
  result
}
