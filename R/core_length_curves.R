# Curves by length in an age-structured model
#
# length_curve() reads a form of any module whose forms read lengths as `x`,
# and curves_at_age() takes the mean at age of any curve of length, so a
# curve by length of another module, such as maturity, uses the same
# integration.
#
# A fleet's selectivity curve by length, s(l), reaches the fish of each age
# through growth, as normal length at age with mean mu_a and SD sigma_a:
#   selectivity at age = E[s(L) | a],
# by 40-node Gauss-Hermite quadrature (expected_at_length()). It reads no
# length bins, so a smooth curve needs none. Fish grow within the year, so a
# fleet reads its curve at the time of each of its events (event_times()):
# its catch at the midpoint of its fishing window, which its F uses, and
# each of its survey reads.
#
# A curve with 1 value per length bin, such as AgeSpecific with `length`
# rows, steps at the edges of the fleet's length bins. Gauss-Hermite reads a
# curve at lengths that move with growth, so its selectivity at age would
# jump as a node crossed an edge. Selectivity at age is then the sum over
# the fleet's bins of the integral of the curve in each bin
# (bin_integrals()).
#
# Retention by length, r(l), splits the caught fish into the retained,
# s(l) r(l), and the discarded, s(l) (1 - r(l)). Retention at age is the
# share retained, E[s r] / E[s], so removal F and the retained and discarded
# catch at age follow as for retention by age (R/module_retention.R).
# Discard mortality is read by age.
#
# An input with 1 value per population length bin, such as fecundity at
# length, is read as its mean at age in the same way as such a curve, as a
# sum over the bins (mean_at_age_of_bins()). With maturity by length, the
# mature fish of an age are its longer fish. So spawning reads the weight and
# fecundity of the mature fish, E[m W] / E[m] and E[m f] / E[m], as each part
# of a fleet's catch below has its own weight (mature_weight_at_age()).
#
# The fish a fleet catches are not a random draw of the lengths of their age.
# So each part p of the catch (selected, retained, and discarded) has its own
# weight at age, E[p W] / E[p], with W = a L^b from growth, and its own
# age-to-length key, the integral of p over each of the fleet's length bins
# over E[p]. A fleet's own weight-at-age rows still replace the weight
# (fleet_weight_at_age()).

#' A curve by length in 1 year
#'
#' Works for any form that reads lengths as its `x`, such as every
#' selectivity form and the Logistic maturity form.
#'
#' @param forms The forms of the module, such as `selectivity_forms`.
#' @param module_type The form, such as "Logistic".
#' @param values The form's values by label: 1 value, 1 per length bin, or a
#'   matrix with 1 row per year.
#' @param year The model year.
#' @return A function of lengths and the length bin of each, as
#'   bin_integrals() reads, that gives the curve at each length. A label with
#'   1 value per length bin gives each length the value of its bin.
#' @noRd
length_curve <- function(forms, module_type, values, year) {
  in_year <- lapply(values, function(value) {
    if (is.matrix(value)) value[year, ] else value
  })
  functions <- lapply(forms, `[[`, "evaluate")
  function(lengths, bin) {
    parameters <- lapply(in_year, function(value) {
      if (length(value) > 1) value[bin] else value
    })
    call_module(functions, module_type, x = lengths, parameters = parameters)
  }
}

