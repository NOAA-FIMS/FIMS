# Rscript inst/rtmb/example-modules.R
source("inst/rtmb/load.R")
rtmb_load()
context <- biology_context(0:20, seq(0, 120, 2), spawning_fraction = 0)
female <- biology_example_parameters()
male <- female
male$linf <- 70
male$k <- .25
groups <- list(
  female = rtmb_group(rtmb_biology_vb(female, first_mature_age = 1), .2),
  male = rtmb_group(rtmb_biology_vb(male, reproductive = FALSE), .25)
)
recruitment <- rtmb_recruitment_bh(1000, .75, c(female = .5, male = .5),
  sigma_r = .3, bias_adjustment = 1
)
selection <- rtmb_selectivity("length_logistic", location = 40, slope = .25)
timing <- rtmb_timing("same_year",
  spawning_fraction = 0,
  fleet_biology_fraction = .5, survey_fraction = .5
)
model <- rtmb_population_model(
  context, 2000:2010, groups, recruitment,
  rtmb_fleet(selection, c(0, rep(c(.1, .2), 5)), q = .01), timing
)
parameters <- model$parameters
rtmb_validate_model(model, parameters)
output <- rtmb_population(model, parameters)
print(data.frame(
  year = model$years, annual_f = output$annual_f,
  spawning_eggs = output$spawning, recruits = output$recruitment,
  catch_kg = output$catch_weight, index = output$index
))
cat("Array dimensions (year, age, group):", dim(output$numbers_begin), "\n")

# Reconstruct the same trajectory from attainable catches instead of prescribed F.
conditioned <- rtmb_population_model(
  context, model$years, groups, recruitment,
  rtmb_fleet(selection, output$catch_weight, mode = "bounded_root", q = .01), timing
)
reconstructed <- rtmb_population(conditioned)
cat("Maximum reconstructed F error:", max(abs(output$annual_f - reconstructed$annual_f)), "\n")
# Replace natural-scale parameters with transformations in an RTMB objective.
objective <- function(par) {
  runtime <- model$parameters
  runtime$recruitment$r0 <- exp(par$log_r0)
  prediction <- rtmb_population(model, runtime)
  log(sum(prediction$spawning))
}
obj <- RTMB::MakeADFun(objective, list(log_r0 = log(1000)), silent = TRUE)
cat("Derivative of log total spawning with respect to log R0:", obj$gr(obj$par), "\n")
