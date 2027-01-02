# Projections: the user's rules as parameter rows
#
# add_projection() writes 1 row per choice and value, with module_name
# "Projection" and the choice in `label`, as add_reference_points() does
# (R/setup_reference_points.R). Each row of the `fishing` table is 1 row with
# label "fishing": its type in `choice`, and its fleet, year (`timing`),
# value, unit, and disposition in the columns of those names. Only these rows
# use `unit` and `disposition`, and they share `choice` with the
# ReferencePoints rows. initialize_fims() takes
# the rows out of the parameters (read_projection()), so no module reads
# them, and run_history() (R/core_schedule_step_year.R) applies them on the
# tape that fit_fims() records after the fit (R/core_projection.R).

# The types of a fishing rule, and the words of the other choices.
projection_words <- list(
  type = c("Fmort", "mean_Fmort", "catch"),
  unit = c("mt", "number"),
  recruitment = c("process", "mean", "median")
)

# The columns of the `fishing` table of add_projection().
projection_fishing_columns <- c(
  "type", "fleet", "timing", "value", "unit", "disposition"
)

#' Add a projection to a model
#'
#' A projection runs the population forward through the model years after
#' the last year with data, with the fishing you choose in each year. FIMS
#' fits the model first and then runs the projection at the estimates, so the
#' projection does not change the estimates. Its standard errors come from
#' the same `sdreport()` as the other derived quantities.
#'
#' Get the projection with [get_projection()], and each projected quantity,
#' such as spawning biomass, from [get_estimates()].
#'
#' The projection years are the model years after the last year with data.
#' Add them with the `years` argument of [FIMSFrame()], such as
#' `FIMSFrame(data, years = 1:35)` for data that end in year 30. Weight at
#' age, and maturity or fecundity at age when they are data, need rows for
#' those years and the year after the last, as in any model.
#'
#' Each row of `fishing` sets 1 fleet's F in 1 projection year:
#' * `"Fmort"` sets the fleet's `Fmort` to `value`, in every category the
#'   fleet fishes.
#' * `"mean_Fmort"` sets it to the mean of its estimated `Fmort` over
#'   `fmort_years`, the status quo F.
#' * `"catch"` finds the F that gives a catch of `value`, in the `unit`
#'   `"mt"` (weight) or `"number"`. `disposition` is `NA` for all of the
#'   catch, or `"retained"` for the retained catch.
#'
#' With a fleet, a catch is that fleet's, and its mean `Fmort` over
#' `share_years` is scaled. With `fleet = NA`, the catch is the sum over every
#' fleet that fishes, and 1 multiplier scales each fleet's mean `Fmort` over
#' `share_years`, so the fleets keep those shares of F. The catches of 1 year
#' are solved together.
#'
#' A fleet that fishes but has no row in a projection year has an F of 0
#' that year. `NULL` for `fishing` gives no fishing in any projection year.
#'
#' A fleet's F at age is its `Fmort` times its `Fmort_multiplier` and its
#' selectivity of that year, as in the other model years. The `Fmort` rows of
#' the projection years are not read, and [initialize_fims()] holds those
#' that are fixed effects constant.
#'
#' Each F for a catch is found by a root finder at the estimates, and then
#' `newton_steps` Newton steps inside the model give it its standard error.
#' The root finder searches until the largest F at age of the fish that die
#' reaches 20.
#'
#' When no F in that range reaches the catch, FIMS warns after the fit, and
#' the fit is kept. That year and the later projection years are then `NA` in
#' [get_estimates()] and [get_projection()], as are reference points that
#' average F or recruitment over them. [get_report()] keeps the values of
#' the model, in which every fleet has an F of 0 from that year on.
#'
#' The fit holds the F of the projection years at their `Fmort` values, so
#' those years must not change the fit. [initialize_fims()] stops on a
#' penalty on a model quantity in a projection year, such as on spawning
#' biomass, and on a fixed effect there whose mean reads the model, such as a
#' fixed-effect `log_r`, whose mean is the stock-recruit curve. Random effects
#' there do not change the fit, as only their own process scores them.
#'
#' Recruitment in the projection years is either the recruitment process,
#' or 1 number for every projection year:
#' * `"process"`: the stock-recruit curve at the projected spawning output,
#'   with the recruitment deviations or `log_r` values of those years. When
#'   they are random effects, no data inform them, so each takes the value
#'   its process predicts from the fitted years: the curve for independent
#'   deviations, or a deviation that decays toward 0 for deviations
#'   correlated from year to year (AR1). Their variance is in the standard
#'   errors of the projection.
#' * `"mean"` or `"median"`: that statistic of the recruits that enter in
#'   `recruitment_years`, as `expected_recruitment` in [get_estimates()]
#'   gives them.
#'
#' FIMS makes no projection choice for you, so each argument is required.
#' `NULL` is a choice for `fishing`, `fmort_years`, `share_years`, and
#' `recruitment_years`. Call this last, after [add_partition()] and the other
#' steps that add rows.
#'
#' @param parameters The parameter tibble.
#' @param fishing A data frame with at most 1 row per fleet and projection
#'   year, and the columns `type` (`"Fmort"`, `"mean_Fmort"`, or `"catch"`),
#'   `fleet`, `timing` (the year), `value`, `unit`, and `disposition`.
#'   `value` is `NA` for `"mean_Fmort"`, and `unit` and `disposition` are
#'   `NA` except for `"catch"`. `NULL` for no fishing.
#' @param fmort_years The model years with data whose `Fmort` is averaged for
#'   `"mean_Fmort"`, or `NULL` with no `"mean_Fmort"` row.
#' @param share_years The model years with data whose `Fmort` is averaged and
#'   scaled for `"catch"`, or `NULL` with no `"catch"` row.
#' @param recruitment `"process"`, `"mean"`, or `"median"`.
#' @param recruitment_years The model years with data whose recruits are
#'   averaged with `"mean"` or `"median"`, or `NULL` with `"process"`.
#' @param newton_steps The number of Newton steps, 1 or more, taken inside the
#'   model from each F that a root finder first finds at the estimates. The
#'   steps give F its standard error.
#' @return The parameter tibble with the Projection rows.
#' @keywords setup_default_parameters
#' @export
#' @examples
#' \dontrun{
#' # data_big has data in years 1 to 30, so years 31 to 33 are projected.
#' # Weight at age of year 31 is repeated to year 34, the year after the last.
#' weight_added <- lapply(32:34, function(year) {
#'   data_big |>
#'     dplyr::filter(type == "weight_at_age", timing == 31) |>
#'     dplyr::mutate(timing = year)
#' })
#' data_4_model <- data_big |>
#'   dplyr::bind_rows(weight_added) |>
#'   FIMSFrame(years = 1:33)
#' parameters <- setup_default_parameters(data_4_model) |>
#'   add_projection(
#'     fishing = tibble::tribble(
#'       ~type, ~fleet, ~timing, ~value, ~unit, ~disposition,
#'       "catch", "fleet1", 31, 1000, "mt", NA,
#'       "mean_Fmort", "fleet1", 32, NA, NA, NA,
#'       "Fmort", "fleet1", 33, 0.2, NA, NA
#'     ),
#'     fmort_years = 28:30, share_years = 28:30, recruitment = "mean",
#'     recruitment_years = 1:30, newton_steps = 3
#'   )
#' fit <- initialize_fims(parameters, data_4_model) |> fit_fims()
#' get_projection(fit)
#' }
add_projection <- function(parameters, fishing, fmort_years, share_years,
                           recruitment, recruitment_years, newton_steps) {
  choice_names <- setdiff(names(formals()), "parameters")
  not_given <- setdiff(choice_names, names(match.call()))
  if (length(not_given) > 0) {
    cli::cli_abort(c(
      "x" = "{.fn add_projection} was not given {.arg {not_given}}.",
      "i" = "FIMS makes no projection choice for you, so each argument is
      required. {.code NULL} is a choice for {.arg fishing},
      {.arg fmort_years}, {.arg share_years}, and
      {.arg recruitment_years}."
    ))
  }
  if (any(parameters[["module_name"]] %in% "Projection")) {
    cli::cli_abort(c(
      "x" = "{.arg parameters} already has Projection rows.",
      "i" = "Remove them first with {.code dplyr::filter(parameters,
      module_name != \"Projection\")}."
    ))
  }
  if (!is.null(fishing)) {
    fishing <- tibble::as_tibble(fishing)
  }
  check_projection_choices(mget(choice_names))
  rows <- function(label, value = NA_real_, timing = NA_integer_,
                   fleet = NA_character_, choice = NA_character_,
                   unit = NA_character_, disposition = NA_character_) {
    tibble::tibble(
      module_name = "Projection", label = label, value = value,
      timing = as.integer(timing), fleet = fleet, choice = choice,
      unit = unit, disposition = disposition, estimation_type = "constant"
    )
  }
  new_rows <- dplyr::bind_rows(
    if (!is.null(fishing) && nrow(fishing) > 0) {
      rows("fishing",
        value = as.numeric(fishing[["value"]]), timing = fishing[["timing"]],
        fleet = as.character(fishing[["fleet"]]), choice = fishing[["type"]],
        unit = as.character(fishing[["unit"]]),
        disposition = as.character(fishing[["disposition"]])
      )
    },
    if (length(fmort_years) > 0) rows("fmort_year", timing = fmort_years),
    if (length(share_years) > 0) rows("share_year", timing = share_years),
    rows("recruitment", choice = recruitment),
    if (length(recruitment_years) > 0) {
      rows("recruitment_year", timing = recruitment_years)
    },
    rows("newton_steps", value = newton_steps)
  )
  dplyr::bind_rows(parameters, new_rows)
}

