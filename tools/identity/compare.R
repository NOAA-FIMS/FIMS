# Compares 2 outputs of identity.R, value by value, and exits with status 1
# if any value differs.
#
# Usage:
#   Rscript tools/identity/compare.R <base.rds> <new.rds>
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) {
  stop("Usage: Rscript tools/identity/compare.R <base.rds> <new.rds>")
}
base <- readRDS(args[[1]])
new <- readRDS(args[[2]])

# The largest absolute difference of 2 values that hold only numbers, such
# as a gradient or a report, or NA for any other value.
largest_difference <- function(base_value, new_value) {
  base_numbers <- unlist(base_value)
  new_numbers <- unlist(new_value)
  if (!is.numeric(base_numbers) || !is.numeric(new_numbers) ||
    length(base_numbers) != length(new_numbers)) {
    return(NA_real_)
  }
  max(abs(base_numbers - new_numbers))
}

n_different <- 0
for (model in union(names(base), names(new))) {
  if (is.null(base[[model]]) || is.null(new[[model]])) {
    cat(model, ": in only 1 of the 2 files\n", sep = "")
    n_different <- n_different + 1
    next
  }
  for (field in union(names(base[[model]]), names(new[[model]]))) {
    base_value <- base[[model]][[field]]
    new_value <- new[[model]][[field]]
    if (identical(base_value, new_value)) {
      next
    }
    n_different <- n_different + 1
    cat(
      model, " ", field, ": different, largest difference ",
      largest_difference(base_value, new_value), "\n",
      sep = ""
    )
  }
}
cat(
  length(union(names(base), names(new))), "models compared,",
  n_different, "values different\n"
)
if (n_different > 0) {
  quit(status = 1)
}
