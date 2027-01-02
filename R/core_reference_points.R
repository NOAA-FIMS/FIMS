# Reference points: the population at equilibrium under fishing, with the
# biology and fishing of a reference period
#
# add_reference_points() (R/setup_reference_points.R) writes the user's
# choices as ReferencePoints rows, and initialize_fims() reads them into
# `model_data[["reference_points"]]`. reference_points() runs after the year
# loop, on the 2nd tape that fit_fims() records at the estimates, and adds
# nothing to the likelihood.
#
# Every input that changes by year is the user's statistic (the mean,
# median, or geometric mean) over the user's years: the biology over
# `biology_years` and fishing over `fishing_years`. Proportions that sum to 1
# (the fleets' shares of F, the rows of a growth matrix, and the flows of a
# transition) always take the mean, because a median or geometric mean would
# not keep their sum at 1. Event times are those of `event_year`. 1
# multiplier m scales the reference F at age of every fleet, so m = 1 is the
# reference period's F and m = 0 is no fishing.
# per_recruit() (R/core_per_recruit.R) gives spawning output, spawning
# biomass, and catch per recruit at each m.
#
# The reference points, their names, and the cases of
# tests/testthat/test-reference_points.R follow the dev-rp-investigation
# branch of FIMS by Matthew Supernaw and Jon Brodziak. Its solvers work on
# plain numbers, so the solves here are new: a root in plain numbers at the
# estimates, then Newton steps on the tape, which carry the derivatives.

#' The statistic over years of values with the same dimensions
#'
#' Element by element: the mean, the median, or the geometric mean,
#' exp(mean(log x)). The median sorts each element's values with
#' RTMB::sort(), which keeps derivatives on the tape. With an even number of
#' years it is the mean of the 2 middle values.
#'
#' @param values A list with 1 number, vector, or matrix per year, all of the
#'   same dimensions.
#' @param statistic "mean", "median", or "geometric_mean".
#' @return A number, vector, or matrix with the dimensions of 1 value.
#' @noRd
year_statistic <- function(values, statistic) {
  # RTMB: lets c() and `x[i] <- value` keep AD values.
  "c" <- RTMB::ADoverload("c")
  "[<-" <- RTMB::ADoverload("[<-")
  n_years <- length(values)
  if (statistic == "mean") {
    return(Reduce(`+`, values) / n_years)
  }
  if (statistic == "geometric_mean") {
    return(exp(Reduce(`+`, lapply(values, log)) / n_years))
  }
  result <- values[[1]]
  for (element in seq_along(result)) {
    sorted <- RTMB::sort(do.call(c, lapply(values, function(value) {
      value[element]
    })))
    result[element] <- (sorted[(n_years + 1) %/% 2] +
      sorted[n_years %/% 2 + 1]) / 2
  }
  result
}

#' 1 value per year, as year_statistic() reads them
#'
#' @param by_year A vector with 1 value per model year, or a matrix with 1
#'   row per model year.
#' @param years The model years, or every position of a vector.
#' @return A list with 1 value, or 1 row, per year.
#' @noRd
year_values <- function(by_year, years = seq_along(by_year)) {
  if (is.matrix(by_year)) {
    return(lapply(years, function(year) by_year[year, ]))
  }
  lapply(years, function(year) by_year[year])
}

#' A fleet's values at age in the categories it fishes
#'
#' @param biology The output of schedule_biology().
#' @param fleet The fleet.
#' @param by_category A list with 1 vector at age per category, NULL in the
#'   categories the fleet does not fish.
#' @return A [category, age] matrix over the categories the fleet fishes,
#'   with the dimnames of its F at age.
#' @noRd
fleet_matrix <- function(biology, fleet, by_category) {
  reach <- biology[["fleets"]][[fleet]][["reach"]]
  values <- do.call(rbind, by_category[reach])
  dimnames(values) <- dimnames(
    biology[["by_year"]][[1]][["fishing_mortality_at_age"]][[fleet]]
  )
  values
}

