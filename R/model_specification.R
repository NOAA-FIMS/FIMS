# The supported JSON Schema subset is intentionally explicit. Fail closed if a
# future contract adds keywords that this interpreter does not implement.
.fims_spec_error <- function(path, message) {
  stop(sprintf("%s: %s", path, message), call. = FALSE)
}

.fims_spec_schema <- function(schema) {
  if (!is.character(schema) || length(schema) != 1L || !file.exists(schema)) {
    stop("schema: supply the installed v0.1 model schema path", call. = FALSE)
  }
  jsonlite::fromJSON(schema, simplifyVector = FALSE)
}

.fims_spec_schema_for <- function(spec, schema) {
  if (is.null(schema)) {
    if (!is.list(spec)) .fims_spec_error("$", "expected a named model object")
    version <- spec$schema_version
    if (!is.character(version) || length(version) != 1L || is.na(version) ||
      !version %in% c("0.1.0", "0.2.0", "0.3.0", "0.4.0", "0.5.0", "0.6.0", "0.7.0")) {
      .fims_spec_error("$.schema_version", "unsupported specification version")
    }
    minor <- substr(version, 1, 3)
    schema <- system.file(paste0("model-specification/schema/model-spec-v", minor, ".schema.json"), package = "FIMS")
  }
  .fims_spec_schema(schema)
}

.fims_spec_walk <- function(x, rule, path = "$", strict_arrays = FALSE) {
  fail <- function(message) .fims_spec_error(path, message)
  allowed <- c(
    "$schema", "title", "type", "properties", "required",
    "additionalProperties", "propertyNames", "minProperties",
    "oneOf", "const", "pattern", "minLength", "items", "minItems",
    "maxItems", "uniqueItems", "minimum", "maximum",
    "exclusiveMinimum"
  )
  if (length(setdiff(names(rule), allowed))) fail("unsupported schema keyword")
  if (!is.null(rule$oneOf)) {
    results <- lapply(rule$oneOf, function(branch) {
      tryCatch(list(ok = TRUE, value = .fims_spec_walk(
        x, branch, path, strict_arrays
      )), error = function(e) list(ok = FALSE))
    })
    valid <- which(vapply(results, function(r) r$ok, logical(1)))
    if (length(valid) != 1L) fail("must match exactly one supported declaration")
    return(results[[valid]]$value)
  }
  if ("const" %in% names(rule)) {
    if (length(x) != 1L || is.list(x) || is.na(x) ||
      !identical(x, rule$const)) {
      # JSON numbers may be represented as either integer or double in R.
      if (!(is.numeric(x) && is.numeric(rule$const) && length(x) == 1L &&
        is.finite(x) && x == rule$const)) {
        fail(paste("expected", as.character(rule$const)))
      }
    }
    return(rule$const)
  }
  type <- rule$type
  if (identical(type, "object")) {
    if (!is.list(x) || is.null(names(x)) || anyNA(names(x)) ||
      any(!nzchar(names(x))) || anyDuplicated(names(x))) {
      fail("expected a named object with unique keys")
    }
    required <- unlist(rule$required, use.names = FALSE)
    missing <- setdiff(required, names(x))
    if (length(missing)) .fims_spec_error(paste0(path, ".", missing[1]), "required field missing")
    if (!is.null(rule$minProperties) && length(x) < rule$minProperties) fail("too few properties")
    extra <- setdiff(names(x), names(rule$properties))
    if (identical(rule$additionalProperties, FALSE) && length(extra)) {
      .fims_spec_error(paste0(path, ".", extra[1]), "unsupported field")
    }
    keys <- c(intersect(names(rule$properties), names(x)), sort(extra))
    result <- setNames(vector("list", length(keys)), keys)
    for (key in keys) {
      if (!is.null(rule$propertyNames)) .fims_spec_walk(key, rule$propertyNames, paste0(path, ".", key))
      child <- rule$properties[[key]]
      if (is.null(child)) child <- rule$additionalProperties
      result[[key]] <- .fims_spec_walk(x[[key]], child, paste0(path, ".", key), strict_arrays)
    }
    return(result)
  }
  if (identical(type, "array")) {
    if ((!is.list(x) && (!is.atomic(x) || !is.null(dim(x)))) ||
      !is.null(names(x)) || (strict_arrays && !is.list(x)) || is.null(x)) {
      fail("expected an array")
    }
    if (!is.null(rule$minItems) && length(x) < rule$minItems) fail("too few array entries")
    if (!is.null(rule$maxItems) && length(x) > rule$maxItems) fail("too many array entries")
    if (isTRUE(rule$uniqueItems) && anyDuplicated(x)) fail("array entries must be unique")
    if (!length(x)) {
      return(list())
    }
    result <- lapply(seq_along(x), function(i) {
      .fims_spec_walk(
        x[[i]], rule$items, sprintf("%s[%d]", path, i), strict_arrays
      )
    })
    if (!is.null(rule$items$type) && rule$items$type %in% c("number", "integer", "string")) {
      return(unlist(result, use.names = FALSE))
    }
    return(result)
  }
  if (length(x) != 1L || is.list(x) || !is.null(dim(x)) || is.na(x)) fail("expected a nonmissing scalar")
  if (identical(type, "string")) {
    if (!is.character(x)) fail("expected a string")
    if (!is.null(rule$minLength) && nchar(x) < rule$minLength) fail("string is too short")
    if (!is.null(rule$pattern) && !grepl(rule$pattern, x, perl = TRUE)) fail("invalid identifier")
    return(unname(x))
  }
  if (type %in% c("number", "integer")) {
    if (!is.numeric(x) || !is.finite(x)) fail("expected a finite number")
    if (identical(type, "integer") && x != floor(x)) fail("expected an integer")
    for (bound in c("minimum", "maximum", "exclusiveMinimum")) {
      limit <- rule[[bound]]
      if (!is.null(limit) && switch(bound,
        minimum = x < limit,
        maximum = x > limit,
        exclusiveMinimum = x <= limit
      )) {
        fail(sprintf("violates %s %s", bound, limit))
      }
    }
    return(as.numeric(x))
  }
  fail("unsupported schema type")
}

