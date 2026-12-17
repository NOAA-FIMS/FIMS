.fims_request_schema <- function(version = "0.1.0") {
  object <- function(properties) {
    list(
      type = "object", properties = properties,
      required = as.list(names(properties)), additionalProperties = FALSE
    )
  }
  constant <- function(x) list(const = x)
  text <- list(type = "string", minLength = 1)
  list_request <- object(list(
    request_version = constant(version), model_id = text, model_file = text,
    target = constant("marginal_likelihood"),
    integrate = list(type = "array", minItems = 1, maxItems = 1, items = object(list(
      process = text, coordinates = constant("native_normal_deviations"), method = constant("laplace")
    ))),
    free_parameters = list(type = "array", minItems = 2, maxItems = if (version == "0.1.0") 2 else if (version == "0.4.0") 5 else if (version == "0.5.0") 6 else if (version == "0.6.0") 8 else if (version == "0.7.0") 10 else 3, items = object(list(
      id = text, working_transform = constant("log")
    ))),
    include_priors = constant(FALSE), include_density_constants = constant(TRUE),
    optimization_coordinate_density_jacobian = constant(FALSE),
    latent_integration_measure = constant("Lebesgue on native recruitment deviations"),
    optimizer = object(list(method = constant("nlminb"))), status = constant("experimental_execution")
  ))
  list_request
}

.fims_target_fingerprint <- function(x) {
  path <- tempfile("fims-target-")
  on.exit(unlink(path))
  # Versioned serialization is a provenance fingerprint, not a security digest.
  writeBin(serialize(x, NULL, version = 2), path)
  unname(tools::md5sum(path))
}

#' Compile an experimental marginal-likelihood target
#'
#' Supports closed scientific graphs v0.1.0 through v0.7.0 with log-transformed positive
#' parameters and native IID recruitment deviations integrated by Laplace.
#' Fixing and sharing are resolved before assigning independent working slots.
#' No optimization-coordinate Jacobian is added to this likelihood target.
#' @param graph A compiled scientific graph.
#' @param request A nested inference request list, read with
#'   `jsonlite::fromJSON(path, simplifyVector = FALSE)`.
#' @param schema Optional schema path; NULL resolves the declared installed version.
#' @return A data-only `fims_inference_target` list containing the scientific
#'   graph, validated request, coordinate maps, starting values and manifest.
#' @export
compile_inference_target <- function(graph, request, schema = NULL) {
  .fims_validate_scientific(graph, schema)
  version <- request$request_version
  if (!is.character(version) || length(version) != 1L || is.na(version) || !version %in% c("0.1.0", "0.2.0", "0.3.0", "0.4.0", "0.5.0", "0.6.0", "0.7.0")) .fims_spec_error("$request.request_version", "unsupported request version")
  if (version != graph$model$schema_version) .fims_spec_error("$request.request_version", "must match scientific specification version")
  request <- .fims_spec_walk(request, .fims_request_schema(version), "$request")
  if (request$model_id != graph$model_id) .fims_spec_error("$request.model_id", "does not match scientific graph")
  if (request$integrate[[1]]$process != graph$latent_process$id) .fims_spec_error("$request.integrate[1].process", "does not match latent process")
  free <- Filter(function(p) p$declaration$role == "estimated", graph$parameters)
  ids <- vapply(free, function(p) p$id, character(1))
  requested <- vapply(request$free_parameters, function(p) p$id, character(1))
  if (anyDuplicated(requested) || !setequal(ids, requested)) .fims_spec_error("$request.free_parameters", "must identify each free scientific parameter exactly once")
  request$free_parameters <- request$free_parameters[match(ids, requested)]
  coordinates <- lapply(seq_along(free), function(i) {
    list(
      scientific_id = free[[i]]$id, working_block = "alpha", index = i, transform = "exp",
      units = free[[i]]$units, source_paths = free[[i]]$source_paths
    )
  })
  initial <- list(
    alpha = setNames(vapply(free, function(p) log(p$declaration$initial), numeric(1)), ids),
    u = setNames(rep(0, length(graph$latent_process$coordinates)), graph$latent_process$coordinates)
  )
  manifest <- list(
    manifest_version = version, model_id = graph$model_id,
    graph_version = graph$graph_version, graph_fingerprint = .fims_target_fingerprint(graph),
    fingerprint_format = "MD5 of R serialization version 2 (provenance only)",
    target = "laplace_marginal_likelihood", request_fingerprint = .fims_target_fingerprint(request),
    coordinates = coordinates,
    fixed_parameters = Filter(function(p) p$declaration$role == "fixed", graph$parameters),
    latent_process = graph$latent_process$id,
    latent_coordinates = graph$latent_process$coordinates,
    latent_measure = graph$latent_process$measure, latent_transform = "identity",
    density_constants = "included", priors = "none", optimization_coordinate_jacobian = "none",
    biology_evaluation = if (graph$biology_products_at == "initial_estimated_coefficients") "parameter_dependent_on_tape" else "validated_fixed_cache",
    numerical_profile = list(
      growth_mean_numerics = "1-exp(-k*age_offset) on AD tape; double reference uses -expm1(-k*age_offset)",
      inner_newton = list(tol = 1e-12, grad.tol = 1e-12, step.tol = 1e-12),
      nlminb = list(rel.tol = 1e-14, x.tol = 1e-12, sing.tol = 1e-20, iter.max = 300, eval.max = 500),
      outer_refinement = list(method = "Newton from marginal Hessian after nlminb convergence", max_steps = 3L,
        step_scales = c(1, .5, .25, .125), max_objective_roundoff = 1e-10),
      acceptance = list(max_outer_gradient = 1e-4, max_inner_gradient = 1e-6, min_marginal_hessian_rcond = 1e-10)
    ),
    factor_ids = vapply(graph$factors, function(f) f$id, character(1)),
    equation_versions = lapply(graph$equations, function(e) list(id = e$id, version = e$version))
  )
  structure(list(
    plan_version = version, graph = graph, request = request,
    coordinates = coordinates, fixed_parameters = Filter(function(p) p$declaration$role == "fixed", graph$parameters),
    initial = initial, manifest = manifest
  ), class = c("fims_inference_target", "list"))
}

.fims_validate_target <- function(plan, schema) {
  if (!inherits(plan, "fims_inference_target")) stop("plan: use compile_inference_target()", call. = FALSE)
  expected <- compile_inference_target(plan$graph, plan$request, schema)
  if (!identical(plan, expected)) stop("plan: compiled fields were changed; recompile the inference target", call. = FALSE)
  invisible(TRUE)
}
