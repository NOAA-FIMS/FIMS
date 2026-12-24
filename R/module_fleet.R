# Fleet
#
# The Fleet module type has no forms. Its parameters are annual fishing
# mortality (Fmort) and, in the schedule core, a fixed number from 0 to 1
# that scales that F in each category (Fmort_multiplier). The model reads
# them in population_biology() (R/core_catch_at_age.R) and fleet_biology()
# (R/core_schedule_step_year.R). Catchability is a module of each fleet
# (R/module_catchability.R). Fmort gives capture F, the rate at which the
# fleet catches fish. A fleet with retention adds less to Z when some of its
# discards survive (R/module_retention.R).

# The rules of the Fleet labels. The columns are described in "Module
# declarations" in R/module_registry.R. Fmort has 1 value per catch cell
# (fishing_cells()), estimated on the log scale.
fleet_declaration <- list(
  forms = NULL,
  owner = NULL,
  required = TRUE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
    ~upper, ~schedule_only, ~is_input, ~process_mean, ~process_structures,
    "Fmort", NA, NA, FALSE, "log", 0, Inf, FALSE, FALSE, NA, NA,
    "Fmort_multiplier", NA, NA, FALSE, "identity", -Inf, Inf, TRUE, FALSE,
    NA, NA
  )
)

#' Stop when the parameter tibble gives q as a Fleet parameter
#'
#' q is a Catchability module of each fleet. A Fleet q row, or a process or
#' prior on log_q, would otherwise be read as an unknown Fleet parameter.
#'
#' @param parameters The parameter tibble.
#' @noRd
check_fleet_log_q_rows <- function(parameters) {
  parameters <- add_process_columns(parameters)
  is_fleet_log_q <- parameters[["module_name"]] %in% "Fleet" &
    (parameters[["label"]] %in% "q" |
      parameters[["target_label"]] %in% "log_q")
  if (!any(is_fleet_log_q)) {
    return(invisible(TRUE))
  }
  fleets <- unique(parameters[["fleet"]][is_fleet_log_q])
  cli::cli_abort(c(
    "x" = "{.var parameters} has {.val q} rows with {.var module_name}
    {.val Fleet}, for {cli::qty(length(fleets))}fleet{?s} {.val {fleets}}.",
    "i" = "Catchability is a module of each fleet, with {.var module_name}
    {.val Catchability} and a form in {.var module_type}, such as
    {.val Linear}. Replace the Fleet {.val q} rows with the rows from
    {.code setup_default_Catchability(data, fleet)}, and give a process or
    prior on {.val q} {.code module_name = \"Catchability\"}.",
    "i" = "Find the rows with {.code dplyr::filter(parameters, module_name
    == \"Fleet\", label == \"q\")}."
  ))
}