#' The mean at age of curves of length in 1 year
#'
#' Each curve p(l) is the share of the fish of length l it picks, such as the
#' fish a fleet catches or the mature fish. Its mean at age is E[p(L) | a]
#' over the length at age of growth.
#'
#' @param curves A list of curves of length (length_curve()), such as the
#'   parts of a fleet's catch.
#' @param growth The population's growth at the time the curves are read.
#' @param year The model year.
#' @param edges The edges of the length bins of the keys, or NULL for none.
#' @param by_bin TRUE when a curve has 1 value per length bin, so its means
#'   are sums over the bins.
#' @return A list by curve of `at_age`, E[p] at each age, `weight`, the mean
#'   weight of the fish it picks at each age, E[p W] / E[p], and `key`, their
#'   age-to-length key (NULL with no edges).
#' @noRd
curves_at_age <- function(curves, growth, year, edges, by_bin) {
  in_year <- function(value) if (is.matrix(value)) value[year, ] else value
  mean_length <- in_year(growth[["mean_length_at_age"]])
  sd_length <- in_year(growth[["sd_length_at_age"]])
  # 1 value, or 1 per year (add_weight_at_age()).
  weight_a <- growth[["length_weight_a"]]
  weight_b <- growth[["length_weight_b"]]
  weight_a <- weight_a[min(year, length(weight_a))]
  weight_b <- weight_b[min(year, length(weight_b))]
  weight <- function(fish_length) weight_a * fish_length^weight_b
  lapply(curves, function(curve) {
    in_weight <- function(fish_length, bin) {
      curve(fish_length, bin) * weight(fish_length)
    }
    if (by_bin) {
      integrals <- bin_integrals(
        list(curve, in_weight), mean_length, sd_length, edges
      )
      at_age <- RTMB::rowSums(integrals[[1]])
      weight_at_age <- RTMB::rowSums(integrals[[2]])
      key <- integrals[[1]]
    } else {
      # A smooth curve reads no bin.
      at_age <- expected_at_length(
        function(fish_length) curve(fish_length, NULL),
        mean_length, sd_length, 40
      )
      weight_at_age <- expected_at_length(
        function(fish_length) in_weight(fish_length, NULL),
        mean_length, sd_length, 40
      )
      key <- if (!is.null(edges)) {
        bin_integrals(list(curve), mean_length, sd_length, edges)[[1]]
      }
    }
    # An age the curve does not pick has E[p] of 0, so 1e-300 keeps its
    # weight at 0, not 0 / 0. 1e-12 keeps every bin of the key above 0, as
    # in length_distribution().
    if (!is.null(key)) {
      key <- key / (RTMB::rowSums(key) + 1e-300) + 1e-12
      key <- key / RTMB::rowSums(key)
    }
    list(
      at_age = at_age,
      weight = weight_at_age / (at_age + 1e-300),
      key = key
    )
  })
}

#' The mean at age of curves of length in every model year
#'
#' Curves or growth that vary by year are read in each year. Otherwise the
#' curves are read once, and their values are the same in every year.
#'
#' @param curves_in_year A function of the model year that gives the list of
#'   curves of that year (length_curve()).
#' @inheritParams curves_at_age
#' @param varies TRUE when the curves or growth vary by year.
#' @param n_years The number of years to read, from year 1.
#' @return A list by curve of `at_age` and `weight`, [year, age] matrices,
#'   and `key`, 1 key or a list with 1 key per year (NULL with no edges).
#' @noRd
curves_by_year <- function(curves_in_year, growth, edges, by_bin, varies,
                           n_years) {
  # RTMB: lets `x[i, ] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  at_year <- function(year) {
    curves_at_age(curves_in_year(year), growth, year, edges, by_bin)
  }
  if (!varies) {
    return(lapply(at_year(1), function(curve) {
      n_ages <- length(curve[["at_age"]])
      in_every_year <- function(values) {
        RTMB::matrix(values, n_years, n_ages, byrow = TRUE)
      }
      list(
        at_age = in_every_year(curve[["at_age"]]),
        weight = in_every_year(curve[["weight"]]),
        key = curve[["key"]]
      )
    }))
  }
  by_year <- lapply(seq_len(n_years), at_year)
  lapply(stats::setNames(nm = names(by_year[[1]])), function(curve) {
    n_ages <- length(by_year[[1]][[curve]][["at_age"]])
    at_age <- matrix(0, n_years, n_ages)
    weight <- matrix(0, n_years, n_ages)
    for (year in seq_len(n_years)) {
      at_age[year, ] <- by_year[[year]][[curve]][["at_age"]]
      weight[year, ] <- by_year[[year]][[curve]][["weight"]]
    }
    list(
      at_age = at_age,
      weight = weight,
      key = if (!is.null(edges)) {
        lapply(by_year, function(values) values[[curve]][["key"]])
      }
    )
  })
}

