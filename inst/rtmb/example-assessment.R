# Run from repository root: Rscript inst/rtmb/example-assessment.R
source("inst/rtmb/biology.R")
source("inst/rtmb/population.R")
source("inst/rtmb/fleet.R")
source("inst/rtmb/modules.R")
source("inst/rtmb/engine.R")
source("inst/rtmb/assessment.R")
context <- biology_context(0:20, seq(0, 120, 2))
config <- assessment_config(
  context, biology_example_parameters(), .2, .75,
  rep(c(.5, 1, 1.5, .8), 5), 3, 1
)
truth <- c(r0 = 1000, f_scale = .25, q = .01)
prediction <- assessment_predict(config, truth[1], truth[2], truth[3])
set.seed(20261207)
sd <- .1
data <- assessment_data(
  config,
  rlnorm(20, log(prediction$catch) - sd^2 / 2, sd),
  rlnorm(20, log(prediction$index) - sd^2 / 2, sd), sd, sd
)
objective <- assessment_objective(config, data)
obj <- RTMB::MakeADFun(objective,
  list(log_r0 = log(800), log_f_scale = log(.15), log_q = log(.02)),
  silent = TRUE
)
fit <- nlminb(obj$par, obj$fn, obj$gr)
if (fit$convergence != 0) stop(fit$message)
print(data.frame(parameter = names(truth), truth = truth, estimate = exp(fit$par)))
cat("Maximum absolute gradient:", max(abs(obj$gr(fit$par))), "\n")
cat("Fixed-parameter uncertainty on log scale:\n")
print(summary(RTMB::sdreport(obj, par.fixed = fit$par), "fixed"))
