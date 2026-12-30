# Densities: priors, processes and data, by name
#
# initialize_fims() builds the densities in 2 steps:
# 1. initialize_densities() writes 1 spec per prior and process from the
#    parameter tibble, and data_density_specs() 1 per data set. A spec names
#    what the density scores (`target`), its expected values (`expected`)
#    and its own parameters (`hyperparameters`). A character value is a name
#    and a number is a constant. A multivariate normal prior names several
#    targets, with the positions of each in `target_positions` and 1
#    `jacobian` per target.
# 2. resolve_densities() looks up each name at setup, in the table from
#    density_name_table(): a parameter, a population quantity, a fleet
#    prediction or a data set, and the positions each density reads. So
#    fims_model() only reads values by name, at those positions
#    (density_inputs() in R/core_model.R). Each density is linked to its values
#    once, when the model is set up.
#
# Densities are in the order of nll_components: priors, processes, then data
# sets.

#' 1 density spec per parameter with a prior or a process
#'
#' Priors come first, as they are first in nll_components.
#'
#' @param parameter_table The `parameter_table` from initialize_parameters().
#' @param axes The axes of the partition.
#' @param model_data The model data, for the model type, years and ages that
#'   a penalty on a model quantity reads (quantity_prior_density()), and the
#'   categories that a multivariate normal prior reads
#'   (multivariate_prior_densities()), or NULL for a model with no penalty.
#'   Without a schedule, as in the catch-at-age model, or with NULL, the
#'   model has 1 category.
#' @return A list of density specs, each with its type, nll_components label,
#'   family, target, positions, number of values it scores, expected values
#'   and hyperparameters, by flat name.
#' @noRd
initialize_densities <- function(parameter_table, axes = character(0),
                                 model_data = NULL) {
  c(
    prior_densities(parameter_table, model_data),
    process_densities(parameter_table, axes)
  )
}

#' 1 density spec per prior
#'
#' A prior is its rows with distribution_type "prior" and the target's name
#' in the model in `target_label`: its working label, such as log_M, for a
#' prior on the scale the model estimates it, or its natural label, such as
#' M, for a prior on the natural value. A prior on a natural value has a
#' `jacobian`, the transformation and bounds of its target, which the model
#' adds for MCMC (model_likelihood()). The row labeled expected_mean is the
#' mean, and a mean on the natural scale is inside the bounds
#' (check_prior_mean()).
#' Each other row is a parameter of the density, by its label, such as
#' log_sd. add_priors() writes expected_mean and log_sd. The density is named
#' in the `distribution` column (prior_family()). The target's own
#' rows are not changed, so a prior can be put on any parameter, including a
#' process's own sd. A prior on a constant value is still scored, so a
#' likelihood profile, which holds the profiled parameter constant, includes
#' the prior in its objective. A process leaves constant values out instead,
#' because a constant is not a process value (process_densities()). A
#' penalty on a model quantity, such as spawning_biomass, scores it in the
#' years of its rows (quantity_prior_density()).
#' A multivariate normal prior on several targets is read from its own rows
#' (multivariate_prior_densities()) and comes after the other priors.
#' @inheritParams initialize_densities
#' @noRd
prior_densities <- function(parameter_table, model_data = NULL) {
  prior_rows <- dplyr::filter(
    parameter_table,
    .data[["distribution_type"]] %in% "prior",
    !is.na(.data[["target_label"]]),
    !tolower(.data[["distribution"]]) %in% "dmvnorm",
    .data[["label"]] != "cholesky_correlation"
  )
  groups <- dplyr::distinct(
    prior_rows, .data[["module_name"]], .data[["fleet"]], .data[["target_label"]]
  )
  densities <- lapply(seq_len(nrow(groups)), function(group) {
    module_name <- groups[["module_name"]][group]
    fleet <- groups[["fleet"]][group]
    target_label <- groups[["target_label"]][group]
    rows <- dplyr::filter(
      prior_rows,
      .data[["module_name"]] == .env[["module_name"]],
      .data[["fleet"]] %in% .env[["fleet"]],
      .data[["target_label"]] == .env[["target_label"]]
    )
    if (module_name == "Population" && target_label %in% prior_quantities &&
      !is.null(model_data)) {
      return(quantity_prior_density(rows, target_label, model_data))
    }
    target <- if (is.na(fleet)) {
      paste(module_name, target_label, sep = ".")
    } else {
      paste(module_name, fleet, target_label, sep = ".")
    }
    is_natural <- !target %in% parameter_table[["name"]]
    target_rows <- dplyr::filter(
      parameter_table,
      .data[["name"]] == target | .data[["natural_name"]] == target
    )
    if (nrow(target_rows) == 0) {
      cli::cli_abort(c(
        "x" = "The prior on {.val {target}} has no target in the model.",
        "i" = "A prior's {.var target_label} names a parameter of the same
        module and fleet. {.fn add_priors} writes priors and checks the name.",
        "i" = "Find the prior rows with {.code dplyr::filter(parameters,
        distribution_type == \"prior\")}."
      ))
    }
    # Values that share 1 estimate (time blocks, a process mean) are scored
    # once, and each constant value is scored too. Positions are in the
    # parameter's own order (by column).
    shared_key <- dplyr::if_else(
      target_rows[["estimation_type"]] == "constant",
      paste0("row_", seq_len(nrow(target_rows))),
      paste(target_rows[["rtmb_name"]], target_rows[["rtmb_level"]])
    )
    positions <- value_position(target_rows, shape_parameter(target_rows))
    name_of <- function(label) rows[["name"]][rows[["label"]] == label][1]
    check_density_parameter_rows(rows, target_rows, target)
    family <- prior_family(rows, target)
    hyperparameter_labels <- setdiff(unique(rows[["label"]]), "expected_mean")
    expected <- name_of("expected_mean")
    hyperparameters <- lapply(
      stats::setNames(hyperparameter_labels, hyperparameter_labels),
      name_of
    )
    # A mean or density parameter, such as an sd, with 1 row per target value
    # is read at the target's positions, so each target value is scored with
    # its own mean and sd. Its rows match the target's by year and age
    # (check_density_parameter_rows()).
    has_target_rows <- function(name) {
      sum(rows[["name"]] %in% name) == nrow(target_rows)
    }
    spec <- list(
      distribution_type = "prior",
      nll_label = target,
      family = family,
      target = target,
      positions = positions[!duplicated(shared_key)],
      n_values = sum(!duplicated(shared_key)),
      expected = expected,
      hyperparameters = hyperparameters,
      by_value = names(Filter(
        has_target_rows, c(list(expected = expected), hyperparameters)
      )),
      fleet = NA_character_
    )
    if (is_natural) {
      spec[["jacobian"]] <- prior_jacobian(parameter_table, target)
      # The meanlog of dlnorm is on the log scale, so only a mean argument is
      # on the scale of the natural value.
      if (density_functions[[family]][["formula"]][["expected"]] == "mean") {
        check_prior_mean(
          rows[["value"]][rows[["label"]] == "expected_mean"],
          spec[["jacobian"]], target
        )
      }
      target_rows[["value"]] <- target_rows[["original_value"]]
    }
    # The prior's rows must be its density's parameters, such as log_sd,
    # before the density can check the target's values with them.
    check_density_arguments(spec)
    check_prior_values(rows, target_rows, target, family)
    spec
  })
  # The catch-at-age model has no schedule, and 1 category with no axes.
  categories <- if (utils::hasName(model_data, "schedule")) {
    model_data[["schedule"]][["categories"]]
  } else {
    tibble::tibble(.rows = 1)
  }
  multivariate <- multivariate_prior_densities(parameter_table, categories)
  # A parameter with 2 priors would be scored twice. add_priors() stops on
  # it, but rows written by hand can repeat a target.
  check_one_prior(
    as.character(unlist(lapply(densities, `[[`, "target"))),
    as.character(unlist(lapply(multivariate, `[[`, "target"))),
    parameter_table
  )
  c(densities, multivariate)
}

#' 1 density spec per multivariate normal prior
#'
#' add_priors() with `cbind()` writes an expected_mean and a log_sd row for
#' each target, with the distribution "Dmvnorm", and 1 cholesky_correlation
#' row per pair of targets (add_multivariate_prior()). A pair's
#' `target_label` names its 2 targets by flat name, such as
#' "NaturalMortality.log_M:Growth.log_growth_coefficient". The targets of a
#' set of pairs are 1 prior, and each target is paired with every other
#' target. Its density is dmvnorm, with the targets, means, sds and
#' correlation free values in the order correlation_order() gives. The
#' values each category reads, 1 of each target, are 1 draw
#' (multivariate_prior_draws()).
#'
#' @param parameter_table The `parameter_table` from initialize_parameters().
#' @param categories The category table of the model's schedule, or 1
#'   category with no axes.
#' @return A list of density specs, 1 per multivariate normal prior.
#' @noRd
multivariate_prior_densities <- function(parameter_table, categories) {
  prior_rows <- dplyr::filter(
    parameter_table,
    .data[["distribution_type"]] %in% "prior",
    !is.na(.data[["target_label"]])
  )
  is_correlation <- prior_rows[["label"]] == "cholesky_correlation"
  correlation_rows <- prior_rows[is_correlation, ]
  target_rows <- dplyr::filter(
    prior_rows[!is_correlation, ],
    tolower(.data[["distribution"]]) %in% "dmvnorm"
  )
  # The flat name of each row's target, as a pair names it.
  row_target <- flat_name(target_rows, target_rows[["target_label"]])
  pairs <- strsplit(correlation_rows[["target_label"]], ":", fixed = TRUE)
  unpaired <- setdiff(row_target, unlist(pairs))
  if (length(unpaired) > 0) {
    cli::cli_abort(c(
      "x" = "The multivariate normal prior rows of {.val {unpaired}} have no
      {.val cholesky_correlation} row.",
      "i" = "A {.val Dmvnorm} prior is on 2 or more targets, with 1
      correlation row per pair. {.fn add_priors} writes them from
      {.code cbind()}.",
      "i" = "Find the prior rows with {.code dplyr::filter(parameters,
      distribution_type == \"prior\")}."
    ))
  }
  # Each target is paired with every other target of its prior. So the
  # targets paired with the first target of an unread pair, and every pair
  # among them, are 1 prior.
  densities <- list()
  is_read <- rep(FALSE, length(pairs))
  while (!all(is_read)) {
    first_target <- pairs[[which(!is_read)[1]]][1]
    prior_targets <- unique(unlist(Filter(
      function(pair) first_target %in% pair, pairs
    )))
    is_in_prior <- !is_read & vapply(
      pairs, function(pair) any(pair %in% prior_targets), logical(1)
    )
    is_read <- is_read | is_in_prior
    densities[[length(densities) + 1]] <- multivariate_prior_density(
      parameter_table, correlation_rows[is_in_prior, ],
      target_rows, row_target, categories
    )
  }
  densities
}

