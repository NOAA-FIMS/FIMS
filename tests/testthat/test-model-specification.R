# These checks need jsonlite but neither RTMB nor a compiled objective.
.spec_schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.1.schema.json")
.spec_example <- testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-catch-at-age-iid.json")
.spec_raw <- function() jsonlite::fromJSON(.spec_example, simplifyVector = FALSE)
.spec_normalize <- function(x) normalize_model_specification(x, .spec_schema)

test_that("complete example normalizes without changing scientific values", {
  s <- read_model_specification(.spec_example, .spec_schema)
  expect_true(validate_model_specification(s, .spec_schema))
  expect_identical(.spec_normalize(s), s)
  expect_identical(s$dimensions$years, as.numeric(2000:2009))
  expect_identical(s$dimensions$ages, as.numeric(0:10))
  expect_identical(s$recruitment$process$entry_years, as.numeric(2001:2009))
  expect_identical(s$initialization$recruitment, s$recruitment$R0)
  expect_length(s$parameters, 5)
  expect_length(s$priors, 0)
  expect_equal(
    s$observations$catch$samples[[1]]$value,
    .spec_raw()$observations$catch$samples[[1]]$value
  )
})

test_that("equivalent field, parameter and sample orders normalize identically", {
  s <- .spec_raw()
  reordered <- s[rev(names(s))]
  reordered$parameters <- s$parameters[rev(names(s$parameters))]
  reordered$biology <- s$biology[rev(names(s$biology))]
  reordered$observations$catch$samples <- rev(s$observations$catch$samples)
  expect_identical(.spec_normalize(reordered), .spec_normalize(s))
  native <- .spec_normalize(s)
  expect_identical(.spec_normalize(native), .spec_normalize(s))
  expect_identical(s, .spec_raw()) # no mutation of caller's input
})

test_that("structural errors identify user field paths", {
  s <- .spec_raw()
  s$optimizer <- "nlminb"
  expect_error(.spec_normalize(s), "\\$\\.optimizer: unsupported field")
  s <- .spec_raw()
  s$units$biomass <- "tonnes"
  expect_error(.spec_normalize(s), "\\$\\.units\\.biomass: expected kg")
  s <- .spec_raw()
  s$biology$weight <- NULL
  expect_error(.spec_normalize(s), "\\$\\.biology\\.weight: required")
  s <- .spec_raw()
  s$parameters[[1]]$initial <- Inf
  expect_error(.spec_normalize(s), "\\$\\.parameters\\.recruitment.R0:")
  s <- .spec_raw()
  s$biology$weight[[1]] <- NA_real_
  expect_error(.spec_normalize(s), "\\$\\.biology\\.weight\\[1\\]")
  s <- .spec_raw()
  s$timing$spawning_fraction <- 2
  expect_error(.spec_normalize(s), "\\$\\.timing\\.spawning_fraction")
  s <- .spec_raw()
  s$schema_version <- "0.2.0"
  expect_error(.spec_normalize(s), "\\$\\.schema_version")
  s <- .spec_raw()
  names(s)[2] <- names(s)[1]
  expect_error(.spec_normalize(s), "unique keys")
})

test_that("scientific coordinate and parameter errors fail before computation", {
  s <- .spec_raw()
  s$biology$weight <- s$biology$weight[-1]
  expect_error(.spec_normalize(s), "\\$\\.biology\\.weight: must match the age axis")
  s <- .spec_raw()
  s$dimensions$ages[[2]] <- 1.5
  expect_error(.spec_normalize(s), "\\$\\.dimensions\\.ages\\[2\\]: expected an integer")
  s <- .spec_raw()
  s$dimensions$years <- rev(s$dimensions$years)
  expect_error(.spec_normalize(s), "\\$\\.dimensions\\.years: must be consecutive")
  s <- .spec_raw()
  s$recruitment$R0 <- "unknown"
  expect_error(.spec_normalize(s), "\\$\\.recruitment\\.R0: unknown parameter ID")
  s <- .spec_raw()
  s$initialization$recruitment <- "survey.q"
  expect_error(.spec_normalize(s), "\\$\\.initialization\\.recruitment: must reference")
  s <- .spec_raw()
  s$parameters$unused <- list(role = "fixed", value = 1)
  expect_error(.spec_normalize(s), "\\$\\.parameters: contains unused")
  s <- .spec_raw()
  s$parameters$biology.M$value <- 0
  expect_error(.spec_normalize(s), "\\$\\.parameters\\.biology.M\\.value: must be positive")
  s <- .spec_raw()
  s$parameters$recruitment.h$value <- 1.1
  expect_error(.spec_normalize(s), "\\$\\.recruitment\\.steepness")
  s <- .spec_raw()
  s$parameters$recruitment.sigma <- list(role = "estimated", support = "positive", initial = .3)
  expect_error(.spec_normalize(s), "recruitment.sigma: must be fixed")
  s <- .spec_raw()
  s$recruitment$process$entry_years <- s$dimensions$years
  expect_error(.spec_normalize(s), "\\$\\.recruitment\\.process\\.entry_years")
  s <- .spec_raw()
  s$recruitment$process$id <- "survey.q"
  expect_error(.spec_normalize(s), "\\$\\.recruitment\\.process\\.id: collides")
  s <- .spec_raw()
  s$biology$maturity <- rep(0, 11)
  expect_error(.spec_normalize(s), "positive unfished spawning biomass")
})

test_that("observations have explicit sample identity, year and support", {
  s <- .spec_raw()
  s$observations$index$samples[[1]]$sample_id <- "catch.y2000"
  expect_error(.spec_normalize(s), "\\$\\.observations\\.index\\.samples\\[1\\]\\.sample_id: duplicate")
  s <- .spec_raw()
  s$observations$catch$samples[[1]]$year <- 1999
  expect_error(.spec_normalize(s), "samples\\[1\\]\\.year: not on the year axis")
  s <- .spec_raw()
  s$observations$catch$samples[[2]]$year <- 2000
  expect_error(.spec_normalize(s), "samples\\[2\\]\\.year: duplicate year")
  s <- .spec_raw()
  s$observations$catch$samples[[1]]$value <- 0
  expect_error(.spec_normalize(s), "samples\\[1\\]\\.value")
  s <- .spec_raw()
  s$fleet$annual_fishing_mortality[[1]] <- 0
  expect_error(.spec_normalize(s), "positive catch datum has zero predicted catch")
  s$observations$catch$samples <- s$observations$catch$samples[-1]
  expect_true(validate_model_specification(s, .spec_schema))
  s <- .spec_raw()
  s$observations$index$selectivity <- rep(0, 11)
  expect_error(.spec_normalize(s), "positive survey vulnerability")
})

test_that("JSON array syntax is strict and round trips preserve meaning", {
  path <- tempfile(fileext = ".json")
  on.exit(unlink(path))
  raw <- .spec_raw()
  jsonlite::write_json(raw, path, auto_unbox = TRUE, digits = NA)
  # jsonlite serializes doubles to about 15 significant digits.
  expect_equal(read_model_specification(path, .spec_schema), .spec_normalize(raw),
    tolerance = 1e-14
  )
  # A JSON number is not an array, even for a one-element latent axis.
  raw$recruitment$process$entry_years <- 2001
  jsonlite::write_json(raw, path, auto_unbox = TRUE, digits = NA)
  expect_error(read_model_specification(path, .spec_schema), "entry_years: expected an array")
  writeLines('{"bad":', path)
  expect_error(read_model_specification(path, .spec_schema), "cannot read JSON")
})
