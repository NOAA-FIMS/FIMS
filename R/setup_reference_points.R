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
  yield = c("retained", "total", "both"),
  biomass = c("spawning_output", "spawning_biomass"),
  recruitment = c("mean", "median")
)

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
#' so SPR is 1 with no fishing. Biomass at each target is its value per
#' recruit times the mean or median of the model's recruitment over
#' `recruitment_years`.
#'
#' When fish spawn before they are caught, such as young fish of low
#' selectivity or old fish under dome-shaped selectivity, SPR cannot fall
#' below a floor. For a target that no F reaches, FIMS warns after the fit,
#' and the target's reference points are `NA`, with no standard error.
#'
#' FIMS makes no reference point choice for you, so each argument is
#' required. `NULL` is a choice for `spr_targets`, `biomass_fractions`,
#' `f_shares`, and `f_ages`. Call this last, after [add_partition()] and the
#' other steps that add rows.
#'
#' @param parameters The parameter tibble.
#' @param spr_targets The SPR levels to find F for, each above 0 and below 1,
#'   such as `c(0.35, 0.40)`, or `NULL` for none.
#' @param biomass_fractions Fractions of unfished biomass to report, such as
#'   `c(0.20, 0.40)`, each above 0, or `NULL` for none. Each gives the biomass
#'   only, with no F.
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
#' @param yield The catch that counts as yield: `"retained"`, `"total"` (all
#'   catch, retained and discarded), or `"both"`. Dead discards are reported
#'   beside them.
#' @param yield_fleets The fleets whose yield is summed. Every fishing fleet
#'   still fishes, and its yield is reported.
#' @param biomass The measure of spawning used for SPR and unfished
#'   biomass: `"spawning_output"`, which uses fecundity at age, or
#'   `"spawning_biomass"`, which uses spawning weight at age. Both are
#'   reported.
#' @param recruitment The recruitment that turns values per recruit into
#'   biomass and yield: the `"mean"` or `"median"` of the model's
#'   recruitment over `recruitment_years`.
#' @param recruitment_years The model years whose recruitment is averaged:
#'   the recruits that enter in those years, with their recruitment
#'   deviations, as `expected_recruitment` in [get_estimates()] gives them.
#'   With a youngest age of 1, the recruits of year 10 were spawned in
#'   year 9.
#' @param f_ages The ages of mean F, or `NULL` for no mean F. An
#'   age-structured model only.
#' @param newton_steps The number of Newton steps, 1 or more, taken inside
#'   the model from each F that a root finder first finds at the estimates.
#'   The steps give F its standard error. 1 step is enough from an exact
#'   root, and more steps guard against a root that is not exact.
#' @return The parameter tibble with the ReferencePoints rows.
#' @keywords setup_default_parameters
#' @export
#' @examples
#' \dontrun{
#' data_4_model <- FIMSFrame(data_big)
#' parameters <- setup_default_parameters(data_4_model) |>
#'   add_reference_points(
#'     spr_targets = c(0.35, 0.40), biomass_fractions = 0.40,
#'     biology_years = 26:30, biology_statistic = "mean",
#'     fishing_years = 26:30, fishing_statistic = "mean",
#'     fishing_pattern = "by_fleet", f_shares = NULL, event_year = 30,
#'     yield = "retained", yield_fleets = "fleet1",
#'     biomass = "spawning_output", recruitment = "mean",
#'     recruitment_years = 1:30, f_ages = NULL, newton_steps = 3
#'   )
#' fit <- initialize_fims(parameters, data_4_model) |> fit_fims()
#' get_reference_points(fit)
#' }
add_reference_points <- function(parameters, spr_targets, biomass_fractions,
                                 biology_years, biology_statistic,
                                 fishing_years, fishing_statistic,
                                 fishing_pattern, f_shares, event_year, yield,
                                 yield_fleets, biomass, recruitment,
                                 recruitment_years, f_ages, newton_steps) {
  choice_names <- setdiff(names(formals()), "parameters")
  not_given <- setdiff(choice_names, names(match.call()))
  if (length(not_given) > 0) {
    cli::cli_abort(c(
      "x" = "{.fn add_reference_points} was not given {.arg {not_given}}.",
      "i" = "FIMS makes no reference point choice for you, so each
      argument is required. {.code NULL} is a choice for {.arg spr_targets},
      {.arg biomass_fractions}, {.arg f_shares}, and {.arg f_ages}."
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
  yield_kinds <- if (yield == "both") c("retained", "total") else yield
  new_rows <- dplyr::bind_rows(
    if (length(spr_targets) > 0) rows("spr_target", value = spr_targets),
    if (length(biomass_fractions) > 0) {
      rows("biomass_fraction", value = biomass_fractions)
    },
    rows("biology_year", timing = biology_years),
    rows("biology_statistic", choice = biology_statistic),
    rows("fishing_year", timing = fishing_years),
    rows("fishing_statistic", choice = fishing_statistic),
    rows("fishing_pattern", choice = fishing_pattern),
    if (length(f_shares) > 0) {
      rows("f_share", value = unname(f_shares), fleet = names(f_shares))
    },
    rows("event_year", timing = event_year),
    rows("yield", choice = yield_kinds),
    rows("yield_fleet", fleet = yield_fleets),
    rows("biomass", choice = biomass),
    rows("recruitment", choice = recruitment),
    rows("recruitment_year", timing = recruitment_years),
    if (length(f_ages) > 0) rows("f_age", age = f_ages),
    rows("newton_steps", value = newton_steps)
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
    allowed <- reference_point_words[[name]]
    if (!rlang::is_string(choices[[name]]) || !choices[[name]] %in% allowed) {
      cli::cli_abort(c(
        "x" = "{.arg {name}} is {.val {choices[[name]]}}.",
        "i" = "Use 1 of {.or {.val {allowed}}}."
      ))
    }
  }
  year_names <- c(
    "biology_years", "fishing_years", "recruitment_years", "event_year"
  )
  for (name in intersect(year_names, names(choices))) {
    values <- choices[[name]]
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
    "biology_year", "biology_statistic", "fishing_year", "fishing_statistic",
    "fishing_pattern", "event_year", "yield", "yield_fleet", "biomass",
    "recruitment", "recruitment_year", "newton_steps"
  )
  missing_labels <- setdiff(required, rows[["label"]])
  optional <- c("spr_target", "biomass_fraction", "f_share", "f_age")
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
  choices <- list(
    spr_targets = of_label("spr_target")[["value"]],
    biomass_fractions = of_label("biomass_fraction")[["value"]],
    biology_years = of_label("biology_year")[["timing"]],
    biology_statistic = word_of("biology_statistic"),
    fishing_years = of_label("fishing_year")[["timing"]],
    fishing_statistic = word_of("fishing_statistic"),
    fishing_pattern = word_of("fishing_pattern"),
    f_shares = f_shares,
    event_year = of_label("event_year")[["timing"]],
    yield_fleets = of_label("yield_fleet")[["fleet"]],
    biomass = word_of("biomass"),
    recruitment = word_of("recruitment"),
    recruitment_years = of_label("recruitment_year")[["timing"]],
    f_ages = if (length(f_ages) > 0) f_ages,
    newton_steps = of_label("newton_steps")[["value"]]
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
  yield <- of_label("yield")[["choice"]]
  if (!all(yield %in% c("retained", "total")) || anyDuplicated(yield) > 0) {
    cli::cli_abort(c(
      "x" = "The ReferencePoints {.val yield} rows are {.val {yield}}.",
      "i" = "Give 1 row of {.val retained} or {.val total}, or 1 of each.",
      "i" = find_rows
    ))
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
    biology_years = model_years("biology_year"),
    biology_statistic = choices[["biology_statistic"]],
    fishing_years = model_years("fishing_year"),
    fishing_statistic = choices[["fishing_statistic"]],
    fishing_pattern = choices[["fishing_pattern"]],
    f_shares = f_shares,
    event_year = model_years("event_year"),
    yield = yield,
    yield_fleets = fleets_of("yield_fleet"),
    biomass = choices[["biomass"]],
    recruitment = choices[["recruitment"]],
    recruitment_years = model_years("recruitment_year"),
    f_ages = choices[["f_ages"]],
    newton_steps = choices[["newton_steps"]],
    log_multiplier_starts = NULL,
    bins_with_fish = NULL
  )
}
