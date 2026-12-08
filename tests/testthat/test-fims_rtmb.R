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