#' Check the projection choices
#'
#' add_projection() checks its arguments here, and read_projection() checks
#' the rows, which can be edited by hand.
#'
#' @param choices A named list of choices, named as the arguments of
#'   add_projection().
#' @return NULL, invisibly.
#' @noRd
check_projection_choices <- function(choices) {
  fishing <- choices[["fishing"]]
  types <- character(0)
  if (!is.null(fishing)) {
    check_projection_fishing(fishing)
    types <- fishing[["type"]]
  }
  recruitment <- choices[["recruitment"]]
  allowed <- projection_words[["recruitment"]]
  if (!rlang::is_string(recruitment) || !recruitment %in% allowed) {
    cli::cli_abort(c(
      "x" = "{.arg recruitment} is {.val {recruitment}}.",
      "i" = "Use 1 of {.or {.val {allowed}}}."
    ))
  }
  # Each set of years is read by 1 choice, so years that no choice reads, or
  # a choice with no years, stop.
  needs <- list(
    fmort_years = list(
      needed = "mean_Fmort" %in% types, by = "a {.val mean_Fmort} row"
    ),
    share_years = list(needed = "catch" %in% types, by = "a {.val catch} row"),
    recruitment_years = list(
      needed = recruitment != "process",
      by = "{.arg recruitment} {.val {recruitment}}"
    )
  )
  for (name in names(needs)) {
    years <- choices[[name]]
    needed <- needs[[name]][["needed"]]
    if (needed && length(years) == 0) {
      cli::cli_abort(c(
        "x" = "{.arg {name}} is {.code NULL}, but
        {needs[[name]][['by']]} reads it.",
        "i" = "Give the model years with data to average."
      ))
    }
    if (!needed && length(years) > 0) {
      cli::cli_abort(c(
        "x" = "{.arg {name}} is given, but nothing reads it.",
        "i" = "Only {needs[[name]][['by']]} reads {.arg {name}}. Use
        {.code {name} = NULL}."
      ))
    }
    if (length(years) > 0 && (!is.numeric(years) || anyNA(years) ||
      any(years != round(years)) || anyDuplicated(years) > 0)) {
      cli::cli_abort(c(
        "x" = "{.arg {name}} is {.val {years}}.",
        "i" = "Give each model year once, as a whole number."
      ))
    }
  }
  newton_steps <- choices[["newton_steps"]]
  # With no step, F would be a constant on the tape, with a standard error
  # of 0.
  if (!rlang::is_scalar_integerish(newton_steps) || newton_steps < 1) {
    cli::cli_abort(c(
      "x" = "{.arg newton_steps} is {.val {newton_steps}}.",
      "i" = "Give 1 whole number, 1 or more, such as 3. The steps give each
      F its standard error."
    ))
  }
  invisible(NULL)
}

