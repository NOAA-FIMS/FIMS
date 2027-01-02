# Projections: the fishing of each model year after the last data
#
# add_projection() (R/setup_projection.R) writes the user's rules as
# Projection rows, and initialize_fims() reads them into
# `model_data[["projection"]]`. fit_fims() fits the model without them, so
# the projection years run at the F of their Fmort rows, which no data
# inform. Their random effects then integrate out exactly: each is scored
# only by its own process, whose mean reads earlier years, so the Laplace
# approximation of their integral is 1, and the estimates are those of the
# model without the projection. fit_fims() then records the model again at
# the estimates with the projection. There, run_history()
# (R/core_schedule_step_year.R) sets each projection year's F by its rules
# (project_year()) before the year runs, and recruitment follows the user's
# choice (event_recruitment() in R/core_schedule_events.R).
#
# A fleet's F at age in a projection year is its Fmort times its
# Fmort_multiplier and its selectivity of the year, as fleet_biology() makes
# it in the other years. Each rule gives Fmort by category: a value, the mean
# of the estimated Fmort over `fmort_years`, or, for a catch, a multiplier m
# times the mean over `share_years`. Each m is solved as the reference
# points are (solve_log_multiplier() in R/core_reference_points.R): a root in
# plain numbers at the estimates, then Newton steps on the tape, which carry
# the derivatives. The catches of 1 year are solved together, with the
# Jacobian of the log catches from a tape of the year.

#' The inputs of the projection that do not change by year
#'
#' @param biology The output of schedule_biology().
#' @param model_data The `model_data` element of initialize_fims().
#' @return The `projection` settings of the model data, with `fleets`: for
#'   each fishing fleet, its `reach`, by category it fishes its `mean_fmort`
#'   over `fmort_years` and its `base_fmort` over `share_years` (NULL with no
#'   years), its `catch_weight` at age by year, and the `catch_unit` of its
#'   catch data.
#' @noRd
projection_inputs <- function(biology, model_data) {
  settings <- model_data[["projection"]]
  n_years <- model_data[["n_years"]]
  fishing_fleets <- names(
    biology[["by_year"]][[1]][["fishing_mortality_at_age"]]
  )
  mean_over <- function(values, years) {
    if (length(years) > 0) year_statistic(year_values(values, years), "mean")
  }
  settings[["fleets"]] <- lapply(
    stats::setNames(nm = fishing_fleets), function(fleet) {
      fleet_biology <- biology[["fleets"]][[fleet]]
      fleet_data <- model_data[["fleets"]][[fleet]]
      reach <- fleet_biology[["reach"]]
      fmort <- fleet_biology[["fmort"]][reach]
      # As in observation_predictions(): the weight at the midpoint of the
      # fleet's fishing window, or the fleet's own weight at age.
      weight <- biology[["weight_at_time"]][[catch_time_name(fleet)]]
      list(
        reach = reach,
        mean_fmort = lapply(fmort, mean_over, settings[["fmort_years"]]),
        base_fmort = lapply(fmort, mean_over, settings[["share_years"]]),
        catch_weight = lapply(reach, function(category) {
          fleet_weight_at_age(
            fleet_data, weight[[category]][seq_len(n_years), , drop = FALSE]
          )
        }),
        catch_unit = if (fleet_data[["observed_catch_units"]] == "number") {
          "number"
        } else {
          "mt"
        }
      )
    }
  )
  settings
}

