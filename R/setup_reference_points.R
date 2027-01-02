# Reference points: the user's choices as parameter rows
#
# add_reference_points() writes 1 row per choice and value, with
# module_name "ReferencePoints" and the choice in `label`. Numbers are in
# `value`, years in `timing`, ages in `age`, fleets in `fleet`, and words in
# a `choice` column that only these rows use. initialize_fims() takes the
# rows out of the parameters (read_reference_points()), so no module reads
# them, and reference_points() (R/core_reference_points.R) computes the
# reference points after the fit. The choices and their names follow the
# dev-rp-investigation branch of FIMS by Matthew Supernaw and Jon Brodziak.

# The words each choice takes.
reference_point_words <- list(
  biology_statistic = c("mean", "median", "geometric_mean"),
  fishing_statistic = c("mean", "median", "geometric_mean"),
  fishing_pattern = c("by_fleet", "total"),
  biomass = c("spawning_output", "spawning_biomass"),
  recruitment = c("mean", "median", "curve"),
  f_basis = c("apical", "mean", "sum"),
  dynamic_b0 = c("curve", "rzero")
)

# The kinds of yield, any of which `yield` takes.
yield_kinds <- c("retained", "dead", "total")

#' Add reference points to a model
#'
#' Reference points are F, spawning output, and yield at equilibrium, for
#' targets such as F40%, the F at which spawning output per recruit is 40% of
#' its value with no fishing. FIMS computes them after the fit, at the
#' estimates, with standard errors from the same sdreport as the other
#' derived quantities. Get them with [get_reference_points()].
#'
#' The equilibrium repeats 1 year, `event_year`, with the biology and
#' fishing of a reference period:
#' * Each biological input that changes by year, such as M, maturity,
#'   fecundity, and spawning and catch weight at age, is its mean, median,
#'   or geometric mean over `biology_years`. Survival deviations are left
#'   out.
#' * The reference F at age of each fleet, with its retention and discard
#'   mortality, comes from `fishing_years`. 1 multiplier scales the F of
#'   every fleet, so each target is 1 multiplier, and the fleets keep their
#'   shares of F. A multiplier of 1 is the reference F.
#' * The times of spawning, recruitment, transitions, and each fleet's
#'   fishing window are those of `event_year`.
#'
#' Proportions that sum to 1 (the fleets' shares of F, the rows of a growth
#' matrix, and the flows of a transition) always take the mean, because a
#' median or geometric mean would not keep their sum at 1.
#'
#' SPR, the spawning potential ratio, is spawning output per recruit at an F
#' divided by its value with no fishing. Both use the same reference biology,
#' so SPR is 1 with no fishing. Biomass and yield at each target are their
#' values per recruit times recruitment. That is the mean or median of the
#' model's recruitment over `recruitment_years`, the same at every F, or the
#' recruitment at equilibrium from the model's stock-recruit curve at each F.
#'
#' MSY is the highest yield at equilibrium, and Fmsy the F that gives it.
#' With recruitment from the curve, yield falls at high F as recruitment
#' falls. With mean or median recruitment, Fmsy is Fmax, the F at the peak
#' of yield per recruit.
#'
#' When fish spawn before they are caught, such as young fish of low
#' selectivity or old fish under dome-shaped selectivity, SPR cannot fall
#' below a floor. For a target that no F reaches, FIMS warns after the fit,
#' and the target's reference points are `NA`, with no standard error and
#' the status `"not reached"` in [get_reference_points()]. MSY gets the same
#' warning and status when yield still rises where the largest removal F at
#' age reaches 20, or is 0 at every F, as for retained yield when no fleet
#' keeps a fish.
#'
#' With recruitment from the curve and `curve_phi0 = "reference"`,
#' recruitment at equilibrium is 0 or less below an SPR of (1 - h) / (4 h)
#' for Beverton-Holt and (5 h)^-1.25 for Ricker, with h the steepness, so no
#' stock persists there. A target below it warns, and its reference points
#' are `NA`. With `"fitted"`, no stock may persist even with no fishing, and
#' then every reference point is `NA`.
#'
#' A Ricker equilibrium where the curve falls steeply can cycle rather than
#' settle. FIMS warns when the slope of the curve times spawning output per
#' recruit is below -1 there.
#'
#' Each year's spawning output (or spawning biomass) is reported over that of
#' each reference point, and each year's F over that of each point with an
#' F, such as F40%. Dynamic B0, spawning output by year with no fishing, is
#' reported with each year's spawning output over it.
#'
#' In an age-structured model with Equilibrium initial numbers, dynamic B0
#' from the curve starts from the unfished numbers times the recruitment
#' deviation of each cohort in the first year, as the fit does, but without
#' the fit's `log_init_rzero_offset`, which stands in for fishing before the
#' first year. Otherwise it starts from the unfished numbers. With states of
#' numbers at age, dynamic B0 leaves out their process errors.
#'
#' FIMS makes no reference point choice for you, so each argument is
#' required. `NULL` is a choice for `spr_targets`, `biomass_fractions`,
#' `f_shares`, `recruitment_years`, `curve_phi0`, `f_ages`, and `dynamic_b0`.
#' Call this last, after [add_partition()] and the other steps that add rows.
#'
#' @param parameters The parameter tibble.
#' @param spr_targets The SPR levels to find F for, each above 0 and below 1,
#'   such as `c(0.35, 0.40)`, or `NULL` for none.
#' @param biomass_fractions Fractions of unfished biomass to report, such as
#'   `c(0.20, 0.40)`, each above 0, or `NULL` for none. Each gives the biomass
#'   only, with no F.
#' @param msy `TRUE` to find MSY for each kind of yield in `yield`, or
#'   `FALSE`.
#' @param biology_years The model years whose biology is averaged: M,
#'   maturity, fecundity, weight at age (of the population and of the catch),
#'   transitions, and growth.
#' @param biology_statistic How the biology is averaged over
#'   `biology_years`: `"mean"`, `"median"`, or `"geometric_mean"`.
#' @param fishing_years The model years whose F is averaged, with the
#'   fleets' selectivity, retention, and discard mortality.
#' @param fishing_statistic How F is averaged over `fishing_years`:
#'   `"mean"`, `"median"`, or `"geometric_mean"`.
#' @param fishing_pattern `"by_fleet"` builds each fleet's F at age from 3
#'   parts, each averaged separately over `fishing_years`. They are the
#'   total F of the fleets that fish the same fish (the sum of their
#'   `Fmort`), the fleet's share of it, and its selectivity (times its
#'   `Fmort_multiplier`). `"total"` averages each fleet's F at age as a
#'   whole.
#' @param f_shares With `"by_fleet"`, `NULL` for each fleet's share of F in
#'   `fishing_years`, or fixed shares named by fleet, such as
#'   `c(fleet1 = 0.7, fleet2 = 0.3)`. In a model with areas or other
#'   categories, the shares split the F of each category among the fleets
#'   that fish it, and are scaled to sum to 1 there. `NULL` with `"total"`.
#' @param event_year The model year whose event times are used.
#' @param yield The catch that counts as yield, 1 or more of `"retained"`,
#'   `"dead"` (the retained catch and the discards that die), and `"total"`
#'   (all catch, retained and discarded). Each is summed over
#'   `yield_fleets`, and MSY is found for each. Every fleet's retained
#'   catch, dead discards, dead catch, and total catch are reported.
#' @param yield_fleets The fleets whose yield is summed. Every fishing fleet
#'   still fishes, and its yield is reported.
#' @param biomass The measure of spawning used for SPR and unfished
#'   biomass: `"spawning_output"`, which uses fecundity at age, or
#'   `"spawning_biomass"`, which uses spawning weight at age. Both are
#'   reported.
#' @param recruitment The recruitment that turns values per recruit into
#'   biomass and yield: the `"mean"` or `"median"` of the model's
#'   recruitment over `recruitment_years`, or `"curve"`, the recruitment at
#'   equilibrium from the model's stock-recruit curve at each F.
#' @param recruitment_years The model years whose recruitment is averaged:
#'   the recruits that enter in those years, with their recruitment
#'   deviations, as `expected_recruitment` in [get_estimates()] gives them.
#'   With a youngest age of 1, the recruits of year 10 were spawned in
#'   year 9. `NULL` with `"curve"`.
#' @param curve_phi0 With `"curve"`, the unfished spawning output per
#'   recruit inside the curve: `"fitted"`, that of the first model year, as
#'   in the fit, or `"reference"`, that of the reference biology. The curve
#'   gives R0 where spawning output per recruit equals it. `NULL` with
#'   `"mean"` or `"median"`.
#' @param f_ages The ages of mean F, or `NULL` for no mean F. An
#'   age-structured model only.
#' @param newton_steps The number of Newton steps, 1 or more, taken inside
#'   the model from each F that a root finder first finds at the estimates.
#'   The steps give F its standard error. 1 step is enough from an exact
#'   root, and more steps guard against a root that is not exact.
#' @param f_basis The F of the F ratios, each year's F over F at each
#'   reference point: `"apical"`, the highest removal F at any age, `"mean"`,
#'   the mean removal F at the ages in `f_ages`, or `"sum"`, the sum of the
#'   fleets' `Fmort`.
#' @param dynamic_b0 The recruits of dynamic B0, spawning output (or
#'   spawning biomass, as `biomass` chooses) by year with no fishing:
#'   `"curve"`, `"rzero"`, or `NULL` for no dynamic B0. `"curve"` takes its
#'   recruits from the stock-recruit curve at that spawning output times the
#'   model's recruitment deviations, and keeps survival deviations.
#'   `"rzero"` starts from the unfished numbers and takes R0 in every year.
#' @return The parameter tibble with the ReferencePoints rows.
#' @keywords setup_default_parameters
#' @export
#' @examples
#' \dontrun{
#' data_4_model <- FIMSFrame(data_big)
#' parameters <- setup_default_parameters(data_4_model) |>
#'   add_reference_points(
#'     spr_targets = c(0.35, 0.40), biomass_fractions = 0.40, msy = TRUE,
#'     biology_years = 26:30, biology_statistic = "mean",
#'     fishing_years = 26:30, fishing_statistic = "mean",
#'     fishing_pattern = "by_fleet", f_shares = NULL, event_year = 30,
#'     yield = "retained", yield_fleets = "fleet1",
#'     biomass = "spawning_output", recruitment = "curve",
#'     recruitment_years = NULL, curve_phi0 = "fitted", f_ages = NULL,
#'     newton_steps = 3, f_basis = "apical", dynamic_b0 = "curve"
#'   )
#' fit <- initialize_fims(parameters, data_4_model) |> fit_fims()
#' get_reference_points(fit)
#' }
add_reference_points <- function(parameters, spr_targets, biomass_fractions,
                                 msy, biology_years, biology_statistic,
                                 fishing_years, fishing_statistic,
                                 fishing_pattern, f_shares, event_year, yield,
                                 yield_fleets, biomass, recruitment,
                                 recruitment_years, curve_phi0, f_ages,
                                 newton_steps, f_basis, dynamic_b0) {
  choice_names <- setdiff(names(formals()), "parameters")
  not_given <- setdiff(choice_names, names(match.call()))
  if (length(not_given) > 0) {
    cli::cli_abort(c(
      "x" = "{.fn add_reference_points} was not given {.arg {not_given}}.",
      "i" = "FIMS makes no reference point choice for you, so each
      argument is required. {.code NULL} is a choice for {.arg spr_targets},
      {.arg biomass_fractions}, {.arg f_shares}, {.arg recruitment_years},
      {.arg curve_phi0}, {.arg f_ages}, and {.arg dynamic_b0}."
    ))
  }
  if (any(parameters[["module_name"]] %in% "ReferencePoints")) {
    cli::cli_abort(c(
      "x" = "{.arg parameters} already has ReferencePoints rows.",
      "i" = "Remove them first with {.code dplyr::filter(parameters,
      module_name != \"ReferencePoints\")}."
    ))
  }
  check_reference_choices(mget(choice_names))
  rows <- function(label, value = NA_real_, timing = NA_integer_,
                   age = NA_real_, fleet = NA_character_,
                   choice = NA_character_) {
    tibble::tibble(
      module_name = "ReferencePoints", label = label, value = value,
      timing = as.integer(timing), age = age, fleet = fleet, choice = choice,
      estimation_type = "constant"
    )
  }
  new_rows <- dplyr::bind_rows(
    if (length(spr_targets) > 0) rows("spr_target", value = spr_targets),
    if (length(biomass_fractions) > 0) {
      rows("biomass_fraction", value = biomass_fractions)
    },
    rows("msy", value = as.numeric(msy)),
    rows("biology_year", timing = biology_years),
    rows("biology_statistic", choice = biology_statistic),
    rows("fishing_year", timing = fishing_years),
    rows("fishing_statistic", choice = fishing_statistic),
    rows("fishing_pattern", choice = fishing_pattern),
    if (length(f_shares) > 0) {
      rows("f_share", value = unname(f_shares), fleet = names(f_shares))
    },
    rows("event_year", timing = event_year),
    rows("yield", choice = yield),
    rows("yield_fleet", fleet = yield_fleets),
    rows("biomass", choice = biomass),
    rows("recruitment", choice = recruitment),
    if (length(recruitment_years) > 0) {
      rows("recruitment_year", timing = recruitment_years)
    },
    if (length(curve_phi0) > 0) rows("curve_phi0", choice = curve_phi0),
    if (length(f_ages) > 0) rows("f_age", age = f_ages),
    rows("newton_steps", value = newton_steps),
    rows("f_basis", choice = f_basis),
    if (length(dynamic_b0) > 0) rows("dynamic_b0", choice = dynamic_b0)
  )
  dplyr::bind_rows(parameters, new_rows)
}

