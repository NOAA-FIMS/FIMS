# A length-structured model for tests, and the age-structured model it equals
#
# The tests add BinShift, a growth module that makes the length model equal
# the age model, with testthat::local_mocked_bindings(). Its population
# length bins have lower edges at the ages - 0.5 and are 1 wide, so the forms
# read the ages as the bin midpoints. Each year, a share `stay` of the fish
# in each bin stays in it and the rest grow into the next bin, and the last
# bin keeps its fish. Recruits enter the first bin. With stay = 0 the fish
# move up 1 bin a year, as ageing moves them up 1 age, so the model equals
# the age-structured model of the same data and parameters.

#' The BinShift growth module
#'
#' @param stay The share of the fish in each bin that stays in it for 1
#'   year.
#' @param weight Weight in each bin, the population weight at age of the
#'   age-structured model.
#' @return An entry of `growth_modules` (R/module_growth.R).
bin_shift_growth <- function(stay, weight) {
  force(stay)
  force(weight)
  n_bins <- length(weight)
  growth_matrix <- diag(stay, n_bins)
  growth_matrix[cbind(1:(n_bins - 1), 2:n_bins)] <- 1 - stay
  growth_matrix[n_bins, n_bins] <- 1
  list(
    evaluate = function() {
      list(
        growth_matrix = growth_matrix,
        recruit_size = c(1, rep(0, n_bins - 1)),
        weight_at_length = weight
      )
    },
    by_year = NULL,
    inputs = function(data, parameters) list(),
    models_length = FALSE,
    model_types = "LengthStructured",
    working_scale = function(rows) rep(NA_character_, nrow(rows))
  )
}

#' The age-structured model and its length-structured twin, from data_big
#'
#' The age model fits catch, index, and age compositions with EWAA growth.
#' The length model fits the same catch and index, and the age compositions
#' as length compositions at the bin of each age. It reads the same
#' parameters, without the recruitment deviations of the cohorts in the
#' first-year numbers, which a length-structured model does not have, and
#' with its selectivity curves read by length bin.
#'
#' @return A list with `ages`, `weight`, and by model (`age`, `length`) its
#'   `data` (a FIMSFrame) and `parameters`.
length_structured_twin <- function() {
  age_rows <- dplyr::filter(
    FIMS::data_big,
    type %in% c("catch", "index", "age_comp", "weight_at_age")
  )
  ages <- sort(unique(stats::na.omit(age_rows[["age"]])))
  weight <- dplyr::filter(
    age_rows, type == "weight_at_age", is.na(fleet), timing == 1
  ) |>
    dplyr::arrange(age) |>
    dplyr::pull(observed)
  length_rows <- dplyr::bind_rows(
    dplyr::filter(age_rows, type %in% c("catch", "index")),
    dplyr::filter(age_rows, type == "age_comp") |>
      dplyr::mutate(
        type = "length_comp",
        length = age - 0.5,
        age = NA,
        uncertainty = sub("agecomp", "lengthcomp", uncertainty)
      )
  )
  age_data <- FIMSFrame(age_rows)
  age_parameters <- suppressMessages(setup_default_parameters(age_data))
  length_parameters <- age_parameters |>
    dplyr::filter(!(module_name == "Recruitment" & label == "log_devs" &
      timing <= get_start_year(age_data))) |>
    dplyr::mutate(
      module_type = dplyr::if_else(
        module_name == "Growth", "BinShift", module_type
      ),
      dimension = dplyr::if_else(is.na(dimension), NA, "length")
    )
  list(
    ages = ages,
    weight = weight,
    age = list(data = age_data, parameters = age_parameters),
    length = list(
      data = FIMSFrame(
        length_rows,
        model_type = "LengthStructured", length_bins = ages - 0.5
      ),
      parameters = length_parameters
    )
  )
}

#' The growth modules with BinShift added
#'
#' @inheritParams bin_shift_growth
with_bin_shift <- function(stay, weight) {
  modules <- FIMS:::growth_modules
  modules[["BinShift"]] <- bin_shift_growth(stay, weight)
  modules
}

#' The report of a model at its starting values
#'
#' @param input The output of initialize_fims().
report_at_start <- function(input) {
  RTMB::MakeADFun(
    function(parameters) FIMS:::fims_model(parameters, input[["model_data"]]),
    input[["parameters"]],
    map = input[["map"]], random = input[["random"]], silent = TRUE
  )$report()
}

#' A length-structured model of data_big, with bins 50 mm wide from 0
#'
#' @return A FIMSFrame of the catch, index, and length compositions.
length_frame_big <- function() {
  FIMSFrame(
    dplyr::filter(data_big, type %in% c("catch", "index", "length_comp")),
    model_type = "LengthStructured", length_bins = seq(0, 1100, by = 50)
  )
}

#' 1 row of an input by length for each population length bin
#'
#' @param type The data type, such as "fecundity_at_length".
#' @param observed The value in each bin.
#' @param timing The year, or NA for every year.
#' @param length The lower edges of the bins, by default those of
#'   length_frame_big().
#' @param ... Axis columns, such as `sex = "female"`.
#' @return A tibble with the columns of `data_big` and any axis columns.
by_length_rows <- function(type = "fecundity_at_length", observed = 1,
                           timing = NA_real_,
                           length = seq(0, 1100, by = 50), ...) {
  unit <- if (type == "maturity_at_length") "proportion" else "eggs"
  tibble::tibble(
    type = type, fleet = NA_character_, age = NA_real_, length = length,
    timing = timing, observed = observed, unit = unit,
    uncertainty = NA_character_, ...
  )
}
