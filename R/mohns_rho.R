#' Calculate Mohn's rho for retrospective analysis
#'
#' @title Calculate Mohn's rho for retrospective analysis
#'
#' @description
#' Calculates Mohn's rho, a diagnostic statistic that summarizes the bias in
#' retrospective analysis. The statistic measures the average relative difference
#' between estimates from retrospective peels and the reference model at the
#' corresponding terminal year of each peel. A value close to zero suggests
#' minimal retrospective bias, while larger absolute values indicate potential
#' model misspecification or data conflicts.
#'
#' The formula for Mohn's rho is:
#' \deqn{\rho = \frac{1}{n} \sum_{i=1}^{n} \frac{x_{peel,i} - x_{base,i}}{x_{base,i}}}
#' where n is the number of retrospective peels, \eqn{x_{peel,i}} is the
#' estimated value from peel i at its terminal year, and \eqn{x_{base,i}} is
#' the value from the base model at that same year.
#'
#' The terminal year of a peel is its last model year, which is the last year
#' of `log_Fmort`. Some quantities, such as `spawning_biomass` and
#' `expected_recruitment`, also have a value for the start of the year after,
#' which is not used. For recruitment, that value is the mean of the
#' stock-recruitment relationship, with no recruitment deviation.
#'
#' A quantity can have more than 1 series, for example `index_expected` has 1
#' series per fleet and `numbers_at_age` has 1 series per age. Mohn's rho is
#' calculated for each series, where a series is a unique combination of
#' `module_name`, `module_id`, `fleet`, `age`, and `length`.
#'
#' @param retro_fit List returned by the [run_fims_retrospective()] function
#' containing `years_to_remove` (vector of years peeled) and `estimates`
#' (data frame with retrospective results, including the `log_Fmort` rows)
#' @param quantity Character string specifying which quantity to calculate
#' Mohn's rho for (e.g., "spawning_biomass", "expected_recruitment",
#' "index_expected", "numbers_at_age"). The quantity must be estimated for
#' each year.
#'
#' @return A tibble with 1 row per series. It has a `label` column, the
#' identifying columns that apply to the quantity (e.g., `fleet` for
#' `index_expected` or `age` for `numbers_at_age`), and a `mohns_rho` column.
#' A series with no valid peel has a `mohns_rho` of `NA`. Values close to zero
#' indicate minimal retrospective bias. Positive values mean that, on average,
#' each peel's terminal-year estimate is higher than the reference model's
#' estimate for the same year (retrospective overestimation), while negative
#' values mean retrospective underestimation.
#'
#' @references
#' Mohn (1999). The retrospective problem in sequential population analysis:
#' An investigation using cod fishery and simulated data. ICES Journal of Marine
#' Science, 56(4), 473-488. https://doi.org/10.1006/jmsc.1999.0481.
#'
#' Hurtado-Ferro et al. (2015). Looking in the rear-view mirror: bias and
#' retrospective patterns in integrated, age-structured stock assessment models.
#' ICES Journal of Marine Science, 72(1), 99-110.
#' https://doi.org/10.1093/icesjms/fsu198.
#'
#' @export
#' @keywords diagnostics
#'
#' @importFrom rlang .data
#'
#' @examples
#' \dontrun{
#' library(FIMS)
#' # Use built-in dataset from FIMS
#' data("data_big")
#' # Prepare data for FIMS model
#' data_4_model <- FIMSFrame(data_big)
#' # Create parameters
#' parameters <- setup_default_parameters(data = data_4_model)
#'
#' # Run retrospective analysis
#' retro_fit <- run_fims_retrospective(
#'   years_to_remove = 0:5,
#'   data = data_big,
#'   parameters = parameters,
#'   n_cores = 1
#' )
#'
#' # Calculate Mohn's rho for spawning biomass
#' rho_sb <- calculate_mohns_rho(retro_fit, quantity = "spawning_biomass")
#'
#' # Calculate Mohn's rho for recruitment
#' rho_rec <- calculate_mohns_rho(retro_fit, quantity = "expected_recruitment")
#'
#' # Calculate Mohn's rho for each fleet's expected index
#' rho_index <- calculate_mohns_rho(retro_fit, quantity = "index_expected")
#' }
calculate_mohns_rho <- function(retro_fit, quantity) {
  # Input validation
  if (!is.list(retro_fit)) {
    cli::cli_abort("{.arg retro_fit} must be a list")
  }

  if (!all(c("years_to_remove", "estimates") %in% names(retro_fit))) {
    cli::cli_abort("{.arg retro_fit} must contain 'years_to_remove' and 'estimates' elements")
  }

  if (!is.character(quantity) || length(quantity) != 1) {
    cli::cli_abort("{.arg quantity} must be a single character string")
  }

  # Check that the first model has 0 years peeled (i.e., it's the reference model)
  if (0 != retro_fit[["years_to_remove"]][[1]]) {
    cli::cli_abort(c(
      "x" = "{.arg retro_fit} must contain the reference run, with 0 years
      removed, first.",
      "i" = "{.code years_to_remove} starts at
      {retro_fit[['years_to_remove']][[1]]}. Run
      {.fn run_fims_retrospective} with {.arg years_to_remove} starting at 0,
      for example {.code years_to_remove = 0:5}."
    ))
  }

  # Filter estimates for the specified quantity
  retro_estimates <- retro_fit[["estimates"]] |>
    dplyr::filter(.data$label %in% quantity)

  # Check that the quantity exists in the estimates
  if (nrow(retro_estimates) == 0) {
    cli::cli_abort("Quantity {.val {quantity}} not found in estimates. Check the {.field label} column")
  }

  if (all(is.na(retro_estimates[["year"]]))) {
    cli::cli_abort(c(
      "x" = "Quantity {.val {quantity}} has no {.field year}, so it has no
      terminal year to compare across peels.",
      "i" = "Use a quantity that is estimated for each year, for example
      {.val spawning_biomass}."
    ))
  }

  # Each peel is compared in its last model year. log_Fmort has 1 value per
  # fleet and model year, so its last year is the last model year.
  reference_Fmort_years <- retro_fit[["estimates"]] |>
    dplyr::filter(
      .data$label == "log_Fmort",
      .data$retrospective_peel == retro_fit[["years_to_remove"]][[1]]
    ) |>
    dplyr::pull(.data$year)
  if (length(reference_Fmort_years) == 0) {
    cli::cli_abort(c(
      "x" = "{.arg retro_fit} has no {.val log_Fmort} estimates for the
      reference run.",
      "i" = "Each run is compared in its last model year, the last year of
      {.val log_Fmort}.",
      "i" = "Use {.code dplyr::count(retro_fit[['estimates']], label)} to see
      which labels are in the estimates."
    ))
  }
  end_year <- max(reference_Fmort_years, na.rm = TRUE) -
    retro_fit[["years_to_remove"]]

  # A quantity can have more than 1 series, e.g., 1 per fleet or 1 per age.
  # Each series gets its own rho.
  series_columns <- intersect(
    c("module_name", "module_id", "fleet", "age", "length"),
    names(retro_estimates)
  )

  # Stop if a series has more than 1 row for the same year and peel, because
  # then there is no single value to compare
  duplicates <- retro_estimates |>
    dplyr::count(dplyr::across(dplyr::all_of(
      c(series_columns, "year", "retrospective_peel")
    ))) |>
    dplyr::filter(.data$n > 1)
  if (nrow(duplicates) > 0) {
    cli::cli_abort(c(
      "x" = "Quantity {.val {quantity}} has more than 1 row for the same
      year and peel within a series.",
      "i" = "A series is set by {.field {series_columns}}. For example, peel
      {duplicates[['retrospective_peel']][[1]]} has
      {duplicates[['n']][[1]]} rows in year {duplicates[['year']][[1]]}."
    ))
  }

  # 1 row per peel with the year it is compared in, its last model year
  peels <- tibble::tibble(
    retrospective_peel = retro_fit[["years_to_remove"]][-1],
    year = end_year[-1]
  )
  # 1 row per series of the quantity
  series <- retro_estimates |>
    dplyr::distinct(dplyr::across(dplyr::all_of(series_columns)))
  # Values from the reference model, for every series and year
  reference_values <- retro_estimates |>
    dplyr::filter(
      .data$retrospective_peel == retro_fit[["years_to_remove"]][[1]]
    ) |>
    dplyr::select(
      dplyr::all_of(c(series_columns, "year")),
      ref_value = "estimated"
    )
  # Values from every model, for every series, year, and peel
  peel_values <- retro_estimates |>
    dplyr::select(
      dplyr::all_of(c(series_columns, "year", "retrospective_peel")),
      peel_value = "estimated"
    )
  # 1 row for each series and peel, with the peel's value and the reference
  # model's value in the peel's last model year. A row is skipped if either
  # value is missing or the reference value is 0, because the relative
  # difference cannot be calculated.
  comparisons <- dplyr::cross_join(series, peels) |>
    dplyr::left_join(
      peel_values,
      by = c(series_columns, "year", "retrospective_peel")
    ) |>
    dplyr::left_join(reference_values, by = c(series_columns, "year")) |>
    dplyr::mutate(
      skip_reason = dplyr::case_when(
        is.na(.data$peel_value) | is.na(.data$ref_value) ~
          "missing or NA value",
        .data$ref_value == 0 ~ "reference value is zero",
        .default = NA_character_
      ),
      relative_difference = dplyr::if_else(
        is.na(.data$skip_reason),
        (.data$peel_value - .data$ref_value) / .data$ref_value,
        NA_real_
      )
    )

  # Report all skipped comparisons in 1 warning, grouped by reason and peel
  skipped <- dplyr::filter(comparisons, !is.na(.data$skip_reason))
  if (nrow(skipped) > 0) {
    skipped_summary <- skipped |>
      dplyr::count(.data$skip_reason, .data$retrospective_peel, .data$year)
    cli::cli_warn(c(
      "!" = "Skipped {nrow(skipped)} of {nrow(comparisons)} peel comparison{?s}
      for {.val {quantity}}.",
      stats::setNames(
        sprintf(
          "Peel %s, year %s: %s (%s series)",
          skipped_summary[["retrospective_peel"]],
          skipped_summary[["year"]],
          skipped_summary[["skip_reason"]],
          skipped_summary[["n"]]
        ),
        rep("i", nrow(skipped_summary))
      )
    ))
  }

  # Stop if no series has a single peel to compare
  if (all(is.na(comparisons[["relative_difference"]]))) {
    cli::cli_abort("No valid retrospective peels found to calculate Mohn's rho")
  }

  # Average across peels (not including the reference model). A series with
  # no valid peel gets NA.
  mohn_rho <- comparisons |>
    dplyr::summarize(
      mohns_rho = if (all(is.na(.data$relative_difference))) {
        NA_real_
      } else {
        mean(.data$relative_difference, na.rm = TRUE)
      },
      .by = dplyr::all_of(series_columns)
    ) |>
    # Drop identifiers that do not apply to this quantity, e.g., age for
    # spawning biomass
    dplyr::select(dplyr::where(\(x) !all(is.na(x)))) |>
    dplyr::mutate(label = quantity, .before = 1)

  return(mohn_rho)
}