#' The density spec of 1 multivariate normal prior
#'
#' @param parameter_table The parameter table from initialize_parameters().
#' @param rows The prior's cholesky_correlation rows.
#' @param target_rows The expected_mean and log_sd rows of every
#'   multivariate normal prior.
#' @param row_target The flat name of the target of each of `target_rows`.
#' @inheritParams multivariate_prior_densities
#' @noRd
multivariate_prior_density <- function(parameter_table, rows, target_rows,
                                       row_target, categories) {
  pair_order <- correlation_order(rows[["target_label"]])
  targets <- pair_order[["targets"]]
  find_rows <- "Find the prior rows with {.code dplyr::filter(parameters,
    distribution_type == \"prior\")}."
  if (!pair_order[["is_complete"]]) {
    cli::cli_abort(c(
      "x" = "The {.val cholesky_correlation} rows of the multivariate normal
      prior on {.val {targets}} name the pairs
      {.val {rows[['target_label']]}}.",
      "i" = "A multivariate normal prior on n targets needs 1 row per pair of
      targets, n (n - 1) / 2 rows, and each target is in 1 prior.
      {.fn add_priors} writes them from {.code cbind()}.",
      "i" = find_rows
    ))
  }
  own_row <- function(target, label) {
    name <- target_rows[["name"]][
      row_target == target & target_rows[["label"]] == label
    ]
    if (length(name) != 1) {
      cli::cli_abort(c(
        "x" = "The multivariate normal prior on {.val {target}} has
        {length(name)} {.val {label}} rows.",
        "i" = "Each target needs 1 {.val expected_mean} and 1 {.val log_sd}
        row with the distribution {.val Dmvnorm}.",
        "i" = find_rows
      ))
    }
    name
  }
  # The value of each target that each category reads.
  values_read <- lapply(targets, function(target) {
    values <- dplyr::filter(
      parameter_table,
      .data[["name"]] == target | .data[["natural_name"]] == target
    )
    rows_read <- category_rows(values, categories, value_keys(values))[["rows"]]
    if (any(lengths(rows_read) != 1)) {
      cli::cli_abort(c(
        "x" = "The multivariate normal prior on {.val {targets}} scores
        {.val {target}}, which has {max(lengths(rows_read))} values in a
        category.",
        "i" = "Each category reads 1 value of each target, so a target with
        values by year or age cannot be in a multivariate normal prior.",
        "i" = find_rows
      ))
    }
    row <- unlist(rows_read)
    # Values that share 1 estimate, through NA on an axis or map_group, are
    # 1 value. Each constant row is a value of its own, as in
    # prior_densities().
    key <- dplyr::if_else(
      values[["estimation_type"]] == "constant",
      paste0("row_", seq_len(nrow(values))),
      paste(values[["rtmb_name"]], values[["rtmb_level"]])
    )[row]
    position <- value_position(values, shape_parameter(values))[row]
    # NULL for a target on the scale the model estimates it.
    jacobian <- if (!target %in% parameter_table[["name"]]) {
      prior_jacobian(parameter_table, target)
    }
    if (!is.null(jacobian)) {
      check_prior_mean(
        target_rows[["value"]][
          row_target == target & target_rows[["label"]] == "expected_mean"
        ],
        jacobian, target
      )
    }
    list(
      positions = position[!duplicated(key)],
      index = match(key, unique(key)),
      jacobian = jacobian
    )
  })
  draws <- multivariate_prior_draws(
    do.call(cbind, lapply(values_read, `[[`, "index")), targets
  )
  spec <- list(
    distribution_type = "prior",
    nll_label = paste(targets, collapse = ":"),
    family = "dmvnorm",
    target = targets,
    positions = NULL,
    # Each target is read at its own positions, and its 1 mean once for each
    # of them (resolve_densities()).
    target_positions = lapply(values_read, `[[`, "positions"),
    expected = vapply(targets, own_row, character(1), "expected_mean",
      USE.NAMES = FALSE
    ),
    hyperparameters = list(
      log_sd = vapply(
        targets, own_row, character(1), "log_sd",
        USE.NAMES = FALSE
      ),
      cholesky_correlation = rows[["name"]][
        match(pair_order[["pairs"]], rows[["target_label"]])
      ],
      draws = draws[["draws"]],
      given = draws[["given"]]
    ),
    fleet = NA_character_
  )
  jacobian <- lapply(values_read, `[[`, "jacobian")
  if (!all(vapply(jacobian, is.null, logical(1)))) {
    spec[["jacobian"]] <- jacobian
  }
  check_density_arguments(spec)
  spec
}

#' The draws of a multivariate normal prior, 1 per set of values a
#' category reads
#'
#' Categories that read the same value of every target are 1 draw. A value
#' that several draws share, such as 1 k for both sexes when M differs by
#' sex, is scored once, so the number of categories does not change how much
#' the prior says about it.
#'
#' The targets are taken from the one with the fewest values to the one with
#' the most, and the values of each draw are scored given the values it
#' shares with draws of fewer values: the log density of all of them less
#' the log density of those it is given. With M by sex and 1 k, the prior is
#' log MVN(M_female, k) + log MVN(M_male, k) - log N(k): k once, and each M
#' given k. With no shared values, each draw is scored whole.
#'
#' This needs the values to nest: each value of a target goes with 1 value
#' of every target with as many values or fewer. M by sex and q by area do
#' not nest, as each M goes with both values of q.
#'
#' @param value_index A matrix with 1 row per category and 1 column per
#'   target: which of the target's values the category reads, numbered from
#'   1 in order of first use.
#' @param targets The targets' flat names, for the error message.
#' @return A list of 2 matrices with 1 row per scored draw and 1 column per
#'   target: `draws`, the position of the draw's value of each target among
#'   the targets' values joined target by target, or 0 for a target it
#'   leaves out, and `given`, the same positions for the values it is given
#'   and 0 elsewhere.
#' @noRd
multivariate_prior_draws <- function(value_index, targets) {
  value_index <- unique(value_index)
  # Values are numbered from 1, so the largest is the number of values.
  n_values <- vapply(seq_along(targets), function(target) {
    max(value_index[, target])
  }, numeric(1))
  for (target in seq_along(targets)) {
    for (other in seq_along(targets)) {
      if (target == other || n_values[other] > n_values[target]) {
        next
      }
      partners <- tapply(
        value_index[, other], value_index[, target], dplyr::n_distinct
      )
      if (any(partners > 1)) {
        cli::cli_abort(c(
          "x" = "The values of {.val {targets[target]}} and
          {.val {targets[other]}} do not nest across the categories of the
          multivariate normal prior on {.val {targets}}.",
          "i" = "Each value of a target must go with 1 value of every target
          with as many values or fewer. M by sex and 1 k nest, but M by sex
          and q by area do not.",
          "i" = "Give the targets values by the same axes and
          {.var map_group}, or use 1 prior per target."
        ))
      }
    }
  }
  first_position <- cumsum(c(0, n_values[-length(n_values)]))
  position <- value_index + rep(first_position, each = nrow(value_index))
  steps <- sort(unique(n_values))
  step_rows <- lapply(seq_along(steps), function(step) {
    is_in_draw <- n_values <= steps[step]
    # Each step is given the values of every step before it.
    is_given <- if (step == 1) {
      rep(FALSE, length(targets))
    } else {
      n_values <= steps[step - 1]
    }
    step_draws <- unique(position[, is_in_draw, drop = FALSE])
    draws <- matrix(0L, nrow(step_draws), length(targets))
    draws[, is_in_draw] <- step_draws
    list(draws = draws, given = draws * rep(is_given, each = nrow(draws)))
  })
  list(
    draws = do.call(rbind, lapply(step_rows, `[[`, "draws")),
    given = do.call(rbind, lapply(step_rows, `[[`, "given"))
  )
}

#' Stop when a parameter has more than 1 prior
#'
#' @param targets,multivariate_targets The flat names the priors on 1
#'   target and the multivariate normal priors score.
#' @param parameter_table The parameter table from initialize_parameters().
#' @noRd
check_one_prior <- function(targets, multivariate_targets, parameter_table) {
  # A natural name, such as NaturalMortality.M, is the parameter of its
  # working name, NaturalMortality.log_M.
  parameter_of <- function(names) {
    natural <- match(names, parameter_table[["natural_name"]])
    dplyr::if_else(
      is.na(natural), names, parameter_table[["name"]][natural]
    )
  }
  multivariate_parameters <- parameter_of(multivariate_targets)
  repeated <- multivariate_targets[
    duplicated(multivariate_parameters) |
      multivariate_parameters %in% parameter_of(targets)
  ]
  if (length(repeated) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {repeated}} {?has/have} more than 1 prior.",
      "i" = "A parameter can have 1 prior, on 1 target or with others in
      {.code cbind()}.",
      "i" = "Find the prior rows with {.code dplyr::filter(parameters,
      distribution_type == \"prior\")}."
    ))
  }
  invisible(TRUE)
}

#' The Jacobian of a prior on a natural value
#'
#' The transformation and bounds of the target's natural value. The bound of
#' a growth length is the other length, by its natural name.
#'
#' @param parameter_table The parameter table from initialize_parameters().
#' @param target The target's natural name, such as "NaturalMortality.M".
#' @return The `transformation`, `lower` and `upper` of the target, for
#'   log_jacobian().
#' @noRd
prior_jacobian <- function(parameter_table, target) {
  natural_spec <- natural_parameter_specs(parameter_table)[[target]]
  # Without it, fit_fims(jacobian = TRUE) would add no Jacobian.
  if (is.null(natural_spec)) {
    cli::cli_abort(c(
      "x" = "The prior on {.val {target}} has no natural value to score.",
      "i" = "Write the prior on the scale the model estimates its target
      on, such as {.code log(q) ~ ...}."
    ))
  }
  natural_spec[c("transformation", "lower", "upper")]
}

#' Stop on the mean of a prior on a natural value outside its bounds
#'
#' A prior on M takes its mean on the scale of M, so a mean of log(0.2) is
#' below the lower bound of 0, and the prior pulls M to 0. A mean on a bound
#' is kept, as a prior can pull a value toward its bound. A bound that is a
#' growth length is a value of the model, so it is not checked here.
#'
#' @param mean The prior's mean, 1 value or 1 per target value.
#' @param jacobian The target's `transformation`, `lower` and `upper`, from
#'   prior_jacobian().
#' @param target The target's natural name, such as "NaturalMortality.M".
#' @noRd
check_prior_mean <- function(mean, jacobian, target) {
  lower <- if (is.numeric(jacobian[["lower"]])) jacobian[["lower"]] else -Inf
  upper <- if (is.numeric(jacobian[["upper"]])) jacobian[["upper"]] else Inf
  outside <- mean[mean < lower | mean > upper]
  if (length(outside) == 0) {
    return(invisible(TRUE))
  }
  label <- sub("^.*\\.", "", target)
  transformation <- jacobian[["transformation"]]
  bounds <- if (is.finite(lower) && is.finite(upper)) {
    cli::format_inline("from {.val {lower}} to {.val {upper}}")
  } else if (is.finite(lower)) {
    cli::format_inline("at least {.val {lower}}")
  } else {
    cli::format_inline("at most {.val {upper}}")
  }
  cli::cli_abort(c(
    "x" = "The prior on {.val {target}} has the mean
    {.val {signif(outside, 3)}}, but {.code {label}} is {bounds}.",
    "i" = "A prior on {.code {label}} takes its mean on the scale of
    {.code {label}}.",
    "i" = "For a mean on the scale the model estimates {.code {label}} on,
    name the target {.code {transformation}({label})} in the formula of
    {.fn add_priors}.",
    "i" = "Find the prior rows with {.code dplyr::filter(parameters,
    distribution_type == \"prior\")}."
  ))
}

#' The density of a prior, from its `distribution` column
#'
#' The column names a density with a `formula` (data_families()), matched
#' without case, so "Dnorm" is dnorm. A prior with no distribution is
#' normal.
#'
#' @param rows The prior's own rows.
#' @param target The target's flat name.
#' @noRd
prior_family <- function(rows, target) {
  distribution <- unique(tolower(stats::na.omit(rows[["distribution"]])))
  if (length(distribution) == 0) {
    return("dnorm")
  }
  families <- names(data_families())
  if (length(distribution) > 1 || !distribution %in% families) {
    cli::cli_abort(c(
      "x" = "The prior on {.val {target}} has the distribution
      {.val {unique(stats::na.omit(rows[['distribution']]))}}, which is not
      a FIMS density.",
      "i" = "Use 1 of {.val {families}}. Case is ignored, so {.val Dnorm} is
      {.val dnorm}.",
      "i" = "Check the prior rows with {.code dplyr::filter(parameters,
      distribution_type == \"prior\")}."
    ))
  }
  distribution
}

