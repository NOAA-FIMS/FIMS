# The year lag of the random effects ----
# Used by test-event_states.R. The Laplace approximation is fast when the
# Hessian of the random effects is sparse: each random effect is linked only
# to random effects of nearby years. A process on states, such as the states
# of numbers at age, keeps the Hessian sparse when each state depends only
# on the year before. A case of a new process adds 1 row to the table of
# cases in the test.

#' The largest gap in years between 2 linked random effects
#'
#' 2 random effects are linked when the sparsity pattern of the Hessian of
#' the joint negative log-likelihood (obj$env$spHess()) has an entry for the
#' pair. The pattern keeps entries that are 0 at the start values, so it
#' shows which random effects can be linked. Each random effect's year is
#' the `timing` of its row. The recruitment of the cohorts in the first-year
#' numbers at age (log_devs or log_r up to the first year, with Equilibrium
#' initial numbers) enters the model in the first year, so its year is the
#' first year.
#'
#' @param parameters A parameter tibble whose random effects all have a
#'   year.
#' @param data A FIMSFrame.
#' @return The largest difference in years between 2 linked random effects.
random_effect_year_lag <- function(parameters, data) {
  input <- initialize_fims(parameters, data)
  obj <- fit_fims(input, optimize = FALSE, get_sd = FALSE) |>
    get_obj()
  hessian <- obj[["env"]][["spHess"]](obj[["env"]][["par"]], random = TRUE)
  # The random effects in the order of the Hessian: by RTMB parameter, then
  # by its map level (rtmb_level), 1 row per level.
  table <- input[["parameter_table"]]
  random_names <- unique(names(obj[["env"]][["par"]])[obj[["env"]][["random"]]])
  years <- unlist(lapply(random_names, function(name) {
    rows <- table[table[["rtmb_name"]] %in% name, ]
    rows <- rows[!is.na(rows[["rtmb_level"]]), ]
    rows <- rows[order(rows[["rtmb_level"]]), ]
    rows[["timing"]][!duplicated(rows[["rtmb_level"]])]
  }))
  stopifnot(length(years) == length(obj[["env"]][["random"]]))
  years <- pmax(years, get_start_year(data))
  # The row and column of each entry of the pattern.
  row <- hessian@i + 1
  column <- rep(seq_len(ncol(hessian)), diff(hessian@p))
  max(abs(years[row] - years[column]))
}
