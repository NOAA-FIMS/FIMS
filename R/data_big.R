#' FIMS input data frame
#'
#' A data frame containing the information needed to run an age-structured stock
#' assessment model in FIMS. This data was generated using
#' the `ASSAMC` package written for the [model comparison project](
#' https://github.com/NOAA-FIMS/Age_Structured_Stock_Assessment_Model_Comparison).
#' The source code to make this dataset is in `data-raw/data_big.R` which is on
#' GitHub but will not be in your local installation because it is in the
#' .Rbuildignore file.
#'
#' @format
#' A data frame with `r NROW(data_big)` observations of `r NCOL(data_big)`
#' variables:
#' \describe{
#'   \item{type}{The type of input the row contains. Allowed types include
#'   `r glue::glue_collapse(fims_input_types, sep = ", ", last = ", and ")`.}
#'   \item{fleet}{A character string providing the name of the information
#'     source that the input was collected from, e.g., `"Trawl fishery"` or
#'     `"age_zero_survey"`. Entries can be `NA` for information that is not
#'     fleet/vessel specific.}
#'   \item{age}{An integer age. Entry can be `NA` if information pertains to
#'     multiple ages, e.g., total catch rather than catch of age-4 fish.
#'     In this dataset, ages start at one, therefore recruitment happens at age
#'     one not age zero.}
#'   \item{length}{A numeric length. Entry can be `NA` if information doesn't
#'     pertain to length. For `length_comp`, `length_bin`, and
#'     `age_to_length_conversion` rows, this is the lower edge of the length
#'     bin. A bin holds lengths from its lower edge up to the next lower edge.
#'     When growth is estimated in FIMS, the first bin also holds all smaller
#'     fish and the last bin holds all larger fish. With fixed
#'     `age_to_length_conversion` rows, those rows set what each bin holds. In
#'     this dataset, the bins are 50 mm wide, so `length = 250` is the bin from
#'     250 to 300 mm, and the conversion puts all fish under 50 mm in the first
#'     bin and all fish of 1100 mm or more in the last. `length_bin` rows with
#'     `fleet = NA` and `timing = NA` set the population length bins (see
#'     `vignette("fims-input-data", package = "FIMS")`).}
#'   \item{timing}{The timing, i.e., year the data was collected.}
#'   \item{observed}{The observed measurement of interest.}
#'   \item{unit}{A character string specifying the units of `observed`. Allowed
#'     units for each data type are as follows. `mt` or `number` are used for
#'     `index` and `catch` data, with 1 unit per fleet for each type.
#'     `proportion_mt` or `proportion_number` are used for `catch` rows with a
#'     `disposition` that give the share of the catch retained or discarded,
#'     by weight or by numbers (see
#'     `vignette("fims-input-data", package = "FIMS")`). `mt` is
#'     used for `weight_at_age` data. `number` or `proportion` are each viable
#'     units for the composition data, where the former is the preferred unit
#'     of measurement. `proportion` is also used for `ageing_error` data, the
#'     probability that a fish of a given true age is read as the age in
#'     `age`, and for `maturity_at_age` data, the proportion of fish at each
#'     age that are mature.}
#'   \item{uncertainty}{A character string with a right-handed formula
#'     specifying the distributional assumptions for the entry in `observed`.
#'     See [FIMSFrame()] for more information about this column. For
#'     `ageing_error` rows, the string is the true age, e.g., `"5"`.
#' }
#' }
#' @source
#' Li, B., Shertzer, K.W., Lynch, P.D., Ianelli, J.N., Legault, C.M.,
#' Williams, E.H., Methot, R.D. Jr., Brooks, E.N., Deroba, J.J., Berger, A.M.,
#' Sagarese, S.R., Brodziak, J.K.T., Taylor, I.G., Karp, M.A., Wetzel, C.R.,
#' and Supernaw, M. 2021. A comparison of 4 primary age-structured stock
#' assessment models used in the United States. Fishery Bulletin 119(2-3):
#' 149-167. \doi{10.7755/FB.119.2-3.5}
#'
#' \url{https://github.com/NOAA-FIMS/Age_Structured_Stock_Assessment_Model_Comparison}
#' @seealso
#' * [FIMSFrame()]
"data_big"

#' FIMS parameter tibble
#'
#' A tibble of default FIMS parameters updated with operating-model values for
#' the example data set. The parameter table uses the same columns and
#' structure returned by [setup_default_parameters()].
#'
#' @source
#' Li, B., Shertzer, K.W., Lynch, P.D., Ianelli, J.N., Legault, C.M.,
#' Williams, E.H., Methot, R.D. Jr., Brooks, E.N., Deroba, J.J., Berger, A.M.,
#' Sagarese, S.R., Brodziak, J.K.T., Taylor, I.G., Karp, M.A., Wetzel, C.R.,
#' and Supernaw, M. 2021. A comparison of 4 primary age-structured stock
#' assessment models used in the United States. Fishery Bulletin 119(2-3):
#' 149-167. \doi{10.7755/FB.119.2-3.5}
#'
#' \url{https://github.com/NOAA-FIMS/Age_Structured_Stock_Assessment_Model_Comparison}
#' @seealso [setup_default_parameters()]
"parameters_big"

#' FIMS fit using the example data
#'
#' Precomputed [FIMSFit] objects for the example data, with and without
#' optimization. Both objects have the same slots; the optimized fit includes
#' uncertainty information when available.
#'
#' @format An object of class `FIMSFit`.
#' @seealso [fit_fims()]
"fit_big_optimized"

#' FIMS estimates for the example data
#'
#' Precomputed estimate tibbles returned by [get_estimates()] for the example
#' data, with and without optimization.
#'
#' @format A tibble returned by [get_estimates()].
#' @seealso [get_estimates()]
"estimates_big_optimized"