#' The rule of each fishing fleet in 1 projection year
#'
#' @param projection The output of projection_inputs().
#' @param year The position of the model year.
#' @return A list with `by_fleet`, the rule of each fishing fleet (`type`
#'   "none" for a fleet with no rule, and `unknown`, the position of its
#'   multiplier for a catch), and `targets`, 1 per catch, with its `fleet` (NA
#'   for a total), the `fleets` it sums, `value`, `unit`, and `disposition`.
#' @noRd
year_rules <- function(projection, year) {
  fleets <- names(projection[["fleets"]])
  rows <- projection[["rules"]]
  rows <- rows[rows[["year"]] == year, ]
  by_fleet <- lapply(stats::setNames(nm = fleets), function(fleet) {
    list(type = "none", unknown = NA_integer_)
  })
  targets <- list()
  for (row in seq_len(nrow(rows))) {
    rule <- as.list(rows[row, ])
    rule_fleets <- if (is.na(rule[["fleet"]])) fleets else rule[["fleet"]]
    rule[["unknown"]] <- NA_integer_
    if (rule[["type"]] == "catch") {
      targets[[length(targets) + 1]] <- list(
        fleet = rule[["fleet"]], fleets = rule_fleets,
        value = rule[["value"]], unit = rule[["unit"]],
        disposition = rule[["disposition"]]
      )
      rule[["unknown"]] <- length(targets)
    }
    for (fleet in rule_fleets) {
      by_fleet[[fleet]] <- rule
    }
  }
  list(by_fleet = by_fleet, targets = targets)
}

#' The rates of 1 projection year with the F of its rules
#'
#' Each fleet's capture F at age is its Fmort in each category it fishes
#' times the category's selectivity of the year and Fmort_multiplier, and its
#' removal F follows from retention (removal_mortality_at_age()), in the
#' order of fleet_biology(), so an Fmort rule gives the F of Fmort rows of
#' the same value.
#'
#' @param biology The output of schedule_biology().
#' @param projection The output of projection_inputs().
#' @param rules The output of year_rules().
#' @param year The position of the model year.
#' @param log_multipliers The log of the multiplier of each catch.
#' @return A list with `fmort`, each fleet's Fmort by category it fishes,
#'   and `rates`, the year's rates (year_step_inputs()) with the F of each
#'   fishing fleet.
#' @noRd
year_fishing <- function(biology, projection, rules, year, log_multipliers) {
  rates <- biology[["by_year"]][[year]]
  fmort <- list()
  for (fleet in names(projection[["fleets"]])) {
    inputs <- projection[["fleets"]][[fleet]]
    rule <- rules[["by_fleet"]][[fleet]]
    fmort[[fleet]] <- switch(rule[["type"]],
      none = lapply(inputs[["reach"]], function(category) 0),
      Fmort = lapply(inputs[["reach"]], function(category) rule[["value"]]),
      mean_Fmort = inputs[["mean_fmort"]],
      catch = lapply(inputs[["base_fmort"]], function(base) {
        exp(log_multipliers[rule[["unknown"]]]) * base
      })
    )
    fleet_biology <- biology[["fleets"]][[fleet]]
    at_age <- Map(function(category_fmort, category) {
      capture <- category_fmort *
        fleet_biology[["selectivity"]][[category]][year, ]
      multiplier <- fleet_biology[["fmort_multiplier"]][[category]]
      if (!is.null(multiplier)) {
        capture <- capture * multiplier
      }
      removal <- capture
      if (!is.null(fleet_biology[["retention"]])) {
        retention <- fleet_biology[["retention"]][[category]]
        removal <- removal_mortality_at_age(capture, list(
          discard_mortality_at_age =
            retention[["discard_mortality_at_age"]][year, ],
          retention_at_age = retention[["retention_at_age"]][year, ]
        ))
      }
      list(capture = capture, removal = removal)
    }, fmort[[fleet]], inputs[["reach"]])
    # [category, age] over the categories the fleet fishes.
    by_row <- function(name) {
      values <- do.call(rbind, lapply(at_age, `[[`, name))
      dimnames(values) <- dimnames(rates[["fishing_mortality_at_age"]][[fleet]])
      values
    }
    rates[["fishing_mortality_at_age"]][[fleet]] <- by_row("capture")
    rates[["removal_mortality_at_age"]][[fleet]] <- by_row("removal")
  }
  list(fmort = fmort, rates = rates)
}

