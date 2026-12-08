#' @description The experimental loader reports missing or unsupported RTMB.
test_that("the RTMB loader explains its optional dependency", {
  loader <- fims_rtmb
  environment(loader) <- list2env(
    list(requireNamespace = function(...) FALSE),
    parent = environment(fims_rtmb)
  )
  expect_error(loader(), "require RTMB >= 1.7", fixed = TRUE)
})

#' @description A missing installed source directory produces an actionable error.
test_that("the RTMB loader detects an incomplete installation", {
  skip_if_not_installed("RTMB", minimum_version = "1.7")
  loader <- fims_rtmb
  environment(loader) <- list2env(
    list(system.file = function(...) ""), parent = environment(fims_rtmb)
  )
  expect_error(loader(), "source directory is incomplete", fixed = TRUE)
})

#' @description Loaded tools run independently of caller bindings and other loads.
test_that("the package RTMB entry point supports isolated predictions and gradients", {
  skip_if_not_installed("RTMB", minimum_version = "1.7")
  tools <- fims_rtmb()
  other <- fims_rtmb()
  expect_identical(parent.env(tools), baseenv())
  expect_identical(environment(tools$rtmb_population), tools)
  tools$biology_example_parameters <- function() stop("changed first environment")
  expect_type(other$biology_example_parameters(), "list")

  model <- with(other, rtmb_population_model(
    biology_context(0:5, seq(0, 120, 2)), 2000:2002,
    list(stock = rtmb_group(rtmb_biology_vb(biology_example_parameters()), .2)),
    rtmb_recruitment_bh(1000, .75, c(stock = 1)),
    rtmb_fleet(rtmb_selectivity("age_logistic", 3, 1), .2)
  ))
  prediction <- other$rtmb_population(model)
  expect_identical(dim(prediction$numbers_begin), c(3L, 6L, 1L))
  expect_true(all(is.finite(prediction$catch_weight)))
  expect_true(all(prediction$catch_weight > 0))

  objective <- function(par) {
    parameters <- model$parameters
    parameters$recruitment$r0 <- exp(par$log_r0)
    log(sum(other$rtmb_population(model, parameters)$spawning))
  }
  obj <- RTMB::MakeADFun(objective, list(log_r0 = log(1000)), silent = TRUE)
  expect_equal(unname(obj$gr(obj$par)), 1, tolerance = 1e-8, ignore_attr = TRUE)
})

#' @description Mixed fixed and estimated groups retain AD classes in isolation.
test_that("isolated tools concatenate fixed and estimated biological groups", {
  skip_if_not_installed("RTMB", minimum_version = "1.7")
  tools <- fims_rtmb()
  model <- with(tools, rtmb_population_model(
    biology_context(0:5, seq(0, 120, 2)), 2000:2002,
    list(
      fixed = rtmb_group(rtmb_biology_empirical(1, 1), .2),
      estimated = rtmb_group(rtmb_biology_empirical(2, 1), .3)
    ),
    rtmb_recruitment_bh(1000, .75, c(fixed = .5, estimated = .5)),
    rtmb_fleet(rtmb_selectivity("age_supplied", values = 1), .2)
  ))
  objective <- function(par) {
    parameters <- model$parameters
    parameters$biology$estimated$weight <- exp(par$log_weight)
    prediction <- tools$rtmb_population(model, parameters)
    log(sum(prediction$spawning)) + log(sum(prediction$catch_weight))
  }
  initial <- list(log_weight = log(2))
  obj <- RTMB::MakeADFun(objective, initial, silent = TRUE)
  delta <- 1e-5
  numerical <- (objective(list(log_weight = log(2) + delta)) -
    objective(list(log_weight = log(2) - delta))) / (2 * delta)
  expect_equal(as.numeric(obj$gr(obj$par)), numerical, tolerance = 1e-6)
  expect_equal(obj$fn(obj$par), objective(initial), tolerance = 1e-10)
})
