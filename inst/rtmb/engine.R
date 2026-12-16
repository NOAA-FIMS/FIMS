# Shared differentiable evaluation. Validate numeric configurations/starting
# parameters before RTMB::MakeADFun; pass transformed parameters at runtime.
rtmb_evaluate_biology <- function(module, context, parameters, fraction) {
  if (module$type == "vb_length") {
    context$spawning_fraction <- fraction
    products <- biology_products(context, parameters)
  } else {
    n_age <- length(context$ages)
    weight <- rtmb_expand(parameters$weight, n_age, "weight")
    maturity <- rtmb_expand(parameters$maturity, n_age, "maturity")
    products <- list(
      mean_weight = weight, mature_fraction = maturity,
      reproductive_output = weight * maturity * parameters$fecundity_per_weight
    )
  }
  multiplier <- as.numeric(module$reproductive)
  if (!is.null(module$first_mature_age)) {
    multiplier <- multiplier * as.numeric(context$ages >= module$first_mature_age)
  }
  products$reproductive_output <- products$reproductive_output * multiplier
  products
}

rtmb_prepare_products <- function(model, parameters) {
  context <- model$context
  selection <- model$fleet$selectivity$type
  p_sel <- parameters$fleet$selectivity
  lapply(seq_along(model$groups), function(g) {
    module <- model$groups[[g]]$biology
    p <- parameters$biology[[g]]
    spawning <- rtmb_evaluate_biology(module, context, p, model$timing$spawning_fraction)
    fleet <- rtmb_evaluate_biology(module, context, p, model$timing$fleet_biology_fraction)
    if (selection == "length_logistic") {
      selected <- biology_maturity(context$length_centers, p_sel$location, p_sel$slope)
      selectivity <- drop(fleet$probability_length %*% selected)
      weight <- biology_weight(context$length_centers, p$weight_alpha, p$weight_beta)
      selected_weight <- drop(fleet$probability_length %*% (selected * weight)) / selectivity
    } else {
      selectivity <- if (selection == "age_supplied") {
        rtmb_expand(p_sel$values, length(context$ages), "selectivity")
      } else {
        fleet_selectivity_logistic(context$ages, p_sel$location, p_sel$slope)
      }
      selected_weight <- fleet$mean_weight
    }
    survey <- NULL
    if (!is.null(model$survey)) {
      survey_biology <- rtmb_evaluate_biology(module, context, p, model$survey$fraction)
      sp <- parameters$survey$selectivity
      st <- model$survey$selectivity$type
      if (st == "length_logistic") {
        selected <- biology_maturity(context$length_centers, sp$location, sp$slope)
        survey_selectivity <- drop(survey_biology$probability_length %*% selected)
        weight <- biology_weight(context$length_centers, p$weight_alpha, p$weight_beta)
        vulnerable_weight <- drop(survey_biology$probability_length %*% (selected * weight))
      } else {
        survey_selectivity <- if (st == "age_supplied") {
          rtmb_expand(sp$values, length(context$ages), "survey selectivity")
        } else fleet_selectivity_logistic(context$ages, sp$location, sp$slope)
        vulnerable_weight <- survey_selectivity * survey_biology$mean_weight
      }
      survey <- list(biology = survey_biology, selectivity = survey_selectivity,
        vulnerable_weight = vulnerable_weight)
    }
    list(
      spawning = spawning, fleet = fleet, selectivity = selectivity,
      selected_weight = selected_weight, survey = survey
    )
  })
}

rtmb_equilibrium <- function(model, parameters, products = rtmb_prepare_products(model, parameters)) {
  context <- model$context
  context$spawning_fraction <- model$timing$spawning_fraction
  r <- parameters$recruitment
  groups <- lapply(seq_along(model$groups), function(g) {
    population_unfished(
      context, products[[g]]$spawning, parameters$mortality[[g]],
      r$r0 * unname(r$fractions[g])
    )
  })
  names(groups) <- names(model$groups)
  b0 <- sum(do.call(c, lapply(groups, `[[`, "b0")))
  list(groups = groups, b0 = b0, spr0 = b0 / r$r0, r0 = r$r0)
}