#' The reference capture F of each fishing fleet
#'
#' Under the "by_fleet" fishing pattern, each fleet's reference capture F at
#' age in a category is L s S. L is the statistic of the category's total
#' F, the sum of the fleets' Fmort. s is the fleet's share of L, the mean of
#' its share in each year, or its share in `f_shares` over the sum of the
#' shares of the fleets that fish the category, so the shares of a category
#' sum to 1. S is the statistic of its selectivity times its
#' Fmort_multiplier. Under "total", each fleet's F at age is the statistic of
#' its F at age in each year.
#'
#' @param biology The output of schedule_biology().
#' @param settings The `reference_points` element of the model data.
#' @return A list with `capture`, each fishing fleet's reference capture F at
#'   age, [category, age] over the categories it fishes, and `fmort`, its
#'   reference Fmort by category, NULL where it does not fish.
#' @noRd
reference_fishing <- function(biology, settings) {
  fishing_years <- settings[["fishing_years"]]
  of_fishing <- function(values) {
    year_statistic(values, settings[["fishing_statistic"]])
  }
  by_year <- biology[["by_year"]]
  fleets <- biology[["fleets"]]
  fishing_fleets <- names(by_year[[1]][["fishing_mortality_at_age"]])
  fmort <- list()
  capture <- list()
  if (settings[["fishing_pattern"]] == "total") {
    for (fleet in fishing_fleets) {
      capture[[fleet]] <- of_fishing(lapply(
        by_year[fishing_years], function(year) {
          year[["fishing_mortality_at_age"]][[fleet]]
        }
      ))
      fmort[[fleet]] <- lapply(fleets[[fleet]][["fmort"]], function(values) {
        if (!is.null(values)) of_fishing(year_values(values[fishing_years]))
      })
    }
    return(list(capture = capture, fmort = fmort))
  }
  n_categories <- length(biology[["categories"]])
  fishing <- function(fleet, category) {
    category %in% fleets[[fleet]][["reach"]]
  }
  # The total F of each category in each fishing year.
  level <- lapply(seq_len(n_categories), function(category) {
    fished_by <- Filter(
      function(fleet) fishing(fleet, category),
      fishing_fleets
    )
    if (length(fished_by) == 0) {
      return(NULL)
    }
    Reduce(`+`, lapply(fished_by, function(fleet) {
      fleets[[fleet]][["fmort"]][[category]][fishing_years]
    }))
  })
  # Each fleet's share of each category's total F: the mean of its share in
  # each year, whose sum over the fleets is 1, or its share in `f_shares`.
  share <- lapply(stats::setNames(nm = fishing_fleets), function(fleet) {
    lapply(seq_len(n_categories), function(category) {
      if (!fishing(fleet, category)) {
        return(NULL)
      }
      if (!is.null(settings[["f_shares"]])) {
        return(settings[["f_shares"]][[fleet]])
      }
      in_years <- fleets[[fleet]][["fmort"]][[category]][fishing_years] /
        level[[category]]
      year_statistic(year_values(in_years), "mean")
    })
  })
  # Fixed shares are scaled to sum to 1 over the fleets that fish each
  # category.
  share_total <- lapply(seq_len(n_categories), function(category) {
    shares <- Filter(Negate(is.null), lapply(share, `[[`, category))
    if (length(shares) == 0 || is.null(settings[["f_shares"]])) {
      return(1)
    }
    Reduce(`+`, shares)
  })
  reference_level <- lapply(level, function(values) {
    if (!is.null(values)) of_fishing(year_values(values))
  })
  for (fleet in fishing_fleets) {
    fleet_biology <- fleets[[fleet]]
    by_category <- lapply(seq_len(n_categories), function(category) {
      if (!fishing(fleet, category)) {
        return(NULL)
      }
      shape <- fleet_biology[["selectivity"]][[category]]
      if (!is.null(fleet_biology[["fmort_multiplier"]][[category]])) {
        shape <- shape * fleet_biology[["fmort_multiplier"]][[category]]
      }
      fleet_share <- share[[fleet]][[category]] / share_total[[category]]
      list(
        fmort = reference_level[[category]] * fleet_share,
        at_age = reference_level[[category]] * fleet_share *
          of_fishing(year_values(shape, fishing_years))
      )
    })
    fmort[[fleet]] <- lapply(by_category, `[[`, "fmort")
    capture[[fleet]] <- fleet_matrix(
      biology, fleet, lapply(by_category, `[[`, "at_age")
    )
  }
  list(capture = capture, fmort = fmort)
}

