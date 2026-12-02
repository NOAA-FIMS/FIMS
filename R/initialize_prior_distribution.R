#' Initialize independent scalar or annual priors
#'
#' Link a normal or lognormal prior to a module parameter vector. Values are
#' aligned by position with the parameter vector, in model year order for annual
#' parameters. A scalar mean or standard deviation is shared across all entries.
#' Expand time blocks into annual vectors before calling this function.
#'
#' @param module A FIMS module containing the parameter.
#' @param par Name of the module parameter vector.
#' @param family Either `stats::gaussian()` or [lognormal()].
#' @param mean Numeric scalar or vector of prior means. For lognormal priors,
#'   these are means on the log scale (`meanlog`).
#' @param sd Positive numeric scalar or vector of prior standard deviations.
#'   For lognormal priors, these are standard deviations on the log scale
#'   (`sdlog`). Internally these values are stored as `log_sd = log(sd)`.
#' @return A linked `DnormDistribution` or `DlnormDistribution` object.
#' @export
#' @examples
#' fleet <- methods::new(Fleet)
#' fleet$log_Fmort[] <- rep(log(0.2), 4)
#' prior <- initialize_prior_distribution(
#'   fleet, "log_Fmort", mean = log(c(0.2, 0.2, 0.3, 0.3)), sd = 0.5
#' )
initialize_prior_distribution <- function(
  module, par, family = stats::gaussian(), mean = 0, sd = 1
) {
  if (!is.character(par) || length(par) != 1L || is.na(par)) {
    stop("par must name one module parameter vector.", call. = FALSE)
  }
  target <- tryCatch(module$field(par), error = function(e) NULL)
  if (is.null(target) || !inherits(target, "Rcpp_VariableVector")) {
    stop("par must name a module VariableVector.", call. = FALSE)
  }
  n <- length(target)
  if (n == 0L) {
    stop("Prior target must be nonempty.", call. = FALSE)
  }
  validate <- function(x, name, positive = FALSE) {
    if (!is.numeric(x) || !length(x) %in% c(1L, n) ||
        any(!is.finite(x)) || (positive && any(x <= 0))) {
      stop(
        name, " must contain finite ", if (positive) "positive " else "",
        "numeric values and have length 1 or ", n, ".", call. = FALSE
      )
    }
  }
  validate(mean, "mean")
  validate(sd, "sd", positive = TRUE)
  if (!inherits(family, "family") ||
      !family$family %in% c("gaussian", "lognormal")) {
    stop("family must be gaussian() or lognormal().", call. = FALSE)
  }
  prior <- if (family$family == "gaussian") {
    methods::new(DnormDistribution)
  } else {
    methods::new(DlnormDistribution)
  }
  prior$expected_values[] <- mean
  prior$log_sd[] <- log(sd)
  prior$expected_values$set_estimation_types("constant")
  prior$log_sd$set_estimation_types("constant")
  prior$set_distribution_links("prior", target$get_id())
  prior
}