.fims_spec_semantics <- function(s) {
  check <- function(ok, path, message) {
    if (!isTRUE(ok)) .fims_spec_error(path, message)
  }
  years <- s$dimensions$years
  ages <- s$dimensions$ages
  check(all(diff(years) == 1), "$.dimensions.years", "must be consecutive ascending years")
  check(ages[1] == 0 && all(diff(ages) == 1), "$.dimensions.ages", "must be consecutive ages starting at zero")
  length_biology <- s$biology$type == "vb_normal_length"
  vectors <- list(
    "$.fleet.selectivity" = s$fleet$selectivity,
    "$.observations.index.selectivity" = s$observations$index$selectivity
  )
  if (!length_biology) {
    vectors <- c(list(
      "$.biology.weight" = s$biology$weight,
      "$.biology.maturity" = s$biology$maturity
    ), vectors)
  }
  for (path in names(vectors)) check(length(vectors[[path]]) == length(ages), path, "must match the age axis")
  check(length(s$fleet$annual_fishing_mortality) == length(years), "$.fleet.annual_fishing_mortality", "must match the year axis")
  process <- s$recruitment$process
  check(identical(process$entry_years, years[-1]), "$.recruitment.process.entry_years", "must contain every year after the initial year, in order")
  refs <- list(
    "$.biology.natural_mortality" = s$biology$natural_mortality,
    "$.initialization.recruitment" = s$initialization$recruitment,
    "$.recruitment.R0" = s$recruitment$R0,
    "$.recruitment.steepness" = s$recruitment$steepness,
    "$.recruitment.process.sd" = process$sd,
    "$.observations.index.catchability" = s$observations$index$catchability
  )
  biology_refs <- list()
  if (length_biology) {
    for (component in c("growth", "length_weight", "maturity")) {
      for (key in if (component == "length_weight") c("alpha", "beta") else names(s$biology[[component]])) biology_refs[[paste0("$.biology.", component, ".", key)]] <- s$biology[[component]][[key]]
    }
    refs <- c(refs, biology_refs)
  }
  for (path in names(refs)) check(refs[[path]] %in% names(s$parameters), path, "unknown parameter ID")
  check(setequal(unlist(refs), names(s$parameters)), "$.parameters", "contains unused parameter IDs")
  check(s$initialization$recruitment == s$recruitment$R0, "$.initialization.recruitment", "must reference the same R0 as recruitment")
  estimated_sd <- s$schema_version %in% c("0.2.0", "0.3.0", "0.4.0", "0.5.0", "0.6.0", "0.7.0") && s$parameters[[process$sd]]$role == "estimated"
  fixed <- c(s$biology$natural_mortality, s$recruitment$steepness)
  if (!estimated_sd) fixed <- c(fixed, process$sd)
  free <- c(s$recruitment$R0, s$observations$index$catchability)
  if (estimated_sd) free <- c(free, process$sd)
  all_bio_ids <- unlist(biology_refs, use.names = FALSE)
  check(!anyDuplicated(c(fixed, free, all_bio_ids)), "$.parameters", "distinct scientific roles cannot share a parameter")
  for (id in fixed) {
    p <- s$parameters[[id]]
    check(p$role == "fixed", paste0("$.parameters.", id), "must be fixed in this specification version")
    check(p$value > 0, paste0("$.parameters.", id, ".value"), "must be positive")
  }
  h <- s$parameters[[s$recruitment$steepness]]$value
  check(h > .2 && h < 1, "$.recruitment.steepness", "must reference a value strictly between 0.2 and 1")
  for (id in free) check(s$parameters[[id]]$role == "estimated", paste0("$.parameters.", id), "must be estimated in this specification version")
  if (length_biology) {
    for (path in names(biology_refs)) {
      p <- s$parameters[[biology_refs[[path]]]]
      allowed_growth <- if (s$schema_version == "0.7.0") c("$.biology.growth.linf", "$.biology.growth.k", "$.biology.growth.cv", "$.biology.length_weight.alpha", "$.biology.length_weight.beta", "$.biology.maturity.l50", "$.biology.maturity.slope") else if (s$schema_version == "0.6.0") c("$.biology.growth.linf", "$.biology.growth.k", "$.biology.growth.cv", "$.biology.length_weight.alpha", "$.biology.length_weight.beta") else if (s$schema_version == "0.5.0") c("$.biology.growth.linf", "$.biology.growth.k", "$.biology.growth.cv") else if (s$schema_version == "0.4.0") c("$.biology.growth.linf", "$.biology.growth.k") else character()
      growth_unknown <- path %in% allowed_growth && p$role == "estimated"
      if (!growth_unknown) check(p$role == "fixed", path, "biological coefficients must be fixed in this version")
      if (path != "$.biology.growth.t0") check((if (growth_unknown) p$initial else p$value) > 0, path, "must reference a positive coefficient")
    }
    check(
      s$parameters[[s$biology$growth$t0]]$value < min(ages) + s$biology$evaluation_fraction,
      "$.biology.growth.t0", "must precede the first biological evaluation age"
    )
    check(all(diff(s$biology$length_edges) > 0), "$.biology.length_edges", "must be strictly increasing")
  }
  check(!process$id %in% names(s$parameters), "$.recruitment.process.id", "collides with a parameter ID")
  if (!length_biology) check(any(s$biology$weight * s$biology$maturity > 0), "$.biology.maturity", "must yield positive unfished spawning biomass")
  check(any(s$observations$index$selectivity > 0), "$.observations.index.selectivity", "must yield positive survey vulnerability")
  ids <- character()
  for (stream in c("catch", "index")) {
    samples <- s$observations[[stream]]$samples
    seen <- numeric()
    for (i in seq_along(samples)) {
      sample <- samples[[i]]
      path <- sprintf("$.observations.%s.samples[%d]", stream, i)
      check(sample$year %in% years, paste0(path, ".year"), "not on the year axis")
      check(!sample$year %in% seen, paste0(path, ".year"), "duplicate year in observation stream")
      check(!sample$sample_id %in% ids, paste0(path, ".sample_id"), "duplicate sample ID")
      if (stream == "catch") check(s$fleet$annual_fishing_mortality[match(sample$year, years)] > 0 && any(s$fleet$selectivity > 0), path, "positive catch datum has zero predicted catch")
      seen <- c(seen, sample$year)
      ids <- c(ids, sample$sample_id)
    }
  }
  if (!is.null(s$observations$length_at_age)) {
    for (i in seq_along(s$observations$length_at_age$samples)) {
      sample <- s$observations$length_at_age$samples[[i]]
      path <- sprintf("$.observations.length_at_age.samples[%d]", i)
      check(sample$year %in% years, paste0(path, ".year"), "not on the year axis")
      check(sample$age %in% ages, paste0(path, ".age"), "not on the age axis")
      check(length(sample$counts) == length(s$biology$length_edges) - 1, paste0(path, ".counts"), "must match length bins")
      check(sum(sample$counts) > 0, paste0(path, ".counts"), "sample must have positive total count")
      check(!sample$sample_id %in% ids, paste0(path, ".sample_id"), "duplicate sample ID")
      ids <- c(ids, sample$sample_id)
    }
    estimated_growth <- vapply(s$parameters[c(s$biology$growth$linf, s$biology$growth$k)], function(p) p$role == "estimated", logical(1))
    if (all(estimated_growth)) {
      check(
        length(unique(vapply(s$observations$length_at_age$samples, function(x) x$age, numeric(1)))) >= 2,
        "$.observations.length_at_age.samples", "estimating Linf and k requires at least two sampled ages; this is not sufficient proof of identification"
      )
    }
  }
  if (!is.null(s$observations$length_weight)) {
    samples <- s$observations$length_weight$samples
    for (i in seq_along(samples)) {
      sample <- samples[[i]]
      path <- sprintf("$.observations.length_weight.samples[%d]", i)
      check(sample$year %in% years, paste0(path, ".year"), "not on the year axis")
      check(!sample$sample_id %in% ids, paste0(path, ".sample_id"), "duplicate sample ID")
      ids <- c(ids, sample$sample_id)
    }
    estimated_weight <- vapply(s$parameters[c(s$biology$length_weight$alpha, s$biology$length_weight$beta)], function(p) p$role == "estimated", logical(1))
    if (all(estimated_weight)) {
      check(
        length(unique(vapply(samples, function(x) x$length, numeric(1)))) >= 2,
        "$.observations.length_weight.samples", "estimating weight scale and exponent requires at least two distinct lengths; this is not sufficient proof of identification"
      )
    }
  }
  if (!is.null(s$observations$maturity)) {
    samples <- s$observations$maturity$samples
    for (i in seq_along(samples)) {
      sample <- samples[[i]]
      path <- sprintf("$.observations.maturity.samples[%d]", i)
      check(sample$year %in% years, paste0(path, ".year"), "not on the year axis")
      check(sample$mature <= sample$examined, paste0(path, ".mature"), "cannot exceed examined count")
      check(!sample$sample_id %in% ids, paste0(path, ".sample_id"), "duplicate sample ID")
      ids <- c(ids, sample$sample_id)
    }
    estimated_maturity <- vapply(s$parameters[c(s$biology$maturity$l50, s$biology$maturity$slope)], function(p) p$role == "estimated", logical(1))
    if (all(estimated_maturity)) {
      check(
        length(unique(vapply(samples, function(x) x$length, numeric(1)))) >= 2,
        "$.observations.maturity.samples", "estimating L50 and slope requires at least two distinct lengths; this is not sufficient proof of identification"
      )
    }
    if (any(estimated_maturity)) {
      check(
        sum(vapply(samples, function(x) x$mature, numeric(1))) > 0 &&
          sum(vapply(samples, function(x) x$examined - x$mature, numeric(1))) > 0,
        "$.observations.maturity.samples", "estimated maturity requires both mature and immature fish; this is not sufficient to exclude separation"
      )
    }
  }
  invisible(TRUE)
}

