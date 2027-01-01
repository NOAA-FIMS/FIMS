fims_input_types <- c(
  "age_comp",
  "age_to_length_conversion",
  "ageing_error",
  "index",
  "catch",
  "conditional_age_at_length",
  "fecundity_at_age",
  "fecundity_at_length",
  "length_bin",
  "length_comp",
  "maturity_at_age",
  "maturity_at_length",
  "weight_at_age"
)

usethis::use_data(fims_input_types, overwrite = TRUE)
save(fims_input_types, file = file.path("data-raw", "fims_input_types.rda"))
on.exit(rm(fims_input_types), add = TRUE)