#' Selectivity, retention, weight, and keys at age of a fleet that reads a
#' curve by length
#'
#' The categories that share a set of the fleet's curves by length share
#' their values, so each set is evaluated once. Retention is read at the
#' catch time, as F is, or at the primary survey read of a fleet with no
#' catch.
#'
#' @param fleet The fleet name.
#' @param fleet_data The fleet's data and settings (initialize_fleet()).
#' @param selectivity_sets,retention_sets The fleet's sets of Selectivity
#'   and Retention values (module_sets()). `retention_sets` is NULL with no
#'   retention.
#' @param growth_at_time The growth of each set at each event time
#'   (schedule_biology()). Growth has 1 set.
#' @param model_data The `model_data` element of initialize_fims().
#' @return A list of:
#'   * `selectivity` and `retention_at_age`, by category, at the catch time,
#'     or NULL for a curve read by age.
#'   * `selectivity_at_read`, by survey read and category.
#'   * `weight_at_time` and `key_at_time`, by time, part, and category, for
#'     the parts read by length. The parts are `selected`, and with
#'     retention `retained` and `discarded` at the catch time.
#'   * `curve_group`, the group of curves of each category.
#' @noRd
fleet_length_curves <- function(fleet, fleet_data, selectivity_sets,
                                retention_sets, growth_at_time, model_data) {
  n_years <- model_data[["n_years"]]
  schedule <- model_data[["schedule"]]
  module_types <- fleet_data[["module_types"]]
  has_retention <- !is.null(retention_sets)
  selectivity_by_length <- "selectivity" %in% fleet_data[["curves_by_length"]]
  retention_by_length <- "retention" %in% fleet_data[["curves_by_length"]]
  # The group of each category: its set of each curve read by length, and 0
  # for a curve read by age, which does not change its parts by length.
  n_categories <- length(selectivity_sets[["set"]])
  selectivity_set <- if (selectivity_by_length) {
    selectivity_sets[["set"]]
  } else {
    rep(0, n_categories)
  }
  retention_set <- if (retention_by_length) {
    retention_sets[["set"]]
  } else {
    rep(0, n_categories)
  }
  group_of <- paste(selectivity_set, retention_set)
  curve_group <- match(group_of, unique(group_of))
  first_of_group <- match(seq_len(max(curve_group)), curve_group)
  # The form values of a curve, without the asymptote and discard mortality
  # of retention.
  form_values <- function(values) {
    values[setdiff(names(values), retention_labels)]
  }
  selectivity_values <- function(group) {
    selectivity_sets[["values"]][[selectivity_set[first_of_group[group]]]]
  }
  retention_values <- function(group) {
    retention_sets[["values"]][[retention_set[first_of_group[group]]]]
  }
  curve_values <- c(
    if (selectivity_by_length) selectivity_sets[["values"]],
    if (retention_by_length) lapply(retention_sets[["values"]], form_values)
  )
  # A curve with more than 1 value of a label in a year has 1 value per
  # length bin (length_curve()).
  by_bin <- any(vapply(
    unlist(curve_values, recursive = FALSE), function(value) {
      (if (is.matrix(value)) ncol(value) else length(value)) > 1
    }, logical(1)
  ))
  edges <- if (utils::hasName(fleet_data, "derived_key_edges")) {
    fleet_data[["derived_key_edges"]]
  }
  # The parts of 1 group at 1 time: by year when its growth or curves vary
  # by year, else once for every year.
  parts_of_group <- function(group, time, with_retention) {
    growth <- growth_at_time[[time]][[1]]
    asymptote <- if (retention_by_length) {
      retention_values(group)[["asymptote"]]
    }
    varies <- is.matrix(growth[["mean_length_at_age"]]) ||
      length(asymptote) > 1 ||
      any(vapply(c(
        if (selectivity_by_length) selectivity_values(group),
        if (retention_by_length) form_values(retention_values(group))
      ), is.matrix, logical(1)))
    parts_in_year <- function(year) {
      selected <- if (selectivity_by_length) {
        length_curve(
          selectivity_forms, module_types[["selectivity"]],
          selectivity_values(group), year
        )
      }
      parts <- list(selected = selected)
      if (retention_by_length && with_retention) {
        form <- length_curve(
          selectivity_forms, module_types[["retention"]],
          form_values(retention_values(group)), year
        )
        asymptote_in_year <- per_year(asymptote, n_years)[year]
        # A fleet whose selectivity is by age selects every length of an
        # age alike, so its parts are the retention curve alone.
        of_selected <- function(fish_length, bin) {
          if (is.null(selected)) 1 else selected(fish_length, bin)
        }
        parts[["retained"]] <- function(fish_length, bin) {
          of_selected(fish_length, bin) * asymptote_in_year *
            form(fish_length, bin)
        }
        parts[["discarded"]] <- function(fish_length, bin) {
          of_selected(fish_length, bin) *
            (1 - asymptote_in_year * form(fish_length, bin))
        }
      }
      Filter(Negate(is.null), parts)
    }
    curves_by_year(parts_in_year, growth, edges, by_bin, varies, n_years)
  }
  # The times the fleet reads: its catch and each of its survey reads. F and
  # retention are read at the catch time, or at the primary read of a fleet
  # with no catch.
  reads <- schedule[["survey_reads"]]
  is_fleet <- reads[["fleet"]] == fleet
  fleet_reads <- reads[["read"]][is_fleet]
  catch_time <- catch_time_name(fleet)
  main_time <- if (utils::hasName(schedule[["event_times"]], catch_time)) {
    catch_time
  } else {
    fleet_reads[reads[["primary"]][is_fleet]]
  }
  times <- unique(c(main_time, fleet_reads))
  # Times with the same fractions read the same growth, so they share 1
  # evaluation, as in at_event_times().
  time_keys <- vapply(
    schedule[["event_times"]][times], paste, character(1),
    collapse = "/"
  )
  each_key <- unique(time_keys)
  by_key <- lapply(each_key, function(key) {
    lapply(
      seq_along(first_of_group), parts_of_group,
      time = times[match(key, time_keys)],
      with_retention = key == time_keys[[1]]
    )
  })
  at_time <- stats::setNames(by_key[match(time_keys, each_key)], times)
  # The values of each category of 1 part, from its group, or NULL for a
  # part not read by length.
  by_category <- function(time, part, name) {
    by_group <- at_time[[time]]
    if (!utils::hasName(by_group[[1]], part)) {
      return(NULL)
    }
    lapply(curve_group, function(group) by_group[[group]][[part]][[name]])
  }
  # Retention by age keeps the same share of every length of an age, so
  # the retained and discarded fish are the selected fish.
  part_values <- function(time, name) {
    parts <- if (has_retention && time == main_time) {
      c("selected", "retained", "discarded")
    } else {
      "selected"
    }
    values <- lapply(stats::setNames(nm = parts), function(part) {
      by_category(time, if (retention_by_length) part else "selected", name)
    })
    Filter(Negate(is.null), values)
  }
  selectivity <- by_category(main_time, "selected", "at_age")
  retention_at_age <- if (retention_by_length) {
    retained <- by_category(main_time, "retained", "at_age")
    # The share of the caught fish of an age that are kept, E[s r] / E[s].
    # An age the fleet does not catch has E[s] of 0, so 1e-300 keeps its
    # retention at 0, not 0 / 0.
    if (selectivity_by_length) {
      Map(function(kept, caught) {
        kept / (caught + 1e-300)
      }, retained, selectivity)
    } else {
      retained
    }
  }
  each_time <- stats::setNames(nm = times)
  list(
    selectivity = selectivity,
    retention_at_age = retention_at_age,
    selectivity_at_read = if (selectivity_by_length) {
      lapply(stats::setNames(nm = fleet_reads), by_category,
        part = "selected", name = "at_age"
      )
    } else {
      list()
    },
    weight_at_time = lapply(each_time, part_values, name = "weight"),
    key_at_time = if (!is.null(edges)) {
      lapply(each_time, part_values, name = "key")
    } else {
      list()
    },
    curve_group = curve_group
  )
}