#' Validate and normalize an experimental model specification
#'
#' Supports annual age-structured v0.1.0 through v0.7.0 contracts. These functions do
#' not compile a scientific graph or fit a model. No implicit defaults are added.
#' @param spec A nested R list following the model specification schema.
#' @param schema Optional schema path; NULL resolves the declared installed version.
#' @return `validate_model_specification()` returns invisible TRUE. The normalizer
#'   returns an ordinary nested list with canonical field/parameter/sample order,
#'   numeric axis vectors and parameter references preserved without duplication.
#' @export
normalize_model_specification <- function(spec, schema = NULL) {
  result <- .fims_spec_walk(spec, .fims_spec_schema_for(spec, schema))
  .fims_spec_semantics(result)
  for (stream in c("catch", "index")) {
    samples <- result$observations[[stream]]$samples
    result$observations[[stream]]$samples <- samples[order(vapply(samples, function(x) x$year, numeric(1)))]
  }
  if (!is.null(result$observations$length_at_age)) {
    samples <- result$observations$length_at_age$samples
    result$observations$length_at_age$samples <- samples[order(vapply(samples, function(x) x$sample_id, character(1)))]
  }
  if (!is.null(result$observations$length_weight)) {
    samples <- result$observations$length_weight$samples
    result$observations$length_weight$samples <- samples[order(vapply(samples, function(x) x$sample_id, character(1)))]
  }
  if (!is.null(result$observations$maturity)) {
    samples <- result$observations$maturity$samples
    result$observations$maturity$samples <- samples[order(vapply(samples, function(x) x$sample_id, character(1)))]
  }
  result
}

#' @rdname normalize_model_specification
#' @export
validate_model_specification <- function(spec, schema = NULL) {
  normalize_model_specification(spec, schema)
  invisible(TRUE)
}

#' Read an experimental model specification
#' @param path Path to a JSON model specification file.
#' @param schema Optional schema path; NULL resolves the declared installed version.
#' @return A validated, normalized nested list. Errors identify specification fields.
#' @export
read_model_specification <- function(path, schema = NULL) {
  if (!is.character(path) || length(path) != 1L || is.na(path) || !file.exists(path)) {
    .fims_spec_error("$", "model specification file does not exist")
  }
  spec <- tryCatch(jsonlite::fromJSON(path, simplifyVector = FALSE),
    error = function(e) .fims_spec_error("$", paste("cannot read JSON:", conditionMessage(e)))
  )
  spec <- .fims_spec_walk(spec, .fims_spec_schema_for(spec, schema), strict_arrays = TRUE)
  normalize_model_specification(spec, schema)
}
