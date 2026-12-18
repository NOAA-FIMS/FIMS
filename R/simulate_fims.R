# Simulation from a fitted model, and a simulation self-test
#
# simulate_fims() draws new data from the model's predictions at the fitted
# values, in plain R. Each density has a matching draw function, or NULL if
# it cannot be simulated (density_functions in R/distributions.R), and the
# predictions come from model_predictions(), the same code the likelihood
# uses. Random effects are either kept at their fitted values (simulation
# conditional on them) or redrawn from their process densities first. The
# simulated data come back in the FIMSFrame input format, ready for
# FIMSFrame() and initialize_fims().
#
# Why not RTMB's obj$simulate(): it records a simulated observation only when
# every element is drawn and a variable with the observation's name is on the
# call stack, so subsets (missing years), helper functions and row-by-row
# compositions are silently dropped. Writing the likelihoods around those
# rules would cost readability.
#
# run_fims_self_test() simulates data, refits with the same parameter tibble,
# and reports convergence and relative errors.

#' Simulate data sets from a fitted model
#'
#' @param fit A FIMSFit from fit_fims().
#' @param number_of_simulations Number of data sets.
#' @param random_effects "keep" to hold random effects at their fitted values,
#'   or "redraw" to draw new ones from their densities.
#' @return A list with 1 element per data set. Each has `data` (a tibble for
#'   FIMSFrame()), `parameters` (the flat parameter list used) and `truth`
#'   (the model's predictions at those values).
#' @keywords diagnostics
#' @export
#' @examples
#' \dontrun{
#' data("data_big")
#' data_4_model <- FIMSFrame(data_big)
#' fit <- setup_default_parameters(data = data_4_model) |>
#'   initialize_fims(data = data_4_model) |>
#'   fit_fims(optimize = TRUE)
#'
#' # 2 data sets, with the random effects held at their fitted values
#' simulations <- simulate_fims(fit, number_of_simulations = 2)
#'
#' # Refit the model to the first data set
#' refit <- FIMSFrame(simulations[[1]][["data"]]) |>
#'   initialize_fims(parameters = get_input(fit)[["tibble"]]) |>
#'   fit_fims(optimize = TRUE)
#' }
simulate_fims <- function(fit, number_of_simulations = 1,
                          random_effects = c("keep", "redraw")) {
  random_effects <- match.arg(random_effects)
  input <- get_input(fit)
  obj <- get_obj(fit)
  fitted_parameters <- obj[["env"]][["parList"]](par = obj[["env"]][["last.par.best"]])
  lapply(seq_len(number_of_simulations), function(i) {
    parameters <- fitted_parameters
    if (random_effects == "redraw") {
      parameters <- redraw_random_effects(parameters, input)
    }
    truth <- model_predictions(parameters, input[["model_data"]])
    list(
      data = write_simulated_data(input, draw_observations(truth, input[["model_data"]])),
      parameters = parameters,
      truth = truth
    )
  })
}

#' New random effects from their process densities
#'
#' Only processes whose values are random effects are redrawn. A penalized
#' process (fixed effects) keeps its fitted values, as do all other
#' parameters. Constant values keep theirs (see process_densities()), and so
#' does the first estimated value of a random walk, a fixed effect.
#' @noRd
redraw_random_effects <- function(parameters, input) {
  splits <- input[["model_data"]][["split_parameters"]]
  whole <- assemble_split_parameters(parameters, splits)
  is_sem <- vapply(input[["model_data"]][["densities"]], function(density) {
    density[["distribution_type"]] == "sem"
  }, logical(1))
  if (any(is_sem)) {
    cli::cli_abort(c(
      "x" = "Cannot redraw the random effects of a model with an SEM.",
      "i" = "The SEM's covariates and processes would need to be drawn
      together, which is not implemented.",
      "i" = "Use {.code simulate_fims(fit, random_effects = \"keep\")}."
    ))
  }
  for (density in input[["model_data"]][["densities"]]) {
    if (density[["distribution_type"]] != "process") {
      next
    }
    # A process scores 1 parameter.
    target <- density_targets(density)
    is_random <- target %in% input[["random"]] ||
      paste0(target, "|random") %in% input[["random"]]
    if (!is_random) {
      next
    }
    if (density[["expected"]][[1]][["kind"]] == "population") {
      cli::cli_abort(c(
        "x" = "Cannot redraw {.val {target}}.",
        "i" = "Its mean depends on the population it drives, so it cannot be
        drawn before the population.",
        "i" = "Use {.code simulate_fims(fit, random_effects = \"keep\")}."
      ))
    }
    inputs <- density_inputs(density, whole, model = NULL, model_data = NULL)
    drawn <- do.call(
      density_draw(density),
      c(
        list(inputs[["observed"]], inputs[["expected"]]),
        inputs[["hyperparameters"]]
      )
    )
    positions <- density[["observed"]][[1]][["positions"]]
    if (!is.null(positions)) {
      drawn <- replace(whole[[target]], positions, drawn)
    }
    if (utils::hasName(splits, target)) {
      parameters[[paste0(target, "|random")]] <-
        as.vector(drawn)[splits[[target]][["random"]]]
    } else {
      parameters[[target]] <- drawn
    }
  }
  parameters
}