#' The density spec of a penalty on a model quantity
#'
#' The quantity, such as spawning_biomass, has no parameter rows, so the
#' penalty's expected_mean rows say which values it scores: 1 per row, at its
#' `timing` and, for a quantity by year and age, its `age`. A quantity has 1
#' row per model year and 1 more for the year after the last, so the value at
#' year index y and age index a is at position y + (a - 1) * (n_years + 1),
#' by column, as density_inputs() reads it. The penalty's mean and sd are read
#' whole, so the positions follow the order of the mean's values. The
#' quantity is the population total over every category, so the rows have no
#' axis level or fleet.
#'
#' @param rows The penalty's own rows, from the parameter table.
#' @param quantity The quantity's name.
#' @inheritParams initialize_densities
#' @noRd
quantity_prior_density <- function(rows, quantity, model_data) {
  name <- paste("Population", quantity, sep = ".")
  model_type <- model_data[["model_type"]]
  find_rows <- "Find the penalty's rows with {.code dplyr::filter(parameters,
    target_label == \"{quantity}\")}."
  if (!quantity %in% model_quantities[[model_type]][["population"]]) {
    cli::cli_abort(c(
      "x" = "The penalty on {.val {quantity}} names a quantity the
      {.val {model_type}} model does not make.",
      "i" = "Its population quantities are
      {.val {intersect(prior_quantities,
      model_quantities[[model_type]][['population']])}}.",
      "i" = find_rows
    ))
  }
  # A row with a fleet or an axis level, such as sex, would still score the
  # total over every category.
  level_columns <- Filter(
    function(column) any(!is.na(rows[[column]])),
    c("fleet", setdiff(names(rows), partition_reserved_names))
  )
  if (length(level_columns) > 0) {
    cli::cli_abort(c(
      "x" = "The penalty on {.val {quantity}} has rows with a level in
      {.var {level_columns}}.",
      "i" = "A penalty reads the population total over every fleet and
      category, so its rows need {.code NA} in {.var {level_columns}}.",
      "i" = find_rows
    ))
  }
  mean_rows <- dplyr::filter(rows, .data[["label"]] == "expected_mean")
  check_density_parameter_rows(rows, mean_rows, name)
  # Every quantity a penalty reads, such as biomass, numbers at age or
  # depletion, is positive by construction, so a lognormal density can score
  # it. Its values are not known before the fit, so check_prior_values() has
  # nothing to check.
  family <- prior_family(rows, name)
  years <- model_data[["start_year"]] + seq_len(model_data[["n_years"]]) - 1
  ages <- model_data[["ages"]]
  is_by_age <- quantity %in% population_quantities_by_year_age
  year_index <- match(mean_rows[["timing"]], years)
  age_index <- if (is_by_age) {
    match(mean_rows[["age"]], ages)
  } else {
    dplyr::if_else(is.na(mean_rows[["age"]]), 1L, NA_integer_)
  }
  is_outside <- is.na(year_index) | is.na(age_index)
  if (any(is_outside)) {
    outside <- mean_rows[is_outside, ]
    cells <- dplyr::if_else(
      is.na(outside[["age"]]), paste("year", outside[["timing"]]),
      paste("year", outside[["timing"]], "at age", outside[["age"]])
    )
    at_ages <- if (is_by_age) {
      cli::format_inline(" at the model ages {year_ranges(ages)}")
    } else {
      ", with no age"
    }
    cli::cli_abort(c(
      "x" = "The penalty on {.val {quantity}} has {cli::qty(length(cells))}
      row{?s} for {.val {cells}}, which the model does not have.",
      "i" = "A penalty scores a model quantity in the model years
      {year_ranges(years)}{at_ages}, given in {.var timing}.",
      "i" = find_rows
    ))
  }
  position <- year_index + (age_index - 1) * (model_data[["n_years"]] + 1)
  positions <- integer(length(position))
  positions[value_position(mean_rows, shape_parameter(mean_rows))] <- position
  hyperparameter_labels <- setdiff(unique(rows[["label"]]), "expected_mean")
  spec <- list(
    distribution_type = "prior",
    nll_label = name,
    family = family,
    target = quantity,
    positions = positions,
    expected = mean_rows[["name"]][1],
    hyperparameters = lapply(
      stats::setNames(hyperparameter_labels, hyperparameter_labels),
      function(label) rows[["name"]][rows[["label"]] == label][1]
    ),
    by_value = character(0),
    fleet = NA_character_
  )
  check_density_arguments(spec)
  spec
}