#' Check the fishing table of add_projection()
#'
#' @param fishing The `fishing` table, a tibble.
#' @return NULL, invisibly.
#' @noRd
check_projection_fishing <- function(fishing) {
  missing_columns <- setdiff(projection_fishing_columns, names(fishing))
  unknown_columns <- setdiff(names(fishing), projection_fishing_columns)
  if (length(missing_columns) > 0 || length(unknown_columns) > 0) {
    cli::cli_abort(c(
      "x" = "{.arg fishing} does not have the columns of a fishing table.",
      "i" = if (length(missing_columns) > 0) {
        "Missing: {.val {missing_columns}}."
      },
      "i" = if (length(unknown_columns) > 0) {
        "Not known: {.val {unknown_columns}}."
      },
      "i" = "Give the columns {.val {projection_fishing_columns}}."
    ))
  }
  type <- fishing[["type"]]
  unknown_types <- setdiff(type, projection_words[["type"]])
  if (length(unknown_types) > 0) {
    cli::cli_abort(c(
      "x" = "{.arg fishing} has the type{?s} {.val {unknown_types}}.",
      "i" = "Use {.or {.val {projection_words[['type']]}}}."
    ))
  }
  timing <- fishing[["timing"]]
  value <- suppressWarnings(as.numeric(fishing[["value"]]))
  fleet <- fishing[["fleet"]]
  unit <- fishing[["unit"]]
  disposition <- fishing[["disposition"]]
  is_catch <- type == "catch"
  # 1 problem per row, with the rule it breaks.
  problems <- c(
    "a {.var timing} that is not a whole number" = !is.numeric(timing) ||
      anyNA(timing) || any(timing != round(timing)),
    "a {.var fleet} of {.code NA} other than for a total {.val catch}" =
      any(is.na(fleet) & !is_catch),
    "an {.val Fmort} {.var value} that is not 0 or more" =
      any(type == "Fmort" & !(value >= 0) %in% TRUE),
    "a {.val mean_Fmort} {.var value} that is not {.code NA}" =
      any(type == "mean_Fmort" & !is.na(fishing[["value"]])),
    "a {.val catch} {.var value} that is not above 0" =
      any(is_catch & !(value > 0) %in% TRUE),
    "a {.val catch} {.var unit} that is not {.val mt} or {.val number}" =
      any(is_catch & !unit %in% projection_words[["unit"]]),
    "a {.val catch} {.var disposition} that is not {.code NA} or
    {.val retained}" = any(is_catch & !disposition %in% c(NA, "retained")),
    "a {.var unit} or {.var disposition} that is not {.code NA} on a row
    that is not {.val catch}" =
      any(!is_catch & (!is.na(unit) | !is.na(disposition)))
  )
  if (any(problems)) {
    problem <- cli::format_inline(names(problems)[problems][1])
    cli::cli_abort(c(
      "x" = "{.arg fishing} has {problem}.",
      "i" = "Each row sets 1 fleet's F in 1 year: {.val Fmort} with a value
      of 0 or more, {.val mean_Fmort} with a value of {.code NA}, or
      {.val catch} with a value above 0, a {.var unit} of {.val mt} or
      {.val number}, and a {.var disposition} of {.code NA} or
      {.val retained}. A total catch has a {.var fleet} of {.code NA}."
    ))
  }
  by_year <- split(fleet, timing)
  repeated <- names(Filter(function(fleets) anyDuplicated(fleets) > 0, by_year))
  if (length(repeated) > 0) {
    cli::cli_abort(c(
      "x" = "{.arg fishing} has 2 rows for 1 fleet in
      {cli::qty(length(repeated))}year{?s} {.val {repeated}}.",
      "i" = "Give each fleet 1 row a year."
    ))
  }
  mixed <- names(Filter(function(fleets) {
    anyNA(fleets) && length(fleets) > 1
  }, by_year))
  if (length(mixed) > 0) {
    cli::cli_abort(c(
      "x" = "{.arg fishing} has a total catch and other rows in
      {cli::qty(length(mixed))}year{?s} {.val {mixed}}.",
      "i" = "A total catch sets the F of every fleet that fishes, so it is
      the only row of its year."
    ))
  }
  invisible(NULL)
}