#' Check the values of the reference point choices
#'
#' add_reference_points() checks its arguments here, and
#' read_reference_points() checks the rows, which can be edited by hand. A
#' value given twice stops, as it would count twice in a sum or a statistic.
#'
#' @param choices A named list of choices, named as the arguments of
#'   add_reference_points(). A choice that is left out is not checked.
#' @return NULL, invisibly.
#' @noRd
check_reference_choices <- function(choices) {
  fraction_names <- c("spr_targets", "biomass_fractions")
  for (name in intersect(fraction_names, names(choices))) {
    values <- choices[[name]]
    upper <- if (name == "spr_targets") 1 else Inf
    rule <- if (name == "spr_targets") "above 0 and below 1" else "above 0"
    if (!is.null(values) && (!is.numeric(values) || anyNA(values) ||
      any(values <= 0) || any(values >= upper) || anyDuplicated(values) > 0)) {
      cli::cli_abort(c(
        "x" = "{.arg {name}} is {.val {values}}.",
        "i" = "Give different values, each {rule}."
      ))
    }
  }
  for (name in intersect(names(reference_point_words), names(choices))) {
    # NULL is the choice of no dynamic B0.
    if (name == "dynamic_b0" && is.null(choices[[name]])) {
      next
    }
    allowed <- reference_point_words[[name]]
    if (!rlang::is_string(choices[[name]]) || !choices[[name]] %in% allowed) {
      cli::cli_abort(c(
        "x" = "{.arg {name}} is {.val {choices[[name]]}}.",
        "i" = "Use 1 of {.or {.val {allowed}}}."
      ))
    }
  }
  if ("msy" %in% names(choices) && !rlang::is_bool(choices[["msy"]])) {
    cli::cli_abort(c(
      "x" = "{.arg msy} is {.val {choices[['msy']]}}.",
      "i" = "Use {.code TRUE} or {.code FALSE}."
    ))
  }
  if ("yield" %in% names(choices)) {
    yield <- choices[["yield"]]
    if (!is.character(yield) || length(yield) == 0 ||
      !all(yield %in% yield_kinds) || anyDuplicated(yield) > 0) {
      cli::cli_abort(c(
        "x" = "{.arg yield} is {.val {yield}}.",
        "i" = "Use 1 or more of {.val {yield_kinds}}, each only once."
      ))
    }
  }
  # The curve gives recruitment at each F, so it has no years to average and
  # reads phi_0 (curve_phi0). Mean or median recruitment has years and no
  # curve.
  if ("recruitment" %in% names(choices)) {
    from_curve <- identical(choices[["recruitment"]], "curve")
    recruitment_years <- choices[["recruitment_years"]]
    if (from_curve != is.null(recruitment_years)) {
      cli::cli_abort(c(
        "x" = "{.arg recruitment_years} is {.val {recruitment_years}} with
        {.arg recruitment} {.val {choices[['recruitment']]}}.",
        "i" = if (from_curve) {
          "The curve gives recruitment at each F. Use
          {.code recruitment_years = NULL}."
        } else {
          "Give the model years whose recruitment is averaged."
        }
      ))
    }
    curve_phi0 <- choices[["curve_phi0"]]
    if (from_curve && (!rlang::is_string(curve_phi0) ||
      !curve_phi0 %in% c("fitted", "reference"))) {
      cli::cli_abort(c(
        "x" = "{.arg curve_phi0} is {.val {curve_phi0}} with
        {.arg recruitment} {.val curve}.",
        "i" = "Use 1 of {.val fitted} or {.val reference}."
      ))
    }
    if (!from_curve && !is.null(curve_phi0)) {
      cli::cli_abort(c(
        "x" = "{.arg curve_phi0} is {.val {curve_phi0}} with
        {.arg recruitment} {.val {choices[['recruitment']]}}.",
        "i" = "Only the curve reads it. Use {.code curve_phi0 = NULL}."
      ))
    }
  }
  year_names <- c(
    "biology_years", "fishing_years", "recruitment_years", "event_year"
  )
  for (name in intersect(year_names, names(choices))) {
    values <- choices[[name]]
    if (name == "recruitment_years" && is.null(values)) {
      next
    }
    wanted <- "different model years"
    if (name == "event_year") {
      wanted <- "1 model year"
    }
    if (!is.numeric(values) || length(values) == 0 || anyNA(values) ||
      any(values != round(values)) || anyDuplicated(values) > 0 ||
      (name == "event_year" && length(values) != 1)) {
      cli::cli_abort(c(
        "x" = "{.arg {name}} is {.val {values}}.",
        "i" = "Give {wanted}, as whole numbers."
      ))
    }
  }
  f_shares <- choices[["f_shares"]]
  if (!is.null(f_shares)) {
    if (identical(choices[["fishing_pattern"]], "total")) {
      cli::cli_abort(c(
        "x" = "{.arg f_shares} is given with {.arg fishing_pattern}
        {.val total}.",
        "i" = "Under {.val total}, each fleet's F at age is averaged as a
        whole, so it has no share. Use {.code f_shares = NULL}, or
        {.code fishing_pattern = \"by_fleet\"}."
      ))
    }
    if (!is.numeric(f_shares) || is.null(names(f_shares)) ||
      anyNA(f_shares) || any(f_shares < 0) || sum(f_shares) <= 0 ||
      anyDuplicated(names(f_shares)) > 0) {
      cli::cli_abort(c(
        "x" = "{.arg f_shares} is {.val {f_shares}}.",
        "i" = "Give 1 share of F, 0 or more, for each fishing fleet, named by
        fleet, such as {.code c(fleet1 = 0.7, fleet2 = 0.3)}."
      ))
    }
  }
  if ("yield_fleets" %in% names(choices)) {
    yield_fleets <- choices[["yield_fleets"]]
    if (!is.character(yield_fleets) || length(yield_fleets) == 0 ||
      anyNA(yield_fleets) || anyDuplicated(yield_fleets) > 0) {
      cli::cli_abort(c(
        "x" = "{.arg yield_fleets} is {.val {yield_fleets}}.",
        "i" = "Name each fleet whose yield is summed, each only once, such
        as {.code \"fleet1\"}."
      ))
    }
  }
  f_ages <- choices[["f_ages"]]
  if (!is.null(f_ages) && (!is.numeric(f_ages) || anyNA(f_ages) ||
    anyDuplicated(f_ages) > 0)) {
    cli::cli_abort(c(
      "x" = "{.arg f_ages} is {.val {f_ages}}.",
      "i" = "Give each age of mean F once, or {.code NULL} for none."
    ))
  }
  if (identical(choices[["f_basis"]], "mean") &&
    "f_ages" %in% names(choices) && is.null(f_ages)) {
    cli::cli_abort(c(
      "x" = "{.arg f_basis} is {.val mean}, with {.code f_ages = NULL}.",
      "i" = "Mean F is over the ages in {.arg f_ages}. Give them, or use
      {.val apical} or {.val sum}."
    ))
  }
  if ("newton_steps" %in% names(choices)) {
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
  }
  invisible(NULL)
}

#' Read the ReferencePoints rows into the model data
#'
#' The rows hold years as model years, which become positions of the model
#' years here. The fleets are fishing fleets, the fleets with catch. Only
#' the rows add_reference_points() writes are read, so a row removed by hand
#' stops here rather than giving another choice. The rows can also be edited
#' by hand, so their values are checked as add_reference_points() checks its
#' arguments.
#'
#' @param rows The ReferencePoints rows.
#' @param data A FIMSFrame.
#' @param schedule The schedule of the model data, with `reach`, the
#'   categories each fleet fishes, and `categories`.
#' @return NULL with no rows, or the settings reference_points() reads.
#' @noRd
read_reference_points <- function(rows, data, schedule) {
  if (nrow(rows) == 0) {
    return(NULL)
  }
  read_env <- environment()
  fishing_fleets <- names(Filter(length, schedule[["reach"]]))
  find_rows <- "Find the rows with {.code dplyr::filter(parameters,
    module_name == \"ReferencePoints\")}."
  of_label <- function(label) rows[rows[["label"]] %in% label, ]
  required <- c(
    "msy", "biology_year", "biology_statistic", "fishing_year",
    "fishing_statistic", "fishing_pattern", "event_year", "yield",
    "yield_fleet", "biomass", "recruitment", "newton_steps", "f_basis"
  )
  missing_labels <- setdiff(required, rows[["label"]])
  optional <- c(
    "spr_target", "biomass_fraction", "f_share", "recruitment_year",
    "curve_phi0", "f_age", "dynamic_b0"
  )
  unknown_labels <- setdiff(rows[["label"]], c(required, optional))
  if (length(missing_labels) > 0 || length(unknown_labels) > 0) {
    cli::cli_abort(c(
      "x" = "The ReferencePoints rows are not those of
      {.fn add_reference_points}.",
      "i" = if (length(missing_labels) > 0) {
        "Missing: {.val {missing_labels}}."
      },
      "i" = if (length(unknown_labels) > 0) {
        "Not known: {.val {unknown_labels}}."
      },
      "i" = "Remove the rows and make them again with
      {.fn add_reference_points}.",
      "i" = find_rows
    ))
  }
  word_of <- function(label) unique(of_label(label)[["choice"]])
  share_rows <- of_label("f_share")
  f_shares <- NULL
  if (nrow(share_rows) > 0) {
    f_shares <- stats::setNames(share_rows[["value"]], share_rows[["fleet"]])
  }
  f_ages <- of_label("f_age")[["age"]]
  recruitment_years <- of_label("recruitment_year")[["timing"]]
  curve_phi0 <- word_of("curve_phi0")
  # add_reference_points() writes msy as 1 or 0.
  msy <- of_label("msy")[["value"]]
  dynamic_b0 <- word_of("dynamic_b0")
  choices <- list(
    spr_targets = of_label("spr_target")[["value"]],
    biomass_fractions = of_label("biomass_fraction")[["value"]],
    msy = if (length(msy) == 1 && msy %in% c(0, 1)) msy == 1 else msy,
    biology_years = of_label("biology_year")[["timing"]],
    biology_statistic = word_of("biology_statistic"),
    fishing_years = of_label("fishing_year")[["timing"]],
    fishing_statistic = word_of("fishing_statistic"),
    fishing_pattern = word_of("fishing_pattern"),
    f_shares = f_shares,
    event_year = of_label("event_year")[["timing"]],
    yield = of_label("yield")[["choice"]],
    yield_fleets = of_label("yield_fleet")[["fleet"]],
    biomass = word_of("biomass"),
    recruitment = word_of("recruitment"),
    recruitment_years = if (length(recruitment_years) > 0) recruitment_years,
    curve_phi0 = if (length(curve_phi0) > 0) curve_phi0,
    f_ages = if (length(f_ages) > 0) f_ages,
    newton_steps = of_label("newton_steps")[["value"]],
    f_basis = word_of("f_basis"),
    dynamic_b0 = if (length(dynamic_b0) > 0) dynamic_b0
  )
  tryCatch(check_reference_choices(choices), error = function(e) {
    cli::cli_abort(c(
      "x" = "The ReferencePoints rows do not hold valid choices.",
      "i" = find_rows
    ), parent = e, call = read_env)
  })
  years <- get_start_year(data):get_end_year(data)
  model_years <- function(label) {
    timing <- of_label(label)[["timing"]]
    outside <- setdiff(timing, years)
    if (length(outside) > 0) {
      cli::cli_abort(c(
        "x" = "The ReferencePoints {.val {label}} rows have years outside the
        model: {.val {outside}}.",
        "i" = "The model years are {year_ranges(years)}.",
        "i" = find_rows
      ))
    }
    match(timing, years)
  }
  fleets_of <- function(label) {
    fleets <- of_label(label)[["fleet"]]
    unknown <- setdiff(fleets, fishing_fleets)
    if (length(unknown) > 0) {
      cli::cli_abort(c(
        "x" = "The ReferencePoints {.val {label}} rows name
        {.val {unknown}}, which {?is not a fleet/are not fleets} that
        fish{?es/}.",
        "i" = "The fleets with catch are {.val {fishing_fleets}}.",
        "i" = find_rows
      ))
    }
    fleets
  }
  if (!is.null(f_shares)) {
    fleets_of("f_share")
    missing_fleets <- setdiff(fishing_fleets, names(f_shares))
    if (length(missing_fleets) > 0) {
      cli::cli_abort(c(
        "x" = "{.arg f_shares} has no share for {.val {missing_fleets}}.",
        "i" = "Give 1 share for each fleet that fishes:
        {.val {fishing_fleets}}. A share of 0 leaves a fleet out of the
        reference F.",
        "i" = find_rows
      ))
    }
    # Shares split the F of each category among the fleets that fish it
    # (reference_fishing()).
    fleets_by_category <- lapply(
      seq_len(nrow(schedule[["categories"]])), function(category) {
        Filter(function(fleet) {
          category %in% schedule[["reach"]][[fleet]]
        }, fishing_fleets)
      }
    )
    fished <- lengths(fleets_by_category) > 0
    share_sums <- vapply(fleets_by_category, function(fleets) {
      sum(f_shares[fleets])
    }, numeric(1))
    no_share <- fished & share_sums <= 0
    if (any(no_share)) {
      labels <- category_labels(schedule[["categories"]])[no_share]
      cli::cli_abort(c(
        "x" = "In {.arg f_shares}, every fleet that fishes {.val {labels}}
        has a share of 0.",
        "i" = "Give at least 1 of them a share above 0.",
        "i" = find_rows
      ))
    }
    if (all(lengths(fleets_by_category[fished]) == 1)) {
      cli::cli_abort(c(
        "x" = "{.arg f_shares} would change nothing, as no category is
        fished by more than 1 fleet.",
        "i" = "The shares split the F of each category among the fleets that
        fish it. Use {.code f_shares = NULL}.",
        "i" = find_rows
      ))
    }
  }
  if (length(f_ages) > 0) {
    if (get_model_type(data) != "AgeStructured") {
      cli::cli_abort(c(
        "x" = "{.arg f_ages} is given in a length-structured model.",
        "i" = "Mean F is over ages, which a length-structured model does
        not track. Use {.code f_ages = NULL}.",
        "i" = find_rows
      ))
    }
    outside <- setdiff(f_ages, get_ages(data))
    if (length(outside) > 0) {
      cli::cli_abort(c(
        "x" = "{.arg f_ages} has ages outside the model: {.val {outside}}.",
        "i" = "The model ages are {.val {get_ages(data)}}.",
        "i" = find_rows
      ))
    }
  }
  list(
    spr_targets = choices[["spr_targets"]],
    biomass_fractions = choices[["biomass_fractions"]],
    msy = choices[["msy"]],
    biology_years = model_years("biology_year"),
    biology_statistic = choices[["biology_statistic"]],
    fishing_years = model_years("fishing_year"),
    fishing_statistic = choices[["fishing_statistic"]],
    fishing_pattern = choices[["fishing_pattern"]],
    f_shares = f_shares,
    event_year = model_years("event_year"),
    yield = choices[["yield"]],
    yield_fleets = fleets_of("yield_fleet"),
    biomass = choices[["biomass"]],
    recruitment = choices[["recruitment"]],
    recruitment_years = model_years("recruitment_year"),
    curve_phi0 = choices[["curve_phi0"]],
    f_ages = choices[["f_ages"]],
    newton_steps = choices[["newton_steps"]],
    f_basis = choices[["f_basis"]],
    dynamic_b0 = choices[["dynamic_b0"]],
    log_multiplier_starts = NULL,
    bins_with_fish = NULL,
    statuses = NULL
  )
}
