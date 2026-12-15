# Fleet
#
# The Fleet module type has no forms. Its parameters are annual fishing
# mortality (log_Fmort) and, in the schedule core, a fixed number from 0 to 1
# that scales that F in each category (Fmort_multiplier). The model reads
# them in population_biology() (R/catch_at_age.R) and fleet_biology()
# (R/step_year.R). Catchability is a module of each fleet
# (R/index_catchability.R).

# The rules of the Fleet labels. The columns are described in "Module
# declarations" in R/modules.R.
fleet_declaration <- list(
  forms = NULL,
  owner = NULL,
  by_year = TRUE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~schedule_only, ~is_input,
    "Fmort_multiplier", NA, NA, FALSE, TRUE, FALSE
  )
)