#' A fleet's catch in 1 year, in weight or numbers, of all or the retained
#' catch
#'
#' As observation_predictions() gives it: each category's catch numbers at
#' age, times its retention for the retained catch, and times the fleet's
#' catch weight at age for weight, summed. A fleet with no retention keeps
#' every fish.
#'
#' @param records The records of the history, with the year's catch.
#' @param biology The output of schedule_biology().
#' @param projection The output of projection_inputs().
#' @param fleet The fleet.
#' @param year The position of the model year.
#' @param unit "mt" or "number".
#' @param disposition NA for all of the catch, or "retained".
#' @noRd
fleet_catch <- function(records, biology, projection, fleet, year, unit,
                        disposition) {
  inputs <- projection[["fleets"]][[fleet]]
  retention <- biology[["fleets"]][[fleet]][["retention"]]
  Reduce(`+`, Map(function(category, weight) {
    caught <- records[["catch_numbers_at_age"]][[fleet]][[category]][year, ]
    if (identical(disposition, "retained") && !is.null(retention)) {
      caught <- caught * retention[[category]][["retention_at_age"]][year, ]
    }
    if (unit == "mt") {
      caught <- caught * weight[year, ]
    }
    sum(caught)
  }, inputs[["reach"]], inputs[["catch_weight"]]))
}

#' The catch of 1 target: the sum of its fleets' catches
#' @noRd
target_catch <- function(records, biology, projection, target, year) {
  Reduce(`+`, lapply(target[["fleets"]], function(fleet) {
    fleet_catch(
      records, biology, projection, fleet, year, target[["unit"]],
      target[["disposition"]]
    )
  }))
}

#' Solve for the log multipliers at which each catch is reached
#'
#' With no start, the root comes from Newton steps in plain numbers from a
#' log multiplier of 0, each multiplier kept at or below `upper`. The log
#' catch rises with log F and levels off as F takes every fish, so the steps
#' approach the root from below. A catch that no multiplier up to `upper`
#' reaches, or whose fleets have no F to scale, warns and gives NA, so the
#' fit is kept, and a start of NA gives NA with no warning. Then `n_steps`
#' Newton steps refine the root. The Jacobian comes from a tape of the
#' residuals (RTMB::MakeTape()), so on the model's tape the root carries the
#' derivatives of the implicit function. The year step has no branch on F,
#' so 1 tape holds at every multiplier.
#'
#' @param residual A function of the log multipliers, 0 at the targets: the
#'   log catch of each target minus the log of its value.
#' @param start The root in plain numbers at the estimates, or NULL to find
#'   it.
#' @param n_steps The number of Newton steps, 1 or more.
#' @param upper A function that gives the log multiplier of each target at
#'   which the largest removal F at age of its fleets reaches 20, read only
#'   to find the root in plain numbers.
#' @param target_words The targets, for the message when no F reaches them.
#' @return A list with the `log_multipliers` and the `start`, with `start`
#'   NA for a catch that no F reaches.
#' @noRd
solve_catch_multipliers <- function(residual, start, n_steps, upper,
                                    target_words) {
  not_reached <- list(log_multipliers = NULL, start = NA_real_)
  if (is.null(start)) {
    bound <- upper()
    if (!all(is.finite(bound))) {
      cli::cli_warn(c(
        "!" = "No F reaches {target_words}, as its fleets catch no fish at
        their F over {.arg share_years}. The projection is NA from that year
        on.",
        "i" = "An F of 0 over {.arg share_years}, or a selectivity or
        {.code Fmort_multiplier} of 0, leaves no F at age to scale. Choose
        years with fishing for {.arg share_years} in {.fn add_projection}."
      ), class = "fims_target_not_reached")
      return(not_reached)
    }
    start <- rep(0, length(bound))
    slope <- RTMB::MakeTape(residual, start)$jacfun()
    values <- residual(start)
    for (iteration in seq_len(100)) {
      if (!all(is.finite(values)) || max(abs(values)) < 1e-12) {
        break
      }
      start <- pmin(start - solve(slope(start), values), bound)
      values <- residual(start)
    }
    if (!all(is.finite(values)) || max(abs(values)) > 1e-8) {
      cli::cli_warn(c(
        "!" = "No F reaches {target_words}. The projection is NA from that
        year on.",
        "i" = "The search goes until the largest F at age of the fish that
        die reaches 20, and no F in that range gives the catch. Choose a
        lower catch in {.fn add_projection}."
      ), class = "fims_target_not_reached")
      return(not_reached)
    }
  }
  if (anyNA(start)) {
    return(not_reached)
  }
  log_multipliers <- start
  slope <- RTMB::MakeTape(residual, start)$jacfun()
  for (step in seq_len(n_steps)) {
    # RTMB::solve() records the solve on the tape. base::solve() would not.
    log_multipliers <- log_multipliers -
      RTMB::solve(slope(log_multipliers), residual(log_multipliers))
  }
  list(log_multipliers = log_multipliers, start = start)
}

