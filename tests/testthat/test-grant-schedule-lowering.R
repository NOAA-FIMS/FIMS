.grant_example <- function(stem, version) {
  schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", paste0("model-spec-v", version, ".schema.json"))
  spec <- read_model_specification(testthat::test_path("..", "..", "inst", "model-specification", "examples", paste0(stem, ".json")), schema)
  list(spec = spec, schema = schema)
}
.grant_plan <- function(fixed_sigma = TRUE) {
  x <- .grant_example("reference-estimated-sd", "0.2")
  request <- jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "reference-estimated-sd-marginal-likelihood.json"), simplifyVector = FALSE)
  if (fixed_sigma) {
    id <- x$spec$recruitment$process$sd
    x$spec$parameters[[id]] <- list(role = "fixed", value = .3)
    request$free_parameters <- Filter(function(p) p$id != id, request$free_parameters)
  }
  list(plan = compile_inference_target(compile_scientific_model(x$spec, x$schema), request, x$schema), schema = x$schema)
}

test_that("Grant lowering preserves scientific identities and likelihood measures", {
  x <- .grant_plan()
  original <- x$plan
  lowered <- .fims_lower_grant_schedule(x$plan, x$schema)
  expect_identical(x$plan, original)
  expect_identical(lowered, .fims_lower_grant_schedule(x$plan, x$schema))
  expect_identical(lowered$manifest$coordinates, x$plan$coordinates)
  expect_identical(lowered$manifest$graph_fingerprint, x$plan$manifest$graph_fingerprint)
  expect_length(lowered$manifest$factor_sources, length(x$plan$graph$factors))
  expect_identical(lapply(lowered$factors, `[[`, "measure"), lapply(x$plan$graph$factors, `[[`, "measure"))
  expect_identical(lapply(lowered$factors, `[[`, "source_path"), lapply(x$plan$graph$factors, `[[`, "source_path"))
  observations <- Filter(function(f) f$kind == "observation", lowered$factors)
  sd <- vapply(observations, `[[`, numeric(1), "sd_log")
  expect_equal(exp(vapply(observations, `[[`, numeric(1), "backend_log_sd")), sd)
  expect_equal(vapply(observations, `[[`, numeric(1), "meanlog_offset"), -sd^2 / 2)
})

test_that("Grant schedule places biological events and year boundaries explicitly", {
  x <- .grant_plan()
  core_before <- getOption("fims.core")
  lowered <- .fims_lower_grant_schedule(x$plan, x$schema)
  expect_identical(getOption("fims.core"), core_before)
  expect_length(lowered$schedule$events, 60)
  events <- lowered$schedule$events[[1]]
  expect_equal(vapply(events, `[[`, numeric(1), "fraction"), c(0, .25, .5, 1, 1, 1))
  expect_equal(vapply(events, `[[`, character(1), "run"), c("mortality", "spawning_output", "survey", "catch", "ageing", "recruitment"))
  expect_equal(lowered$manifest$state_years, 1980:2039)
  expect_equal(names(x$plan$initial$u), as.character(1981:2039))
})

test_that("Grant first slice rejects unsupported science with source locations", {
  x <- .grant_plan(FALSE)
  expect_error(.fims_lower_grant_schedule(x$plan, x$schema), "$request.free_parameters", fixed = TRUE)
  x <- .grant_example("reference-vb-biology", "0.3")
  request <- jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "reference-vb-biology-marginal-likelihood.json"), simplifyVector = FALSE)
  plan <- compile_inference_target(compile_scientific_model(x$spec, x$schema), request, x$schema)
  expect_error(.fims_lower_grant_schedule(plan, x$schema), "$.biology.type", fixed = TRUE)
})
