# Run from repository root: Rscript inst/rtmb/example-population.R
source("inst/rtmb/biology.R")
source("inst/rtmb/population.R")
context <- biology_context(0:20, seq(0, 120, by = 2))
parameters <- biology_example_parameters()
mortality <- .2
r0 <- 1000
steepness <- .75
biology_validate_parameters(context, parameters)
population_validate(context, mortality, r0, steepness)
products <- biology_products(context, parameters)
equilibrium <- population_unfished(context, products, mortality, r0)
print(data.frame(age = context$ages, numbers = equilibrium$numbers))
cat("Unfished spawning output per recruit:", equilibrium$spr0, "\n")
cat("B0 (eggs):", equilibrium$b0, "\n")
cat(
  "Recruitment at B0:",
  population_recruitment_bh(equilibrium$b0, equilibrium, steepness), "\n"
)
cat(
  "Recruitment at 20% B0:",
  population_recruitment_bh(.2 * equilibrium$b0, equilibrium, steepness), "\n"
)

# Demonstrate annual recovery from a one-time 50% reduction in abundance.
# Spawning in year t determines recruits entering the first age in year t+1.
# This explicit one-year lag is an example convention, not SS timing parity.
numbers <- .5 * equilibrium$numbers
trajectory <- lapply(0:30, function(year) {
  spawning <- biology_spawning_output(numbers, mortality, context, products)
  recruits <- population_recruitment_bh(spawning, equilibrium, steepness)
  record <- data.frame(
    year = year, spawning_fraction_b0 = spawning / equilibrium$b0,
    next_recruits = recruits
  )
  numbers <<- population_advance(numbers, mortality, recruits)
  record
})
print(do.call(rbind, trajectory))
