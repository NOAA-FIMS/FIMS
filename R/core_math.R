#' Bounded logit and inverse logit
#'
#' FIMS estimates parameters bounded between `a` and `b` on this logit scale,
#' e.g., steepness between 0.2 and 1:
#'   logit(a, b, x) = log(x - a) - log(b - x),
#'   inv_logit(a, b, logit_x) = a + (b - a) / (1 + exp(-logit_x)).
#'
#' @param a,b The lower and upper bounds.
#' @param x A value between `a` and `b`.
#' @param logit_x A value on the logit scale.
#' @return The value on the logit scale (`logit()`), or between `a` and `b`
#'   (`inv_logit()`).
#' @keywords distribution
#' @export
#' @examples
#' logit(0.2, 1, 0.75)
#' inv_logit(0.2, 1, logit(0.2, 1, 0.75))
logit <- function(a, b, x) {
  -log(b - x) + log(x - a)
}

#' @rdname logit
#' @export
inv_logit <- function(a, b, logit_x) {
  a + (b - a) / (1 + exp(-logit_x))
}

#' Logistic function
#'
#' 1 / (1 + exp(-slope * (x - inflection_point))): 0.5 at the inflection
#' point, rising toward 1 for a positive slope and falling toward 0 for a
#' negative one. Used by logistic maturity and selectivity.
#'
#' @param inflection_point The value of `x` where the function is 0.5.
#' @param slope The slope parameter, positive for a rising curve. The curve's
#'   slope at the inflection point is slope / 4.
#' @param x Values, e.g., ages.
#' @return The logistic function at each `x`.
#' @noRd
logistic <- function(inflection_point, slope, x) {
  1 / (1 + exp(-slope * (x - inflection_point)))
}

#' Smooth absolute value and maximum
#'
#' Numerical guards with derivatives everywhere, unlike abs() and max().
#' `ad_fabs(x) = sqrt(x^2 + C)` is about `|x| + C / (2 |x|)`, and
#' `ad_max(a, b) = (a + b + ad_fabs(a - b)) / 2`. The cost is a small shift
#' even where no guard is needed.
#'
#' @param x,a,b Values.
#' @param C A constant above 0 that sets how smooth the result is. `ad_max()`
#'   passes it to `ad_fabs()`, which stops if it is not above 0.
#' @return The smooth absolute value of `x` (`ad_fabs()`), or the smooth
#'   maximum of `a` and `b` (`ad_max()`).
#' @noRd
ad_fabs <- function(x, C = 1e-5) {
  # C = 0 gives the exact |x|, which has a NaN derivative at x = 0. C < 0
  # gives NaN when |x| is small. C is a fixed setting, not an estimated
  # value, so this `if` is safe on the tape.
  if (!isTRUE(C > 0)) {
    cli::cli_abort(c(
      "x" = "The smoothing constant {.arg C} is {.val {C}}, which is not
      greater than 0."
    ))
  }
  sqrt(x * x + C)
}

#' @rdname ad_fabs
#' @noRd
ad_max <- function(a, b, C = 1e-5) {
  (a + b + ad_fabs(a - b, C)) * 0.5
}

#' Gauss-Hermite nodes and weights for a standard normal
#'
#' The sum over k of weight_k g(node_k) approximates E[g(Z)] for Z ~ N(0, 1),
#' and is exact when g is a polynomial of degree below 2 n_nodes. The nodes
#' are the eigenvalues of the symmetric tridiagonal matrix of the Hermite
#' recurrence, with sqrt(1), ..., sqrt(n_nodes - 1) next to the diagonal, and
#' each weight is the squared first element of its eigenvector (Golub and
#' Welsch 1969). The values are plain numbers, not AD values.
#'
#' @param n_nodes Number of nodes.
#' @return A list with `node` and `weight`, each of length n_nodes. The
#'   weights sum to 1.
#' @noRd
normal_quadrature <- function(n_nodes) {
  recurrence <- matrix(0, n_nodes, n_nodes)
  next_to_diagonal <- cbind(seq_len(n_nodes - 1), seq_len(n_nodes - 1) + 1)
  recurrence[next_to_diagonal] <- sqrt(seq_len(n_nodes - 1))
  recurrence[next_to_diagonal[, 2:1, drop = FALSE]] <-
    sqrt(seq_len(n_nodes - 1))
  decomposition <- eigen(recurrence, symmetric = TRUE)
  list(
    node = decomposition[["values"]],
    weight = decomposition[["vectors"]][1, ]^2
  )
}

#' Gauss-Legendre nodes and weights on (-1, 1)
#'
#' The sum over k of weight_k g(node_k) approximates the mean of g over
#' (-1, 1), and is exact when g is a polynomial of degree below 2 n_nodes.
#' As in normal_quadrature(), the nodes are the eigenvalues of the matrix of
#' the recurrence, here Legendre's, with k / sqrt(4 k^2 - 1) next to the
#' diagonal for k = 1, ..., n_nodes - 1. The values are plain numbers.
#'
#' @param n_nodes Number of nodes.
#' @return A list with `node` and `weight`, each of length n_nodes. The
#'   weights sum to 1.
#' @noRd
legendre_quadrature <- function(n_nodes) {
  recurrence <- matrix(0, n_nodes, n_nodes)
  degree <- seq_len(n_nodes - 1)
  next_to_diagonal <- cbind(degree, degree + 1)
  off_diagonal <- degree / sqrt(4 * degree^2 - 1)
  recurrence[next_to_diagonal] <- off_diagonal
  recurrence[next_to_diagonal[, 2:1, drop = FALSE]] <- off_diagonal
  decomposition <- eigen(recurrence, symmetric = TRUE)
  list(
    node = decomposition[["values"]],
    weight = decomposition[["vectors"]][1, ]^2
  )
}

#' The mean of a function of length over the normal length at age
#'
#' E[g(L) | a], where length at age L is normal with mean mu_a and SD
#' sigma_a. Gauss-Hermite quadrature (normal_quadrature()) computes it as the
#' sum over the nodes z_k, with weights w_k, of
#'   w_k g(mu_a + sigma_a z_k),
#' which is exact for a polynomial g of degree below 2 n_nodes when every node
#' is above 0 length. It reads no length bins. Growth weight at age is the
#' mean of W = alpha L^beta (add_weight_at_age()).
#'
#' Fish are never shorter than 0. At a CV above about 0.2, the lowest nodes
#' are below 0 length. They count as length 0, by the smooth positive part
#' (L + sqrt(L^2 + (1e-4 sigma)^2)) / 2. It is scaled to the SD, so it does
#' not depend on the length unit, and it has derivatives everywhere, unlike
#' max(L, 0). It moves a length of 1 SD or more by less than 3e-9 SD.
#'
#' @param at_length The function g. It is given lengths with the shape of
#'   `mean_length` and returns 1 value per length.
#' @param mean_length,sd_length Mean and SD of length at each age: vectors
#'   by age, or [year, age] matrices.
#' @param n_nodes Number of nodes.
#' @return E[g(L) | a], with the shape of `mean_length`.
#' @noRd
expected_at_length <- function(at_length, mean_length, sd_length, n_nodes) {
  quadrature <- normal_quadrature(n_nodes)
  expected <- 0
  for (k in seq_along(quadrature[["node"]])) {
    node_length <- mean_length + sd_length * quadrature[["node"]][k]
    positive_length <- (node_length +
      sqrt(node_length^2 + (1e-4 * sd_length)^2)) / 2
    expected <- expected +
      quadrature[["weight"]][k] * at_length(positive_length)
  }
  expected
}
