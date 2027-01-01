# Growth from the mean length 1 year later and its spread
#
# An increment growth form (R/module_growth.R) gives m(L), the mean length 1
# year after a length L, and the spread of that length, a distribution with
# its CDF and its variance (growth_spreads). 2 converters turn it into what
# each model type reads:
# - growth_matrix_from_spread(): the growth matrix G[from, to] of a
#   length-structured model, from the CDF at the population bin edges, and
#   recruit_size_from_spread() the share of recruits in each bin.
# - length_at_age_from_increment(): the mean and SD of length at age of an
#   age-structured model, from the mean and variance of 1 year of growth.
# So a form is written once and runs in both model types.

#' The share of a distribution between each pair of edges
#'
#' The first share takes all the mass below the first edge, and the last
#' share all the mass above the last edge. So the shares sum to 1 with no
#' rescaling.
#'
#' @param edges The edges, from smallest to largest, all above 0.
#' @param mean_length The mean of the distribution.
#' @param spread The spread (growth_spreads), with its `cdf`.
#' @param spread_value The spread's value, such as the gamma scale.
#' @return length(edges) + 1 shares.
#' @noRd
shares_between_edges <- function(edges, mean_length, spread, spread_value) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector. c() would
  # drop them, as it dispatches on its first value, a number.
  "[<-" <- RTMB::ADoverload("[<-")
  below <- spread[["cdf"]](edges, mean_length, spread_value)
  n_edges <- length(edges)
  shares <- numeric(n_edges + 1)
  shares[1] <- below[1]
  if (n_edges > 1) {
    shares[2:n_edges] <- below[-1] - below[-n_edges]
  }
  shares[n_edges + 1] <- 1 - below[n_edges]
  shares
}

#' The growth matrix of a length-structured model from the spread of growth
#'
#' G[from, to] is the share of the fish in bin `from` that are in bin `to`
#' 1 year later. The fish of a bin start at its midpoint, L, and their length
#' 1 year later has the spread's CDF F, with mean m(L). With e_b the lower
#' edge of bin b,
#'   G[from, to] = F(e_{to + 1}) - F(e_to)
#' for the bins between. Fish do not shrink, so bin `from` keeps all the mass
#' below its upper edge, F(e_{from + 1}). The last bin is a plus group and
#' takes all the mass above its lower edge, 1 - F(e_n). So each row sums to 1
#' and G is 0 below its diagonal, with no rescaling. F is read only at upper
#' edges of bins, which are above 0, so a gamma CDF is never read at 0.
#'
#' @param lower_edges The lower edges of the population length bins.
#' @param mean_length m(L) at the midpoint of each bin.
#' @inheritParams shares_between_edges
#' @return The growth matrix, [from, to].
#' @noRd
growth_matrix_from_spread <- function(lower_edges, mean_length, spread,
                                      spread_value) {
  # RTMB: lets `x[i, j] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  n_bins <- length(lower_edges)
  growth_matrix <- matrix(0, n_bins, n_bins)
  for (from in seq_len(n_bins - 1)) {
    growth_matrix[from, from:n_bins] <- shares_between_edges(
      lower_edges[(from + 1):n_bins], mean_length[from], spread, spread_value
    )
  }
  growth_matrix[n_bins, n_bins] <- 1
  growth_matrix
}

#' The share of recruits that enter each length bin
#'
#' Recruits have the spread's distribution with the recruits' mean length.
#' They enter the bins from the first up to the bin whose lower edge is
#' `recruit_max_length`. As for growth (growth_matrix_from_spread()), the
#' first bin takes the recruits below its upper edge, and that largest bin
#' takes all the recruits above its lower edge. So the shares sum to 1 with
#' no rescaling.
#'
#' @param lower_edges The lower edges of the population length bins.
#' @param recruit_max_length The lower edge of the largest bin recruits enter.
#' @param recruit_mean_length The mean length of recruits.
#' @inheritParams shares_between_edges
#' @return The share of recruits in each bin.
#' @noRd
recruit_size_from_spread <- function(lower_edges, recruit_max_length,
                                     recruit_mean_length, spread,
                                     spread_value) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector.
  "[<-" <- RTMB::ADoverload("[<-")
  largest <- match(recruit_max_length, lower_edges)
  recruit_size <- numeric(length(lower_edges))
  recruit_size[seq_len(largest)] <- if (largest == 1) {
    1
  } else {
    shares_between_edges(
      lower_edges[2:largest], recruit_mean_length, spread, spread_value
    )
  }
  recruit_size
}