#' New observations for every data set, from the model's predictions
#'
#' @return A list by data set name (e.g., "fleet1_catch"), each the shape of
#'   that data set's observations.
#' @noRd
draw_observations <- function(model, model_data) {
  draws <- list()
  for (density in model_data[["densities"]]) {
    if (density[["distribution_type"]] != "data") {
      next
    }
    inputs <- density_inputs(density, model[["parameters"]], model, model_data)
    # The data set's name, which write_simulated_data() reads.
    draws[[density[["observed"]][[1]][["name"]]]] <- do.call(
      density_draw(density),
      c(
        list(inputs[["observed"]], inputs[["expected"]]),
        inputs[["hyperparameters"]]
      )
    )
  }
  draws
}

#' A density's draw function, stopping when it has none
#' @noRd
density_draw <- function(density) {
  draw <- density_functions[[density[["family"]]]][["draw"]]
  if (is.null(draw)) {
    cli::cli_abort(c(
      "x" = "The {density[['distribution_type']]} density
      {.val {density[['nll_label']]}} uses {.val {density[['family']]}},
      which has no draw function, so it cannot be simulated.",
      "i" = "A density is simulated with the {.var draw} function of its
      entry in {.var density_functions} (R/distributions.R).",
      "i" = "Check it with {.code
      FIMS:::density_functions[[\"{density[['family']]}\"]][[\"draw\"]]}."
    ))
  }
  draw
}

#' Put simulated observations into a copy of the model's data tibble
#'
#' Each data set's simulated values are put on its data rows: its reader
#' gave the position of each row's value (`read` in its entry). A row is
#' found by fleet, type, year, age, length and every other column, such as an
#' axis or a data type's key. Compositions given as proportions are returned
#' as proportions of the simulated row total. Values that were missing stay
#' as they were.
#' @noRd
write_simulated_data <- function(input, simulated) {
  data <- get_data(input[["frame"]])
  key_columns <- c(
    intersect(c("fleet", "type", "timing", "age", "length"), names(data)),
    setdiff(names(data), data_columns)
  )
  # A separator no value holds, so rows that differ in any key column never
  # paste to the same key.
  row_key <- function(rows) do.call(paste, c(rows[key_columns], sep = "\r"))
  data_keys <- row_key(data)
  for (data_set in input[["model_data"]][["likelihoods"]]) {
    values <- simulated[[data_set[["name"]]]]
    # A covariate is not a fleet's data set, so it has no reader's rows. It
    # is simulated on its standardized scale, and its data are in their own
    # units (read_covariates()).
    if (data_set[["data_type"]] == "covariate") {
      is_row <- which(
        data[["fleet"]] %in% data_set[["fleet"]] & data[["type"]] == "covariate"
      )
      year <- data[["timing"]][is_row] - get_start_year(input[["frame"]]) + 1
      new_values <- as.vector(values)[year] * data_set[["scale"]] +
        data_set[["center"]]
      data[["observed"]][is_row] <- dplyr::coalesce(
        new_values, data[["observed"]][is_row]
      )
      next
    }
    rows <- data_set[["rows"]]
    positions <- data_set[["positions"]]
    new_values <- flatten_by_year(values)[positions]
    is_composition <-
      observation_types()[[data_set[["data_type"]]]][["composition"]]
    if (is_composition) {
      # The matrix row of each value: a year, or a year and length bin.
      row_totals <- rowSums(values)[(positions - 1) %/% ncol(values) + 1]
      new_values <- dplyr::if_else(
        rows[["unit"]] == "proportion", new_values / row_totals, new_values
      )
    }
    data_row <- match(row_key(rows), data_keys)
    # A data set by axis level has -999 rows that fill its years, which are
    # not in the data. Their values are NA.
    has_row <- !is.na(data_row)
    n_lost <- sum(!has_row & !is.na(new_values))
    if (n_lost > 0) {
      cli::cli_abort(c(
        "x" = "{.val {data_set[['name']]}} has {n_lost} simulated value{?s}
        with no data row.",
        "i" = "The reader of {.val {data_set[['data_type']]}} data must give
        its data rows in {.var rows}, unchanged. See \"Data types\" in
        {.file R/observations.R}."
      ))
    }
    data[["observed"]][data_row[has_row]] <- dplyr::coalesce(
      new_values, rows[["observed"]]
    )[has_row]
  }
  data
}

#' Simulation self-test: simulate, refit, and compare with the truth
#'
#' Each data set is drawn after a call to set.seed(), so the self-test
#' changes the state of the random number generator for the rest of the
#' session.
#'
#' @param fit A FIMSFit from fit_fims().
#' @param number_of_simulations Number of simulated data sets.
#' @param random_effects "keep" or "redraw", as in simulate_fims().
#' @param seed Seed for the data sets: data set i uses seed + i.
#' @return A tibble with 1 row per data set: convergence (nlminb code 0
#'   and maximum gradient at most 0.01), and relative errors in
#'   terminal spawning biomass, terminal depletion, mean recruitment and the
#'   largest relative error in spawning biomass over all years.
#' @keywords diagnostics
#' @export
#' @examples
#' \dontrun{
#' data("data_big")
#' data_4_model <- FIMSFrame(data_big)
#' fit <- setup_default_parameters(data = data_4_model) |>
#'   initialize_fims(data = data_4_model) |>
#'   fit_fims(optimize = TRUE)
#'
#' # Simulate and refit 5 data sets, then look at the relative errors
#' self_test <- run_fims_self_test(fit, number_of_simulations = 5)
#' summary(self_test[["relative_error_terminal_spawning_biomass"]])
#' }
run_fims_self_test <- function(fit, number_of_simulations = 10,
                               random_effects = c("keep", "redraw"), seed = 20261106) {
  random_effects <- match.arg(random_effects)
  input <- get_input(fit)
  rows <- lapply(seq_len(number_of_simulations), function(i) {
    set.seed(seed + i)
    simulation <- simulate_fims(fit, 1, random_effects)[[1]]
    truth <- simulation[["truth"]][["population"]]
    refit <- tryCatch(
      suppressWarnings(FIMSFrame(simulation[["data"]])) |>
        initialize_fims(parameters = input[["tibble"]]) |>
        fit_fims(get_sd = FALSE, number_of_loops = 1),
      error = function(e) e
    )
    if (inherits(refit, "error")) {
      return(tibble::tibble(
        simulation = i, converged = FALSE, note = conditionMessage(refit)
      ))
    }
    obj <- get_obj(refit)
    estimate <- model_predictions(
      obj[["env"]][["parList"]](par = obj[["env"]][["last.par.best"]]),
      get_input(refit)[["model_data"]]
    )[["population"]]
    terminal <- length(truth[["spawning_biomass"]])
    relative_error <- function(name, index = seq_along(truth[[name]])) {
      estimate[[name]][index] / truth[[name]][index] - 1
    }
    tibble::tibble(
      simulation = i,
      converged = get_opt(refit)[["convergence"]] == 0 &&
        get_max_gradient(refit) <= 0.01,
      max_gradient = get_max_gradient(refit),
      relative_error_terminal_spawning_biomass =
        relative_error("spawning_biomass", terminal),
      relative_error_terminal_depletion =
        relative_error("spawning_biomass_ratio", terminal),
      relative_error_mean_recruitment = mean(estimate[["expected_recruitment"]]) /
        mean(truth[["expected_recruitment"]]) - 1,
      max_abs_relative_error_spawning_biomass =
        max(abs(relative_error("spawning_biomass"))),
      note = ""
    )
  })
  dplyr::bind_rows(rows)
}