#' Hold the Fmort rows of the projection years constant
#'
#' The rules of add_projection() give F in the projection years, the model
#' years after the last year with data, so the projection does not read their
#' Fmort rows. No data inform them in the fit either, so a fixed effect there
#' would have a flat likelihood (check_values_after_data()). Each becomes
#' constant at its value. A random effect is scored by its process, and
#' integrates out, so it is left.
#'
#' @param parameters The parameter tibble, without its Projection rows.
#' @param data A FIMSFrame.
#' @return `parameters`.
#' @noRd
hold_projected_fmort <- function(parameters, data) {
  data_years <- years_with_data(get_data(data))
  if (length(data_years) == 0) {
    return(parameters)
  }
  is_held <- parameters[["module_name"]] %in% "Fleet" &
    parameters[["label"]] %in% "Fmort" &
    parameters[["estimation_type"]] %in% "fixed_effects" &
    (parameters[["timing"]] > max(data_years)) %in% TRUE
  parameters[["estimation_type"]][is_held] <- "constant"
  parameters
}

#' Stop on values of the fit that read the projection
#'
#' fit_fims() fits the model without the projection, so no density of the
#' fit may read a projection year. A penalty on a model quantity in a
#' projection year, such as spawning biomass, would score the F of the Fmort
#' rows in the fit, and the projected F after it. So would the process of a
#' fixed effect whose process mean is a model quantity, such as log_r, whose
#' mean reads the projected spawning output. As random effects, those values
#' are found again on the projection's tape (fit_fims()).
#'
#' @param parameter_table The parameter table from initialize_parameters().
#' @param projection The output of read_projection().
#' @return NULL, invisibly.
#' @noRd
check_projection_reads <- function(parameter_table, projection) {
  projection_years <- projection[["model_years"]]
  in_projection <- parameter_table[["timing"]] %in% projection_years
  is_penalty <- in_projection &
    parameter_table[["module_name"]] %in% "Population" &
    parameter_table[["distribution_type"]] %in% "prior" &
    parameter_table[["target_label"]] %in% prior_quantities
  if (any(is_penalty)) {
    quantities <- unique(parameter_table[["target_label"]][is_penalty])
    years <- unique(parameter_table[["timing"]][is_penalty])
    cli::cli_abort(c(
      "x" = "A penalty on {.val {quantities}} scores the projection
      {cli::qty(length(years))}year{?s} {.val {years}}.",
      "i" = "{.fn fit_fims} fits the model before the projection runs, so a
      penalty can score only the years with data, up to
      {min(projection_years) - 1}.",
      "i" = "Find the rows with {.code dplyr::filter(parameters,
      target_label %in% {deparse1(quantities)})}."
    ))
  }
  process_mean <- parameter_rules(parameter_table)[["process_mean"]]
  is_fixed_at_mean <- in_projection &
    parameter_table[["estimation_type"]] %in% "fixed_effects" &
    parameter_table[["distribution_type"]] %in% "process" &
    !process_mean %in% c(NA, "zero")
  if (any(is_fixed_at_mean)) {
    labels <- unique(parameter_table[["label"]][is_fixed_at_mean])
    cli::cli_abort(c(
      "x" = "{.val {labels}} {?is a/are} fixed effect{?s} in the projection
      years, with a process whose mean reads the model.",
      "i" = "The mean, such as the stock-recruit curve for {.val log_r},
      reads the projected F after the fit, so the fixed effects would no
      longer be at their estimates.",
      "i" = "Make them random effects, or constant, in the projection years."
    ))
  }
  invisible(NULL)
}

