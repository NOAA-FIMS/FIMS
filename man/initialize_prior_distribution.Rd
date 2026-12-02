% Generated from R/initialize_prior_distribution.R
\name{initialize_prior_distribution}
\alias{initialize_prior_distribution}
\title{Initialize independent scalar or annual priors}
\usage{
initialize_prior_distribution(
  module, par, family = stats::gaussian(), mean = 0, sd = 1
)
}
\arguments{
\item{module}{A FIMS module containing the parameter.}
\item{par}{Name of the module parameter vector.}
\item{family}{Either \code{stats::gaussian()} or \code{lognormal()}.}
\item{mean}{Numeric scalar or vector of prior means. For lognormal priors,
these are means on the log scale (\code{meanlog}).}
\item{sd}{Positive numeric scalar or vector of prior standard deviations.
For lognormal priors these are on the log scale (\code{sdlog}). Internally,
\code{log_sd = log(sd)}.}
}
\value{A linked \code{DnormDistribution} or \code{DlnormDistribution} object.}
\description{
Link a normal or lognormal prior to a module parameter vector. Values are
aligned by position with the parameter vector, in model year order for annual
parameters. A scalar mean or standard deviation is shared across all entries.
Expand time blocks into annual vectors before calling this function.
}
\examples{
fleet <- methods::new(Fleet)
fleet$log_Fmort[] <- rep(log(0.2), 4)
prior <- initialize_prior_distribution(
  fleet, "log_Fmort", mean = log(c(0.2, 0.2, 0.3, 0.3)), sd = 0.5
)
}