#' 1 density spec per process
#'
#' Target rows have `distribution_type` "process". Their hyperparameters are
#' rows labeled expected_mean, log_sd and logit_rho (logit_rho_age and
#' logit_rho_year for an AR1 process across ages) with the target's label
#' in `target_label`. The recruitment process rows from
#' setup_default_parameters() have no target_label: their log_sd belongs to
#' log_devs or log_r. The cohort deviations of Equilibrium initial numbers
#' (log_cohort_devs) with no process of their own are joined to the
#' recruitment process (join_cohort_deviations()).
#'
#' An iid process is normal, each value on its own (the dnorm density). An
#' AR1 process or random walk is the density its `re_structure` names. An
#' AR1 process across ages, by itself or with years linked too, scores the
#' [year, age] matrix of the target, so every value must be estimated. The
#' mean of the density is the expected_mean parameter if there is one.
#' Otherwise it is the population quantity the label's `process_mean` names,
#' such as log_expected_recruitment for log_r, or 0 (log_devs, other
#' deviations, random walks). See "Module declarations" in R/module_registry.R.
#'
#' A process whose random effects are shared across rows (add_process())
#' scores its `deviation` rows, with mean 0. Its expected_mean rows are not
#' the mean of the density but part of the target's values
#' (derive_parameters()).
#'
#' Constant values of the target are left out of the density, whatever their
#' `distribution_type`. A constant is a value held fixed, such as
#' `AgeSpecific` selectivity at its oldest age or Fmort at exp(-200) in a year
#' with no catch. It is neither data nor a process value, so it is not scored,
#' and the density is that of the process seen only at the estimated values.
#' `positions` then index the estimated values. A density with `steps` in
#' its entry of density_functions (an AR1 process or random walk) steps
#' across the constant ones (process_steps()). Positions are left out when
#' every value is estimated, and steps when every step is 1.
#'
#' Targets whose iid processes are correlated have cholesky_correlation rows,
#' 1 per pair of targets, with the pair's labels in `target_label`, such as
#' "inflection_point:slope". Their processes are then 1 density, dmvnorm,
#' that scores the targets together (correlated_processes()).
#' @param parameter_table The parameter table from initialize_parameters().
#' @param axes The axes of the partition.
#' @noRd
process_densities <- function(parameter_table, axes = character(0)) {
  hyperparameter_labels <- c(
    "expected_mean", "log_sd", "logit_rho", "logit_rho_age", "logit_rho_year",
    "cholesky_correlation"
  )
  is_process <- parameter_table[["distribution_type"]] %in% "process"
  targets <- dplyr::filter(
    parameter_table,
    is_process & !.data[["label"]] %in% hyperparameter_labels
  )
  densities <- list()
  cohort_target <- NULL
  owner <- parameter_owner(parameter_table)
  for (target in unique(targets[["name"]])) {
    rows <- dplyr::filter(targets, .data[["name"]] == target)
    is_deviation <- rows[["label"]][1] == "deviation"
    label <- if (is_deviation) rows[["target_label"]][1] else rows[["label"]][1]
    target_owner <- parameter_owner(rows)[1]
    # Every row of the target, whatever its distribution_type, so every
    # constant value is left out.
    target_rows <- dplyr::filter(parameter_table, .data[["name"]] == target)
    distribution <- unique(stats::na.omit(rows[["distribution"]]))
    if (length(distribution) > 0 && !distribution %in% "Dnorm") {
      cli::cli_abort(c(
        "x" = "The process on {.val {target}} is {.val {distribution}}.",
        "i" = "Only {.val Dnorm} processes are implemented.",
        "i" = "Check the {.var distribution} column with
        {.code dplyr::filter(parameters, distribution_type == \"process\")}."
      ))
    }
    process_structure <- unique(stats::na.omit(rows[["re_structure"]]))
    if (length(process_structure) == 0) {
      process_structure <- "iid"
    }
    # A density with a formula, such as dlnorm, scores data and priors, not
    # processes. An iid process is normal. dmvnorm scores several targets
    # together, chosen by their correlation rows, not by re_structure.
    process_structures <- c("iid", setdiff(names(Filter(
      function(entry) is.null(entry[["formula"]]), density_functions
    )), "dmvnorm"))
    if (length(process_structure) > 1 ||
      !process_structure %in% process_structures) {
      cli::cli_abort(c(
        "x" = "The process on {.val {target}} has the {.var re_structure}
        {.val {process_structure}}, which is not a FIMS process structure.",
        "i" = "Use 1 of {.val {process_structures}}.",
        "i" = "Check the {.var re_structure} column with
        {.code dplyr::filter(parameters, distribution_type == \"process\")}."
      ))
    }
    if (process_structure %in% c("ar1_age", "ar1_age_year")) {
      check_age_year_grid(target_rows, target)
    }
    # A process's own rows name their target in target_label. The 1
    # exception is the default recruitment process from
    # setup_default_parameters(), whose log_sd row has no target_label and
    # belongs to log_devs or log_r.
    is_hyperparameter <- is_process &
      parameter_table[["label"]] %in% setdiff(
        hyperparameter_labels, if (is_deviation) "expected_mean"
      ) &
      parameter_table[["module_name"]] == rows[["module_name"]][1] &
      owner %in% target_owner &
      (parameter_table[["target_label"]] %in% label |
        (is.na(parameter_table[["target_label"]]) &
          parameter_table[["module_name"]] == "Recruitment" &
          label %in% names(recruitment_process_functions)))
    hyperparameter_rows <- dplyr::filter(parameter_table, is_hyperparameter)
    # The cohort deviations of Equilibrium initial numbers with no process of
    # their own are the earliest values of the recruitment process, so they
    # join its density after the loop. Held constant, at equilibrium, they
    # have no density.
    is_cohort_deviation <- rows[["module_name"]][1] == "InitialNumbers" &&
      label == "log_cohort_devs" && nrow(hyperparameter_rows) == 0
    if (is_cohort_deviation) {
      if (any(target_rows[["estimation_type"]] != "constant")) {
        cohort_target <- target
      }
      next
    }
    check_density_parameter_rows(hyperparameter_rows, target_rows, target)
    check_estimated_process(
      target_rows, hyperparameter_rows, target, parameter_table, axes
    )
    hyperparameters <- dplyr::distinct(
      hyperparameter_rows, .data[["label"]], .data[["name"]]
    )
    hyperparameter_name <- stats::setNames(
      hyperparameters[["name"]], hyperparameters[["label"]]
    )
    # The parameter table holds the labels on the scale they are estimated
    # on (log_sd, logit_rho). The user writes sd and rho.
    if (is.na(hyperparameter_name["log_sd"])) {
      cli::cli_abort(c(
        "x" = "The process on {.val {target}} has no {.val sd} row.",
        "i" = "Every process needs an {.val sd} row whose
        {.var target_label} is the target. {.fn add_process} adds it.",
        "i" = "Find the process rows with {.code dplyr::filter(parameters,
        distribution_type == \"process\")}."
      ))
    }
    # The table holds each rho on the logit scale, such as logit_rho_age for
    # rho_age.
    rho_labels <- process_rho_labels[[process_structure]]
    rho_names <- paste0("logit_", rho_labels)
    missing_rho <- rho_labels[is.na(hyperparameter_name[rho_names])]
    if (length(missing_rho) > 0) {
      cli::cli_abort(c(
        "x" = "The AR1 process on {.val {target}} has no {.val {missing_rho}}
        row.",
        "i" = "An AR1 process needs {cli::qty(length(rho_labels))}
        {?a/the} {.val {rho_labels}} row{?s} whose {.var target_label} is the
        target. {.fn add_process} adds {?it/them}.",
        "i" = "Find the process rows with {.code dplyr::filter(parameters,
        distribution_type == \"process\")}."
      ))
    }
    # The rule of the target's label, also for the rows of a deviation
    # process, which are labelled deviation. Their target_label is cleared,
    # as a row with a target_label reads the rule of its own label
    # (parameter_rules()).
    process_mean <- parameter_rules(
      dplyr::mutate(rows[1, ], label = label, target_label = NA_character_)
    )[["process_mean"]]
    expected <- if (!is.na(hyperparameter_name["expected_mean"])) {
      hyperparameter_name[["expected_mean"]]
    } else if (!process_mean %in% c(NA, "zero")) {
      process_mean
    } else {
      0
    }
    family <- if (process_structure == "iid") "dnorm" else process_structure
    density_parameters <- as.list(hyperparameter_name[intersect(
      c("log_sd", rho_names), names(hyperparameter_name)
    )])
    # A mean, sd or rho with 1 row per target value is read at the target's
    # positions, so each target value is scored with its own. Its rows match
    # the target's by year and age (check_density_parameter_rows()). When the
    # mean is a population quantity, as for a recruitment process, it has 1
    # value per process value: 1 per year from the 2nd model year.
    has_target_rows <- function(name) {
      sum(hyperparameter_rows[["name"]] %in% name) == nrow(target_rows)
    }
    is_mean_by_value <- if (!is.na(hyperparameter_name["expected_mean"])) {
      has_target_rows(hyperparameter_name[["expected_mean"]])
    } else {
      is.character(expected)
    }
    by_value <- c(
      if (is_mean_by_value) "expected",
      names(Filter(has_target_rows, density_parameters))
    )
    is_estimated <- target_rows[["estimation_type"]] != "constant"
    positions <- NULL
    if (!all(is_estimated)) {
      position <- value_position(target_rows, shape_parameter(target_rows))
      positions <- sort(position[is_estimated])
    }
    # Steps are a constant of the density, read like any number in a spec.
    if (isTRUE(density_functions[[family]][["steps"]])) {
      density_parameters[["steps"]] <- process_steps(
        target_rows, is_estimated, target
      )
    }
    # A random walk has no mean, so its first estimated value has no density
    # term. As a random effect it would have a flat density, as one with no
    # process does (check_random_effect_densities()). add_process() makes it
    # a fixed effect, but a value set constant after add_process() can leave
    # a random effect first. This runs after process_steps(), because a walk
    # by year and by age has no first value.
    first <- which(is_estimated)[1]
    if (process_structure == "rw" &&
      target_rows[["estimation_type"]][first] == "random_effects") {
      first_row <- target_rows[first, ]
      at_index <- if (!is.na(first_row[["timing"]])) {
        cli::format_inline(" in year {.val {first_row[['timing']]}}")
      } else if (!is.na(first_row[["age"]])) {
        cli::format_inline(" at age {.val {first_row[['age']]}}")
      } else {
        ""
      }
      cli::cli_abort(c(
        "x" = "The random walk on {.val {target}} starts with a random
        effect{at_index}.",
        "i" = "A random walk has no mean, so its first estimated value has no
        density term. As a random effect it would have a flat density.
        {.fn add_process} makes it a fixed effect.",
        "i" = "Set the constant rows, then run {.fn add_process}. Or set the
        {.var estimation_type} of this row to {.val fixed_effects}.",
        "i" = "Check the estimation types with
        {.code dplyr::filter(parameters, module_name ==
        \"{first_row[['module_name']]}\", label ==
        \"{first_row[['original_label']]}\") |> dplyr::count(fleet, timing,
        age, estimation_type)}."
      ))
    }
    densities[[length(densities) + 1]] <- list(
      distribution_type = "process",
      nll_label = target,
      family = family,
      target = target,
      positions = positions,
      n_values = sum(is_estimated),
      expected = expected,
      hyperparameters = density_parameters,
      by_value = by_value,
      fleet = NA_character_
    )
  }
  densities <- join_correlated_densities(
    densities, correlated_processes(parameter_table)
  )
  if (!is.null(cohort_target)) {
    densities <- join_cohort_deviations(
      densities, cohort_target, parameter_table
    )
  }
  densities
}

#' The targets of correlation rows, in the order RTMB::unstructured() reads
#' them
#'
#' Each row's `target_label` names 2 targets, such as
#' "inflection_point:slope". The free values of RTMB::unstructured() are the
#' lower triangle of the correlation matrix, by column, so for targets a, b
#' and c the rows are a:b, a:c and b:c. With n targets, the first target is
#' then first in n - 1 pairs, the second in n - 2, and so on, which gives the
#' targets' order.
#'
#' @param pair_labels The `target_label` of each correlation row.
#' @return A list with the `targets` in order, the `pairs` in the order
#'   RTMB::unstructured() reads them, and `is_complete`, TRUE when the rows
#'   name each pair of the targets once.
#' @noRd
correlation_order <- function(pair_labels) {
  pairs <- strsplit(pair_labels, ":", fixed = TRUE)
  first <- vapply(pairs, `[`, character(1), 1)
  second <- vapply(pairs, `[`, character(1), 2)
  targets <- unique(c(first, second))
  targets <- targets[order(-tabulate(match(first, targets), length(targets)))]
  lower <- which(lower.tri(diag(length(targets))), arr.ind = TRUE)
  ordered_pairs <- paste(
    targets[lower[, "col"]], targets[lower[, "row"]],
    sep = ":"
  )
  list(
    targets = targets,
    pairs = ordered_pairs,
    is_complete = all(lengths(pairs) == 2) &&
      length(pair_labels) == nrow(lower) &&
      setequal(pair_labels, ordered_pairs)
  )
}

#' The targets and correlation rows of each correlated process
#'
#' A correlated process is the cholesky_correlation rows of 1 module and
#' owner, read in the order correlation_order() gives.
#'
#' @param parameter_table The parameter table from initialize_parameters().
#' @return A list with 1 element per correlated process: its `nll_label`,
#'   the flat names of its `targets`, and the flat names of its
#'   `correlations` in the order RTMB::unstructured() reads them.
#' @noRd
correlated_processes <- function(parameter_table) {
  correlation_rows <- dplyr::filter(
    parameter_table, .data[["label"]] == "cholesky_correlation"
  )
  # A correlation row is read only as part of a process or of a multivariate
  # normal prior, so a row of another distribution_type would be left out of
  # the model without a word.
  is_other_type <- !correlation_rows[["distribution_type"]] %in%
    c("process", "prior")
  if (any(is_other_type)) {
    cli::cli_abort(c(
      "x" = "The {.val cholesky_correlation} row{?s}
      {.val {correlation_rows[['target_label']][is_other_type]}} {?has/have} a
      {.var distribution_type} other than {.val process} or {.val prior}.",
      "i" = "A correlation row is part of a correlated process, with
      {.var distribution_type} {.val process}, or of a multivariate normal
      prior, with {.val prior}. {.fn add_process} and {.fn add_priors} write
      them from {.code cbind()}.",
      "i" = "Check them with {.code dplyr::filter(parameters, label ==
      \"cholesky_correlation\") |> dplyr::count(module_name, fleet,
      target_label, distribution_type)}."
    ))
  }
  correlation_rows <- dplyr::filter(
    correlation_rows, .data[["distribution_type"]] == "process"
  )
  owner <- parameter_owner(correlation_rows)
  # The module and owner, as in flat names: "Selectivity.fleet1", or
  # "Maturity" for a module with no fleet.
  group_of_row <- dplyr::if_else(
    is.na(owner), correlation_rows[["module_name"]],
    paste(correlation_rows[["module_name"]], owner, sep = ".")
  )
  lapply(unique(group_of_row), function(group) {
    rows <- correlation_rows[group_of_row == group, ]
    pair_order <- correlation_order(rows[["target_label"]])
    labels <- pair_order[["targets"]]
    pair_labels <- pair_order[["pairs"]]
    module_name <- rows[["module_name"]][1]
    count_rows <- "Count the rows with {.code dplyr::filter(parameters,
      module_name == \"{module_name}\", distribution_type == \"process\") |>
      dplyr::count(fleet, label, target_label, re_structure,
      estimation_type)}."
    if (!pair_order[["is_complete"]]) {
      cli::cli_abort(c(
        "x" = "The {.val cholesky_correlation} rows of {.val {group}} name the
        pairs {.val {rows[['target_label']]}}.",
        "i" = "A correlated process on n targets needs 1 row per pair of
        targets, n (n - 1) / 2 rows, each with a {.var target_label} such as
        {.val inflection_point:slope}. {.fn add_process} writes them from
        {.code cbind()}.",
        "i" = count_rows
      ))
    }
    target_rows <- lapply(labels, function(label) {
      dplyr::filter(
        parameter_table,
        .data[["module_name"]] == .env[["module_name"]],
        parameter_owner(parameter_table) %in% parameter_owner(rows)[1],
        .data[["label"]] == .env[["label"]],
        is.na(.data[["target_label"]])
      )
    })
    is_iid_process <- vapply(target_rows, function(target) {
      nrow(target) > 0 && all(target[["distribution_type"]] %in% "process") &&
        all(target[["re_structure"]] %in% c("iid", NA))
    }, logical(1))
    if (!all(is_iid_process)) {
      cli::cli_abort(c(
        "x" = "The correlation rows of {.val {group}} name
        {.val {labels[!is_iid_process]}}, which {?has/have} no iid process.",
        "i" = "Each target of a correlated process needs its own iid process
        by year. AR1 processes, random walks and deviations shared across
        rows are not supported with correlations.",
        "i" = count_rows
      ))
    }
    has_constant <- vapply(target_rows, function(target) {
      any(target[["estimation_type"]] == "constant")
    }, logical(1))
    if (any(has_constant)) {
      cli::cli_abort(c(
        "x" = "{.val {labels[has_constant]}} of {.val {group}} {?has/have}
        constant values.",
        "i" = "A correlated process pairs the targets' values year by year, so
        every value must be estimated.",
        "i" = count_rows
      ))
    }
    # The penalized values of 2 targets can line up year by year. An
    # estimated correlation then goes to 1 or -1, as an estimated sd goes to
    # 0 on 1 penalized target, and the objective has no lower bound. With 2
    # targets over n years, the process gains about (n / 2) log(1 + x^2) as
    # the free value x grows, and a normal prior on x costs about
    # x^2 / (2 sd^2). So a prior on each estimated correlation row bounds the
    # objective, and the prior's sd then sets how near 1 the estimate goes.
    is_penalized <- vapply(target_rows, function(target) {
      any(target[["estimation_type"]] == "fixed_effects")
    }, logical(1))
    has_correlation_prior <- vapply(seq_len(nrow(rows)), function(row) {
      has_prior(
        parameter_table, flat_label(rows[row, ]), module_name,
        rows[["fleet"]][row]
      )
    }, logical(1))
    is_unbounded <- rows[["estimation_type"]] != "constant" &
      !has_correlation_prior
    if (sum(is_penalized) > 1 && any(is_unbounded)) {
      cli::cli_warn(c(
        "!" = "{.val {labels[is_penalized]}} of {.val {group}} are penalized
        (fixed effects), and their correlations are estimated.",
        "i" = "The penalized objective is unbounded as a correlation goes to 1
        or -1. Make the targets random effects, hold the
        {.val cholesky_correlation} rows constant, or give them a prior.",
        "i" = count_rows
      ))
    }
    check_correlated_rows(
      target_rows, labels, c("axis_key", "timing", "age"), module_name
    )
    list(
      nll_label = paste(group, paste(labels, collapse = ":"), sep = "."),
      targets = vapply(
        target_rows, function(target) target[["name"]][1], character(1)
      ),
      correlations = rows[["name"]][match(pair_labels, rows[["target_label"]])]
    )
  })
}

#' Join the cohort deviations of Equilibrium initial numbers to the
#' recruitment process
#'
#' The cohort deviations are the recruitment deviations of the cohorts in the
#' first-year numbers at age, which recruited before the 2nd model year. With no
#' process of their own, they are the earliest values of the recruitment
#' process: 1 density scores them, oldest cohort first, then the process
#' values from the 2nd model year. An iid process scores each with the same
#' sd. An AR1 starts at the oldest cohort, from its stationary distribution,
#' and steps across cohorts and years held constant. Under log_r the process
#' runs on log recruitment minus the stock-recruit curve, which the cohort
#' deviations already are, so their mean is 0. Under log_devs they take its
#' mean.
#'
#' The process mean, sd, and rho must each be 1 value, as the model gives
#' none by year before the first year. A random walk has no mean to start
#' from. Each cohort is 1 value, so its rows have no axis level.
#'
#' @param densities The process density specs, 1 per target.
#' @param cohort_target The flat name of the cohort deviations.
#' @param parameter_table The parameter table from initialize_parameters().
#' @return The densities, with the recruitment process density scoring the
#'   cohort deviations too.
#' @noRd
join_cohort_deviations <- function(densities, cohort_target,
                                   parameter_table) {
  hold_constant <- "Set the {.var estimation_type} of the
    {.val log_cohort_devs} rows to {.val constant}, which at 0 starts each
    cohort at its unfished number, or give them their own process with
    {.fn add_process}."
  find_recruitment_rows <- "Find the rows with {.code dplyr::filter(parameters,
    module_name == \"Recruitment\")}."
  cohort_rows <- dplyr::filter(
    parameter_table, .data[["name"]] == cohort_target
  )
  is_estimated <- cohort_rows[["estimation_type"]] != "constant"
  position <- value_position(cohort_rows, shape_parameter(cohort_rows))
  # The cohort of age a recruited a - a_1 years before the first year, where
  # a_1 is the youngest age, so the oldest cohort is first in time.
  ages <- cohort_rows[["age"]][is_estimated]
  # Each cohort recruited once, as 1 value of the recruitment process, so it
  # has 1 deviation for every category, also when only some of its rows are
  # estimated.
  all_ages <- cohort_rows[["age"]]
  repeated_ages <- intersect(unique(all_ages[duplicated(all_ages)]), ages)
  if (length(repeated_ages) > 0) {
    cli::cli_abort(c(
      "x" = "The cohort deviations {.val {cohort_target}} have more than 1
      row at {cli::qty(length(repeated_ages))}age{?s} {.val {repeated_ages}}.",
      "i" = "Each cohort is 1 value of the recruitment process, so its
      {.val log_cohort_devs} row has no axis level.",
      "i" = "Find the rows with {.code dplyr::filter(parameters,
      label == \"log_cohort_devs\")}."
    ))
  }
  oldest_first <- order(ages, decreasing = TRUE)
  cohort_positions <- position[is_estimated][oldest_first]
  years_before <- (ages - min(cohort_rows[["age"]]))[oldest_first]
  n_cohorts <- length(cohort_positions)

  # The process the model uses: log_devs, or log_r when there is no log_devs
  # (recruitment_process_type()).
  process_labels <- names(recruitment_process_functions)
  recruitment_names <- parameter_table |>
    dplyr::filter(
      .data[["module_name"]] %in% "Recruitment",
      .data[["label"]] %in% process_labels
    ) |>
    dplyr::arrange(match(.data[["label"]], process_labels)) |>
    dplyr::pull(.data[["name"]])
  # A process correlated with other targets is 1 dmvnorm density, so the
  # density is found by any of its targets, and its family stops below.
  index <- Position(function(density) {
    recruitment_names[1] %in% density[["target"]]
  }, densities)

  if (is.na(index)) {
    cli::cli_abort(c(
      "x" = "The estimated cohort deviations {.val {cohort_target}} are the
      earliest values of the recruitment process, but the Recruitment rows
      have no process.",
      "i" = hold_constant,
      "i" = find_recruitment_rows
    ))
  }

  recruitment <- densities[[index]]
  recruitment_target <- recruitment[["target"]]
  if (!recruitment[["family"]] %in% c("dnorm", "ar1")) {
    reason <- if (recruitment[["family"]] == "rw") {
      "A random walk has no mean to start the oldest cohort from."
    } else {
      "A process correlated with other values has none of them before the
      first year."
    }
    cli::cli_abort(c(
      "x" = "The recruitment process is {.val {recruitment[['family']]}},
      and it also scores the estimated cohort deviations
      {.val {cohort_target}}.",
      "i" = paste("The cohort deviations follow an iid or AR1 recruitment
      process.", reason),
      "i" = hold_constant,
      "i" = find_recruitment_rows
    ))
  }
  by_year <- setdiff(recruitment[["by_value"]], "expected")
  mean_name <- recruitment[["expected"]]
  is_parameter_mean <- is.character(mean_name) &&
    mean_name %in% parameter_table[["name"]]
  if (is_parameter_mean && "expected" %in% recruitment[["by_value"]]) {
    mean_rows <- dplyr::filter(parameter_table, .data[["name"]] == mean_name)
    # 1 estimate shared by every row, or 1 constant value.
    is_one_mean <- dplyr::n_distinct(mean_rows[["rtmb_level"]]) == 1 &&
      dplyr::n_distinct(mean_rows[["value"]]) == 1
    if (!is_one_mean) {
      by_year <- c("expected_mean", by_year)
    }
  }
  if (length(by_year) > 0) {
    # The labels users write, such as sd for log_sd.
    by_year <- dplyr::coalesce(
      renamed_labels[["label"]][match(by_year, renamed_labels[["old_label"]])],
      by_year
    )
    cli::cli_abort(c(
      "x" = "The recruitment process has {.val {by_year}} by year, and it
      also scores the estimated cohort deviations {.val {cohort_target}}.",
      "i" = "The model has no values by year before the first year, so the
      cohort deviations follow a recruitment process with 1 mean, 1 sd, and
      1 rho.",
      "i" = hold_constant,
      "i" = find_recruitment_rows
    ))
  }

  # Under log_devs the cohorts take the process mean, read once per cohort.
  # Under log_r the mean is the stock-recruit curve of the later years, or
  # an expected_mean row written by hand, and the cohort deviations are
  # deviations from the unfished numbers, with mean 0.
  is_log_devs <- recruitment_names[1] %in%
    parameter_table[["name"]][parameter_table[["label"]] == "log_devs"]
  cohort_mean <- if (is_parameter_mean && is_log_devs) mean_name else 0
  recruitment_mean_positions <- if ("expected" %in% recruitment[["by_value"]]) {
    recruitment[["positions"]]
  } else {
    rep(1L, recruitment[["n_values"]])
  }
  hyperparameters <- recruitment[["hyperparameters"]]
  hyperparameters[["steps"]] <- NULL
  if (isTRUE(density_functions[[recruitment[["family"]]]][["steps"]])) {
    recruitment_rows <- dplyr::filter(
      parameter_table, .data[["name"]] == recruitment_target
    )
    recruitment_years <- sort(recruitment_rows[["timing"]][
      recruitment_rows[["estimation_type"]] != "constant"
    ])
    # The youngest cohort is the first year's recruits, the year before the
    # first process value.
    first_year <- min(recruitment_rows[["timing"]]) - 1
    steps <- diff(c(first_year - years_before, recruitment_years))
    if (any(steps != 1)) {
      hyperparameters[["steps"]] <- steps
    }
  }
  recruitment[["target"]] <- c(cohort_target, recruitment_target)
  recruitment[["target_positions"]] <- list(
    cohort_positions, recruitment[["positions"]]
  )
  recruitment[["positions"]] <- NULL
  recruitment[["expected"]] <- list(cohort_mean, recruitment[["expected"]])
  recruitment[["expected_positions"]] <- list(
    rep(1L, n_cohorts), recruitment_mean_positions
  )
  recruitment[["n_values"]] <- n_cohorts + recruitment[["n_values"]]
  recruitment[["hyperparameters"]] <- hyperparameters
  recruitment[["by_value"]] <- character(0)
  densities[[index]] <- recruitment
  densities
}

#' Replace the iid densities of correlated targets with 1 dmvnorm density
#'
#' The targets' values are joined target by target (density_inputs()), and
#' so are their means and sds.
#'
#' @param densities The process density specs, 1 per target.
#' @param correlated The output of correlated_processes().
#' @noRd
join_correlated_densities <- function(densities, correlated) {
  # Each density has 1 target until it is joined, so the targets are read
  # before any is joined.
  density_target <- vapply(densities, `[[`, character(1), "target")
  is_dropped <- rep(FALSE, length(densities))
  for (process in correlated) {
    members <- densities[match(process[["targets"]], density_target)]
    expected <- lapply(members, `[[`, "expected")
    if (!all(vapply(expected, is.character, logical(1)))) {
      cli::cli_abort(c(
        "x" = "A target of the correlated process
        {.val {process[['nll_label']]}} has no {.val expected_mean} row.",
        "i" = "Each target of a correlated process needs an
        {.val expected_mean} row. {.fn add_process} writes them."
      ))
    }
    joined <- list(
      distribution_type = "process",
      nll_label = process[["nll_label"]],
      family = "dmvnorm",
      target = process[["targets"]],
      positions = NULL,
      expected = unlist(expected),
      hyperparameters = list(
        log_sd = vapply(members, function(member) {
          member[["hyperparameters"]][["log_sd"]]
        }, character(1)),
        cholesky_correlation = process[["correlations"]]
      ),
      fleet = NA_character_
    )
    # The joined density takes the place of its first member, and the other
    # members are dropped after the loop.
    is_member <- density_target %in% process[["targets"]]
    densities[[which(is_member)[1]]] <- joined
    is_dropped[which(is_member)[-1]] <- TRUE
  }
  densities[!is_dropped]
}

#' Steps from each estimated value of an AR1 process or random walk to the
#' next
#'
#' The differences of their years or ages, from the 1 index column
#' (process_index_columns) that varies. A gap of constant values, or years 2 apart, counts as more than 1
#' step.
#'
#' @param target_rows Every row of the target, in the parameter table's order
#'   (by timing, then age).
#' @param is_estimated Which rows are not constant.
#' @param target The target's flat name, for messages.
#' @return The steps, or NULL when every step is 1.
#' @noRd
process_steps <- function(target_rows, is_estimated, target) {
  index_columns <- unname(process_index_columns)
  varies <- vapply(
    index_columns,
    function(column) dplyr::n_distinct(target_rows[[column]], na.rm = TRUE) > 1,
    logical(1)
  )
  count_rows <- "Count the rows by fleet, year and age with
    {.code dplyr::filter(parameters, module_name ==
    \"{target_rows[['module_name']][1]}\", label ==
    \"{target_rows[['original_label']][1]}\") |> dplyr::count(fleet, timing,
    age)}."
  # Values by year and age have no single order to step along.
  if (sum(varies) > 1) {
    cli::cli_abort(c(
      "x" = "The AR1 process or random walk on {.val {target}} has values
      that vary by year and by age.",
      "i" = "An AR1 process or random walk varies by year or by age, not
      both. By age and year, use {.code (1 | age:year)},
      {.code ar1(0 + age | year)} or {.code ar1(ar1(0 + age | year))}.",
      "i" = count_rows
    ))
  }
  if (!any(varies)) {
    return(NULL)
  }
  index <- target_rows[[index_columns[varies]]]
  # A year or age repeated, such as rows by sex, would step back to the
  # first year inside 1 series.
  if (anyDuplicated(index) > 0) {
    cli::cli_abort(c(
      "x" = "The AR1 process or random walk on {.val {target}} has more than
      1 value for a year or age.",
      "i" = "An AR1 process or random walk is 1 series, with 1 value per year
      or per age.",
      "i" = count_rows
    ))
  }
  steps <- diff(index[is_estimated])
  if (all(steps == 1)) {
    return(NULL)
  }
  steps
}

#' Stop unless an AR1 process across ages has 1 estimated value per year and
#' age
#'
#' Its density scores the target as 1 [year, age] matrix, so every year and
#' age needs 1 value, and each value must be estimated. A constant value, or
#' 2 values for 1 year and age, such as rows by sex, has no place in it.
#'
#' @inheritParams process_steps
#' @noRd
check_age_year_grid <- function(target_rows, target) {
  is_estimated <- target_rows[["estimation_type"]] != "constant"
  cells <- target_rows[c("timing", "age")]
  is_grid <- !anyNA(cells) && anyDuplicated(cells) == 0 &&
    nrow(cells) == dplyr::n_distinct(cells[["timing"]]) *
      dplyr::n_distinct(cells[["age"]])
  if (is_grid && all(is_estimated)) {
    return(invisible(TRUE))
  }
  problem <- if (!is_grid) {
    "rows that are not 1 per year and age"
  } else {
    "constant values"
  }
  cli::cli_abort(c(
    "x" = "The AR1 process across ages on {.val {target}} has {problem}.",
    "i" = "It scores the values as 1 matrix by year and age, so it needs 1
    estimated value for each year and age.",
    "i" = "Count the rows with {.code dplyr::filter(parameters, module_name ==
    \"{target_rows[['module_name']][1]}\", label ==
    \"{target_rows[['original_label']][1]}\") |> dplyr::count(timing, age,
    estimation_type)}."
  ))
}

