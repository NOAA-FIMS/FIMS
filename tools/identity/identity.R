# Saves the objective, gradient and report of every model in
# core_configurations() (tests/testthat/helper-core-configurations.R), so
# that compare.R can compare 2 source trees. A refactor gives the same values
# as the commit before it (inst/architecture/README.md).
#
# Usage, from the top folder of a FIMS source tree:
#   Rscript tools/identity/identity.R <source tree> <output.rds> [full]
# With "full", each model also saves get_estimates() at the starting values
# and 2 simulated data sets, which takes longer.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 2) {
  stop(
    "Usage: Rscript tools/identity/identity.R <source tree> <output.rds> [full]"
  )
}
source_tree <- args[[1]]
is_full <- identical(args[3], "full")
# load_all() also sources the test helpers, so core_configurations() and
# its models come from the tree being checked. An older tree may lack a
# model, and compare.R then names it.
suppressMessages(pkgload::load_all(source_tree, quiet = TRUE))
# A tree from before the catch-at-age core was removed builds the schedule
# core only with this option. Later trees do not read it.
options(fims.core = "schedule")

model_values <- function(parameters, data) {
  frame <- suppressWarnings(FIMSFrame(data))
  input <- suppressWarnings(initialize_fims(parameters, frame))
  fit <- suppressWarnings(fit_fims(input, optimize = FALSE))
  obj <- get_obj(fit)
  # Every fixed and random effect at its start and at 1 nearby point, the
  # same in every tree, so a change that only shows away from the starting
  # values is found. The joint negative log-likelihood of the fixed and
  # random effects (obj$env$f()) does not depend on where the Laplace
  # approximation last found the random effects, as in
  # test-integration-partition.R.
  start <- obj[["env"]][["par"]]
  moved <- start +
    withr::with_seed(1, stats::runif(length(start), -0.1, 0.1))
  joint <- obj[["env"]][["f"]]
  values <- list(
    objective_start = joint(start, order = 0),
    gradient_start = joint(start, order = 1),
    objective_moved = joint(moved, order = 0),
    gradient_moved = joint(moved, order = 1),
    report_moved = obj[["report"]](moved)
  )
  if (!is_full) {
    return(values)
  }
  # An error here is saved with the values above.
  full_values <- tryCatch(
    list(
      estimates = suppressWarnings(get_estimates(fit)),
      simulated = withr::with_seed(
        3,
        lapply(simulate_fims(fit, 2), `[[`, "data")
      )
    ),
    error = function(condition) list(full_error = conditionMessage(condition))
  )
  c(values, full_values)
}

configurations <- core_configurations()
result <- list()
for (name in names(configurations)) {
  # A model that does not run saves its error, so the 2 trees can be
  # compared on it too.
  result[[name]] <- tryCatch(
    model_values(
      configurations[[name]][["parameters"]],
      configurations[[name]][["data"]]
    ),
    error = function(condition) list(error = conditionMessage(condition))
  )
}
saveRDS(result, args[[2]])
is_error <- vapply(result, function(values) !is.null(values[["error"]]), TRUE)
cat(
  "Saved", length(result), "models,", sum(is_error), "with an error, to",
  args[[2]], "\n"
)