#' Mean and SD of length at age from the mean length 1 year later
#'
#' Length at the youngest age is normal, with the recruits' mean length and
#' the SD of their spread. Each later age is the age before it grown 1 year:
#'   mu_{a + 1} = E[m(L_a)]
#'   sigma_{a + 1}^2 = Var(m(L_a)) + E[v(L_a)]
#' where L_a is normal with mean mu_a and SD sigma_a, and v(L) is the
#' variance of the spread around m(L). The first term is the spread of the
#' fish of an age carried into the next, and the second the spread that 1
#' year of growth adds. Both are means over the normal length at age by 10
#' Gauss-Hermite nodes (expected_at_length()), as weight at age is. They are
#' exact for an m and a v that are polynomials of degree below 10, such as
#' the linear increment (linear_increment()). Length at each age is then
#' taken as normal with that mean and SD, as the age-to-length keys read it.
#' The oldest age is a plus group whose length is that of the age before it
#' grown 1 year, as for von Bertalanffy growth.
#'
#' With values by year, year y's values grow each cohort from year y to
#' y + 1, the rule of von Bertalanffy growth by year
#' (von_bertalanffy_schnute_growth_by_year()). In the first year, every age is
#' grown from the youngest by the first year's values. Growth is 1 step a
#' year, at the year boundary, so length at age is the same all year.
#'
#' @param n_ages The number of model ages.
#' @param year_values The values of each year: a list with 1 element per
#'   row of the outputs, each with the values `increment` reads and
#'   `spread_value`.
#' @param recruit_mean_length The mean length of recruits.
#' @param recruit_sd The SD of the length of recruits.
#' @param spread The spread (growth_spreads), with its `variance`.
#' @param increment m(L), a function of lengths and 1 year's values, such as
#'   linear_increment().
#' @return A list with the mean and SD of length at age, vectors by age with
#'   1 element in `year_values`, else [year, age] matrices.
#' @noRd
length_at_age_from_increment <- function(n_ages, year_values,
                                         recruit_mean_length, recruit_sd,
                                         spread, increment) {
  # RTMB: lets `x[i, j] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  # The mean and SD of length 1 year after lengths with mean `mean_length`
  # and SD `sd_length`, with 1 year's values.
  grown <- function(mean_length, sd_length, values) {
    mean_at <- function(fish_length) increment(fish_length, values)
    mean_next <- expected_at_length(
      mean_at, mean_length, sd_length,
      n_nodes = 10
    )
    variance_next <- expected_at_length(function(fish_length) {
      (mean_at(fish_length) - mean_next)^2 +
        spread[["variance"]](mean_at(fish_length), values[["spread_value"]])
    }, mean_length, sd_length, n_nodes = 10)
    list(mean = mean_next, sd = sqrt(variance_next))
  }
  n_rows <- length(year_values)
  mean_length <- matrix(0, n_rows, n_ages)
  sd_length <- matrix(0, n_rows, n_ages)
  mean_length[, 1] <- recruit_mean_length
  sd_length[, 1] <- recruit_sd
  # The first year, age by age.
  for (age in seq_len(n_ages - 1)) {
    next_age <- grown(mean_length[1, age], sd_length[1, age], year_values[[1]])
    mean_length[1, age + 1] <- next_age[["mean"]]
    sd_length[1, age + 1] <- next_age[["sd"]]
  }
  # Each later year, every age at once from the year before.
  for (year in seq_len(n_rows)[-1]) {
    next_year <- grown(
      mean_length[year - 1, -n_ages], sd_length[year - 1, -n_ages],
      year_values[[year - 1]]
    )
    mean_length[year, -1] <- next_year[["mean"]]
    sd_length[year, -1] <- next_year[["sd"]]
  }
  if (n_rows == 1) {
    return(list(mean = mean_length[1, ], sd = sd_length[1, ]))
  }
  list(mean = mean_length, sd = sd_length)
}
