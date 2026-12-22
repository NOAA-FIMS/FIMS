# Helpers for test-log_jacobian.R and test-add_multivariate_prior.R, which
# compare a prior and its Jacobian with values worked out by hand.

#' The objective, gradient and negative log-likelihood components of a model
#' at its starting values
#'
#' @param parameters The parameter tibble.
#' @param data The FIMSFrame of the data.
#' @param jacobian Whether the objective adds the log Jacobian of each prior
#'   on a natural value (fit_fims()).
#' @return A list with `fn`, `gr` named by parameter and `nll_components`.
start_objective <- function(parameters, data, jacobian = FALSE) {
  obj <- parameters |>
    initialize_fims(data = data) |>
    fit_fims(optimize = FALSE, jacobian = jacobian) |>
    get_obj()
  list(
    fn = as.numeric(obj[["fn"]]()),
    gr = stats::setNames(as.numeric(obj[["gr"]]()), names(obj[["par"]])),
    nll_components = obj[["report"]]()[["nll_components"]]
  )
}

#' The derivative of each natural value by its working value, by central
#' finite differences
#'
#' @param to_natural The function from working to natural values.
#' @param working The working values.
#' @param step The step on each side.
finite_difference <- function(to_natural, working, step = 1e-6) {
  (to_natural(working + step) - to_natural(working - step)) / (2 * step)
}