#' Check that a process has estimated values
#'
#' With every value constant, the process informs only its own
#' hyperparameters. When the values equal the mean, e.g., deviations fixed at
#' 0, an estimated sd goes to 0 and the objective is unbounded. A process on
#' 1 estimated value, or with an estimated mean for each estimated value, is
#' allowed, as in glmmTMB. If it estimates its sd or rho with no prior on
#' them, the values give little or no information about them, so
#' check_estimated_process() warns and points to [sanity_fims()].
#'
#' Constant values are left out of the process, so they do not inform its
#' estimated mean, sd or rho, and it warns. With every hyperparameter
#' constant, leaving them out adds only a constant to the objective, so it
#' does not warn.
#' @param rows Every row of the target.
#' @param hyperparameter_rows The expected_mean, log_sd and logit_rho rows of
#'   the process.
#' @param target The target's flat name.
#' @param parameter_table The parameter table from initialize_parameters().
#' @param axes The axes of the partition.
#' @noRd
check_estimated_process <- function(rows, hyperparameter_rows, target,
                                    parameter_table, axes) {
  is_estimated <- rows[["estimation_type"]] != "constant"
  n_estimated <- sum(is_estimated)
  estimated_hyperparameters <- hyperparameter_rows |>
    dplyr::filter(.data[["estimation_type"]] != "constant") |>
    dplyr::pull(.data[["label"]]) |>
    unique()
  count_process_rows <- "Count the rows with {.code dplyr::filter(parameters,
    distribution_type == \"process\") |> dplyr::count(module_name, fleet,
    label, estimation_type)}."
  if (n_estimated == 0) {
    cli::cli_abort(c(
      "x" = "The process on {.val {target}} has no estimated values.",
      "i" = "A process needs estimated values ({.val random_effects} or
      {.val fixed_effects}). On constant values it cannot inform the
      estimates, and an estimated process sd can go to 0. Estimate the
      values or remove the process.",
      "i" = "Check the estimation types with
      {.code dplyr::distinct(parameters, module_name, fleet, label,
      estimation_type)}."
    ))
  }
  # An estimated sd or rho is informed by how the estimated values spread
  # around their means. 1 value has little or no spread to go on, and a
  # random walk on 1 value has no density term. An estimated mean for each
  # value can fit it exactly, so the sd can go to 0. glmmTMB fits such
  # models, so this warns and does not stop. A prior on the sd or rho
  # informs it, so it does not warn.
  spread_rows <- dplyr::filter(
    hyperparameter_rows,
    .data[["label"]] %in% c("log_sd", "logit_rho"),
    .data[["estimation_type"]] != "constant"
  )
  # A prior names the sd or rho by its natural or working flat label, such
  # as log_q_sd or log_q_log_sd, and the message names the natural label.
  has_spread_prior <- vapply(seq_len(nrow(spread_rows)), function(row) {
    has_prior(
      parameter_table,
      c(
        flat_label(spread_rows[row, ]),
        flat_label(dplyr::mutate(
          spread_rows[row, ],
          label = .data[["original_label"]]
        ))
      ),
      spread_rows[["module_name"]][row], spread_rows[["fleet"]][row]
    )
  }, logical(1))
  estimated_spread <- unique(
    spread_rows[["original_label"]][!has_spread_prior]
  )
  if (length(estimated_spread) > 0 && n_estimated == 1) {
    problem <- c(
      "!" = "The process on {.val {target}} has 1 estimated value and
      estimates {.val {estimated_spread}}. 1 value gives little or no
      information about {.val {estimated_spread}}.",
      "i" = "Estimate at least 2 values, hold {.val {estimated_spread}}
      constant, or give {?it/them} a prior."
    )
  } else if (length(estimated_spread) > 0 &&
    has_own_means(rows, hyperparameter_rows, parameter_table, axes)) {
    sd_goes_to_0 <- if ("sd" %in% estimated_spread) {
      ", and the sd can go to 0"
    } else {
      ""
    }
    problem <- c(
      "!" = "The process on {.val {target}} has an estimated mean for each
      of its {n_estimated} estimated values, and an estimated
      {.val {estimated_spread}}.",
      "i" = "Each mean can fit its value exactly, so the values give no
      information about {.val {estimated_spread}}{sd_goes_to_0}.",
      "i" = "Use fewer means, so that at least 2 estimated values share each
      one, hold {.val {estimated_spread}} constant, or give {?it/them} a
      prior."
    )
  } else {
    problem <- NULL
  }
  if (!is.null(problem)) {
    cli::cli_warn(c(
      problem,
      "i" = "After the fit, look at the estimate of {.val {estimated_spread}}
      in {.fn get_estimates}, and check the fit with {.fn sanity_fims}.",
      "i" = count_process_rows
    ))
  }
  n_constant <- nrow(rows) - n_estimated
  if (n_constant > 0 && length(estimated_hyperparameters) > 0) {
    cli::cli_warn(c(
      "!" = "{n_constant} of the {nrow(rows)} values of {.val {target}} are
      constant. The process leaves them out, so they do not inform its
      estimated {.val {estimated_hyperparameters}}.",
      "i" = "Constant values are known values, not draws from the process.",
      "i" = count_process_rows
    ))
  }
  invisible(TRUE)
}