#' The biology and fishing of the reference period
#'
#' The rates and weights of each model year in `biology_years` give their
#' statistic. F of each year in `fishing_years` gives the reference F at age
#' (reference_fishing()), and retention and discard mortality, like
#' selectivity, take the fishing statistic over `fishing_years`. Transitions
#' and growth matrices take the mean over `biology_years`, so each keeps its
#' sum of 1. Survival deviations are left out, as in the unfished schedule.
#'
#' @param biology The output of schedule_biology().
#' @param model_data The `model_data` element of initialize_fims().
#' @return A list with:
#'   * `biology`, a copy of `biology` with the reference rates as its only
#'     year, the reference transitions and growth, and the event year's
#'     transition times.
#'   * `capture` and `removal`, the reference capture and removal F at age
#'     of each fishing fleet, [category, age] over the categories it fishes.
#'   * `fmort`, each fleet's reference Fmort by category.
#'   * `retention`, each fleet's reference retention by category, or NULL.
#'   * `catch_weight`, each fleet's reference catch weight at age,
#'     [category, age] over the categories it fishes.
#'   * `events`, `shares`, and `entry`, what per_recruit() reads of the
#'     event year.
#' @noRd
reference_inputs <- function(biology, model_data) {
  settings <- model_data[["reference_points"]]
  schedule <- model_data[["schedule"]]
  n_years <- model_data[["n_years"]]
  biology_years <- settings[["biology_years"]]
  event_year <- settings[["event_year"]]
  of_biology <- function(values) {
    year_statistic(values, settings[["biology_statistic"]])
  }
  of_fishing <- function(values) {
    year_statistic(values, settings[["fishing_statistic"]])
  }
  by_year <- biology[["by_year"]]
  rates <- lapply(
    stats::setNames(nm = c(
      "mortality_M", "proportion_mature_at_age", "spawning_weight_at_age",
      "fecundity_at_age"
    )),
    function(name) of_biology(lapply(by_year[biology_years], `[[`, name))
  )
  fishing <- reference_fishing(biology, settings)
  capture <- fishing[["capture"]]
  # Retention and removal F of each fleet, from the fishing years, and its
  # catch weight, from the biology years.
  retention <- list()
  removal <- list()
  catch_weight <- list()
  for (fleet in names(capture)) {
    fleet_biology <- biology[["fleets"]][[fleet]]
    reach <- fleet_biology[["reach"]]
    removal[[fleet]] <- capture[[fleet]]
    if (!is.null(fleet_biology[["retention"]])) {
      retention[[fleet]] <- lapply(seq_along(reach), function(category_row) {
        by_category <- fleet_biology[["retention"]][[reach[category_row]]]
        lapply(by_category, function(at_age) {
          of_fishing(year_values(at_age, settings[["fishing_years"]]))
        })
      })
      at_age <- function(name) {
        do.call(rbind, lapply(retention[[fleet]], `[[`, name))
      }
      removal[[fleet]] <- removal_mortality_at_age(
        capture[[fleet]], list(
          retention_at_age = at_age("retention_at_age"),
          discard_mortality_at_age = at_age("discard_mortality_at_age")
        )
      )
    }
    # As in observation_predictions(): the weight at the midpoint of the
    # fleet's fishing window, or the fleet's own weight at age.
    weight <- biology[["weight_at_time"]][[catch_time_name(fleet)]]
    catch_weight[[fleet]] <- fleet_matrix(
      biology, fleet, lapply(seq_along(weight), function(category) {
        if (!category %in% reach) {
          return(NULL)
        }
        weight_by_year <- fleet_weight_at_age(
          model_data[["fleets"]][[fleet]],
          weight[[category]][seq_len(n_years), , drop = FALSE]
        )
        of_biology(year_values(weight_by_year, biology_years))
      })
    )
  }
  # The mean transitions and growth of the biology years, at the event
  # year's times.
  transitions <- lapply(biology[["transitions"]], function(transition) {
    proportions <- transition[["proportions"]]
    transition[["proportions"]] <- list(year_statistic(
      proportions[pmin(biology_years, length(proportions))], "mean"
    ))
    fraction <- transition[["fraction"]]
    transition[["fraction"]] <- fraction[min(event_year, length(fraction))]
    transition
  })
  growth_matrix <- lapply(biology[["growth_matrix"]], function(by_year) {
    if (!is.list(by_year)) {
      return(by_year)
    }
    year_statistic(by_year[biology_years], "mean")
  })
  reference_biology <- biology
  reference_biology[["by_year"]] <- list(c(
    rates,
    list(fishing_mortality_at_age = capture, removal_mortality_at_age = removal)
  ))
  reference_biology[["transitions"]] <- transitions
  reference_biology[["growth_matrix"]] <- growth_matrix
  list(
    biology = reference_biology,
    capture = capture,
    removal = removal,
    fmort = fishing[["fmort"]],
    retention = retention,
    catch_weight = catch_weight,
    events = schedule[["events"]][[event_year]],
    shares = biology[["per_recruit"]][["recruits"]],
    entry = schedule[["recruitment_fraction"]][, event_year]
  )
}

#' Per-recruit quantities with every fleet's reference F times m
#'
#' @param reference The output of reference_inputs().
#' @param multiplier m.
#' @return The output of per_recruit().
#' @noRd
per_recruit_at <- function(reference, multiplier) {
  biology <- reference[["biology"]]
  rates <- biology[["by_year"]][[1]]
  rates[["fishing_mortality_at_age"]] <- lapply(
    reference[["capture"]], function(at_age) at_age * multiplier
  )
  rates[["removal_mortality_at_age"]] <- lapply(
    reference[["removal"]], function(at_age) at_age * multiplier
  )
  biology[["by_year"]] <- list(rates)
  per_recruit(
    reference[["events"]], biology, reference[["shares"]], reference[["entry"]]
  )
}

