# Population
#
# The Population module type has no forms. Its parameters are natural
# mortality, the initial numbers at age and the proportion female, and with
# axes the share of recruits in each category. The model reads them in
# population_biology() (R/catch_at_age.R) and schedule_biology()
# (R/step_year.R).

# The rules of the Population labels. The columns are described in "Module
# declarations" in R/modules.R.
# - log_M: 1 value per age in each year, a years-by-ages matrix in both cores.
# - log_init_naa and proportion_female: read by age only. proportion_female
#   can instead have 1 row with no age, for every age.
# - recruitment_proportion: the share of recruits in each category, written
#   by add_recruitment_split().
# - spawning_fraction: the fraction of the year at which spawning output is
#   read, 1 value or 1 per year. 0 when not given, as in the catch-at-age
#   model.
population_declaration <- list(
  forms = NULL,
  owner = NULL,
  by_year = TRUE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~schedule_only, ~is_input,
    "log_M", "each", "each", FALSE, FALSE, FALSE,
    "log_init_naa", "each", "no", TRUE, FALSE, FALSE,
    "proportion_female", "each_or_all", "no", TRUE, FALSE, FALSE,
    "recruitment_proportion", NA, NA, TRUE, TRUE, FALSE,
    "spawning_fraction", NA, NA, FALSE, TRUE, TRUE
  )
)