#' The F of 1 projection year, from its rules
#'
#' The catches of the year are solved from the numbers at the start of the
#' year: each residual runs the year with the F of its multipliers and reads
#' the catch. After a year whose catch no F reaches, every fleet has an F of 0,
#' so the later years are defined, and the output gives them as NA.
#'
#' @param populations The population states at the start of the year.
#' @param events The year's events.
#' @param biology The output of schedule_biology().
#' @param year The position of the model year.
#' @param projection The output of projection_inputs().
#' @param stopped TRUE after a year whose catch no F reaches.
#' @return A list with the year's `fmort` and `rates` (year_fishing()), its
#'   `rules` (year_rules()), the `residuals` of its catches, the `start` of
#'   its solve, `reached`, FALSE from a year whose catch no F reaches, and its
#'   `year`.
#' @noRd
project_year <- function(populations, events, biology, year, projection,
                         stopped) {
  # RTMB: lets c() keep AD values.
  "c" <- RTMB::ADoverload("c")
  rules <- year_rules(projection, year)
  targets <- rules[["targets"]]
  fishing_at <- function(log_multipliers) {
    year_fishing(biology, projection, rules, year, log_multipliers)
  }
  # The year keeps its rules for the output.
  no_fishing <- function() {
    none <- rules
    none[["by_fleet"]] <- lapply(rules[["by_fleet"]], function(rule) {
      list(type = "none", unknown = NA_integer_)
    })
    c(
      year_fishing(biology, projection, none, year, numeric(0)),
      list(
        rules = rules, residuals = rep(NA_real_, length(targets)),
        start = NA_real_, reached = FALSE, year = year
      )
    )
  }
  if (stopped) {
    return(no_fishing())
  }
  if (length(targets) == 0) {
    return(c(fishing_at(numeric(0)), list(
      rules = rules, residuals = numeric(0), start = NULL, reached = TRUE,
      year = year
    )))
  }
  log_values <- log(vapply(targets, `[[`, numeric(1), "value"))
  residual <- function(log_multipliers) {
    year_biology <- biology
    year_biology[["by_year"]][[year]] <- fishing_at(log_multipliers)[["rates"]]
    records <- step_year(populations, events, list(year_biology))[[1]][[
      "records"
    ]]
    catches <- do.call(c, lapply(targets, function(target) {
      target_catch(records, biology, projection, target, year)
    }))
    log(catches) - log_values
  }
  # The multiplier at which the largest removal F at age of a target's
  # fleets is 20.
  upper <- function() {
    removal <- fishing_at(rep(0, length(targets)))[["rates"]][[
      "removal_mortality_at_age"
    ]]
    vapply(targets, function(target) {
      log(20 / max(vapply(removal[target[["fleets"]]], max, numeric(1))))
    }, numeric(1))
  }
  model_year <- projection[["model_years"]][
    match(year, projection[["years"]])
  ]
  target_words <- paste0(
    "the catch of ",
    paste(vapply(targets, function(target) {
      paste(
        prettyNum(signif(target[["value"]], 6), big.mark = ","),
        target[["unit"]],
        if (is.na(target[["fleet"]])) {
          "in total"
        } else {
          paste("of", target[["fleet"]])
        }
      )
    }, character(1)), collapse = " and "),
    " in year ", model_year
  )
  root <- solve_catch_multipliers(
    residual, projection[["log_multiplier_starts"]][[as.character(year)]],
    projection[["newton_steps"]], upper, target_words
  )
  if (is.null(root[["log_multipliers"]])) {
    return(no_fishing())
  }
  c(fishing_at(root[["log_multipliers"]]), list(
    rules = rules, residuals = residual(root[["log_multipliers"]]),
    start = root[["start"]], reached = TRUE, year = year
  ))
}