#' The age-to-length key of the fish of some categories
#'
#' With 1 group of curves, every category has the same key. With more, the
#' key of their pooled fish weights each category's key by its numbers of
#' those fish, such as its catch or index numbers at age, C_c:
#'   K[y][a, l] = sum over c of C_c[y, a] K_c[a, l] / sum over c of C_c[y, a].
#'
#' @param keys The key of each category, 1 or 1 per model year.
#' @param numbers_by_category The numbers at age of the fish of each
#'   category that the key is for, such as its catch, [year, age] matrices.
#'   They are read only with more than 1 group.
#' @param groups The group of curves of each category (fleet_length_curves()).
#' @param n_years The number of model years.
#' @return A key, or a list with 1 key per model year.
#' @noRd
pooled_length_key <- function(keys, numbers_by_category, groups, n_years) {
  if (length(unique(groups)) == 1) {
    return(keys[[1]])
  }
  total <- Reduce(`+`, numbers_by_category)
  lapply(seq_len(n_years), function(year) {
    in_year <- Map(function(key, numbers) {
      year_key <- if (is.matrix(key)) key else key[[year]]
      # 1 value per age, which multiplies each row of the [age, bin] key.
      numbers[year, ] * year_key
    }, keys, numbers_by_category)
    Reduce(`+`, in_year) / (total[year, ] + 1e-300)
  })
}

