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
  probability <- bin_probabilities(
    mean_length, ad_max(sd_length, 1e-8), edges
  ) + 1e-12
  probability / RTMB::rowSums(probability)
}

#' The probability of each length bin at each age
#'
#' Normal length at age integrated over each bin. The first bin also holds
#' all shorter lengths and the last bin all longer lengths.
#'
#' @inheritParams length_distribution
#' @param sd_length SD of length at each age, above 0.
#' @return Matrix of probabilities, ages by bins.
#' @noRd
bin_probabilities <- function(mean_length, sd_length, edges) {
  n_bins <- length(edges) - 1
  n_ages <- length(mean_length)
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
  cbind(
    below[, 1],
    below[, -1, drop = FALSE] - below[, -(n_bins - 1), drop = FALSE],
    above_last
  )
}

#' Integrals of curves of length over each length bin, at each age
#'
#' For a curve g(l), such as selectivity, the integral over bin j of
#' g(l) f(l | a), where f(l | a) is the normal density of length at age a.
#' It is the probability of the bin (bin_probabilities()) times the mean of
#' g over the bin, weighted by f at nodes l_k with weights w_k:
#'   P_j(a) sum_k w_k g(l_k) f(l_k | a) / sum_k w_k f(l_k | a).
#' The constant of the density cancels, so f is exp(-z^2 / 2), with z the
#' length in SD from the mean. This is exact for a curve that is constant
#' within each bin, such as 1 value per bin.
#'
#' A closed bin has 10 Gauss-Legendre nodes (legendre_quadrature()) at fixed
#' lengths, so every age reads the curve at the same lengths. Against
#' stats::integrate() at the same SD, the key of a logistic curve is within
#' 2e-11 at the data_big bins, and 3e-7 for bins up to 10 SD of length at
#' age wide.
#'
#' The first bin holds all shorter fish and the last all longer fish, so each
#' has 16 pieces 1 SD wide from its inner edge outward, with 5 nodes each.
#' When the mean is more than 8 SD inside such a bin, the pieces start 8 SD
#' from the mean, by a smooth maximum (ad_max()), so they still cover its
#' fish. Lengths below 0 in the first bin count as 0, as in
#' expected_at_length(). Each mean adds 1e-300 to the sum of its weights, so
#' a bin far from every node, whose density rounds to 0, gives 0 with a
#' finite gradient.
#'
#' @inheritParams length_distribution
#' @param curves A list of curves, each a function of lengths (a vector) and
#'   the index of the bin of each length, that returns the curve at each
#'   length.
#' @param mean_length,sd_length Mean and SD of length at each age.
#' @return A list of matrices, ages by bins, 1 per curve.
#' @noRd
bin_integrals <- function(curves, mean_length, sd_length, edges) {
  n_bins <- length(edges) - 1
  n_ages <- length(mean_length)
  sd_length <- ad_max(sd_length, 1e-8)
  probability <- bin_probabilities(mean_length, sd_length, edges)
  # The weighted mean of each curve over the nodes of 1 bin: `lengths` is
  # [age, node], and `values` the curve at them.
  node_mean <- function(lengths, weights, values) {
    n_nodes <- length(weights)
    z <- (lengths - RTMB::matrix(mean_length, n_ages, n_nodes)) /
      RTMB::matrix(sd_length, n_ages, n_nodes)
    density <- RTMB::matrix(weights, n_ages, n_nodes, byrow = TRUE) *
      exp(-0.5 * z * z)
    density <- RTMB::matrix(density, n_ages, n_nodes)
    lapply(values, function(at_nodes) {
      RTMB::rowSums(density * RTMB::matrix(at_nodes, n_ages, n_nodes)) /
        (RTMB::rowSums(density) + 1e-300)
    })
  }
  # The bins as columns, 1 list per curve.
  by_bin <- vector("list", n_bins)
  closed <- legendre_quadrature(10)
  for (bin in seq_len(n_bins)[-c(1, n_bins)]) {
    width <- edges[bin + 1] - edges[bin]
    lengths <- edges[bin] + width * (closed[["node"]] + 1) / 2
    # The curve at the 10 lengths, the same for every age.
    values <- lapply(curves, function(curve) {
      RTMB::matrix(curve(lengths, rep(bin, 10)), n_ages, 10, byrow = TRUE)
    })
    by_bin[[bin]] <- node_mean(
      RTMB::matrix(lengths, n_ages, 10, byrow = TRUE), closed[["weight"]],
      values
    )
  }
  # The distance of each node of an open bin from where its pieces start,
  # in SD.
  piece <- legendre_quadrature(5)
  offsets <- as.vector(outer((piece[["node"]] + 1) / 2, 0:15, `+`))
  open_weights <- rep(piece[["weight"]], 16)
  n_open <- length(offsets)
  open_bin <- function(bin, edge, direction) {
    inside <- direction * (mean_length - edge) / sd_length
    start <- edge + direction * sd_length * ad_max(inside - 8, 0)
    lengths <- RTMB::matrix(start, n_ages, n_open) + direction *
      RTMB::matrix(sd_length, n_ages, n_open) *
      RTMB::matrix(offsets, n_ages, n_open, byrow = TRUE)
    lengths <- RTMB::matrix(lengths, n_ages, n_open)
    read_at <- lengths
    if (direction < 0) {
      read_at <- (lengths + sqrt(lengths * lengths +
        (1e-4 * RTMB::matrix(sd_length, n_ages, n_open))^2)) / 2
    }
    values <- lapply(curves, function(curve) {
      curve(as.vector(read_at), rep(bin, n_ages * n_open))
    })
    node_mean(lengths, open_weights, values)
  }
  by_bin[[1]] <- open_bin(1, edges[2], -1)
  by_bin[[n_bins]] <- open_bin(n_bins, edges[n_bins], 1)
  lapply(seq_along(curves), function(curve) {
    means <- do.call(cbind, lapply(by_bin, `[[`, curve))
    probability * RTMB::matrix(means, n_ages, n_bins)
  })
}

#' The midpoints of length bins from their lower edges
#'
#' The last bin is as wide as the one before it (edges_from_lower_edges()).
#' The forms of a length-structured model read the midpoints of the
#' population length bins, and the default rows of a curve by length in an
#' age-structured model those of the fleet's bins (form_bins()).
#'
#' @param lower_edges The lower edges, from smallest to largest.
#' @param fleet The fleet name, or "population", for the error message.
#' @noRd
length_bin_midpoints <- function(lower_edges, fleet = "population") {
  edges <- edges_from_lower_edges(lower_edges, fleet)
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