#' Solve for the log multiplier at which a function of it is 0
#'
#' With no start, the root comes from stats::uniroot() in plain numbers,
#' between log(1e-6) and `max_log_multiplier`. A target outside that range
#' warns and gives NA, so the fit is kept, and a start of NA gives NA with
#' no warning. Then `n_steps` Newton steps on log m refine the root. Each
#' step's slope comes from a tape of the function (RTMB::MakeTape()), so on
#' the model's tape the root carries the derivatives of the implicit
#' function. The branches of per_recruit() do not depend on m, so 1 tape
#' holds at every m.
#'
#' @param residual A function of log m, 0 at the target.
#' @param start The root in plain numbers at the estimates, or NULL to find
#'   it.
#' @param n_steps The number of Newton steps, 1 or more.
#' @param max_log_multiplier A function that gives the log of the multiplier
#'   at which the largest removal F at age reaches 20, read only to find the
#'   root in plain numbers.
#' @param target_words The target, for the message when no F reaches it.
#' @return A list with the `log_multiplier` and the `start`, both NA for a
#'   target that no F reaches.
#' @noRd
solve_log_multiplier <- function(residual, start, n_steps, max_log_multiplier,
                                 target_words) {
  not_reached <- list(log_multiplier = NA_real_, start = NA_real_)
  if (is.null(start)) {
    upper <- max_log_multiplier()
    if (!is.finite(upper)) {
      cli::cli_warn(c(
        "!" = "The reference period has no fishing, so no F reaches
        {target_words}. The reference points at {target_words} are NA.",
        "i" = "The reference F is the F of {.arg fishing_years} in
        {.fn add_reference_points}. Choose years with fishing."
      ), class = "fims_target_not_reached")
      return(not_reached)
    }
    if (residual(upper) > 0) {
      cli::cli_warn(c(
        "!" = "No F reaches {target_words}. The reference points at
        {target_words} are NA.",
        "i" = "With the largest removal F at age at 20, the target is still
        not reached. Fish that spawn before the fleets catch them, such as
        young fish of low selectivity or old fish under dome-shaped
        selectivity, give spawning output per recruit a floor.",
        "i" = "Choose a lower target in {.fn add_reference_points}, or check
        the selectivity of {.arg fishing_years}."
      ), class = "fims_target_not_reached")
      return(not_reached)
    }
    lower <- log(1e-6)
    if (residual(lower) < 0) {
      cli::cli_warn(c(
        "!" = "The F of {target_words} is below 1e-6 times the reference F.
        The reference points at {target_words} are NA.",
        "i" = "A target close to 1 needs almost no fishing. Choose a target
        further below 1 in {.fn add_reference_points}."
      ), class = "fims_target_not_reached")
      return(not_reached)
    }
    start <- stats::uniroot(residual, c(lower, upper), tol = 1e-12)[["root"]]
  }
  if (is.na(start)) {
    return(not_reached)
  }
  log_multiplier <- start
  # The slope is a 1 by 1 Jacobian matrix.
  slope <- RTMB::MakeTape(residual, start)$jacfun()
  for (step in seq_len(n_steps)) {
    log_multiplier <- log_multiplier - residual(log_multiplier) /
      slope(log_multiplier)[1]
  }
  list(log_multiplier = log_multiplier, start = start)
}

