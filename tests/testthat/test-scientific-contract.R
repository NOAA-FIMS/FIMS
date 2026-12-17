test_that("explicit empirical forms retain endpoint fractions", {
  age <- 0:2
  fraction <- c(0, .5, 1)
  expect_identical(maturity_forms$Empirical$evaluate(age, fraction), fraction)
  expect_identical(selectivity_forms$Empirical$evaluate(age, fraction), fraction)
  expect_error(empirical_fraction(age, 1), "one fraction per age")
})

test_that("arithmetic lognormal density includes the observed-data measure", {
  y <- c(10, 20)
  mu <- c(9, 22)
  sd <- c(.1, .3)
  expect_equal(arithmetic_lognormal_lpdf(y, mu, log(sd)),
    stats::dlnorm(y, log(mu) - sd^2 / 2, sd, log = TRUE), tolerance = 1e-12)
  expect_equal(arithmetic_lognormal_lpdf(c(10, NA), mu, log(sd))[2], 0)
})

test_that("native scientific contract validates fixed process identity", {
  contract <- list(version = "0.1.0", reproductive_measure = "all_mature_biomass",
    recruitment_mean = "arithmetic", fixed_process_sd = .3)
  rows <- tibble::tibble(module_name = "Recruitment", label = c("log_sd", "log_devs"),
    estimation_type = c("constant", "random_effects"), value = c(log(.3), 0))
  expect_true(check_scientific_contract(contract, rows, "schedule"))
  expect_error(check_scientific_contract(contract, rows, "catch_at_age"), "Schedule")
  changed <- contract
  changed$fixed_process_sd <- .4
  expect_error(check_scientific_contract(changed, rows, "schedule"), "process SD")
  changed <- rows
  changed$estimation_type[1] <- "fixed_effects"
  expect_error(check_scientific_contract(contract, changed, "schedule"), "process SD")
  changed <- contract
  changed$recruitment_mean <- "typo"
  old_core <- getOption("fims.core")
  expect_error(initialize_fims(rows, data = NULL, core = "schedule", scientific_contract = changed), "unsupported variant")
  expect_identical(getOption("fims.core"), old_core)
})

test_that("explicit units cannot silently mix kilograms and metric tons", {
  rows <- tibble::tibble(type = c("catch", "index", "weight_at_age"),
    fleet = c("fishery", "survey", NA), unit = c("kg", "relative", "kg"))
  expect_true(validate_catch_and_index_units(rows))
  changed <- rows
  changed$unit[3] <- "mt"
  expect_error(validate_catch_and_index_units(changed), "consistent mass unit")
  changed <- rows
  changed$unit[1] <- "relative"
  expect_error(validate_catch_and_index_units(changed), "indices only")
})
