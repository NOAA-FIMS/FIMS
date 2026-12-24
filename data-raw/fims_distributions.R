# Built from the density table (density_functions in R/density_functions.R), so
# it lists each density the uncertainty column and add_priors() can name.
fims_distributions <- FIMS:::data_families() |>
  purrr::imap(\(entry, family) {
    tibble::tibble(
      family = family,
      central_parameter = entry[["formula"]][["expected"]],
      other_parameters = list(as.list(entry[["formula"]][["parameters"]]))
    )
  }) |>
  purrr::list_rbind()

usethis::use_data(fims_distributions, overwrite = TRUE)
on.exit(rm(fims_distributions), add = TRUE)