#' The rates of the model years with a projection year's F
#'
#' The year after the last takes the F of the last year, as it takes its
#' other rates.
#'
#' @param by_year The rates of each model year and of the year after the
#'   last (year_step_inputs()).
#' @param result The output of project_year() for 1 projection year.
#' @param n_years The number of model years.
#' @return `by_year`.
#' @noRd
with_projected_rates <- function(by_year, result, n_years) {
  year <- result[["year"]]
  for (rates_year in if (year == n_years) year + 0:1 else year) {
    for (name in c("fishing_mortality_at_age", "removal_mortality_at_age")) {
      by_year[[rates_year]][[name]] <- result[["rates"]][[name]]
    }
  }
  by_year
}

#' The projected F in the biology the report reads
#'
#' Each projection year's rates, the Fmort and F at age of each fleet, and
#' the F and Z at age of each category become those of the projection, so
#' the report and the reference points read the F that the years ran with.
#'
#' @param biology The output of schedule_biology().
#' @param projected The output of project_year() for each projection year, by
#'   position of the model year.
#' @return `biology`.
#' @noRd
with_projected_fishing <- function(biology, projected) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  for (result in projected) {
    year <- result[["year"]]
    rates <- result[["rates"]]
    biology[["by_year"]] <- with_projected_rates(
      biology[["by_year"]], result, biology[["n_years"]]
    )
    for (fleet in names(result[["fmort"]])) {
      fleet_biology <- biology[["fleets"]][[fleet]]
      reach <- fleet_biology[["reach"]]
      for (row in seq_along(reach)) {
        category <- reach[row]
        fleet_biology[["fmort"]][[category]][year] <-
          result[["fmort"]][[fleet]][[row]]
        fleet_biology[["fishing_mortality_at_age"]][[category]][year, ] <-
          rates[["fishing_mortality_at_age"]][[fleet]][row, ]
        fleet_biology[["removal_mortality_at_age"]][[category]][year, ] <-
          rates[["removal_mortality_at_age"]][[fleet]][row, ]
      }
      biology[["fleets"]][[fleet]] <- fleet_biology
    }
    for (category in seq_along(biology[["categories"]])) {
      by_category <- biology[["categories"]][[category]]
      sum_over_fleets <- function(name) {
        Reduce(`+`, lapply(by_category[["fleets"]], function(fleet) {
          biology[["fleets"]][[fleet]][[name]][[category]][year, ]
        }), 0 * by_category[["mortality_M"]][year, ])
      }
      by_category[["mortality_F"]][year, ] <-
        sum_over_fleets("removal_mortality_at_age")
      if (!is.null(by_category[["mortality_F_capture"]])) {
        by_category[["mortality_F_capture"]][year, ] <-
          sum_over_fleets("fishing_mortality_at_age")
      }
      by_category[["mortality_Z"]][year, ] <-
        by_category[["mortality_M"]][year, ] +
        by_category[["mortality_F"]][year, ]
      biology[["categories"]][[category]] <- by_category
    }
  }
  biology
}