rtmb_population <- function(model, parameters = model$parameters) {
  rtmb_validate_shapes(model, parameters)
  context <- model$context
  context$spawning_fraction <- model$timing$spawning_fraction
  groups <- names(model$groups)
  ng <- length(groups)
  na <- length(context$ages)
  ny <- length(model$years)
  r <- parameters$recruitment
  products <- rtmb_prepare_products(model, parameters)
  names(products) <- groups
  equilibrium <- rtmb_equilibrium(model, parameters, products)
  mortality <- lapply(parameters$mortality, rtmb_expand, size = na, label = "mortality")
  values <- rtmb_expand(parameters$fleet$values, ny, "fleet values")
  deviations <- rtmb_expand(r$deviations, ny, "deviations")
  bias <- rtmb_expand(r$bias_adjustment, ny, "bias_adjustment")
  same_year <- model$timing$recruitment == "same_year"
  numbers <- lapply(equilibrium$groups, `[[`, "numbers")
  records <- vector("list", ny)
  recruit <- function(spawning, year) {
    expected <- population_recruitment_bh(spawning + r$spawning_offset, equilibrium, r$steepness)
    adjusted <- expected * exp(-.5 * r$sigma_r^2 * bias[year])
    list(
      expected_recruitment = expected, bias_adjusted_recruitment = adjusted,
      recruitment = adjusted * exp(deviations[year])
    )
  }
  for (year in seq_len(ny)) {
    if (same_year) {
      spawning <- sum(do.call(c, lapply(seq_len(ng), function(g) {
        biology_spawning_output(numbers[[g]], mortality[[g]], context, products[[g]]$spawning)
      })))
      recruitment <- recruit(spawning, year)
      for (g in seq_len(ng)) numbers[[g]] <- c(recruitment$recruitment * unname(r$fractions[g]), numbers[[g]][-1])
    }
    if (model$fleet$mode == "prescribed_f") {
      annual_f <- values[year]
    } else {
      solver <- if (model$fleet$mode == "ss_hybrid") fleet_solve_ss_hybrid else fleet_solve_catch
      solution <- solver(values[year], do.call(c, numbers), do.call(c, mortality),
        do.call(c, lapply(products, `[[`, "selectivity")),
        do.call(c, lapply(products, `[[`, "selected_weight")),
        max_f = model$fleet$max_f, iterations = model$fleet$iterations
      )
      annual_f <- solution$f
    }
    fleet <- lapply(seq_len(ng), function(g) {
      fleet_annual(
        numbers[[g]], mortality[[g]], annual_f, products[[g]]$selectivity,
        products[[g]]$selected_weight, model$timing$survey_fraction,
        parameters$fleet$q
      )
    })
    index <- if (is.null(model$survey)) {
      sum(do.call(c, lapply(fleet, `[[`, "index")))
    } else {
      parameters$survey$q * sum(do.call(c, lapply(seq_len(ng), function(g) {
        sum(numbers[[g]] * exp(-fleet[[g]]$total_mortality * model$survey$fraction) *
          products[[g]]$survey$vulnerable_weight)
      })))
    }
    if (!same_year) {
      spawning <- sum(do.call(c, lapply(seq_len(ng), function(g) {
        biology_spawning_output(
          numbers[[g]], fleet[[g]]$total_mortality,
          context, products[[g]]$spawning
        )
      })))
      recruitment <- recruit(spawning, year)
    }
    age_records <- lapply(seq_len(ng), function(g) {
      list(
        numbers_begin = numbers[[g]], numbers_mid = numbers[[g]] * exp(-.5 * fleet[[g]]$total_mortality),
        catch_numbers_at_age = fleet[[g]]$catch_numbers,
        catch_weight_at_age = fleet[[g]]$catch_numbers * products[[g]]$selected_weight,
        natural_deaths_at_age = fleet[[g]]$natural_deaths,
        survivors_at_age = fleet[[g]]$survivors,
        fishing_mortality_at_age = annual_f * products[[g]]$selectivity,
        total_mortality_at_age = fleet[[g]]$total_mortality
      )
    })
    records[[year]] <- c(list(
      groups = age_records, spawning = spawning, annual_f = annual_f,
      catch_weight = sum(do.call(c, lapply(fleet, `[[`, "catch_biomass"))),
      catch_numbers = sum(do.call(c, lapply(fleet, function(f) sum(f$catch_numbers)))),
      index = index
    ), recruitment)
    for (g in seq_len(ng)) {
      numbers[[g]] <- population_advance(
        numbers[[g]], fleet[[g]]$total_mortality,
        if (same_year) 0 else recruitment$recruitment * unname(r$fractions[g])
      )
    }
  }
  bind_ages <- function(name) {
    matrices <- lapply(seq_len(ng), function(g) {
      do.call(
        rbind,
        lapply(records, function(record) record$groups[[g]][[name]])
      )
    })
    array <- do.call(c, matrices)
    dim(array) <- c(ny, na, ng)
    dimnames(array) <- list(year = as.character(model$years), age = as.character(context$ages), group = groups)
    array
  }
  result <- stats::setNames(lapply(names(records[[1]]$groups[[1]]), bind_ages), names(records[[1]]$groups[[1]]))
  for (name in setdiff(names(records[[1]]), "groups")) result[[name]] <- do.call(c, lapply(records, `[[`, name))
  result$next_numbers <- do.call(cbind, numbers)
  dimnames(result$next_numbers) <- list(age = as.character(context$ages), group = groups)
  result$next_recruitment_pending <- same_year
  result$recruitment_entry_year <- if (same_year) model$years else model$years + 1
  result$catch_shortfall <- if (model$fleet$mode == "prescribed_f") NULL else values - result$catch_weight
  result$equilibrium <- equilibrium
  result$products <- products
  result$dimensions <- list(year = model$years, age = context$ages, group = groups)
  result$timing <- model$timing
  result$units <- model$units
  result
}