#' Does each estimated value of a process have an estimated mean of its own?
#'
#' A mean of its own is an estimated mean that no other value of the process
#' is read with, so it can fit the value exactly. Values that share 1
#' estimated mean have the same rtmb_level, and a constant mean has none.
#' check_density_parameter_rows() has checked that mean rows by value are in
#' the order of `rows`.
#'
#' A process whose random effects are shared across rows (add_process())
#' scores deviations. Each derived value is its mean plus its deviation
#' (derived_value_sources()), so a deviation has a mean of its own when the
#' derived values of no other deviation read its means, as in
#' `log(q) ~ sex + (1 | sex)`.
#' @inheritParams check_estimated_process
#' @return TRUE or FALSE.
#' @noRd
has_own_means <- function(rows, hyperparameter_rows, parameter_table, axes) {
  if (rows[["label"]][1] == "deviation") {
    owner <- parameter_owner(parameter_table)
    # The deviation rows name their target by the scale the model estimates
    # it on, such as log_M.
    derived_rows <- parameter_table[
      parameter_table[["estimation_type"]] %in% "derived" &
        parameter_table[["label"]] %in% rows[["target_label"]][1] &
        parameter_table[["module_name"]] == rows[["module_name"]][1] &
        owner %in% parameter_owner(rows)[1],
    ]
    sources <- derived_value_sources(parameter_table, derived_rows, axes)
    # derived_parameter_specs() stops when a derived value does not have 1
    # mean and 1 deviation.
    if (anyNA(sources[["mean_of"]]) || anyNA(sources[["deviation_of"]])) {
      return(FALSE)
    }
    # Every derived value reads its mean, whether its deviation is estimated
    # or not.
    is_estimated <- sources[["deviations"]][["estimation_type"]] != "constant"
    value_of <- sources[["deviation_of"]]
    block <- sources[["means"]][["rtmb_level"]][sources[["mean_of"]]]
  } else {
    mean_rows <- dplyr::filter(
      hyperparameter_rows, .data[["label"]] == "expected_mean"
    )
    # 1 mean row is shared by every value, and with no mean row the mean is
    # known.
    if (nrow(mean_rows) != nrow(rows)) {
      return(FALSE)
    }
    # Constant values are left out of the process, so they do not read the
    # mean.
    is_estimated <- rows[["estimation_type"]] != "constant"
    value_of <- which(is_estimated)
    block <- mean_rows[["rtmb_level"]][is_estimated]
  }
  has_own_mean <- vapply(which(is_estimated), function(value) {
    blocks <- block[value_of == value]
    !anyNA(blocks) && all(value_of[block %in% blocks] == value)
  }, logical(1))
  all(has_own_mean)
}

#' Stop unless a prior's or process's own parameter has 1 value or 1 per
#' target value
#'
#' A mean or sd with more than 1 value is read value by value with the
#' target's values, so it needs the target's rows: the same timing and, for a
#' target by age and year, the same age. Rows of any other length would be
#' recycled and read with the value of another year or age.
#'
#' @param rows The density's own rows (expected_mean, log_sd, logit_rho), in
#'   the parameter table's order (by timing, then age).
#' @param target_rows Every row of the target, in the same order.
#' @param target The target's flat name.
#' @noRd
check_density_parameter_rows <- function(rows, target_rows, target) {
  for (name in unique(rows[["name"]])) {
    parameter_rows <- dplyr::filter(rows, .data[["name"]] == .env[["name"]])
    is_matched <- nrow(parameter_rows) == 1 ||
      (identical(
        as.numeric(parameter_rows[["timing"]]),
        as.numeric(target_rows[["timing"]])
      ) &&
        identical(
          as.numeric(parameter_rows[["age"]]),
          as.numeric(target_rows[["age"]])
        ))
    if (is_matched) {
      next
    }
    target_years <- unique(stats::na.omit(target_rows[["timing"]]))
    target_timing <- if (length(target_years) == 0) {
      "It has no values by year."
    } else {
      cli::format_inline(
        "Its values are for the years {.val {min(target_years)}} to
        {.val {max(target_years)}}."
      )
    }
    cli::cli_abort(c(
      "x" = "{.val {name}} has {.val {nrow(parameter_rows)}} rows that do not
      match the {.val {nrow(target_rows)}} value{?s} of {.val {target}} by
      year and age.",
      "i" = "A process or prior mean, sd or rho needs 1 row, or 1 row for
      each value of its target with the same {.var timing} and {.var age}.
      {target_timing}",
      "i" = "Compare the rows by year with {.code dplyr::filter(parameters,
      module_name == \"{parameter_rows[['module_name']][1]}\") |>
      dplyr::count(fleet, label, timing)}."
    ))
  }
  invisible(TRUE)
}