#' Reference points at the estimates
#'
#' For no fishing, each SPR target, and MSY of each kind of yield: F in every
#' basis, SPR, recruitment, spawning output and spawning biomass, and yield
#' by fleet, pooled and by category. For each biomass fraction: that fraction
#' of the biomass with no fishing. Biomass and yield at a point are their
#' values per recruit times recruitment at the point: the mean or median of
#' the recruits of `recruitment_years`, the same at every F, or recruitment
#' at equilibrium from the stock-recruit curve (recruitment_at() below).
#'
#' The F bases are each a removal F but the last:
#' * the multiplier m,
#' * apical F, the largest total removal F at age,
#' * mean F, the mean of total removal F at the ages in `f_ages`, and
#' * the sum of the fleets' reference Fmort times m, a capture F.
#'
#' Rates of more than 1 category are pooled by numbers per recruit at the
#' start of the year, as the report pools them: at age for F at age, as
#' mortality_F is, and summed over ages for the sum of Fmort. So with 2 areas
#' and only 1 fished, apical F is about the F of the fished area times its
#' share of the fish. A bin with no fish in any category, such as a length
#' bin below the smallest recruit, has no pooled F, so it is left out. The
#' bins with fish are found with no fishing, in plain numbers, when the roots
#' are, so no AD value is compared. A bin that no recruit enters and no
#' growth reaches has no fish at any parameter values.
#'
#' Yield is in weight. Each fleet's yield is retained catch R C, dead
#' discards d (1 - R) C, dead catch, their sum, and total catch C, all its
#' catch, with R its retention and d its discard mortality. A fleet with no
#' retention keeps every fish. The pooled yield of each kind in `yield` sums
#' the fleets in `yield_fleets`.
#'
#' Each point's status is `"solved"`, `"not reached"` (no F reaches the SPR
#' target, or yield has no peak), or `"collapsed"` (recruitment from the
#' curve is 0 or less, so no stock persists). Every point is collapsed when
#' no fishing is. The statuses are found in plain numbers, when the roots
#' are, and a point that is not solved has NA values.
#'
#' @param biology The output of schedule_biology().
#' @param records The records of the fished history (run_history()).
#' @param model_data The `model_data` element of initialize_fims().
#' @return A list with `labels`, a tibble with `reference_point`,
#'   `quantity`, `fleet`, and `category` (NA where pooled), `values` in the
#'   same order, `residuals` of each solve (SPR targets, then MSY), and the
#'   results in plain numbers that fit_fims() keeps for the 2nd tape:
#'   `log_multiplier_starts`, the root of each solve, `bins_with_fish`, TRUE
#'   for each bin with fish, and `statuses`, the status of each point.
#' @noRd
reference_points <- function(biology, records, model_data) {
  # RTMB: lets c() and `x[i] <- value` keep AD values.
  "c" <- RTMB::ADoverload("c")
  "[<-" <- RTMB::ADoverload("[<-")
  settings <- model_data[["reference_points"]]
  reference <- reference_inputs(biology, model_data)
  n_categories <- length(biology[["categories"]])
  fishing_fleets <- names(reference[["capture"]])
  bins <- model_data[["bins"]]
  # Total removal F at age of each category, at the reference F times m.
  total_removal <- function(multiplier) {
    Reduce(`+`, lapply(fishing_fleets, function(fleet) {
      by_category <- matrix(0, n_categories, length(bins))
      by_category[biology[["fleets"]][[fleet]][["reach"]], ] <-
        reference[["removal"]][[fleet]] * multiplier
      by_category
    }))
  }
  max_log_multiplier <- function() log(20 / max(total_removal(1)))
  # The sum of the fleets' reference Fmort in each category.
  fmort_by_category <- Reduce(`+`, lapply(fishing_fleets, function(fleet) {
    by_category <- numeric(n_categories)
    reach <- biology[["fleets"]][[fleet]][["reach"]]
    by_category[reach] <- do.call(c, reference[["fmort"]][[fleet]][reach])
    by_category
  }))
  biomass_name <- settings[["biomass"]]
  unfished <- per_recruit_at(reference, 0)
  phi_zero <- unfished[[biomass_name]]
  # Found with the roots, in plain numbers, and read on the 2nd tape.
  bins_with_fish <- settings[["bins_with_fish"]]
  if (is.null(bins_with_fish)) {
    bins_with_fish <- colSums(unfished[["numbers"]]) > 0
  }
  pooled_bins <- if (n_categories > 1) bins[bins_with_fish] else bins
  in_plain_numbers <- is.null(settings[["statuses"]])

  # Recruitment at equilibrium, at a point's spawning output per recruit.
  # The curve reads spawning output, as in the model (event_recruitment()),
  # and gives the median recruitment, with no recruitment deviation.
  curve <- biology[["recruitment"]]
  if (settings[["recruitment"]] == "curve") {
    curve_phi_0 <- curve[["phi_0"]]
    if (settings[["curve_phi0"]] == "reference") {
      curve_phi_0 <- unfished[["spawning_output"]]
    }
    equilibria <- lapply(recruitment_forms, `[[`, "equilibrium")
    recruitment_at <- function(result) {
      call_module(
        equilibria, curve[["type"]],
        spawning_per_recruit = result[["spawning_output"]],
        phi_0 = curve_phi_0, parameters = curve[["stock_recruit_parameters"]]
      )
    }
  } else {
    recruits <- records[["expected_recruitment"]][
      settings[["recruitment_years"]]
    ]
    recruitment <- year_statistic(
      lapply(seq_along(recruits), function(year) recruits[year]),
      settings[["recruitment"]]
    )
    recruitment_at <- function(result) recruitment
  }
  # A small change in spawning output returns after 1 generation times
  # f'(S) phi, the slope of the curve f at the equilibrium S times spawning
  # output per recruit. Between -1 and 0 each return overshoots the
  # equilibrium by less than the last, so the stock settles, and below -1 by
  # more, so it may cycle, as under a Ricker curve. The test treats the fish
  # as spawning at 1 age, and it runs in plain numbers, as the statuses do.
  warn_if_may_cycle <- function(result, recruitment, point_words) {
    if (!in_plain_numbers || settings[["recruitment"]] != "curve") {
      return(invisible(NULL))
    }
    curve_functions <- lapply(recruitment_forms, `[[`, "evaluate")
    curve_at <- function(spawning) {
      call_module(
        curve_functions, curve[["type"]],
        spawning_biomass = spawning, phi_0 = curve_phi_0,
        parameters = curve[["stock_recruit_parameters"]]
      )
    }
    spawning <- recruitment * result[["spawning_output"]]
    slope <- RTMB::MakeTape(curve_at, spawning)$jacfun()(spawning)[1]
    if (slope * result[["spawning_output"]] < -1) {
      cli::cli_warn(c(
        "!" = "The stock may cycle rather than settle at the equilibrium at
        {point_words}.",
        "i" = "There the stock-recruit curve falls so steeply as spawning
        output rises that each return of spawning output overshoots the
        equilibrium by more than the last."
      ), class = "fims_equilibrium_may_cycle")
    }
    invisible(NULL)
  }
  # The status of a point at its recruitment, which only the curve can make
  # 0 or less. It is found in plain numbers and read on the 2nd tape, so no
  # AD value is compared.
  status_at <- function(point, recruitment, point_words) {
    if (!in_plain_numbers) {
      return(settings[["statuses"]][[point]])
    }
    if (recruitment > 0) {
      return("solved")
    }
    choice <- if (point == "unfished") {
      "Check the steepness, or {.arg curve_phi0} in
      {.fn add_reference_points}: with {.val reference} no fishing gives R0."
    } else {
      "Choose a higher SPR target in {.fn add_reference_points}, or check the
      steepness."
    }
    cli::cli_warn(c(
      "!" = "No stock persists at {point_words}. The reference points at
      {point_words} are NA.",
      "i" = "There the stock-recruit curve gives recruitment at equilibrium
      of 0 or less, as spawning output per recruit is too low for the
      recruits to replace themselves.",
      "i" = choice
    ), class = "fims_stock_collapsed")
    "collapsed"
  }

  # 1 row of the result.
  point_row <- function(point, quantity, value, fleet = NA_character_,
                        category = NA_integer_) {
    list(
      label = tibble::tibble(
        reference_point = point, quantity = quantity, fleet = fleet,
        category = category
      ),
      value = value
    )
  }
  # Each fleet's yield of each kind, by the categories it fishes.
  fleet_yields <- function(result, recruitment) {
    lapply(stats::setNames(nm = fishing_fleets), function(fleet) {
      reach <- biology[["fleets"]][[fleet]][["reach"]]
      catch <- result[["catch"]][[fleet]][reach, , drop = FALSE] *
        recruitment * reference[["catch_weight"]][[fleet]]
      retention <- reference[["retention"]][[fleet]]
      if (is.null(retention)) {
        kept <- catch
        dead <- 0 * catch
      } else {
        at_age <- function(name) do.call(rbind, lapply(retention, `[[`, name))
        kept <- at_age("retention_at_age") * catch
        dead <- at_age("discard_mortality_at_age") * (catch - kept)
      }
      by_row <- function(at_age) {
        lapply(seq_along(reach), function(category_row) {
          sum(at_age[category_row, ])
        })
      }
      list(
        reach = reach, retained = by_row(kept),
        discarded_dead = by_row(dead), dead = by_row(kept + dead),
        total = by_row(catch)
      )
    })
  }
  # The yield of 1 kind, summed over the fleets in yield_fleets.
  pooled_yield <- function(yields, kind) {
    Reduce(`+`, lapply(settings[["yield_fleets"]], function(fleet) {
      Reduce(`+`, yields[[fleet]][[kind]])
    }))
  }
  # The rows of 1 reference point at the reference F times m.
  point_rows <- function(point, multiplier, result, recruitment) {
    numbers <- result[["numbers"]]
    # With 1 category, F at age is its own, as in the report, so a bin with
    # no fish does not divide by 0. With more, the pooled F of a bin with no
    # fish would be 0 / 0.
    removal <- total_removal(multiplier)[1, ]
    if (n_categories > 1) {
      with_fish <- numbers[, bins_with_fish, drop = FALSE]
      removal <- RTMB::colSums(
        total_removal(multiplier)[, bins_with_fish, drop = FALSE] * with_fish
      ) / RTMB::colSums(with_fish)
    }
    category_numbers <- RTMB::rowSums(numbers)
    rows <- list(
      point_row(point, "F_multiplier", multiplier),
      point_row(point, "F_apical", max(removal)),
      if (length(settings[["f_ages"]]) > 0) {
        at_ages <- removal[match(settings[["f_ages"]], pooled_bins)]
        point_row(point, "F_mean", sum(at_ages) / length(at_ages))
      },
      point_row(
        point, "F_sum",
        multiplier * sum(fmort_by_category * category_numbers) /
          sum(category_numbers)
      ),
      point_row(point, "spr", result[[biomass_name]] / phi_zero),
      point_row(point, "recruitment", recruitment)
    )
    for (name in c("spawning_output", "spawning_biomass")) {
      pooled <- point_row(point, name, result[[name]] * recruitment)
      rows <- c(rows, list(pooled))
      if (n_categories > 1) {
        by_category <- result[[paste0(name, "_by_category")]]
        rows <- c(rows, lapply(seq_len(n_categories), function(category) {
          point_row(point, name, by_category[[category]] * recruitment,
            category = category
          )
        }))
      }
    }
    yields <- fleet_yields(result, recruitment)
    for (kind in settings[["yield"]]) {
      rows <- c(rows, list(
        point_row(point, paste0("yield_", kind), pooled_yield(yields, kind))
      ))
    }
    for (fleet in fishing_fleets) {
      for (kind in c("retained", "discarded_dead", "dead", "total")) {
        by_category <- yields[[fleet]][[kind]]
        name <- paste0("yield_", kind)
        rows <- c(rows, list(
          point_row(point, name, Reduce(`+`, by_category), fleet = fleet)
        ))
        if (n_categories > 1) {
          rows <- c(rows, Map(function(value, category) {
            point_row(point, name, value, fleet = fleet, category = category)
          }, by_category, yields[[fleet]][["reach"]]))
        }
      }
    }
    Filter(Negate(is.null), rows)
  }
  # The rows of a point that is not solved, with values of NA.
  na_rows <- function(point) {
    lapply(point_rows(point, 0, unfished, 1), function(row) {
      row[["value"]] <- NA_real_
      row
    })
  }

  statuses <- list()
  residuals <- list()
  log_multiplier_starts <- list()
  unfished_recruitment <- recruitment_at(unfished)
  statuses[["unfished"]] <- status_at(
    "unfished", unfished_recruitment, "no fishing"
  )
  if (statuses[["unfished"]] == "solved") {
    warn_if_may_cycle(unfished, unfished_recruitment, "no fishing")
    rows <- point_rows("unfished", 0, unfished, unfished_recruitment)
  } else {
    rows <- na_rows("unfished")
  }
  for (target in settings[["spr_targets"]]) {
    point <- paste0("spr_", target)
    point_words <- paste("an SPR of", target)
    if (statuses[["unfished"]] != "solved") {
      # Fishing lowers spawning output per recruit, so with no stock at no
      # fishing there is none at any F, and no fishing has warned.
      statuses[[point]] <- statuses[["unfished"]]
      log_multiplier_starts[[point]] <- NA_real_
      residuals[[point]] <- NA_real_
      rows <- c(rows, na_rows(point))
      next
    }
    residual <- function(log_m) {
      per_recruit_at(reference, exp(log_m))[[biomass_name]] / phi_zero -
        target
    }
    root <- solve_log_multiplier(
      residual, settings[["log_multiplier_starts"]][[point]],
      settings[["newton_steps"]], max_log_multiplier, point_words
    )
    log_multiplier_starts[[point]] <- root[["start"]]
    if (is.na(root[["start"]])) {
      statuses[[point]] <- "not reached"
      residuals[[point]] <- NA_real_
      rows <- c(rows, na_rows(point))
      next
    }
    multiplier <- exp(root[["log_multiplier"]])
    result <- per_recruit_at(reference, multiplier)
    recruitment <- recruitment_at(result)
    statuses[[point]] <- status_at(point, recruitment, point_words)
    if (statuses[[point]] != "solved") {
      residuals[[point]] <- NA_real_
      rows <- c(rows, na_rows(point))
      next
    }
    warn_if_may_cycle(result, recruitment, point_words)
    residuals[[point]] <- residual(root[["log_multiplier"]])
    rows <- c(rows, point_rows(point, multiplier, result, recruitment))
  }
  unfished_biomass <- phi_zero * unfished_recruitment
  for (fraction in settings[["biomass_fractions"]]) {
    point <- paste0("biomass_fraction_", fraction)
    # A fraction of the biomass with no fishing, so it follows no fishing.
    statuses[[point]] <- statuses[["unfished"]]
    value <- fraction * unfished_biomass
    if (statuses[[point]] != "solved") {
      value <- NA_real_
    }
    rows <- c(rows, list(point_row(point, biomass_name, value)))
  }
  if (settings[["msy"]]) {
    for (kind in settings[["yield"]]) {
      point <- paste0("msy_", kind)
      point_words <- paste("MSY of", kind, "yield")
      yield <- function(log_m) {
        result <- per_recruit_at(reference, exp(log_m))
        pooled_yield(fleet_yields(result, recruitment_at(result)), kind)
      }
      start <- settings[["log_multiplier_starts"]][[point]]
      if (statuses[["unfished"]] != "solved") {
        # No stock persists with no fishing, so none persists at any F, and
        # no fishing has warned.
        start <- NA_real_
        statuses[[point]] <- statuses[["unfished"]]
      } else if (is.null(start)) {
        search <- search_msy(yield, max_log_multiplier, point_words)
        start <- search[["start"]]
        statuses[[point]] <- search[["status"]]
      } else {
        statuses[[point]] <- settings[["statuses"]][[point]]
      }
      log_multiplier_starts[[point]] <- start
      if (is.na(start)) {
        residuals[[point]] <- NA_real_
        rows <- c(rows, na_rows(point))
        next
      }
      # MSY is where the slope of log yield in log m is 0. Its slope comes
      # from a tape of log yield, and solve_log_multiplier() tapes that slope
      # again for its Newton steps. The outer tape keeps the derivatives of
      # both in the model's parameters.
      log_yield <- function(log_m) log(yield(log_m))
      slope <- RTMB::MakeTape(log_yield, start)$jacfun()
      residual <- function(log_m) slope(log_m)[1]
      root <- solve_log_multiplier(
        residual, start, settings[["newton_steps"]], max_log_multiplier,
        point_words
      )
      multiplier <- exp(root[["log_multiplier"]])
      result <- per_recruit_at(reference, multiplier)
      recruitment <- recruitment_at(result)
      warn_if_may_cycle(result, recruitment, point_words)
      residuals[[point]] <- residual(root[["log_multiplier"]])
      rows <- c(rows, point_rows(point, multiplier, result, recruitment))
    }
  }
  list(
    labels = dplyr::bind_rows(lapply(rows, `[[`, "label")),
    values = do.call(c, lapply(rows, `[[`, "value")),
    residuals = if (length(residuals) > 0) {
      do.call(c, unname(residuals))
    } else {
      numeric(0)
    },
    log_multiplier_starts = log_multiplier_starts,
    bins_with_fish = bins_with_fish,
    statuses = unlist(statuses)
  )
}

