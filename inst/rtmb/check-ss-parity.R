# Offline: Rscript inst/rtmb/check-ss-parity.R
# Requires RTMB and testthat, not SS or r4ss.
source("inst/rtmb/biology.R")
source("inst/rtmb/population.R")
source("inst/rtmb/fims-parity.R")
source("inst/rtmb/ss-parity.R")
library(testthat)
fixture <- readRDS("inst/rtmb/fixtures/ss-reference.rds")
actual <- ss_parity_predict(fixture$spec)
comparison <- ss_parity_comparison(actual, fixture$expected)

test_that("SS baseline pins executable, model inputs, and invocation", {
  expect_identical(fixture$schema_version, 1L)
  expect_identical(fixture$provenance$release, "v3.30.26")
  expect_equal(nchar(fixture$provenance$executable_sha256), 64)
  expect_identical(fixture$provenance$arguments, c("-stopph", "0", "-nohess"))
  expect_equal(nchar(fixture$provenance$upstream_model_commit), 40)
  for (name in names(fixture$inputs)) {
    expect_identical(
      readLines(file.path("inst/rtmb/fixtures/ss3-simple", name)),
      fixture$inputs[[name]]
    )
  }
})
test_that("shared biology and equilibrium match SS at report precision", {
  expect_equal(nrow(comparison), 26)
  for (i in seq_len(nrow(comparison))) {
    expect_true(comparison$pass[i], info = paste(
      comparison$quantity[i],
      "scaled error:", comparison$max_scaled_error[i]
    ))
  }
})
test_that("SS-specific offsets and maturity thresholds remain isolated", {
  spec <- fixture$spec
  expect_identical(spec$ss_spawning_offset, .1)
  # The generic BH kernel still satisfies R(0)=0; SS adds its offset externally.
  eq <- list(b0 = actual$b0, r0 = spec$r0)
  expect_equal(population_recruitment_bh(0, eq, spec$steepness), 0)
  expect_gt(population_recruitment_bh(.1, eq, spec$steepness), 0)
  expect_equal(actual$female_reproductive_output[spec$ages < spec$first_mature_age], 0)
  expect_gt(actual$female_maturity[1], 0)
  spec$ss_spawning_offset <- 0
  altered <- ss_parity_comparison(ss_parity_predict(spec), fixture$expected)
  expect_false(altered$pass[altered$quantity == "expected_recruitment"])
})
test_that("comparison detects sex scaling, maturity-sign and ALK-order errors", {
  spec <- fixture$spec
  spec$sex_fraction <- c(1, 0)
  altered <- ss_parity_comparison(ss_parity_predict(spec), fixture$expected)
  expect_false(altered$pass[altered$quantity == "b0"])
  spec <- fixture$spec
  spec$biology[[1]]$maturity_slope <- -spec$biology[[1]]$maturity_slope
  altered <- ss_parity_comparison(ss_parity_predict(spec), fixture$expected)
  expect_false(altered$pass[altered$quantity == "female_maturity"])
  swapped <- actual
  swapped$sex1_alk_begin <- rev(swapped$sex1_alk_begin)
  altered <- ss_parity_comparison(swapped, fixture$expected)
  expect_false(altered$pass[altered$quantity == "sex1_alk_begin"])
})
cat(
  "Compared", nrow(comparison), "SS quantities; maximum tolerance fraction:",
  max(comparison$max_scaled_error), "\n"
)
