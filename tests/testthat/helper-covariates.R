# Helpers for the tests of covariates and the SEM ----
# data_big with 2 covariates, used by the tests of add_covariate() and
# add_sem().

#' data_big with 2 covariates
#'
#' SST is about 10, in its own units, and missing (-999) in year 5. NGAO is
#' observed in every year. The values are smooth functions of the year, so
#' the tests need no seed.
#'
#' @return A data frame for FIMSFrame().
data_with_covariates <- function() {
  years <- 1:30
  sst <- 10 + 0.5 * sin(years / 3) + 0.1 * cos(years)
  ngao <- cos(years / 2)
  dplyr::bind_rows(
    data_big,
    tibble::tibble(
      type = "covariate", fleet = rep(c("SST", "NGAO"), each = 30),
      timing = rep(years, 2), observed = c(replace(sst, 5, -999), ngao),
      unit = "index"
    )
  )
}

#' The negative log density of a multivariate normal SEM, from its dense
#' covariance
#'
#' x = P x + e, e ~ Normal(0, diag(sd^2)), so x has the covariance
#' Sigma = solve(I - P) diag(sd^2) t(solve(I - P)). With covariances
#' (`<->`), e = t(G) u with u standard normal, as in dsem, so e has the
#' covariance t(G) G, and G replaces diag(sd).
#'
#' @param x The values minus their means.
#' @param P The path matrix, with the effect of x[j] on x[i] in P[i, j].
#' @param sd The SD of each value's innovation.
#' @param G The factor of the innovations' covariance, or NULL for
#'   diag(sd).
#' @return The negative log density,
#'   0.5 (n log(2 pi) + log det(Sigma) + x' Sigma^-1 x).
dense_sem_nll <- function(x, P, sd, G = NULL) {
  if (is.null(G)) {
    G <- diag(sd, length(x))
  }
  inverse <- solve(diag(length(x)) - P)
  sigma <- inverse %*% t(G) %*% G %*% t(inverse)
  0.5 * (length(x) * log(2 * pi) +
    as.numeric(determinant(sigma, logarithm = TRUE)[["modulus"]]) +
    drop(t(x) %*% solve(sigma, x)))
}
