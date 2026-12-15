.science_schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.1.schema.json")
.science_example <- testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-catch-at-age-iid.json")
.science_case <- testthat::test_path("..", "..", "inst", "scientific-model", "reference-cases", "reference-catch-at-age-v0.1.json")
.science_graph <- function() compile_scientific_model(read_model_specification(.science_example, .science_schema), .science_schema)
.science_eval <- function(g = .science_graph(), p = c(recruitment.R0 = 1000, survey.q = .01), u = setNames(rep(0, 9), 2001:2009)) evaluate_scientific_model(g, p, u, .science_schema)

test_that("scientific graph preserves identities, time lags and source paths", {
  g <- .science_graph()
  expect_s3_class(g, "fims_scientific_model")
  expect_identical(g, compile_scientific_model(g$model, .science_schema))
  expect_length(g$parameters, 5)
  r0 <- Filter(function(p) p$id == "recruitment.R0", g$parameters)[[1]]
  expect_equal(r0$source_paths, c("$.parameters.recruitment.R0", "$.recruitment.R0", "$.initialization.recruitment"))
  expect_length(g$equations, 8)
  expect_length(g$factors, 29)
  expect_false(anyDuplicated(vapply(g$factors, function(f) f$id, character(1))) > 0)
  expect_equal(g$temporal_edges[[1]], list(from = "spawning.biomass", to = "recruitment.bh", year_lag = 1))
  expect_equal(g$latent_process$coordinates, as.numeric(2001:2009))
  expect_equal(g$axes$entry_year, as.numeric(2001:2009))
  expect_equal(g$temporal_edges[[3]]$year_lag, 0)
  expect_true(all(unlist(lapply(g$equations, function(e) e$output_axes)) %in% names(g$axes)))
  expect_true(all(vapply(g$factors, function(f) nzchar(f$source_path), logical(1))))
  # Data-only graph: no closures, environments or external pointers.
  pure <- function(x) if (is.list(x)) all(vapply(x, pure, logical(1))) else is.atomic(x)
  expect_true(pure(g))
  expect_length(g$priors, 0)
})

test_that("every numeric state and factor agrees with the independent Python case", {
  reference <- jsonlite::fromJSON(.science_case, simplifyVector = FALSE)
  x <- .science_eval()
  close <- function(a, b) expect_true(all(abs(a - b) <= pmax(1e-9, 1e-12 * abs(b))))
  close(x$unfished_spawning_biomass, reference$unfished_spawning_biomass)
  for (i in seq_along(reference$trajectory)) {
    row <- reference$trajectory[[i]]
    expect_equal(rownames(x$numbers_start)[i], as.character(row$year))
    close(x$numbers_start[i, ], unlist(row$numbers_start))
    close(x$spawning_biomass[i], row$spawning_biomass)
    close(x$catch_biomass[i], row$catch_biomass)
    close(x$index[i], row$index)
  }
  expect_identical(colnames(x$numbers_start), as.character(0:10))
  for (i in seq_along(reference$factors)) {
    expect_identical(x$factors[[i]]$id, reference$factors[[i]]$id)
    close(x$factors[[i]]$negative_log_density, reference$factors[[i]]$negative_log_density)
  }
  close(x$joint_negative_log_density, reference$joint_negative_log_density)
  expect_equal(x$joint_negative_log_density, sum(vapply(x$factors, function(f) f$negative_log_density, numeric(1))))
})

test_that("native deviations, parameter IDs and sharing control scientific results", {
  x <- .science_eval()
  twice <- .science_eval(p = c(survey.q = .02, recruitment.R0 = 1000))
  expect_equal(twice$index, 2 * x$index)
  expect_identical(twice$numbers_start, x$numbers_start)
  expect_identical(twice$catch_biomass, x$catch_biomass)
  u <- setNames(rep(0, 9), 2001:2009)
  u["2001"] <- .3
  changed <- .science_eval(u = u)
  expect_equal(changed$numbers_start[1, ], x$numbers_start[1, ])
  expect_equal(changed$numbers_start[2, 1], x$numbers_start[2, 1] * exp(.3))
  expect_equal(changed$numbers_start[2, -1], x$numbers_start[2, -1])
  expect_equal(changed$factors[[21]]$negative_log_density - x$factors[[21]]$negative_log_density, .5)
  s <- .science_graph()$model
  s$parameters$stock.R0 <- s$parameters$recruitment.R0
  s$parameters$recruitment.R0 <- NULL
  s$initialization$recruitment <- s$recruitment$R0 <- "stock.R0"
  g <- compile_scientific_model(s, .science_schema)
  renamed <- .science_eval(g, p = c(stock.R0 = 1000, survey.q = .01))
  expect_identical(renamed, x)
})

test_that("invalid execution coordinates and altered graphs fail explicitly", {
  expect_error(.science_eval(p = c(recruitment.R0 = 1000)), "parameters: supply exactly")
  expect_error(.science_eval(p = c(recruitment.R0 = 1000, survey.q = .01, biology.M = .2)), "parameters: supply exactly")
  expect_error(.science_eval(p = c(recruitment.R0 = -1, survey.q = .01)), "positive")
  expect_error(.science_eval(u = rep(0, 9)), "deviations: supply exactly")
  expect_error(.science_eval(u = setNames(rep(0, 9), 2000:2008)), "deviations: supply exactly")
  expect_error(.science_eval(u = setNames(c(Inf, rep(0, 8)), 2001:2009)), "finite")
  g <- .science_graph()
  g$equations[[1]]$expression <- "different science"
  expect_error(.science_eval(g), "compiled fields were changed")
  g <- .science_graph()
  g$factors[[1]]$constants <- "omitted"
  expect_error(.science_eval(g), "compiled fields were changed")
  s <- .science_graph()$model
  s$observations$catch$samples[[1]]$sample_id <- "recruitment.dev.y2001"
  expect_error(compile_scientific_model(s, .science_schema), "collides with a generated process-factor ID")
})

test_that("minimum axes and partially observed catch handle boundary events", {
  s <- .science_graph()$model
  s$dimensions$years <- 2000:2001
  s$dimensions$ages <- 0:1
  s$recruitment$process$entry_years <- 2001
  s$biology$weight <- c(.1, .25)
  s$biology$maturity <- c(0, 1)
  s$fleet$selectivity <- s$observations$index$selectivity <- c(.1, 1)
  s$fleet$annual_fishing_mortality <- c(0, .1)
  s$observations$catch$samples <- s$observations$catch$samples[2]
  s$observations$index$samples <- s$observations$index$samples[1:2]
  g <- compile_scientific_model(s, .science_schema)
  x <- .science_eval(g, u = c(`2001` = 0))
  expect_equal(dim(x$numbers_start), c(2L, 2L))
  expect_equal(unname(x$catch_biomass[1]), 0)
  expect_equal(unname(x$numbers_start[2, 2]), sum(x$numbers_start[1, ] * exp(-.2)))
  expect_equal(unname(x$recruitment[2]), 1000 * exp(-.3^2 / 2))
  expect_length(x$factors, 4)
})

test_that("generated report names equations, measures and normalized source paths", {
  report <- scientific_model_report(.science_graph(), .science_schema)
  expect_true(any(grepl("recruitment.bh", report, fixed = TRUE)))
  expect_true(any(grepl("native log recruitment deviations", report, fixed = TRUE)))
  expect_true(any(grepl("$.initialization.recruitment", report, fixed = TRUE)))
  expect_true(any(grepl("constants included", report, fixed = TRUE)))
  expect_true(any(grepl("no integration or optimization", report, fixed = TRUE)))
})