#' The projection's values at the estimates
#'
#' By projection year: each fishing fleet's Fmort in each category it
#' fishes, and its catch, in the unit and disposition of its catch rule, or
#' else in the units of its catch data, all of the catch. A total catch adds
#' the sum with a fleet of NA. From a year whose catch no F reaches, the values
#' are NA.
#'
#' @param projected The output of project_year() for each projection year.
#' @param records The records of the history.
#' @param biology The output of schedule_biology().
#' @param projection The output of projection_inputs().
#' @return A list with `labels`, a tibble with `year` (the model year),
#'   `fleet`, `category` (NA with 1 category), `quantity`, `rule`, `target`,
#'   `unit`, `disposition`, and `status` ("set", "solved", or "not reached"),
#'   and in the same order the `values` and the `residuals`, the log catch
#'   minus the log target on the row of each catch, NA on the other rows. It
#'   also has `log_multiplier_starts`, the root of each year's solve in plain
#'   numbers, which fit_fims() keeps for the 2nd tape.
#' @noRd
projection_results <- function(projected, records, biology, projection) {
  # RTMB: lets c() keep AD values.
  "c" <- RTMB::ADoverload("c")
  n_categories <- length(biology[["categories"]])
  rows <- list()
  add_row <- function(label, value, residual = NA_real_) {
    rows[[length(rows) + 1]] <<- list(
      label = label, value = value, residual = residual
    )
  }
  for (result in projected) {
    year <- result[["year"]]
    rules <- result[["rules"]]
    status <- if (!result[["reached"]]) {
      "not reached"
    } else if (length(rules[["targets"]]) > 0) {
      "solved"
    } else {
      "set"
    }
    masked <- function(value) if (result[["reached"]]) value else NA_real_
    label <- function(fleet, category, quantity, rule, target = NA_real_,
                      unit = NA_character_, disposition = NA_character_) {
      tibble::tibble(
        year = projection[["model_years"]][match(year, projection[["years"]])],
        fleet = fleet, category = category, quantity = quantity, rule = rule,
        target = target, unit = unit, disposition = disposition,
        status = status
      )
    }
    for (fleet in names(projection[["fleets"]])) {
      rule <- rules[["by_fleet"]][[fleet]]
      reach <- projection[["fleets"]][[fleet]][["reach"]]
      for (row in seq_along(reach)) {
        add_row(
          label(fleet, if (n_categories > 1) reach[row] else NA_integer_,
            "Fmort", rule[["type"]],
            target = if (rule[["type"]] == "Fmort") {
              rule[["value"]]
            } else {
              NA_real_
            }
          ),
          masked(result[["fmort"]][[fleet]][[row]])
        )
      }
      is_catch <- rule[["type"]] == "catch"
      unit <- projection[["fleets"]][[fleet]][["catch_unit"]]
      disposition <- NA_character_
      if (is_catch) {
        unit <- rule[["unit"]]
        disposition <- rule[["disposition"]]
      }
      # The target of a total is on its own row.
      has_target <- is_catch && !is.na(rule[["fleet"]])
      add_row(
        label(fleet, NA_integer_, "catch", rule[["type"]],
          target = if (has_target) rule[["value"]] else NA_real_, unit = unit,
          disposition = disposition
        ),
        masked(fleet_catch(
          records, biology, projection, fleet, year, unit, disposition
        )),
        if (has_target) result[["residuals"]][rule[["unknown"]]] else NA_real_
      )
    }
    for (target in seq_along(rules[["targets"]])) {
      total <- rules[["targets"]][[target]]
      if (is.na(total[["fleet"]])) {
        add_row(
          label(NA_character_, NA_integer_, "catch", "catch",
            target = total[["value"]], unit = total[["unit"]],
            disposition = total[["disposition"]]
          ),
          masked(target_catch(records, biology, projection, total, year)),
          result[["residuals"]][target]
        )
      }
    }
  }
  starts <- lapply(projected, `[[`, "start")
  list(
    labels = dplyr::bind_rows(lapply(rows, `[[`, "label")),
    values = do.call(c, lapply(rows, `[[`, "value")),
    residuals = do.call(c, lapply(rows, `[[`, "residual")),
    log_multiplier_starts = Filter(Negate(is.null), starts)
  )
}
