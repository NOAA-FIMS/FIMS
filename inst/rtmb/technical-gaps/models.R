# Functions for an investigation, not part of the experimental modeling API.
gap_data <- function(kind = 0L, n = 40L) {
  x <- seq(-1, 1, length.out = n)
  X <- cbind(1, x, x^2)
  group <- if (kind == 2L) seq_len(n) - 1L else rep(0:9, length.out = n)
  nu <- if (kind == 2L) n else 10L
  Q <- Matrix::bandSparse(nu, k = c(-1, 0, 1),
    diagonals = list(rep(-.4, nu - 1L), rep(2, nu), rep(-.4, nu - 1L)))
  set.seed(20261209)
  u <- if (kind == 1L) stats::rnorm(nu, sd = .6) else if (kind == 2L) {
    as.vector(backsolve(chol(as.matrix(Q)), stats::rnorm(nu))) * .6
  } else numeric(nu)
  y <- as.vector(X %*% c(.3, -.2, .1)) + u[group + 1L] + stats::rnorm(n, sd = .7)
  list(kind = as.integer(kind), y = y, X = X, group = as.integer(group), Q = Q)
}

gap_parameters <- function(data) {
  list(beta = c(.3, -.2, .1), log_sd = log(.7), log_tau = log(.6),
    u = if (data$kind %in% c(1L, 2L, 9L)) rep(0, nrow(data$Q)) else numeric(0))
}

gap_rtmb <- function(data, loop = FALSE) {
  force(data); force(loop)
  function(p) {
    if (data$kind == 3L) {
      if (p$beta[1] > 0) return(p$beta[1]^2)
      return(3 * p$beta[1]^2)
    }
    if (data$kind == 4L) return(expm1(p$beta[1]))
    if (data$kind == 5L) return(RTMB::pnorm(p$beta[1]))
    if (data$kind == 6L) {
      config <- RTMB::TapeConfig(comparison = "tape")
      on.exit(do.call(RTMB::TapeConfig, as.list(config)))
      positive <- p$beta[1] > 0
      return(positive * p$beta[1]^2 + (1 - positive) * 3 * p$beta[1]^2)
    }
    if (data$kind == 7L) return(-expm1(-p$beta[1]))
    if (data$kind == 8L) return(1 / (-expm1(-exp(p$beta[1]))))
    nll <- 0
    tau <- exp(p$log_tau)
    if (data$kind %in% c(1L, 9L)) nll <- nll - sum(RTMB::dnorm(p$u, 0, tau, log = TRUE))
    if (data$kind == 2L) {
      nll <- nll - RTMB::dgmrf(p$u / tau, Q = data$Q, log = TRUE) + length(p$u) * p$log_tau
    }
    eta <- as.vector(data$X %*% p$beta)
    if (data$kind > 0L) eta <- eta + p$u[data$group + 1L]
    y <- data$y
    y <- RTMB::OBS(y)
    if (data$kind == 9L) {
      nll <- nll - sum(RTMB::dpois(y, exp(eta), log = TRUE))
    } else if (loop) {
      for (i in seq_along(y)) nll <- nll - RTMB::dnorm(y[i], eta[i], exp(p$log_sd), log = TRUE)
    } else {
      nll <- nll - sum(RTMB::dnorm(y, eta, exp(p$log_sd), log = TRUE))
    }
    level <- exp(p$beta[1])
    latent_level <- exp(p$beta[1] + if (length(p$u)) p$u[1] else 0)
    u <- p$u
    RTMB::REPORT(eta)
    RTMB::REPORT(u)
    RTMB::ADREPORT(level)
    RTMB::ADREPORT(latent_level)
    nll
  }
}

gap_map <- function(data) {
  if (data$kind == 9L) return(list(log_sd = factor(NA), log_tau = factor(NA)))
  if (data$kind %in% 3:8) return(list(beta = factor(c(1, NA, NA)),
    log_sd = factor(NA), log_tau = factor(NA)))
  # A single weakly correlated GMRF realization does not reliably identify both
  # variance components. Hold its prior scale fixed for the covariance comparison.
  if (data$kind == 2L) return(list(log_tau = factor(NA)))
  if (data$kind %in% c(0L, 3L, 4L, 5L, 6L)) list(log_tau = factor(NA)) else list()
}

gap_poisson_data <- function() {
  x <- seq(-1, 1, length.out = 8)
  list(kind = 9L, y = c(1, 2, 0, 3, 2, 1, 4, 1), X = cbind(1, x, x^2),
    group = rep(0L, 8), Q = Matrix::Diagonal(1))
}

gap_poisson_reference <- function(data, p, quadrature = FALSE) {
  joint <- function(z) -sum(stats::dpois(data$y,
    exp(as.vector(data$X %*% p$beta) + z), log = TRUE)) -
    stats::dnorm(z, 0, exp(p$log_tau), log = TRUE)
  if (quadrature) {
    return(-log(stats::integrate(function(z) vapply(z, function(v) exp(-joint(v)), numeric(1)),
      -Inf, Inf, rel.tol = 1e-10)$value))
  }
  # Solve the analytic score, rather than finite-differencing a numerically
  # minimized value: optimizer tolerance otherwise contaminates the reference.
  score <- function(z) sum(exp(as.vector(data$X %*% p$beta) + z) - data$y) +
    z * exp(-2 * p$log_tau)
  mode <- stats::uniroot(score, c(-10, 10), tol = 1e-12)$root
  curvature <- sum(exp(as.vector(data$X %*% p$beta) + mode)) + exp(-2 * p$log_tau)
  joint(mode) + .5 * log(curvature) - .5 * log(2 * pi)
}

# An independent dense Gaussian marginal likelihood. Laplace is exact here.
gap_marginal <- function(data, par) {
  residual <- data$y - as.vector(data$X %*% par$beta)
  covariance <- diag(exp(2 * par$log_sd), length(data$y))
  if (data$kind %in% c(1L, 2L)) {
    Z <- diag(nrow(data$Q))[data$group + 1L, , drop = FALSE]
    V <- if (data$kind == 1L) diag(nrow(data$Q)) else solve(as.matrix(data$Q))
    covariance <- covariance + exp(2 * par$log_tau) * Z %*% V %*% t(Z)
  }
  root <- chol(covariance)
  .5 * (length(residual) * log(2 * pi) + 2 * sum(log(diag(root))) +
    sum(forwardsolve(t(root), residual)^2))
}