#' Find MSY in plain numbers
#'
#' Yield is found on a grid of 100 values of log m, from log(1e-6) to the
#' log m at which the largest removal F at age reaches 20. stats::optimize()
#' then finds the peak between the neighbors of the highest grid point, so
#' of 2 peaks more than a grid step apart, the higher one is found.
#'
#' A peak at the top of the grid is not reached, and so is yield of 0 or
#' less at every F, as for retained yield when no fleet in yield_fleets keeps
#' a fish. Both warn, and the fit is kept.
#'
#' @param yield A function of log m, the yield to maximize.
#' @param max_log_multiplier As in solve_log_multiplier().
#' @param point_words The point, for the messages.
#' @return A list with the `start`, the log m of MSY or NA, and the
#'   `status`.
#' @noRd
search_msy <- function(yield, max_log_multiplier, point_words) {
  upper <- max_log_multiplier()
  if (!is.finite(upper)) {
    cli::cli_warn(c(
      "!" = "The reference period has no fishing, so there is no
      {point_words}. The reference points at {point_words} are NA.",
      "i" = "The reference F is the F of {.arg fishing_years} in
      {.fn add_reference_points}. Choose years with fishing."
    ), class = "fims_target_not_reached")
    return(list(start = NA_real_, status = "not reached"))
  }
  grid <- seq(log(1e-6), upper, length.out = 100)
  yields <- vapply(grid, yield, numeric(1))
  if (!any(yields > 0, na.rm = TRUE)) {
    cli::cli_warn(c(
      "!" = "Yield is 0 or less at every F, so there is no {point_words}. The
      reference points at {point_words} are NA.",
      "i" = "No fleet in {.arg yield_fleets} of {.fn add_reference_points}
      catches this kind of yield, as when no fleet keeps a fish and the yield
      is retained."
    ), class = "fims_target_not_reached")
    return(list(start = NA_real_, status = "not reached"))
  }
  best <- which.max(yields)
  if (best == length(grid)) {
    cli::cli_warn(c(
      "!" = "Yield still rises where the largest removal F at age reaches
      20, so there is no {point_words}. The reference points at
      {point_words} are NA.",
      "i" = "With mean or median recruitment, yield per recruit can rise at
      every F when fish are first caught at or after the age at which the
      biomass of their cohort peaks."
    ), class = "fims_target_not_reached")
    return(list(start = NA_real_, status = "not reached"))
  }
  interval <- grid[c(max(best - 1, 1), best + 1)]
  start <- stats::optimize(yield, interval, maximum = TRUE, tol = 1e-10)[[
    "maximum"
  ]]
  list(start = start, status = "solved")
}