#' The mean at age of an input by population length bin, in every year
#'
#' An input such as fecundity at length gives each population length bin 1
#' value, so the fish of a bin have its value. Its mean at age is
#'   E[v(L) | a] = sum over bins b of v_b P_b(a),
#' where P_b(a) is the normal length at age integrated over bin b
#' (bin_probabilities()). The first bin holds all shorter fish and the last
#' all longer fish, as in the age-to-length keys. This is exact for values
#' that step at the bin edges. Gauss-Hermite nodes would read the step at
#' lengths that move with growth, so the mean would jump as a node crossed an
#' edge, with no derivative in growth between the jumps.
#'
#' @param values A [year, bin] matrix: the model years and the year after the
#'   last, by population length bin.
#' @param growth The growth at the time the input is read, with
#'   `mean_length_at_age` and `sd_length_at_age`: vectors by age, or [year,
#'   age] matrices.
#' @param lower_edges The lower edges of the population length bins.
#' @return A [year, age] matrix with the rows of `values`.
#' @noRd
mean_at_age_of_bins <- function(values, growth, lower_edges) {
  # RTMB: lets `x[i, ] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  edges <- edges_from_lower_edges(lower_edges, "population")
  mean_length <- growth[["mean_length_at_age"]]
  sd_length <- growth[["sd_length_at_age"]]
  # Growth by year has the rows of `values` (check_growth_output()).
  in_row <- function(value, row) {
    if (is.matrix(value)) value[row, ] else value
  }
  # An SD of 0 would put the fish of an age at 1 length, where pnorm() has no
  # derivative, as in length_distribution().
  probability_in <- function(row) {
    bin_probabilities(
      in_row(mean_length, row), ad_max(in_row(sd_length, row), 1e-8), edges
    )
  }
  # Growth that does not change by year gives 1 set of probabilities.
  varies <- is.matrix(mean_length) || is.matrix(sd_length)
  probability <- if (!varies) probability_in(1)
  n_ages <- length(in_row(mean_length, 1))
  at_age <- matrix(0, nrow(values), n_ages)
  for (row in seq_len(nrow(values))) {
    if (varies) {
      probability <- probability_in(row)
    }
    at_age[row, ] <- RTMB::rowSums(
      probability *
        RTMB::matrix(values[row, ], n_ages, ncol(values), byrow = TRUE)
    )
  }
  at_age
}

#' The weight at age of the mature fish, with maturity by population length
#' bin, in every year
#'
#' The mature fish of an age are its longer fish, so their mean weight,
#' E[m W] / E[m], is above the mean weight of the age. It is the weight of
#' the fish a curve with 1 value per length bin picks, as for a part of a
#' fleet's catch (curves_at_age()).
#'
#' @param maturity A [year, bin] matrix of the proportion mature in each
#'   population length bin: the model years and the year after the last.
#' @inheritParams mean_at_age_of_bins
#' @return A [year, age] matrix with the rows of `maturity`.
#' @noRd
mature_weight_at_age <- function(maturity, growth, lower_edges) {
  edges <- edges_from_lower_edges(lower_edges, "population")
  mature_in_year <- function(year) {
    list(mature = function(lengths, bin) maturity[year, bin])
  }
  # Maturity is data, so comparing its rows does not branch on an AD value.
  varies <- is.matrix(growth[["mean_length_at_age"]]) ||
    is.matrix(growth[["sd_length_at_age"]]) || nrow(unique(maturity)) > 1
  curves_by_year(
    mature_in_year, growth, edges,
    by_bin = TRUE, varies = varies, n_years = nrow(maturity)
  )[["mature"]][["weight"]]
}
