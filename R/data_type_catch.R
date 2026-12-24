# Catch data: 1 value per year, the catch a fleet takes over the year, in
# weight or numbers, compared with the Baranov catch.

#' Read 1 fleet's catch, 1 value per year
#'
#' Reads catch rows of any disposition: all of the catch, retained or
#' discarded. Missing values (-999) become NA. A 0 is also left out of the
#' likelihood, because the lognormal is not defined at 0.
#' setup_default_parameters() fixes F near 0 where the fleet caught nothing
#' (caught_nothing()).
#'
#' @inheritParams read_index
#' @return A list with `observed`, `rows` and `positions`, as described in
#'   "Data types" in R/observations.R.
#' @noRd
read_catch <- function(data, fleet, data_type, fleet_data) {
  catch <- read_index(
    data = data, fleet = fleet, data_type = data_type,
    fleet_data = fleet_data
  )
  catch[["observed"]][catch[["observed"]] %in% 0] <- NA
  catch
}

#' Read 1 fleet's share of its catch retained or discarded, 1 value per year
#'
#' Missing values (-999) become NA. A share of 0, such as nothing discarded,
#' is data, so it stays in the likelihood, where an amount of 0 does not.
#'
#' @inheritParams read_index
#' @return A list with `observed`, `rows` and `positions`, as described in
#'   "Data types" in R/observations.R.
#' @noRd
read_catch_share <- function(data, fleet, data_type, fleet_data) {
  read_index(
    data = data, fleet = fleet, data_type = data_type,
    fleet_data = fleet_data
  )
}

# The data set types (data_set_type() in R/observations.R) that give an
# amount of a fleet's catch: catch rows with no disposition, all of the
# catch, and catch rows with the disposition "retained" or "discarded", the
# part kept or discarded. setup_default_Fleet() says which of them F
# follows. Other types with the source "catch", such as compositions of the
# catch or close-kin pairs, give no amount.
catch_amount_types <- c("catch", "catch_retained", "catch_discarded")

# `catch_amount_types` in words, for messages.
catch_amount_words <- c(
  catch = "catch", catch_retained = "retained catch",
  catch_discarded = "discarded catch"
)

# The data set types that give a share of a fleet's catch: catch rows with
# the disposition "retained" or "discarded" and a unit in `share_units`
# (R/observations.R), the share of the catch kept or discarded. A share is
# not an amount, so it sets no F and says nothing about whether the fleet
# fished.
catch_share_types <- c(
  "catch_retained_proportion", "catch_discarded_proportion"
)

# `catch_share_types` in words, for messages.
catch_share_words <- c(
  catch_retained_proportion = "share retained",
  catch_discarded_proportion = "share discarded"
)

