# per_recruit() gives numbers, spawning output, and catch per recruit at
# equilibrium. It is the source of unfished numbers at age, the Equilibrium
# initial numbers, phi_0 (the spawning output per recruit that the
# stock-recruit curve reads), and the reference points
# (R/core_reference_points.R).

#' Numbers, spawning output, and catch per recruit at equilibrium
#'
#' The equilibrium repeats 1 year: the first model year for unfished
#' numbers and phi_0, or the year that reference_inputs() builds for
#' reference points. 1 recruit enters the population, and each category gets
#' its share at its recruitment time. Each
#' age steps through the year's events: survival between events, the
#' transitions within the year at their times, spawning, and recruits into the
#' youngest age at their times. At the year boundary each age moves up 1, then
#' the transitions at time 0 of the first year act at the new age, and the
#' recruits that enter at time 0 join the youngest age.
#'
#' The plus group keeps its own survivors, so its numbers n solve
#' n = x + G n, with x the age below it at the end of the year and G the
#' plus group's survival and transitions over the year, as a [category,
#' category] matrix. With no transitions G is diagonal, so n = x / (1 -
#' exp(-H)), the sum of a geometric series, where H is the plus group's
#' hazard over the year.
#'
#' In a length-structured model, fish grow at the year boundary by the
#' growth matrix G[from, to] of their category, and recruits enter each bin
#' by its recruit size. Fish never shrink, so G is 0 below its diagonal, and
#' the numbers at the start of the year in bin b are those that grew into it
#' from smaller bins, the recruits that enter it, and the fish that stayed in
#' it. So the bins are solved in order, from the smallest: n_b = x_b + G_bb
#' S_b n_b, with x_b the fish that enter bin b and S_b the survival and
#' transitions of bin b over the year, as for the plus group. With no
#' transitions, n_b = x_b / (1 - G_bb exp(-H_b)), with H_b the total mortality
#' of bin b over the year.
#'
#' Spawning output per recruit is the sum, over categories and ages, of
#' numbers at spawning multiplied by proportion female, proportion mature,
#' and fecundity. Spawning biomass per recruit uses spawning weight at age in
#' place of fecundity. Numbers at spawning are the numbers at the last change
#' before it, times their survival since then.
#'
#' Catch per recruit is taken as the year step takes it. Over each interval
#' between events, each fleet catches F dt N (1 - exp(-Z dt)) / (Z dt), with
#' F its capture F divided by the length of its fishing window
#' (event_mortality()) and N the numbers at the start of the interval. In a
#' pulse, each fleet catches F N (1 - exp(-R)) / R, and numbers decline by
#' exp(-R), where R is the sum of the removal F of the pulse's fleets
#' (event_pulse()).
#'
#' @param events The events of 1 year: the first year of the unfished
#'   schedule (unfished_schedule()), or a year with fishing at constant
#'   rates. Its events at the year boundary are not read, as they belong to
#'   the next year.
#' @param biology The biology of the population (schedule_biology()), with
#'   `n_bins`, `by_year`, `fleets`, `proportion_female`, and `transitions`.
#'   The rates of its first year are read.
#' @param shares The share of recruits of each category, 0 where recruits do
#'   not enter.
#' @param entry The fraction of the year at which recruits enter each
#'   category, in the first year for unfished numbers or in `event_year` for
#'   reference points. 0 is the year boundary.
#' @return A list with:
#' * `numbers`, numbers per recruit at the start of the year, [category,
#'   age], whose youngest age holds the recruits at entry.
#' * `recruits`, the recruits of each category per recruit (`shares`).
#' * `spawning_output` and `spawning_biomass`, spawning output and spawning
#'   biomass per recruit.
#' * `spawning_output_by_category` and `spawning_biomass_by_category`, the
#'   same as lists with 1 value per category.
#' * `catch`, catch numbers per recruit of each fishing fleet, [category,
#'   age], 0 in the categories it does not fish.
#' @noRd
per_recruit <- function(events, biology, shares, entry) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector or matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  rates <- biology[["by_year"]][[1]]
  mortality_M <- rates[["mortality_M"]]
  n_categories <- nrow(mortality_M)
  n_bins <- biology[["n_bins"]]
  transitions <- biology[["transitions"]]
  within_year <- Filter(function(event) !event[["boundary"]], events)
  # The transitions at time 0 of the first year.
  at_boundary <- Filter(function(transition) {
    transition[["fraction"]][1] == 0
  }, transitions)
  # 1 transition's flows at 1 age as a matrix, P[to, from], whose columns
  # sum to 1. Its proportions are those of the first year at its time.
  flow_matrix <- function(transition, bin) {
    step <- diag(n_categories)
    flows <- transition[["flows"]]
    for (flow in seq_len(nrow(flows))) {
      from <- flows[["from"]][flow]
      to <- flows[["to"]][flow]
      proportion <- transition[["proportions"]][[1]][flow, bin]
      step[from, from] <- step[from, from] - proportion
      step[to, from] <- step[to, from] + proportion
    }
    step
  }
  after_boundary <- function(numbers, bin) {
    for (transition in at_boundary) {
      numbers <- flow_matrix(transition, bin) %*% numbers
    }
    numbers
  }
  # Each fishing fleet's capture F at 1 age divided by `lengths`, by category,
  # 0 in the categories it does not fish.
  fishing_fleets <- names(rates[["fishing_mortality_at_age"]])
  capture_at_bin <- function(lengths, bin) {
    capture <- list()
    for (fleet in names(lengths)) {
      by_category <- rep(0, n_categories)
      by_category[biology[["fleets"]][[fleet]][["reach"]]] <-
        rates[["fishing_mortality_at_age"]][[fleet]][, bin] / lengths[[fleet]]
      capture[[fleet]] <- by_category
    }
    capture
  }
  # The catch over a step with capture F `capture` and total hazard
  # `step_hazard` over the step: F N (1 - exp(-H)) / H. expm1() keeps it
  # exact for small H, and 1e-200 keeps it at F N, not 0 / 0, where H is 0.
  take_catch <- function(catch, numbers, capture, step_hazard) {
    if (length(capture) == 0) {
      return(catch)
    }
    caught <- -expm1(-(step_hazard + 1e-200)) / (step_hazard + 1e-200)
    for (fleet in names(capture)) {
      catch[[fleet]] <- catch[[fleet]] + capture[[fleet]] * numbers * caught
    }
    catch
  }

  # 1 age through the year. Numbers are kept as the numbers at a change and
  # the hazard, the sum of Z dt, since then, in 2 ways. `changed` and
  # `hazard` start at the cohort's last change, such as its entry or a
  # transition, and carry over years, so a cohort that never changes has
  # survival exp(-cumsum(Z)) to each age. `base` and `since` start at the
  # start of the year or its last change within the year, and give the
  # numbers at spawning and at a transition. `changed` is a vector by
  # category, or a [category, unit] matrix to step 1 fish of each category
  # at once. Returns the numbers at the start of the year, the numbers at the
  # last change before spawning with their survival to spawning, `changed`
  # and `hazard` at the end of the year, and the catch of each fishing fleet
  # over the year.
  through_year <- function(changed, hazard, bin) {
    start <- changed * exp(-hazard)
    base <- start
    since <- rep(0, n_categories)
    time <- 0
    mortality_Z <- NULL
    capture <- list()
    catch <- stats::setNames(
      lapply(fishing_fleets, function(fleet) rep(0, n_categories)),
      fishing_fleets
    )
    for (event in within_year) {
      dt <- event[["fraction"]] - time
      if (event[["run"]] == "spawning_output") {
        spawning_hazard <- since
        if (dt > 0) {
          spawning_hazard <- since + mortality_Z[, bin] * dt
        }
        spawning <- list(numbers = base, survival = exp(-spawning_hazard))
        next
      }
      if (dt > 0) {
        catch <- take_catch(
          catch, base * exp(-since),
          lapply(capture, function(fleet_F) fleet_F * dt),
          mortality_Z[, bin] * dt
        )
        hazard <- hazard + mortality_Z[, bin] * dt
        since <- since + mortality_Z[, bin] * dt
        time <- event[["fraction"]]
      }
      if (event[["run"]] == "mortality") {
        mortality_Z <- mortality_M +
          fishing_removal(event[["fishing"]], rates, biology)
        capture <- capture_at_bin(event[["fishing"]], bin)
      } else if (event[["run"]] == "pulse") {
        # A window of length 0: the fleets share the fish by F alone.
        whole <- stats::setNames(
          rep(1, length(event[["fishing"]])), names(event[["fishing"]])
        )
        removal <- fishing_removal(whole, rates, biology)[, bin]
        catch <- take_catch(
          catch, base * exp(-since), capture_at_bin(whole, bin), removal
        )
        hazard <- hazard + removal
        since <- since + removal
      } else if (event[["run"]] == "transition") {
        changed <- flow_matrix(transitions[[event[["name"]]]], bin) %*%
          (base * exp(-since))
        base <- changed
        hazard <- 0
        since <- rep(0, n_categories)
      } else if (event[["run"]] == "recruitment" && bin == 1) {
        changed <- base * exp(-since)
        rows <- event[["categories"]]
        changed[rows] <- changed[rows] + shares[rows]
        base <- changed
        hazard <- 0
        since <- rep(0, n_categories)
      }
    }
    if (time < 1) {
      catch <- take_catch(
        catch, base * exp(-since),
        lapply(capture, function(fleet_F) fleet_F * (1 - time)),
        mortality_Z[, bin] * (1 - time)
      )
      hazard <- hazard + mortality_Z[, bin] * (1 - time)
    }
    list(
      start = start, spawning = spawning, changed = changed, hazard = hazard,
      catch = catch
    )
  }

  # Numbers n that keep a share `stay` (by category) of their own survivors
  # after the year, with `entering` fish added at the year boundary: n
  # solves n = entering + stay S n, where S is the survival and transitions
  # of the bin over the year. With no transitions S is diagonal, so n =
  # entering / (1 - stay exp(-H)), where H is the bin's hazard over the
  # year.
  keeping_survivors <- function(entering, stay, bin) {
    if (length(transitions) == 0) {
      bin_year <- through_year(rep(1, n_categories), 0, bin)
      return(entering / (1 - stay * exp(-bin_year[["hazard"]])))
    }
    bin_year <- through_year(diag(n_categories), 0, bin)
    moved_and_survived <- after_boundary(
      stay * bin_year[["changed"]] * exp(-bin_year[["hazard"]]), bin
    )
    # RTMB::solve() records the solve on the tape. base::solve() would not.
    RTMB::solve(diag(n_categories) - moved_and_survived, entering)
  }

  # The year of each bin.
  years <- vector("list", n_bins)
  if (is.null(biology[["recruit_size"]])) {
    # Recruits that enter at the year boundary start the youngest age. The
    # others join it at their time.
    changed <- shares
    changed[entry > 0] <- 0
    hazard <- 0
    for (bin in seq_len(n_bins - 1)) {
      years[[bin]] <- through_year(changed, hazard, bin)
      changed <- years[[bin]][["changed"]]
      hazard <- years[[bin]][["hazard"]]
      # Ageing moves the fish to age + 1, where the transitions at the
      # boundary read them.
      if (length(at_boundary) > 0) {
        changed <- after_boundary(changed * exp(-hazard), bin + 1)
        hazard <- 0
      }
    }
    # The plus group keeps all of its survivors.
    plus_group <- keeping_survivors(
      changed * exp(-hazard), rep(1, n_categories), n_bins
    )
    years[[n_bins]] <- through_year(plus_group, 0, n_bins)
  } else {
    # The growth matrix of each category in the first year, [from, to].
    growth_matrix <- lapply(biology[["growth_matrix"]], function(by_year) {
      if (is.list(by_year)) by_year[[1]] else by_year
    })
    # The share of each category's fish in bin `from` that grow to `to`.
    grown_share <- function(from, to) {
      share <- numeric(n_categories)
      for (category in seq_len(n_categories)) {
        share[category] <- growth_matrix[[category]][from, to]
      }
      share
    }
    for (bin in seq_len(n_bins)) {
      # The fish that grow into the bin from smaller bins, at the end of
      # their year, then the transitions at the boundary, then recruits.
      entering <- shares * biology[["recruit_size"]][, bin]
      grown <- 0
      for (from in seq_len(bin - 1)) {
        end_of_year <- years[[from]][["changed"]] *
          exp(-years[[from]][["hazard"]])
        grown <- grown + grown_share(from, bin) * end_of_year
      }
      if (bin > 1) {
        entering <- after_boundary(grown, bin) + entering
      }
      years[[bin]] <- through_year(
        keeping_survivors(entering, grown_share(bin, bin), bin), 0, bin
      )
    }
  }
  # [category, age], 1 column per age.
  by_bin <- function(name, field = NULL) {
    values <- lapply(years, function(year) {
      if (is.null(field)) year[[name]] else year[[name]][[field]]
    })
    values <- do.call(cbind, values)
    dimnames(values) <- dimnames(mortality_M)
    values
  }
  numbers <- by_bin("start")
  # Recruits that enter within the year are at the youngest age at entry.
  if (is.null(biology[["recruit_size"]])) {
    numbers[, 1] <- shares
  }
  # Survival multiplies fecundity, and the categories are summed 1 at a time,
  # so with every event at the year boundary the result is bitwise the closed
  # form of test-per_recruit.R.
  mature_females <- by_bin("spawning", "numbers") *
    biology[["proportion_female"]] * rates[["proportion_mature_at_age"]]
  survival <- by_bin("spawning", "survival")
  by_category <- function(at_age) {
    lapply(seq_len(n_categories), function(row) sum(at_age[row, ]))
  }
  output <- by_category(
    mature_females * (rates[["fecundity_at_age"]] * survival)
  )
  biomass <- by_category(
    mature_females * (rates[["spawning_weight_at_age"]] * survival)
  )
  list(
    numbers = numbers,
    recruits = shares,
    spawning_output = Reduce(`+`, output),
    spawning_biomass = Reduce(`+`, biomass),
    spawning_output_by_category = output,
    spawning_biomass_by_category = biomass,
    catch = stats::setNames(
      lapply(fishing_fleets, function(fleet) by_bin("catch", fleet)),
      fishing_fleets
    )
  )
}
