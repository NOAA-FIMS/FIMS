# Age-to-length keys
#
# An age-to-length key gives P(length bin | age), with 1 row per age that
# sums to 1. A fleet's key is either data (a fixed key in the FIMSFrame) or is
# derived from growth: normal length at age integrated over the fleet's own
# length bins, so no fleet's key depends on another set of bins.

#' Distribution of length at age over length bins
#'
#' Normal length at age, integrated over each bin. The first bin also holds
#' all shorter lengths and the last bin all longer lengths. 1e-12 is added to
#' every bin before the rows are renormalized, so no bin has zero probability
#' and its log stays finite.
#'
#' @param mean_length,sd_length Mean and SD of length at each age.
#' @param edges Bin edges. There are length(edges) - 1 bins.
#' @return Matrix of probabilities, ages by bins.
#' @noRd
length_distribution <- function(mean_length, sd_length, edges) {
  n_bins <- length(edges) - 1
  n_ages <- length(mean_length)
  sd_length <- ad_max(sd_length, 1e-8)
  # Cumulative probability below each interior edge, ages by edges.
  interior_edges <- matrix(edges[2:n_bins], n_ages, n_bins - 1, byrow = TRUE)
  # RTMB's pnorm(), matrix() and rowSums() work on AD values. The base and
  # stats versions do not.
  below <- RTMB::pnorm(
    interior_edges,
    RTMB::matrix(mean_length, n_ages, n_bins - 1),
    RTMB::matrix(sd_length, n_ages, n_bins - 1)
  )
  below <- RTMB::matrix(below, n_ages, n_bins - 1)
  # The upper tail is written as pnorm(2 * mean - edge), which equals
  # 1 - pnorm(edge) but avoids the loss of precision from subtracting a
  # number close to 1 from 1.
  above_last <- RTMB::pnorm(2 * mean_length - edges[n_bins], mean_length, sd_length)
  probability <- cbind(
    below[, 1],
    below[, -1, drop = FALSE] - below[, -(n_bins - 1), drop = FALSE],
    above_last
  ) + 1e-12
  probability / RTMB::rowSums(probability)
}

#' The midpoints of length bins from their lower edges
#'
#' The last bin is as wide as the one before it (edges_from_lower_edges()).
#' The forms of a length-structured model read the midpoints of the
#' population length bins.
#'
#' @param lower_edges The lower edges, from smallest to largest.
#' @noRd
length_bin_midpoints <- function(lower_edges) {
  edges <- edges_from_lower_edges(lower_edges, "population")
  (edges[-1] + edges[-length(edges)]) / 2
}

#' Fleet bin edges from the lower edges in the data
#'
#' The last bin is given the same width as the one before it. The lower edges
#' come from resolve_fleet_length_bins(), which sorts them and removes
#' duplicates.
#'
#' @param lower_edges The fleet's length bins (lower edges).
#' @param fleet The fleet name, for the error message.
#' @noRd
edges_from_lower_edges <- function(lower_edges, fleet) {
  n_bins <- length(lower_edges)
  if (n_bins < 2) {
    cli::cli_abort(c(
      "x" = "Fleet {.val {fleet}} has {n_bins} length bin{?s}:
      {.val {lower_edges}}.",
      "i" = "A fleet with length data needs at least 2 length bins, because
      the width of the last bin is set from the bin before it.",
      "i" = "Check the fleet's lengths with {.code dplyr::count(get_data(data),
      fleet, type, length)}."
    ))
  }
  c(
    lower_edges,
    lower_edges[n_bins] + (lower_edges[n_bins] - lower_edges[n_bins - 1])
  )
}