#' Stop when catch data name a quantity of another part of the catch
#'
#' Each part of the catch has its own quantities, such as
#' `log_catch_retained_expected` for retained catch, and the `uncertainty`
#' formula names 1. Retained catch compared with `log_catch_expected` or
#' `catch_weight`, quantities of all of the catch, would be fit to the wrong
#' values, so it stops. So does a data set whose rows name more than 1
#' quantity. A share, such as the share discarded, is compared with its own
#' expected value on the natural scale, such as
#' `catch_discarded_proportion_expected`, and an amount cannot name it.
#'
#' @param likelihood 1 entry of the model data's likelihoods.
#' @noRd
check_catch_link <- function(likelihood) {
  data_type <- likelihood[["data_type"]]
  links <- unique(likelihood[["link"]])
  catch_words <- c(catch_amount_words, catch_share_words)
  if (!data_type %in% names(catch_words) || length(links) == 0) {
    return(invisible(TRUE))
  }
  fleet <- likelihood[["fleet"]]
  # Such as "retained catch data" or "data on the share discarded".
  is_share <- data_type %in% catch_share_types
  words <- catch_words[[data_type]]
  data_words <- if (is_share) {
    paste("data on the", words)
  } else {
    paste(words, "data")
  }
  # The quantity the data set names. A share can be 0, so it is fit on the
  # natural scale.
  own <- if (is_share) {
    paste0(data_type, "_expected")
  } else {
    paste0("log_", data_type, "_expected")
  }
  # Catch rows of 1 part, such as disposition "retained" for
  # "catch_retained". Rows with no disposition are all of the catch.
  disposition <- sub("_proportion$", "", sub("^catch_", "", data_type))
  find_rows <- if (data_type == "catch" &&
    utils::hasName(likelihood[["rows"]], "disposition")) {
    "Find the rows with {.code dplyr::filter(get_data(data),
    fleet == \"{fleet}\", type == \"catch\", is.na(disposition))}."
  } else if (data_type == "catch") {
    "Find the rows with {.code dplyr::filter(get_data(data),
    fleet == \"{fleet}\", type == \"catch\")}."
  } else if (is_share) {
    "Find the rows with {.code dplyr::filter(get_data(data),
    fleet == \"{fleet}\", type == \"catch\", disposition == \"{disposition}\",
    unit %in% c(\"proportion_mt\", \"proportion_number\"))}."
  } else {
    "Find the rows with {.code dplyr::filter(get_data(data),
    fleet == \"{fleet}\", type == \"catch\",
    disposition == \"{disposition}\")}."
  }
  if (length(links) > 1) {
    cli::cli_abort(c(
      "x" = "Fleet {.val {fleet}} has {data_words} compared with more than 1
      quantity: {.val {links}}.",
      "i" = "Compare every row of 1 fleet and part of the catch with the same
      quantity, such as {.val {own}}.",
      "i" = find_rows
    ))
  }
  # The link can name its fleet, such as "fleet1.log_catch_expected".
  quantity <- sub("^log_", "", sub("^.*\\.", "", links))
  # The part of the catch a quantity is of, from the longest start of its
  # name, so "catch_retained_weight" is of the retained catch,
  # "catch_retained_proportion_expected" of the share retained, and
  # "catch_discarded_dead_weight" of the dead discards, which no data give.
  parts <- c(catch_words, catch_discarded_dead = "dead discards")
  starts <- names(parts)[startsWith(quantity, paste0(names(parts), "_"))]
  if (length(starts) == 0) {
    return(invisible(TRUE))
  }
  part <- starts[which.max(nchar(starts))]
  if (part == data_type) {
    return(invisible(TRUE))
  }
  cli::cli_abort(c(
    "x" = "Fleet {.val {fleet}} has {data_words} compared with
    {.val {links}}, a quantity of the {parts[[part]]}.",
    "i" = if (is_share) {
      "Compare them with {.val {own}} in the {.var uncertainty} formula,
      such as {.code ~ dbeta(mean = {own}, precision = 50)}."
    } else {
      "Compare them with {.val {own}} in the {.var uncertainty} formula,
      such as {.code ~ dlnorm(meanlog = {own}, sdlog = 0.05)}."
    },
    "i" = find_rows
  ))
}

#' Whether a fleet caught nothing in a year, or in a year and axis levels
#'
#' It caught nothing when its catch is given and 0, or when its retained and
#' discarded catch are both given and 0. Given means not -999. A retained
#' catch of 0 alone is not enough: a fleet with Retention rows that keeps
#' nothing, such as a bycatch fleet, still fished. A discarded catch of 0
#' alone is not enough either, as the fleet may have kept all it caught.
#' setup_default_parameters() writes F before the Retention rows are added,
#' so it cannot tell a fleet that keeps every fish, whose retained catch is
#' its catch, from a fleet that keeps nothing. check_initialize_inputs()
#' warns when F is estimated where every catch given is 0.
#'
#' @param type,observed The data set types (data_set_type()) and `observed`
#'   values of the fleet's catch rows there.
#' @return TRUE or FALSE.
#' @noRd
caught_nothing <- function(type, observed) {
  is_given_zero <- function(data_type) {
    given <- observed[type == data_type & observed != -999]
    length(given) > 0 && all(given == 0)
  }
  is_given_zero("catch") ||
    (is_given_zero("catch_retained") && is_given_zero("catch_discarded"))
}

# The rules of catch data. See "Data types" in R/observations.R.
catch_data_type <- list(
  label = "catch",
  source = "catch",
  layout = "year",
  composition = FALSE,
  osa = TRUE,
  keys = NULL,
  read = read_catch,
  expected = NULL,
  quantities = NULL
)

# Retained catch data: catch rows with the disposition "retained", 1 value per
# year, the catch a fleet keeps, compared with retention times the Baranov
# catch (retained_and_discarded_expected()). Its data set type is
# "catch_retained". See "Data types" in R/observations.R.
catch_retained_data_type <- list(
  label = "catch_retained",
  source = "catch",
  layout = "year",
  composition = FALSE,
  osa = TRUE,
  keys = NULL,
  read = read_catch,
  expected = NULL,
  quantities = NULL
)

# Discarded catch data: catch rows with the disposition "discarded", 1 value
# per year, the catch a fleet discards, alive or dead, compared with (1 -
# retention) times the Baranov catch (retained_and_discarded_expected()). Its
# data set type is "catch_discarded". See "Data types" in R/observations.R.
catch_discarded_data_type <- list(
  label = "catch_discarded",
  source = "catch",
  layout = "year",
  composition = FALSE,
  osa = TRUE,
  keys = NULL,
  read = read_catch,
  expected = NULL,
  quantities = NULL
)

# The share of a fleet's catch that it keeps: catch rows with the disposition
# "retained" and a unit in `share_units` (R/observations.R), 1 value per year
# from 0 to 1. By weight, it is compared with the sum over ages of retention
# times the catch weight, over the catch weight, and by numbers the same in
# numbers (retained_and_discarded_expected()). Its data set type is
# "catch_retained_proportion". See "Data types" in R/observations.R. OSA
# residuals are left out, as for the share discarded below.
catch_retained_proportion_data_type <- list(
  label = "catch_retained_proportion",
  source = "catch",
  layout = "year",
  composition = FALSE,
  osa = FALSE,
  keys = NULL,
  read = read_catch_share,
  expected = NULL,
  quantities = NULL
)

# The share of a fleet's catch that it discards: catch rows with the
# disposition "discarded" and a unit in `share_units` (R/observations.R), 1
# value per year from 0 to 1. By weight, it is compared with the sum over ages
# of (1 - retention) times the catch weight, over the catch weight, and by
# numbers the same in numbers (retained_and_discarded_expected()). Its data set
# type is "catch_discarded_proportion". See "Data types" in R/observations.R.
# OSA residuals are left out, as osa_residuals() tells data sets apart by type
# and disposition, and a share and an amount of 1 disposition have the same
# type and disposition.
# TODO: Give shares OSA residuals once the table of osa_residuals() has a
# `unit` column, which tells a share from an amount.
catch_discarded_proportion_data_type <- list(
  label = "catch_discarded_proportion",
  source = "catch",
  layout = "year",
  composition = FALSE,
  osa = FALSE,
  keys = NULL,
  read = read_catch_share,
  expected = NULL,
  quantities = NULL
)
