# Conditional age-at-length data: counts, or proportions with a sample size,
# of the ages in 1 length bin of 1 year, compared with the expected ages of
# the fish in that bin.

#' Read 1 fleet's conditional age-at-length, 1 row per year and length bin by
#' ages
#'
#' Each year and length bin with data becomes 1 row of the observed matrix,
#' with 1 column per age. An age with no data row in that year and bin is a
#' count of 0. Proportions become counts with the multinomial `size` in the
#' uncertainty column. Missing values (-999) become NA.
#'
#' @inheritParams read_index
#' @return A list with `observed` (rows by ages), `rows` and `positions`, as
#'   described in "Data types" in R/data_types.R, and the model `year` and
#'   `length_bin` of each row of `observed`, which the cores read.
#' @noRd
read_conditional_age_at_length <- function(data, fleet, data_type,
                                           fleet_data) {
  length_bins <- fleet_data[["length_bins"]]
  if (length(length_bins) == 0) {
    # The disposition of the rows, such as "retained", or "" for all of the
    # catch, so the message names the type and disposition the user gave.
    part <- sub("^conditional_age_at_length_?", "", data_type)
    cli::cli_abort(c(
      "x" = if (nzchar(part)) {
        "Fleet {.val {fleet}} has {.val conditional_age_at_length} rows with
        the {.var disposition} {.val {part}} but no length bins."
      } else {
        "Fleet {.val {fleet}} has {.val conditional_age_at_length} data but no
        length bins."
      },
      "i" = "Conditional age-at-length needs length bins, from an
      age-to-length conversion or a growth module that models length.",
      "i" = "Check the data types of each fleet with
      {.code dplyr::count(get_data(data), fleet, type)}."
    ))
  }
  ages <- fleet_read_ages(fleet_data, get_ages(data))
  # The order of the observed matrix: by year and length bin, then by age.
  rows <- data_type_rows(data, fleet, data_type) |>
    dplyr::arrange(.data[["timing"]], .data[["length"]], .data[["age"]])
  if (!all(rows[["length"]] %in% length_bins)) {
    cli::cli_abort(c(
      "x" = "Conditional age-at-length lengths
      {.val {setdiff(rows[['length']], length_bins)}} are not the fleet's
      length bins.",
      "i" = "Use the fleet's length bins: {.val {length_bins}}.",
      "i" = "Find the rows with {.code dplyr::filter(get_data(data),
      fleet == \"{fleet}\", type == \"conditional_age_at_length\")}."
    ))
  }
  repeated <- dplyr::filter(
    dplyr::count(rows, .data[["timing"]], .data[["length"]], .data[["age"]]),
    .data[["n"]] > 1
  )
  if (nrow(repeated) > 0) {
    cli::cli_abort(c(
      "x" = "Fleet {.val {fleet}} has more than 1 conditional age-at-length
      row for the same year, length and age, in the year{?s}
      {.val {unique(repeated[['timing']])}}.",
      "i" = "Each year, length bin and age needs 1 row. A repeated row would
      replace the other, and its sd would be paired with another cell.",
      "i" = "Find the rows with {.code dplyr::count(get_data(data), fleet,
      type, timing, length, age) |> dplyr::filter(n > 1)}."
    ))
  }
  size <- unlist(parse_data_distribution(rows[["uncertainty"]])[["size"]])
  counts <- dplyr::case_when(
    rows[["observed"]] == -999 ~ NA_real_,
    rows[["unit"]] == "proportion" ~ rows[["observed"]] * size,
    .default = rows[["observed"]]
  )
  groups <- dplyr::distinct(rows, .data[["timing"]], .data[["length"]])
  row_index <- match(
    paste(rows[["timing"]], rows[["length"]]),
    paste(groups[["timing"]], groups[["length"]])
  )
  age_index <- match(rows[["age"]], ages)
  observed <- matrix(0, nrow(groups), length(ages))
  observed[cbind(row_index, age_index)] <- counts
  list(
    observed = observed,
    rows = rows,
    # Values are flattened by row of `observed` (flatten_by_year()).
    positions = (row_index - 1) * length(ages) + age_index,
    year = groups[["timing"]] - get_start_year(data) + 1,
    length_bin = match(groups[["length"]], length_bins)
  )
}

# The rules of conditional age-at-length data. See "Data types" in
# R/data_types.R.
conditional_age_at_length_data_type <- list(
  label = "conditional_age_at_length",
  source = "fleet",
  layout = "keyed",
  composition = TRUE,
  osa = FALSE,
  keys = NULL,
  read = read_conditional_age_at_length,
  expected = NULL,
  quantities = NULL
)

# Retained conditional age-at-length data: conditional_age_at_length rows with
# the disposition "retained", the ages in 1 length bin of 1 year, compared with
# the expected ages of the fish a fleet keeps in that bin
# (retained_and_discarded_compositions()). Its data set type is
# "conditional_age_at_length_retained". See "Data types" in R/data_types.R.
conditional_age_at_length_retained_data_type <- list(
  label = "conditional_age_at_length_retained",
  source = "catch",
  layout = "keyed",
  composition = TRUE,
  osa = FALSE,
  keys = NULL,
  read = read_conditional_age_at_length,
  expected = NULL,
  quantities = NULL
)

# Discarded conditional age-at-length data: conditional_age_at_length rows with
# the disposition "discarded", the ages in 1 length bin of 1 year, compared
# with the expected ages of the fish a fleet discards, alive or dead, in that
# bin (retained_and_discarded_compositions()). Its data set type is
# "conditional_age_at_length_discarded". See "Data types" in R/data_types.R.
conditional_age_at_length_discarded_data_type <- list(
  label = "conditional_age_at_length_discarded",
  source = "catch",
  layout = "keyed",
  composition = TRUE,
  osa = FALSE,
  keys = NULL,
  read = read_conditional_age_at_length,
  expected = NULL,
  quantities = NULL
)