#' Read the Projection rows into the model data
#'
#' The rows hold years as model years, which become positions of the model
#' years here. The projection years are the model years after the last year
#' with data (years_with_data()). Only the rows add_projection() writes are
#' read, and their values are checked as add_projection() checks its
#' arguments.
#'
#' @param rows The Projection rows.
#' @param data A FIMSFrame.
#' @param schedule The schedule of the model data, with `reach`, the
#'   categories each fleet fishes.
#' @return NULL with no rows, or the settings run_history() reads: the
#'   positions of the projection years (`years`) and their model years
#'   (`model_years`), the fishing `rules` by position, `fmort_years`,
#'   `share_years`, `recruitment`, `recruitment_years`, `newton_steps`, and
#'   `log_multiplier_starts` and `labels`, which fit_fims() fills
#'   (projection_results()).
#' @noRd
read_projection <- function(rows, data, schedule) {
  if (nrow(rows) == 0) {
    return(NULL)
  }
  read_env <- environment()
  find_rows <- "Find the rows with {.code dplyr::filter(parameters,
    module_name == \"Projection\")}."
  of_label <- function(label) rows[rows[["label"]] %in% label, ]
  labels <- c(
    "fishing", "fmort_year", "share_year", "recruitment", "recruitment_year",
    "newton_steps"
  )
  missing_labels <- setdiff(c("recruitment", "newton_steps"), rows[["label"]])
  unknown_labels <- setdiff(rows[["label"]], labels)
  if (length(missing_labels) > 0 || length(unknown_labels) > 0 ||
    nrow(of_label("recruitment")) > 1 || nrow(of_label("newton_steps")) > 1) {
    cli::cli_abort(c(
      "x" = "The Projection rows are not those of {.fn add_projection}.",
      "i" = "Remove the rows and make them again with {.fn add_projection}.",
      "i" = find_rows
    ))
  }
  fishing_rows <- of_label("fishing")
  fishing <- NULL
  if (nrow(fishing_rows) > 0) {
    fishing <- tibble::tibble(
      type = fishing_rows[["choice"]], fleet = fishing_rows[["fleet"]],
      timing = fishing_rows[["timing"]], value = fishing_rows[["value"]],
      unit = fishing_rows[["unit"]],
      disposition = fishing_rows[["disposition"]]
    )
  }
  timing_of <- function(label) {
    timing <- of_label(label)[["timing"]]
    if (length(timing) > 0) timing
  }
  choices <- list(
    fishing = fishing,
    fmort_years = timing_of("fmort_year"),
    share_years = timing_of("share_year"),
    recruitment = of_label("recruitment")[["choice"]],
    recruitment_years = timing_of("recruitment_year"),
    newton_steps = of_label("newton_steps")[["value"]]
  )
  tryCatch(check_projection_choices(choices), error = function(e) {
    cli::cli_abort(c(
      "x" = "The Projection rows do not hold valid choices.",
      "i" = find_rows
    ), parent = e, call = read_env)
  })
  years <- get_start_year(data):get_end_year(data)
  data_years <- years_with_data(get_data(data))
  last_data_year <- max(data_years)
  projection_years <- years[years > last_data_year]
  if (length(projection_years) == 0) {
    cli::cli_abort(c(
      "x" = "The model has no years after {last_data_year}, the last year
      with data, to project.",
      "i" = "Add the years to project with the {.arg years} argument of
      {.fn FIMSFrame}, such as {.code FIMSFrame(data, years =
      {years[1]}:{last_data_year + 5})}."
    ))
  }
  in_years <- function(values, allowed, name, words) {
    outside <- setdiff(values, allowed)
    if (length(outside) > 0) {
      cli::cli_abort(c(
        "x" = "{.arg {name}} has years that are not {words}:
        {.val {outside}}.",
        "i" = "The {words} are {year_ranges(allowed)}.",
        "i" = find_rows
      ))
    }
    match(values, years)
  }
  with_data <- years[years <= last_data_year]
  fishing_fleets <- names(Filter(length, schedule[["reach"]]))
  rules <- tibble::tibble(
    year = integer(0), fleet = character(0), type = character(0),
    value = numeric(0), unit = character(0), disposition = character(0)
  )
  if (!is.null(fishing)) {
    unknown <- setdiff(stats::na.omit(fishing[["fleet"]]), fishing_fleets)
    if (length(unknown) > 0) {
      cli::cli_abort(c(
        "x" = "{.arg fishing} names {.val {unknown}}, which {?is not a fleet
        that fishes/are not fleets that fish}.",
        "i" = "The fleets with catch are {.val {fishing_fleets}}.",
        "i" = find_rows
      ))
    }
    rules <- fishing |>
      dplyr::mutate(year = in_years(
        .data[["timing"]], projection_years, "fishing", "projection years"
      )) |>
      dplyr::select(dplyr::all_of(names(rules))) |>
      dplyr::arrange(.data[["year"]], .data[["fleet"]])
  }
  positions <- function(name) {
    values <- choices[[name]]
    if (length(values) > 0) {
      in_years(values, with_data, name, "model years with data")
    }
  }
  list(
    years = match(projection_years, years),
    model_years = projection_years,
    rules = rules,
    fmort_years = positions("fmort_years"),
    share_years = positions("share_years"),
    recruitment = choices[["recruitment"]],
    recruitment_years = positions("recruitment_years"),
    newton_steps = choices[["newton_steps"]],
    log_multiplier_starts = NULL,
    labels = NULL
  )
}
