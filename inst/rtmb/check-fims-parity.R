# Offline regression check: requires RTMB and testthat, but no FIMS DLL.
# Run from repository root: Rscript inst/rtmb/check-fims-parity.R
source("inst/rtmb/biology.R")
source("inst/rtmb/population.R")
source("inst/rtmb/fleet.R")
source("inst/rtmb/modules.R")
source("inst/rtmb/engine.R")
source("inst/rtmb/fims-parity.R")
library(testthat)
fixture <- readRDS("inst/rtmb/fixtures/fims-reference.rds")

test_that("the reference includes auditable backend provenance and exact inputs", {
  expect_identical(fixture$schema_version, 1L)
  expect_true(nzchar(fixture$provenance$package_version))
  expect_true(all(nchar(fixture$provenance$installed_md5) == 32L))
  expect_length(fixture$cases, 3)
  for (case in fixture$cases) {
    expect_true(is.data.frame(case$input_data))
    expect_true(is.data.frame(case$parameters))
  }
})
for (name in names(fixture$cases)) {
  test_that(paste("RTMB kernels match fixed-parameter FIMS:", name), {
    case <- fixture$cases[[name]]
    comparison <- fims_parity_comparison(fims_parity_predict(case$spec), case$expected)
    for (i in seq_len(nrow(comparison))) {
      expect_true(comparison$pass[i], info = paste(
        comparison$quantity[i],
        "maximum scaled error:", comparison$max_scaled_error[i]
      ))
    }
  })
}
test_that("comparison detects mortality, female-fraction and year-order errors", {
  case <- fixture$cases$fished_age_specific_m
  altered <- case$spec
  altered$m <- rev(altered$m)
  expect_false(all(fims_parity_comparison(fims_parity_predict(altered), case$expected)$pass))
  altered <- case$spec
  altered$proportion_female <- 1
  comparison <- fims_parity_comparison(fims_parity_predict(altered), case$expected)
  expect_false(comparison$pass[comparison$quantity == "spawning_biomass"])
  actual <- fims_parity_predict(case$spec)
  actual$catch_weight <- rev(actual$catch_weight)
  comparison <- fims_parity_comparison(actual, case$expected)
  expect_false(comparison$pass[comparison$quantity == "catch_weight"])
})
# Summary reports use absolute plus relative tolerances, never rounding outputs.
summary <- do.call(rbind, lapply(names(fixture$cases), function(name) {
  case <- fixture$cases[[name]]
  cbind(case = name, fims_parity_comparison(fims_parity_predict(case$spec), case$expected))
}))
cat(
  "Compared", nrow(summary), "quantity/case pairs; maximum absolute error:",
  max(summary$max_abs_error), "\n"
)