#' Stop when a prior's density cannot score a value of its target
#'
#' The target's values are on the scale the prior names, such as
#' log k for a prior on `log(growth_coefficient)`, so a lognormal prior on
#' a value of 0 or less, which would make the objective NaN, is found here.
#' add_priors() checks only the prior's own parameters, because the values
#' can be edited after it and growth values reach their estimation scale
#' only here (growth_to_working_scale()).
#'
#' @param rows The prior's own rows.
#' @param target_rows The target's rows in the parameter table.
#' @param target The target's flat name.
#' @param family The prior's density (prior_family()).
#' @noRd
check_prior_values <- function(rows, target_rows, target, family) {
  density <- density_functions[[family]]
  # A beta mean at or outside 0 and 1 gives a shape of 0 or less, so every
  # log density would be NaN.
  means <- rows[["value"]][rows[["label"]] == "expected_mean"]
  if (family == "dbeta" && any(means <= 0 | means >= 1)) {
    cli::cli_abort(c(
      "x" = "The {.code dbeta} prior on {.val {target}} has the mean
      {.val {means[means <= 0 | means >= 1]}}, which is not above 0 and
      below 1.",
      "i" = "Find the prior rows with {.code dplyr::filter(parameters,
      distribution_type == \"prior\")}."
    ))
  }
  if (is.null(density[["check"]])) {
    return(invisible(TRUE))
  }
  # The prior's own parameters by the names its formula uses, such as sdlog
  # from the log_sd row.
  parameter_rows <- dplyr::filter(rows, .data[["label"]] != "expected_mean")
  parameters <- density[["formula"]][["write"]](
    split(parameter_rows[["value"]], parameter_rows[["label"]])
  )
  values <- target_rows[["value"]]
  problems <- density[["check"]](values, parameters)
  if (all(is.na(problems))) {
    return(invisible(TRUE))
  }
  problem <- stats::na.omit(problems)[[1]]
  cli::cli_abort(c(
    "x" = "The {.code {family}} prior on {.val {target}} has {problem}.",
    "i" = "The prior applies to {.val {target}} on the scale its formula
    names, where it starts at {.val {unique(values[problems %in%
    problem])}}."
  ))
}

#' 1 density spec per data set
#'
#' A data set's density scores its observations (`target` is the data set's
#' name) against the predicted quantity named in its uncertainty formula
#' (`expected`, the `link`). Its own parameters (e.g., log_sd) come from the
#' uncertainty column, unless the parameter tibble has a row with
#' module_name "Data", the fleet, and label "<data set type>_<parameter>"
#' (e.g., "index_log_sd", or "catch_retained_log_sd" for retained catch, see
#' data_set_type()), which replaces it so it can be estimated. A row for a
#' parameter the log density takes but a fit never changes, such as a
#' multinomial offset, stops. A parameter that neither gives stops, apart
#' from the sd of dnorm and dlnorm, so a dbeta formula needs a precision or a
#' Data row.
#'
#' A data set with 1 value per year (layout "year" in observation_types())
#' is compared with the model years of a population quantity by year
#' (`model_years`, used in resolve_densities()). Rows of any other layout
#' are not years, so the quantity is read whole.
#'
#' @param likelihoods The `likelihoods` element of the model data.
#' @param parameter_names The flat parameter names.
#' @param n_years The number of model years.
#' @noRd
data_density_specs <- function(likelihoods, parameter_names, n_years) {
  lapply(unname(likelihoods), function(likelihood) {
    check_catch_link(likelihood)
    check_composition_link(likelihood)
    hyperparameters <- likelihood[["parameters"]]
    # A parameter a fit never changes, such as a multinomial offset, keeps
    # the value its formula gives, which get_estimates() reports. The
    # offsets have the same name in the formula and in the lpdf, so the
    # names below can be compared with the formula's.
    unfitted <- unfitted_parameters(
      data_families()[[likelihood[["family"]]]][["formula"]]
    )
    for (name in names(hyperparameters)) {
      label <- paste(likelihood[["data_type"]], name, sep = "_")
      flat_name <- paste("Data", likelihood[["fleet"]], label, sep = ".")
      if (!flat_name %in% parameter_names) {
        next
      }
      if (name %in% unfitted) {
        cli::cli_abort(c(
          "x" = "A {.val Data} row for {.val {likelihood[['fleet']]}} has
          label {.val {label}}, but {.var {name}} is not estimated.",
          "i" = "{.var {name}} comes from the {.var uncertainty} formulas.
          Remove the row and give {.var {name}} in the formulas.",
          "i" = "Find the row with {.code dplyr::filter(parameters,
          module_name == \"Data\", label == \"{label}\")}."
        ))
      }
      hyperparameters[[name]] <- flat_name
    }
    # A parameter of the family that neither the formula nor a Data row
    # gives is NA, which makes every log density NaN.
    # TODO: Stop the same way for dnorm and dlnorm, which give NaN with no
    # message for a formula with no sd.
    unset <- names(hyperparameters)[vapply(hyperparameters, function(value) {
      is.numeric(value) && anyNA(value)
    }, logical(1))]
    if (length(unset) > 0 &&
      !likelihood[["family"]] %in% c("dnorm", "dlnorm")) {
      formula <- density_functions[[likelihood[["family"]]]][["formula"]]
      cli::cli_abort(c(
        "x" = "Fleet {.val {likelihood[['fleet']]}} fits its
        {.val {likelihood[['data_type']]}} data with
        {.code {likelihood[['family']]}}, but its formula gives no
        {.or {.arg {formula[['parameters']]}}} and no Data row estimates
        it.",
        "i" = "Give it in the {.var uncertainty} formula, or add a
        {.val Data} row labeled
        {.val {paste(likelihood[['data_type']], unset, sep = '_')}}.",
        "i" = "Find the formulas with {.code dplyr::distinct(get_data(data),
        fleet, type, uncertainty)}."
      ))
    }
    layout <- observation_types()[[likelihood[["data_type"]]]][["layout"]]
    list(
      distribution_type = "data",
      # A data component of the schedule core has its own label
      # (observation_components()).
      nll_label = if (utils::hasName(likelihood, "nll_label")) {
        likelihood[["nll_label"]]
      } else {
        paste(
          likelihood[["fleet"]],
          observation_types()[[likelihood[["data_type"]]]][["label"]],
          sep = "_"
        )
      },
      family = likelihood[["family"]],
      target = likelihood[["name"]],
      positions = NULL,
      expected = likelihood[["link"]],
      hyperparameters = hyperparameters,
      model_years = if (identical(layout, "year")) seq_len(n_years),
      fleet = likelihood[["fleet"]],
      component = likelihood[["name"]]
    )
  })
}

#' Every name a density can read, and where it is
#'
#' Parameters by flat name ("Catchability.survey1.log_q"), the population
#' quantities and fleet predictions the model type declares (model_quantities
#' in R/core_model.R) with the data types' own (`quantities` in their entries),
#' and the data sets by name ("fleet1_catch"). A fleet prediction is named
#' "<fleet>.<prediction>" ("survey1.log_index_expected").
#'
#' @param parameter_names The flat parameter names.
#' @param model_type The model type, e.g., "CatchAtAge".
#' @param fleets The fleet names.
#' @param data_sets The data set names.
#' @param components The data components of the schedule core, by name
#'   (observation_components()), or NULL. Each makes the fleet predictions
#'   for its own categories and time of year, read as the "observation"
#'   kind ("survey1_index_female.log_index_expected").
#' @return A tibble with 1 row per name: `name`, `kind` ("parameter",
#'   "population", "fleet", "observation" or "data"), `fleet` (of a fleet
#'   prediction or a data component), `quantity` (the name the model reads
#'   it by) and `component` (of an observation).
#' @noRd
density_name_table <- function(parameter_names, model_type, fleets,
                               data_sets, components = NULL) {
  quantities <- model_quantities[[model_type]]
  # A data type with its own expected values adds them to its fleet's
  # predictions (data_type_predictions()).
  quantities[["fleet"]] <- c(
    quantities[["fleet"]], names(data_type_quantities())
  )
  fleet_quantities <- expand.grid(
    quantity = quantities[["fleet"]], fleet = fleets,
    stringsAsFactors = FALSE
  )
  observation_quantities <- expand.grid(
    quantity = quantities[["fleet"]], component = names(components),
    stringsAsFactors = FALSE
  )
  observation_fleets <- vapply(
    components[observation_quantities[["component"]]], `[[`, character(1),
    "fleet"
  )
  dplyr::bind_rows(
    tibble::tibble(
      name = parameter_names, kind = "parameter", fleet = NA_character_,
      quantity = parameter_names
    ),
    tibble::tibble(
      name = quantities[["population"]], kind = "population",
      fleet = NA_character_, quantity = quantities[["population"]]
    ),
    tibble::tibble(
      name = paste(
        fleet_quantities[["fleet"]], fleet_quantities[["quantity"]],
        sep = "."
      ),
      kind = "fleet", fleet = fleet_quantities[["fleet"]],
      quantity = fleet_quantities[["quantity"]]
    ),
    tibble::tibble(
      name = paste(
        observation_quantities[["component"]],
        observation_quantities[["quantity"]],
        sep = "."
      ),
      kind = "observation", fleet = unname(observation_fleets),
      quantity = observation_quantities[["quantity"]],
      component = observation_quantities[["component"]]
    ),
    tibble::tibble(
      name = data_sets, kind = "data", fleet = NA_character_,
      quantity = data_sets
    )
  )
}

#' Look up each name of each density spec at setup
#'
#' Each name must be in the name table exactly once. In a data set's
#' density, a name with no fleet, such as "log_catch_expected", is also its
#' own fleet's prediction. A number is a constant, such as the steps of an
#' AR1 process. The positions of a prior or process are those of its 1
#' target, and its mean and own parameters with 1 value per target value
#' (`by_value`) are read at the same positions. Its mean with 1 value is
#' read once for each value it scores (`n_values`). A correlated process on
#' several parameters has no positions and reads each source whole. A
#' multivariate normal prior reads each target at its `target_positions`,
#' the values its categories read. The cohort deviations joined to the
#' recruitment process read each target at its `target_positions` and each
#' target's mean at its `expected_positions` (join_cohort_deviations()). A
#' data set with 1 value per year reads a
#' population quantity by year (population_quantities_by_year) at the model
#' years (`model_years`).
#'
#' @param specs Density specs, from initialize_densities() and
#'   data_density_specs().
#' @param name_table The output of density_name_table().
#' @return The densities for `model_data$densities`. Each has its
#'   `distribution_type`, `nll_label` and `family` (its name in
#'   density_functions), and its `observed`, `expected` and `hyperparameters`
#'   as lists of sources. A source has a `kind` ("parameter", "population",
#'   "fleet", "data" or "constant"), a `name`, a `fleet` (of a fleet
#'   prediction), a `value` (of a constant) and `positions` (the values
#'   density_inputs() reads, NULL for every value).
#' @noRd
resolve_densities <- function(specs, name_table) {
  densities <- lapply(specs, function(spec) {
    check_density_arguments(spec)
    # A prior's or process's mean that is not by value has 1 value: 1 row
    # (check_density_parameter_rows()) or the constant 0. Reading it once per
    # value here gives the density 1 mean per value from setup, so the taped
    # code compares no lengths.
    positions_of <- function(role) {
      if (role %in% spec[["by_value"]]) {
        spec[["positions"]]
      } else if (role == "expected" && !is.null(spec[["n_values"]])) {
        rep(1L, spec[["n_values"]])
      }
    }
    expected <- if (!is.null(spec[["expected_positions"]])) {
      unlist(Map(function(value, positions) {
        resolve_sources(value, "expected value", spec, name_table, positions)
      }, spec[["expected"]], spec[["expected_positions"]]), recursive = FALSE)
    } else {
      resolve_sources(
        spec[["expected"]], "expected value", spec, name_table,
        positions_of("expected")
      )
    }
    if (!is.null(spec[["model_years"]])) {
      expected <- lapply(expected, function(density_source) {
        if (density_source[["kind"]] == "population" &&
          density_source[["name"]] %in% population_quantities_by_year) {
          density_source[["positions"]] <- spec[["model_years"]]
        }
        density_source
      })
    }
    observed <- resolve_sources(
      spec[["target"]], "target", spec, name_table, spec[["positions"]]
    )
    # A multivariate normal prior reads each target at its own positions,
    # and the target's 1 mean once for each of them.
    if (!is.null(spec[["target_positions"]])) {
      # `[[<-` would drop a NULL element, so a target read whole keeps its
      # NULL `positions` this way.
      observed <- Map(function(density_source, positions) {
        density_source["positions"] <- list(positions)
        density_source
      }, observed, spec[["target_positions"]])
      if (is.null(spec[["expected_positions"]])) {
        expected <- Map(function(density_source, positions) {
          density_source[["positions"]] <- rep(1L, length(positions))
          density_source
        }, expected, spec[["target_positions"]])
      }
    }
    list(
      distribution_type = spec[["distribution_type"]],
      nll_label = spec[["nll_label"]],
      family = spec[["family"]],
      jacobian = spec[["jacobian"]],
      observed = observed,
      expected = expected,
      hyperparameters = Map(
        function(value, name) {
          resolve_sources(value, name, spec, name_table, positions_of(name))
        },
        spec[["hyperparameters"]], names(spec[["hyperparameters"]])
      )
    )
  })
  densities
}

