# Offline: Rscript inst/rtmb/check-modules.R
source("inst/rtmb/load.R")
rtmb_load()
library(testthat)
context <- biology_context(0:5, seq(0, 120, 2), 0)
weight <- c(.1, .2, .5, 1, 2, 3)
maturity <- c(0, 0, .1, .5, .9, 1)
groups <- list(
  early = rtmb_group(rtmb_biology_empirical(weight, maturity), .2),
  late = rtmb_group(rtmb_biology_empirical(1.5 * weight, maturity), .35)
)
recruitment <- rtmb_recruitment_bh(1000, .7, c(early = .3, late = .7))
fleet <- rtmb_fleet(rtmb_selectivity("age_supplied", values = 1), 0, q = .01)
units <- list(length = "cm", weight = "kg", abundance = "fish", reproductive_output = "kg mature")
base_groups <- groups
base_recruitment <- recruitment
base_fleet <- fleet
make_model <- function(groups = base_groups, recruitment = base_recruitment, fleet = base_fleet,
                       timing = rtmb_timing("previous_year", 0, .5, 0)) {
  rtmb_population_model(context, 2000:2004, groups, recruitment, fleet, timing, units)
}
model <- make_model()
result <- rtmb_population(model)

test_that("named groups produce explicit axes and preserve unfished equilibrium", {
  expect_identical(dim(result$numbers_begin), c(5L, 6L, 2L))
  expect_identical(names(dimnames(result$numbers_begin)), c("year", "age", "group"))
  expect_identical(dimnames(result$numbers_begin)$group, c("early", "late"))
  expect_equal(result$spawning, rep(result$equilibrium$b0, 5))
  expect_equal(result$recruitment, rep(1000, 5))
  for (g in seq_along(groups)) {
    m <- groups[[g]]$mortality
    n <- 1000 * recruitment$parameters$fractions[g] * exp(-m * context$ages)
    n[6] <- n[6] / (1 - exp(-m))
    expect_equal(unname(result$numbers_begin[1, , g]), unname(n))
    expect_equal(unname(result$next_numbers[, g]), unname(n))
  }
  expect_equal(
    result$natural_deaths_at_age + result$survivors_at_age + result$catch_numbers_at_age,
    result$numbers_begin
  )
  expect_equal(result$catch_weight, rep(0, 5))
  expect_false(result$next_recruitment_pending)
  expect_equal(result$recruitment_entry_year, 2001:2005)
  expect_identical(result$units, units)
})
test_that("same-year timing is explicit and marks pending next-year births", {
  same <- make_model(timing = rtmb_timing("same_year", 0, .5, 0))
  same_result <- rtmb_population(same)
  expect_equal(same_result$numbers_begin, result$numbers_begin)
  expect_true(same_result$next_recruitment_pending)
  expect_equal(same_result$recruitment_entry_year, 2000:2004)
  expect_equal(unname(same_result$next_numbers[1, ]), c(0, 0))
  expect_equal(same_result$next_numbers[-1, ], result$next_numbers[-1, ])
})
test_that("constructors reject incompatible dimensions and recruitment conventions", {
  swapped <- recruitment
  swapped$parameters$fractions <- rev(swapped$parameters$fractions)
  expect_error(make_model(recruitment = swapped), "name groups")
  wrong_sum <- recruitment
  wrong_sum$parameters$fractions[] <- .6
  expect_error(make_model(recruitment = wrong_sum), "sum to one")
  wrong_fleet <- fleet
  wrong_fleet$parameters$values <- c(.1, .2, .3)
  expect_error(make_model(fleet = wrong_fleet), "fleet values")
  expect_error(make_model(timing = rtmb_timing("same_year", .5)), "start-of-year")
  birth_mature <- groups
  birth_mature$early$biology$parameters$maturity[1] <- .1
  expect_error(
    make_model(groups = birth_mature, timing = rtmb_timing("same_year", 0)),
    "nonreproductive age-zero"
  )
  length_fleet <- rtmb_fleet(rtmb_selectivity("length_logistic", 40, .2), .1)
  expect_error(make_model(fleet = length_fleet), "length distributions")
  invalid <- groups
  invalid$late$mortality <- c(.2, .3)
  expect_error(make_model(groups = invalid), "mortality")
  invalid <- groups
  invalid$late$biology$parameters$maturity[2] <- 2
  expect_error(make_model(groups = invalid), "maturity")
  unnamed <- groups
  names(unnamed) <- NULL
  expect_error(make_model(groups = unnamed), "unique nonempty names")
})
test_that("catch-conditioned and prescribed-F modules produce the same attainable trajectory", {
  fished <- fleet
  fished$parameters$values <- c(0, .1, .2, .3, .15)
  prescribed <- rtmb_population(make_model(fleet = fished))
  conditioned <- rtmb_fleet(fleet$selectivity, prescribed$catch_weight, mode = "bounded_root")
  solved <- rtmb_population(make_model(fleet = conditioned))
  expect_equal(solved$annual_f, fished$parameters$values, tolerance = 1e-8)
  expect_equal(solved$numbers_begin, prescribed$numbers_begin, tolerance = 1e-8)
  expect_equal(solved$spawning, prescribed$spawning, tolerance = 1e-8)
  expect_equal(solved$catch_shortfall, rep(0, 5), tolerance = 1e-8)
})
test_that("mixed biology modules support separately supplied AD parameters", {
  mixed <- groups
  vb_parameters <- biology_example_parameters()
  vb_parameters$fecundity_per_weight <- 1
  mixed$early$biology <- rtmb_biology_vb(vb_parameters)
  fished <- fleet
  fished$parameters$values <- .2
  mixed_model <- make_model(groups = mixed, fleet = fished)
  objective <- function(par) {
    parameters <- mixed_model$parameters
    parameters$recruitment$r0 <- exp(par$log_r0)
    parameters$mortality$early <- exp(par$log_m)
    parameters$biology$late$weight <- 1.5 * weight * exp(par$log_weight)
    output <- rtmb_population(mixed_model, parameters)
    log(sum(output$numbers_begin)) + log(sum(output$spawning)) + log(sum(output$catch_weight))
  }
  initial <- list(log_r0 = log(1000), log_m = log(.2), log_weight = 0)
  obj <- RTMB::MakeADFun(objective, initial, silent = TRUE)
  x <- obj$par
  numerical <- vapply(seq_along(x), function(i) {
    upper <- lower <- x
    upper[i] <- upper[i] + 1e-5
    lower[i] <- lower[i] - 1e-5
    (obj$fn(upper) - obj$fn(lower)) / 2e-5
  }, numeric(1))
  expect_equal(as.numeric(obj$gr(x)), numerical, tolerance = 1e-5)
  expect_equal(obj$fn(x), objective(initial), tolerance = 1e-10)
  expect_equal(mixed_model$parameters$recruitment$r0, 1000)
})
test_that("length selection integrates weight jointly and validates numerical products", {
  length_groups <- list(stock = rtmb_group(rtmb_biology_vb(biology_example_parameters()), .2))
  length_model <- rtmb_population_model(
    context, 2000:2004, length_groups,
    rtmb_recruitment_bh(1000, .7, c(stock = 1)),
    rtmb_fleet(rtmb_selectivity("length_logistic", 40, .2), .2)
  )
  output <- rtmb_population(length_model)
  expect_true(all(output$products$stock$selected_weight >= output$products$stock$fleet$mean_weight))
  invalid <- length_model$parameters
  invalid$fleet$selectivity$location <- 1e6
  expect_error(rtmb_validate_model(length_model, invalid), "selected weight")
})
test_that("a one-year one-age model retains all array dimensions", {
  one <- rtmb_population_model(
    biology_context(1, 0:10), 2000,
    list(stock = rtmb_group(rtmb_biology_empirical(1, 1), .2)),
    rtmb_recruitment_bh(1000, .7, c(stock = 1)),
    rtmb_fleet(rtmb_selectivity("age_supplied", values = 1), 0)
  )
  output <- rtmb_population(one)
  expect_identical(dim(output$numbers_begin), c(1L, 1L, 1L))
  expect_equal(unname(output$next_numbers[1, 1]), 1000 / (1 - exp(-.2)))
})
test_that("loader supports isolated environments without loading the FIMS DLL", {
  target <- new.env(parent = globalenv())
  before <- names(getLoadedDLLs())
  rtmb_load(envir = target)
  expect_true(exists("rtmb_population_model", envir = target, inherits = FALSE))
  expect_identical(environment(target$rtmb_population), target)
  expect_identical(names(getLoadedDLLs()), before)
})


test_that("runtime shape validation prevents parameter recycling on a tape", {
  parameters <- model$parameters
  parameters$fleet$values <- c(.1, .2)
  expect_error(rtmb_population(model, parameters), "parameter shape")
  parameters <- model$parameters
  parameters$recruitment$fractions <- unname(parameters$recruitment$fractions)
  expect_error(rtmb_population(model, parameters), "name groups")
  parameters <- model$parameters
  parameters$biology$late$weight <- matrix(weight, 2, 3)
  expect_error(rtmb_population(model, parameters), "parameter shape")
})
