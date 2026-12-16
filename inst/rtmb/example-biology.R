# Run from repository root: Rscript inst/rtmb/example-biology.R
source("inst/rtmb/biology.R")
context <- biology_context(0:20, seq(0, 120, by = 2))
parameters <- biology_example_parameters()
biology_validate_parameters(context, parameters)
products <- biology_products(context, parameters)
print(data.frame(
  age = context$ages,
  mean_length = products$mean_length,
  mean_weight = products$mean_weight,
  mature_fraction = products$mature_fraction,
  reproductive_output = products$reproductive_output
))
# Female abundance at the start of the year, supplied for demonstration only.
# This is not an equilibrium calculation or a fitted population model.
numbers <- 1000 * exp(-0.2 * context$ages)
cat(
  "Spawning output:",
  biology_spawning_output(numbers, 0.2, context, products), "\n"
)