#' The sources of 1 value of a density spec
#'
#' @param value Names, or a number for a constant.
#' @param role What the value is to the density, for error messages.
#' @inheritParams resolve_densities
#' @param spec The density spec.
#' @param positions The positions to read, or NULL for every value.
#' @return A list of sources, 1 per name.
#' @noRd
resolve_sources <- function(value, role, spec, name_table, positions = NULL) {
  if (is.numeric(value)) {
    return(list(list(
      kind = "constant", name = NA_character_, fleet = NA_character_,
      value = value, positions = positions
    )))
  }
  lapply(value, function(name) {
    # In a data component's density, a name with no fleet is the component's
    # own prediction when the model has components, otherwise its fleet's.
    is_observation <- name_table[["kind"]] %in% "observation" &
      name_table[["component"]] %in% spec[["component"]] &
      name_table[["quantity"]] %in% name
    is_fleet <- name_table[["kind"]] == "fleet" &
      name_table[["fleet"]] %in% spec[["fleet"]] &
      name_table[["quantity"]] %in% name
    is_match <- name_table[["name"]] %in% name |
      (if (any(is_observation)) is_observation else is_fleet)
    matches <- name_table[is_match, ]
    if (nrow(matches) != 1) {
      abort_density_name(name, role, spec, matches)
    }
    list(
      kind = matches[["kind"]], name = matches[["quantity"]],
      fleet = matches[["fleet"]],
      component = if (utils::hasName(matches, "component")) {
        matches[["component"]]
      } else {
        NA_character_
      },
      value = NULL, positions = positions
    )
  })
}

#' Stop for a name that is not in the model, or that names more than 1 thing
#' @noRd
abort_density_name <- function(name, role, spec, matches) {
  if (nrow(matches) == 0) {
    cli::cli_abort(c(
      "x" = "The {spec[['distribution_type']]} density
      {.val {spec[['nll_label']]}} reads {.val {name}} as its {role}, which
      is not in the model.",
      "i" = "A name can be a parameter's flat name
      ({.val Catchability.survey1.log_q}), a population quantity
      ({.val spawning_biomass}), a fleet prediction
      ({.val survey1.log_index_expected}, or {.val log_index_expected} in a
      survey1 data set) or a data set ({.val fleet1_catch}). The model's
      quantities are listed in {.code FIMS:::model_quantities}.",
      "i" = density_hint(spec)
    ))
  }
  cli::cli_abort(c(
    "x" = "The {spec[['distribution_type']]} density
    {.val {spec[['nll_label']]}} reads {.val {name}} as its {role}, which
    names {nrow(matches)} things in the model: {.val {matches[['kind']]}}.",
    "i" = "Each name a density reads must name 1 parameter, population
    quantity, fleet prediction or data set. Rename the fleet or the data set
    that repeats it.",
    "i" = density_hint(spec)
  ))
}

#' Where to look for a density's names: the data's uncertainty column, or
#' the prior and process rows of the parameter tibble
#' @noRd
density_hint <- function(spec) {
  if (spec[["distribution_type"]] == "data") {
    "Check the uncertainty column with {.code dplyr::distinct(get_data(data),
    fleet, type, uncertainty)}."
  } else {
    "Check the prior and process rows with {.code dplyr::filter(parameters,
    !is.na(distribution_type))}."
  }
}

#' Stop when a density does not exist, or does not take its parameters
#'
#' Each of the density's own parameters (hyperparameters) must be an
#' argument of its lpdf, and every argument with no default must be given.
#' @noRd
check_density_arguments <- function(spec) {
  density_name <- cli::format_inline(
    "The {spec[['distribution_type']]} density {.val {spec[['nll_label']]}}"
  )
  family_name <- spec[["family"]]
  lpdf <- density_functions[[family_name]][["lpdf"]]
  if (is.null(lpdf)) {
    cli::cli_abort(c(
      "x" = "{density_name} uses {.val {family_name}}, which is not a FIMS
      density.",
      "i" = "The densities are {.val {names(density_functions)}}. A process
      structure is named in {.var re_structure}, such as {.val ar1}.",
      "i" = density_hint(spec)
    ))
  }
  # The first 2 arguments are the values and their expected values.
  # `osa_observed` is not a parameter of the density: model_likelihood()
  # passes the observations marked for OSA residuals.
  arguments <- as.list(formals(lpdf))[-(1:2)]
  arguments <- arguments[names(arguments) != "osa_observed"]
  given <- names(spec[["hyperparameters"]])
  not_taken <- setdiff(given, names(arguments))
  has_no_default <- vapply(
    arguments, function(argument) identical(argument, quote(expr = )),
    logical(1)
  )
  not_given <- setdiff(names(arguments)[has_no_default], given)
  if (length(not_taken) > 0 || length(not_given) > 0) {
    takes <- if (length(arguments) == 0) {
      "no parameters of its own"
    } else {
      cli::format_inline("{.val {names(arguments)}}")
    }
    problems <- c(
      if (length(not_taken) > 0) {
        cli::format_inline(
          "{density_name} gives {.val {family_name}} {.val {not_taken}}, which
          it does not take."
        )
      },
      if (length(not_given) > 0) {
        cli::format_inline(
          "{density_name} leaves out {.val {not_given}}, which
          {.val {family_name}} needs."
        )
      }
    )
    cli::cli_abort(c(
      stats::setNames(problems, rep("x", length(problems))),
      "i" = "{.val {family_name}} takes {takes}. A prior's own parameters are the
      labels of its rows, and a data set's are the names its density's
      {.var formula} gives.",
      "i" = density_hint(spec)
    ))
  }
  invisible(TRUE)
}

#' Stop when 2 data sets are compared with the same expected values
#'
#' get_estimates() lists each data set's observations on the rows of its
#' expected values. So 2 data sets cannot share them, such as a survey
#' compared with fleet1.log_catch_expected and fleet1's own catch, or 2
#' indices of spawning biomass.
#'
#' @param densities The densities, from resolve_densities().
#' @param components The data components of the schedule core, or NULL.
#' @noRd
check_shared_expected_rows <- function(densities, components = NULL) {
  expected_rows <- unlist(lapply(densities, function(density) {
    expected <- density[["expected"]][[1]]
    if (density[["distribution_type"]] != "data") {
      return(NULL)
    }
    # The rows are the fleet's, those of a data component with axis levels,
    # or the population's, as in observation_report_group() in
    # R/output_estimates.R. A fleet-level component's rows are its fleet's, so
    # its data can share them with a data set that names the fleet's prediction.
    owner <- switch(expected[["kind"]],
      fleet = expected[["fleet"]],
      observation = dplyr::if_else(
        components[[expected[["component"]]]][["is_fleet_level"]],
        expected[["fleet"]], expected[["component"]]
      ),
      population = NA_character_
    )
    if (is.null(owner)) {
      return(NULL)
    }
    # The rows of a log-scale or proportion quantity are those of its
    # natural-scale values (estimate_row_label() in R/output_estimates.R).
    row_label <- estimate_row_label(expected[["name"]])
    stats::setNames(
      if (is.na(owner)) row_label else paste(owner, row_label, sep = "."),
      density[["nll_label"]]
    )
  }))
  repeated <- unique(expected_rows[duplicated(expected_rows)])
  if (length(repeated) > 0) {
    data_sets <- names(expected_rows)[expected_rows %in% repeated]
    cli::cli_abort(c(
      "x" = "The data sets {.val {data_sets}} are compared with the same
      expected values, {.val {repeated}}.",
      "i" = "{.fn get_estimates} lists a data set's observations on the rows
      of its expected values, so each set of expected values can be compared
      with only 1 data set.",
      "i" = "Check the uncertainty column with {.code
      dplyr::distinct(get_data(data), fleet, type, uncertainty)}."
    ))
  }
  invisible(TRUE)
}

#' Stop when a density reads a module's parameter as its mean or own
#' parameter
#'
#' A density's mean and own parameters are read by flat name and are not
#' passed to the modules (module_parameter_paths() in initialize_fims()),
#' so the module would no longer get one of its parameters. A density's own
#' rows have a target_label, are Data rows, or are a process's
#' expected_mean, log_sd or logit_rho, such as the recruitment log_sd from
#' setup_default_parameters().
#'
#' @param specs Density specs, from initialize_densities() and
#'   data_density_specs().
#' @param parameter_table The parameter table from initialize_parameters().
#' @noRd
check_density_parameters <- function(specs, parameter_table) {
  is_module_row <- is.na(parameter_table[["target_label"]]) &
    !parameter_table[["module_name"]] %in% "Data" &
    !parameter_table[["label"]] %in% c(
      "expected_mean", "log_sd", "logit_rho", "logit_rho_age", "logit_rho_year"
    )
  module_parameter_names <- parameter_table[["name"]][is_module_row]
  for (spec in specs) {
    names_read <- unlist(Filter(
      is.character, c(list(spec[["expected"]]), spec[["hyperparameters"]])
    ))
    module_parameters <- intersect(names_read, module_parameter_names)
    if (length(module_parameters) > 0) {
      cli::cli_abort(c(
        "x" = "The {spec[['distribution_type']]} density
        {.val {spec[['nll_label']]}} reads {.val {module_parameters}} as its
        expected value or own parameter, but {?it is a parameter/they are
        parameters} of a module.",
        "i" = "A name a density reads as its expected value or own parameter
        is not passed to the modules, so the module would lose that
        parameter. Compare data with a fleet prediction or a population
        quantity.",
        "i" = density_hint(spec)
      ))
    }
  }
  invisible(TRUE)
}

#' The parameters a density scores, by flat name
#'
#' character(0) for a data set's density.
#' @noRd
density_targets <- function(density) {
  observed <- Filter(
    function(density_source) density_source[["kind"]] == "parameter",
    density[["observed"]]
  )
  vapply(
    observed, function(density_source) density_source[["name"]],
    character(1)
  )
}

#' Where each target's values are among the values a process density scores
#'
#' A density reads each target at its positions, or whole, and joins them
#' target by target (density_inputs()), as for the cohort deviations joined
#' to the recruitment process or correlated targets.
#'
#' @param density 1 process density of `model_data$densities`.
#' @param parameters The flat parameter list, with split parameters whole.
#' @return 1 list per target, with its flat `name`, the `positions` of its
#'   values in the target and their `index` among the joined values.
#' @noRd
density_target_values <- function(density, parameters) {
  positions <- lapply(density[["observed"]], function(density_source) {
    density_source[["positions"]] %||%
      seq_along(parameters[[density_source[["name"]]]])
  })
  ends <- cumsum(lengths(positions))
  Map(function(density_source, target_positions, end) {
    list(
      name = density_source[["name"]],
      positions = target_positions,
      index = end - length(target_positions) + seq_along(target_positions)
    )
  }, density[["observed"]], positions, ends)
}

#' Which targets of a process density have a model quantity as their mean
#'
#' The mean of log_r is the stock-recruit curve, a population quantity. The
#' cohort deviations joined to it have mean 0 (join_cohort_deviations()).
#'
#' @param density 1 process density of `model_data$densities`.
#' @return 1 logical per target, in the order of density_target_values().
#' @noRd
is_population_mean <- function(density) {
  vapply(density[["expected"]], function(density_source) {
    density_source[["kind"]] == "population"
  }, logical(1))
}
