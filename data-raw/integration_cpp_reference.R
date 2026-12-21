#' Reference values from the C++ build of FIMS
#'
#' Saves C++ FIMS results to
#' tests/testthat/fixtures/integration_cpp_reference.RDS: the objective, its
#' gradient and every report for each C++ form and likelihood family, at the
#' starting values and at 1 perturbed point, and 1 fit. The tests in
#' test-integration-cpp-reference.R check that the RTMB model gives the same
#' numbers. Run it again with `cpp_sha` set to the last commit with C++ FIMS,
#' so these values stay the reference for the RTMB model once the C++ code is
#' removed.
#'
#' @details
#' * Run from the package root in a new R session:
#'   `Rscript --vanilla data-raw/integration_cpp_reference.R`.
#'   Both builds are called FIMS, so the C++ build cannot be loaded in a
#'   session that has loaded this package.
#' * The C++ build is installed from `cpp_sha` in this repository's history
#'   into a temporary library, which takes a few minutes. To skip that, set
#'   the environment variable FIMS_CPP_LIBRARY to a library that already has
#'   FIMS built from `cpp_sha`.
#' * Configurations, all on `data_big`. Each keeps the data and the parameter
#'   tibble C++ FIMS was given.
#'   * `default`: setup_default_parameters(): logistic selectivity and
#'     maturity, empirical weight at age, Beverton-Holt recruitment with
#'     recruitment deviations (`log_devs`) as random effects, lognormal catch
#'     and index, and multinomial age and length compositions. Also saves the
#'     Laplace approximation.
#'   * `von_bertalanffy`: the defaults without weight-at-age data, so growth
#'     is von Bertalanffy-Schnute with a growth-derived age-to-length key.
#'   * `double_logistic`: double logistic selectivity for fleet1.
#'   * `age_specific`: age-specific selectivity for survey1.
#'   * `selectivity_by_year`: the fleet1 inflection point estimated in each
#'     year.
#'   * `log_r`: log recruitment (`log_r`) as random effects in place of the
#'     deviations, starting at `log_rzero`. Also saves the Laplace
#'     approximation.
#'   * `normal`: normal catch and index. The sd of each row is its observed
#'     value times the sdlog of the default, so each row keeps about the same
#'     CV. The survey q starts at its operating-model value.
#'   * `in_numbers`: the catch and the index read as numbers of fish, not
#'     weight.
#'   * `inputs_by_year`: weight at age that grows by 1% a year, and M that
#'     differs in each age and year. In `data_big` both are the same in every
#'     year, so a value read from the wrong year would still match.
#'   * `missing_compositions`: no fleet1 age or length composition in year 3.
#'   * `ageing_error`: ageing error matrices for the age compositions. Every
#'     fleet reads each age correctly with probability 0.7 and 1 year too old
#'     with probability 0.3, and the plus group correctly. fleet1, and every
#'     fleet in year 10, read ages without error. This checks that a matrix
#'     for 1 fleet or 1 year takes precedence over the matrix for every fleet
#'     and year.
#'   * `multinomial_offsets`: the defaults with the multinomial offsets C++
#'     FIMS uses when a formula gives none, 1e-5 for each, which the RTMB
#'     multinomial also uses. These are the composition likelihoods C++ FIMS
#'     users get by default, which cannot be recorded once the C++ code is
#'     gone.
#'   * `fixed_effects_fit`: the operating-model values with recruitment
#'     deviations as fixed effects (fit_age_length_comp_fixed_effects in
#'     tests/testthat/helper-integration-tests-setup-run.R), fit with
#'     fit_fims().
#' * Every configuration but `multinomial_offsets` sets both multinomial
#'   offsets to 0.
#' * The perturbed point adds a uniform draw between -0.1 and 0.1 to each
#'   estimated value. Default starting values repeat, such as -3 for
#'   log_Fmort in every year, so a value read from the wrong year or age would
#'   still match at the starting values but not at the perturbed point.
#' * Parameters are keyed by `module_name`, `fleet`, `label` and their
#'   position among the estimated values of that parameter, the vocabulary of
#'   the parameter tibble, because C++ and RTMB order and name them
#'   differently.
#'

# The C++ FIMS commit the reference values come from.
cpp_sha <- "4cf3258367b04c58496c015cfba0fdba30d90c00"

###############################################################################
# Load the C++ build
###############################################################################
if ("FIMS" %in% loadedNamespaces()) {
  cli::cli_abort("Run this script in a new R session, with FIMS not loaded.")
}
cpp_library <- Sys.getenv("FIMS_CPP_LIBRARY")
if (!nzchar(cpp_library)) {
  build_dir <- tempfile("fims-cpp-")
  source_dir <- file.path(build_dir, "FIMS")
  cpp_library <- file.path(build_dir, "library")
  dir.create(source_dir, recursive = TRUE)
  dir.create(cpp_library)
  archive <- file.path(build_dir, "FIMS.tar")
  status <- system2(
    "git",
    c("archive", "--format=tar", paste0("--output=", archive), cpp_sha)
  )
  if (status != 0) {
    cli::cli_abort(c(
      "x" = "{.code git archive} failed for {.val {cpp_sha}}.",
      "i" = "Fetch NOAA-FIMS main so the commit exists in this repository."
    ))
  }
  utils::untar(archive, exdir = source_dir)
  utils::install.packages(
    source_dir,
    lib = cpp_library, repos = NULL, type = "source"
  )
}
.libPaths(c(cpp_library, .libPaths()))
library(FIMS)
library(dplyr)
# CreateTMBModel() exists only in the C++ build.
if (!exists("CreateTMBModel", envir = asNamespace("FIMS"))) {
  cli::cli_abort(
    "The FIMS in {.path {find.package('FIMS')}} is not the C++ build."
  )
}

###############################################################################
# Helper functions
###############################################################################
# Key each C++ parameter by the columns of the parameter tibble.
#
# C++ FIMS names each estimated value
# "<module>.<module id>.<label>.<parameter id>". Selectivity and Fleet module
# ids follow the fleet order of the tibble, because initialize_fims() creates 1
# of each per fleet, in that order. The recruitment log_sd belongs to the
# recruitment process's dnorm module. Growth parameters keep their
# natural-scale labels, as in the tibble, though they are estimated on a log,
# logit or log-difference scale.
cpp_parameter_keys <- function(cpp_names, fleets) {
  parts <- strsplit(cpp_names, ".", fixed = TRUE)
  module <- purrr::map_chr(parts, 1)
  module_id <- as.integer(purrr::map_chr(parts, 2))
  label <- purrr::map_chr(parts, 3)
  known_modules <- c(
    "Selectivity", "Fleet", "Recruitment", "Population", "Growth",
    "Maturity", "dnorm"
  )
  # Only the recruitment process has an estimated dnorm parameter in these
  # configurations.
  has_key <- module %in% known_modules &
    (module != "dnorm" | (label == "log_sd" & sum(module == "dnorm") == 1))
  if (!all(has_key)) {
    cli::cli_abort("No key for C++ parameters {.val {cpp_names[!has_key]}}.")
  }
  tibble::tibble(
    module_name = if_else(module == "dnorm", "Recruitment", module),
    fleet = if_else(
      module %in% c("Selectivity", "Fleet"), fleets[module_id], NA_character_
    ),
    label = label
  ) |>
    # The C++ vector lists the values of a parameter in tibble row order
    # (year, then age), so position counts them in that order.
    mutate(position = seq_len(n()), .by = c(module_name, fleet, label))
}

# Every estimated value of a C++ objective, keyed and labeled fixed or random.
cpp_parameters <- function(obj, parameters) {
  par <- obj[["par"]]
  is_random <- names(par) == "re"
  cpp_names <- character(length(par))
  cpp_names[!is_random] <- names(FIMS::get_parameter_names(par[!is_random]))
  if (any(is_random)) {
    cpp_names[is_random] <- names(FIMS::get_random_names(par[is_random]))
  }
  fleets <- parameters[["fleet"]] |>
    unique() |>
    stats::na.omit()
  cpp_parameter_keys(cpp_names, fleets) |>
    mutate(
      estimation = if_else(is_random, "random_effects", "fixed_effects"),
      value = unname(par)
    )
}

# The objective, its gradient and every report at the given parameter values.
# Each report is a list with 1 element per population or fleet, stored as 1
# vector.
cpp_point <- function(obj, parameter_values) {
  report <- obj[["report"]](parameter_values)
  list(
    jnll = obj[["fn"]](parameter_values),
    gradient = as.vector(obj[["gr"]](parameter_values)),
    nll_components = report[["nll_components"]],
    reports = purrr::map(
      report, \(quantity) unlist(quantity, use.names = FALSE)
    )
  )
}

# The joint objective, with every parameter treated as fixed (random = NULL)
# so the gradient covers the random effects, at the starting values and at
# the perturbed point. With laplace = TRUE, also the Laplace approximation of
# the marginal likelihood (random effects integrated out) and its gradient at
# the fixed effects of both points.
cpp_configuration <- function(data, parameters, laplace = FALSE) {
  frame <- FIMSFrame(data)
  input <- initialize_fims(parameters = parameters, data = frame)
  obj <- TMB::MakeADFun(
    data = list(), parameters = input[["parameters"]], random = NULL,
    DLL = "FIMS", silent = TRUE
  )
  values <- cpp_parameters(obj, parameters) |>
    rename(start = value)
  set.seed(1)
  values[["perturbed"]] <- values[["start"]] +
    stats::runif(nrow(values), -0.1, 0.1)
  configuration <- list(
    data = data,
    parameters = parameters,
    values = values,
    start = cpp_point(obj, values[["start"]]),
    perturbed = cpp_point(obj, values[["perturbed"]])
  )
  clear()
  if (laplace) {
    input <- initialize_fims(parameters = parameters, data = frame)
    obj <- TMB::MakeADFun(
      data = list(), parameters = input[["parameters"]], random = "re",
      DLL = "FIMS", silent = TRUE
    )
    # The fixed effects come first in the joint vector, in the same order.
    is_fixed <- values[["estimation"]] == "fixed_effects"
    configuration[["laplace"]] <- purrr::map(
      c(start = "start", perturbed = "perturbed"),
      \(point) {
        fixed_effects <- values[[point]][is_fixed]
        list(
          objective = obj[["fn"]](fixed_effects),
          gradient = as.vector(obj[["gr"]](fixed_effects))
        )
      }
    )
    clear()
  }
  configuration
}

# Both multinomial offsets set to 0 in every multinomial formula.
with_zero_offsets <- function(data) {
  is_multinomial <- grepl("dmultinom", data[["uncertainty"]], fixed = TRUE)
  data[["uncertainty"]][is_multinomial] <- sub(
    "\\)\\s*$", ", offset_expected = 0, offset_observed = 0)",
    data[["uncertainty"]][is_multinomial]
  )
  data
}

# CI runners give 1 of 2 fixed-effect fits, which differ by up to about 6e-6
# relative to the larger of each value and 1. Saving the fixture only when a
# value moves by more than 1e-4 on that scale, the tolerance of the refit test
# in test-integration-cpp-reference.R for estimates, keeps pull requests from
# carrying floating-point noise. The objective must match to 1e-8, also as in
# the refit test. Delete the fixture to force a save.
values_changed <- function(new_values, saved_values, tolerance) {
  # Relative difference above 1 and absolute difference below 1.
  allowed_difference <- tolerance * pmax(abs(saved_values), 1)
  !identical(is.na(new_values), is.na(saved_values)) ||
    any(abs(new_values - saved_values) > allowed_difference, na.rm = TRUE)
}

reference_changed <- function(reference, file) {
  if (!file.exists(file)) {
    return(TRUE)
  }
  saved <- readRDS(file)
  # Everything but the fit and the session comes from fixed parameter values.
  # These runs do not use the optimizer, so they match across runners.
  is_fixed_point <- !names(reference) %in% c("fixed_effects_fit", "session")
  if (!isTRUE(all.equal(
    reference[is_fixed_point],
    saved[!names(saved) %in% c("fixed_effects_fit", "session")],
    tolerance = sqrt(.Machine[["double.eps"]])
  ))) {
    return(TRUE)
  }
  fit <- reference[["fixed_effects_fit"]]
  saved_fit <- saved[["fixed_effects_fit"]]
  if (!identical(names(fit), names(saved_fit)) ||
    !identical(fit[["parameters"]], saved_fit[["parameters"]])) {
    return(TRUE)
  }
  for (table in c("values", "derived")) {
    new_table <- fit[[table]]
    saved_table <- saved_fit[[table]]
    if (!identical(names(new_table), names(saved_table))) {
      return(TRUE)
    }
    is_value <- purrr::map_lgl(new_table, is.double)
    if (!identical(new_table[!is_value], saved_table[!is_value])) {
      return(TRUE)
    }
    for (column in names(new_table)[is_value]) {
      if (values_changed(new_table[[column]], saved_table[[column]], 1e-4)) {
        return(TRUE)
      }
    }
  }
  # max_gradient is near 0 at the optimum, so its difference between runners
  # is large relative to its value and it is not compared.
  values_changed(fit[["objective"]], saved_fit[["objective"]], 1e-8)
}

###############################################################################
# Configurations
###############################################################################
data("data_big", package = "FIMS")
data_zero_offsets <- with_zero_offsets(data_big)
data_4_model <- FIMSFrame(data_zero_offsets)
parameters_default <- setup_default_parameters(data = data_4_model)
years <- get_start_year(data_4_model):get_end_year(data_4_model)
# The operating-model values from the Model Comparison Project, as in
# prepare_test_data() in tests/testthat/helper-integration-tests-setup-run.R.
load(file.path("tests", "testthat", "fixtures", "integration_test_data.RData"))
om_input <- om_input_list[[1]]
om_output <- om_output_list[[1]]

## Defaults ----
default <- cpp_configuration(
  data_zero_offsets, parameters_default,
  laplace = TRUE
)

## von Bertalanffy-Schnute growth ----
# Without weight-at-age data, setup_default_parameters() chooses
# von Bertalanffy-Schnute growth (choose_default_Growth_module_type()).
data_von_bertalanffy <- filter(data_zero_offsets, type != "weight_at_age")
von_bertalanffy <- cpp_configuration(
  data_von_bertalanffy,
  setup_default_parameters(data = FIMSFrame(data_von_bertalanffy))
)

## Selectivity forms ----
with_selectivity <- function(fleet_name, module_type) {
  parameters_default |>
    filter(!(module_name == "Selectivity" & fleet %in% fleet_name)) |>
    bind_rows(
      setup_default_Selectivity(
        data = data_4_model, fleet = fleet_name, module_type = module_type
      )
    )
}
double_logistic <- cpp_configuration(
  data_zero_offsets, with_selectivity("fleet1", "DoubleLogistic")
)
age_specific <- cpp_configuration(
  data_zero_offsets, with_selectivity("survey1", "AgeSpecific")
)

## Selectivity by year ----
is_inflection_point <- parameters_default[["module_name"]] == "Selectivity" &
  parameters_default[["fleet"]] %in% "fleet1" &
  parameters_default[["label"]] == "inflection_point"
inflection_point_by_year <- parameters_default[is_inflection_point, ] |>
  slice(rep(1, length(years))) |>
  mutate(timing = years)
selectivity_by_year <- cpp_configuration(
  data_zero_offsets,
  bind_rows(
    parameters_default[!is_inflection_point, ], inflection_point_by_year
  )
)

## Log recruitment as random effects ----
log_rzero <- parameters_default |>
  filter(label == "log_rzero") |>
  pull(value)
log_r <- cpp_configuration(
  data_zero_offsets,
  parameters_default |>
    mutate(
      is_log_devs = module_name == "Recruitment" & label == "log_devs",
      value = if_else(is_log_devs, log_rzero, value),
      label = if_else(is_log_devs, "log_r", label)
    ) |>
    select(-is_log_devs),
  laplace = TRUE
)

## Normal catch and index ----
is_lognormal <- data_zero_offsets[["type"]] %in% c("catch", "index")
sdlog <- as.numeric(sub(
  ".*sdlog = *([-+0-9.eE]+).*", "\\1",
  data_zero_offsets[["uncertainty"]][is_lognormal]
))
data_normal <- data_zero_offsets
data_normal[["uncertainty"]][is_lognormal] <- paste0(
  "~ dnorm(mean = ", data_normal[["type"]][is_lognormal], "_expected, sd = ",
  data_normal[["observed"]][is_lognormal] * sdlog, ")"
)
# At the default q of 1 the expected index is millions of times the observed
# index. With an sd that is a fraction of the observed value, the index alone
# would then set the objective.
normal <- cpp_configuration(
  data_normal,
  rows_update(
    parameters_default,
    tibble::tibble(
      fleet = "survey1",
      label = "log_q",
      value = log(om_output[["survey_q"]][["survey1"]])
    ),
    by = c("fleet", "label")
  )
)

## Catch and index in numbers ----
in_numbers <- cpp_configuration(
  mutate(
    data_zero_offsets,
    unit = if_else(type %in% c("catch", "index"), "number", unit)
  ),
  parameters_default
)

## Inputs that change by year ----
data_inputs_by_year <- data_zero_offsets |>
  mutate(
    observed = if_else(
      type == "weight_at_age", observed * (1 + 0.01 * (timing - 1)), observed
    )
  )
is_log_M <- parameters_default[["label"]] == "log_M"
set.seed(2)
parameters_inputs_by_year <- parameters_default
parameters_inputs_by_year[["value"]][is_log_M] <- log(0.2) +
  stats::runif(sum(is_log_M), -0.1, 0.1)
inputs_by_year <- cpp_configuration(
  data_inputs_by_year, parameters_inputs_by_year
)

## Missing compositions ----
missing_compositions <- cpp_configuration(
  filter(
    data_zero_offsets,
    !(type %in% c("age_comp", "length_comp") & fleet == "fleet1" & timing == 3)
  ),
  parameters_default
)

## Ageing error ----
ages <- get_ages(data_4_model)
n_ages <- length(ages)
# Rows are true ages and columns are observed ages. The matrix is not
# symmetric, so using it transposed would give different compositions.
reads_older <- diag(0.7, n_ages)
reads_older[cbind(1:(n_ages - 1), 2:n_ages)] <- 0.3
reads_older[n_ages, n_ages] <- 1
ageing_error_rows <- function(matrix, fleet = NA_character_,
                              timing = NA_real_) {
  tibble::tibble(
    type = "ageing_error",
    fleet = fleet,
    age = rep(ages, times = n_ages),
    length = NA_real_,
    timing = timing,
    observed = as.vector(t(matrix)),
    unit = "proportion",
    uncertainty = as.character(rep(ages, each = n_ages))
  )
}
ageing_error <- cpp_configuration(
  bind_rows(
    data_zero_offsets,
    ageing_error_rows(reads_older),
    ageing_error_rows(diag(n_ages), fleet = "fleet1"),
    ageing_error_rows(diag(n_ages), timing = years[10])
  ),
  parameters_default
)

## Multinomial offsets ----
multinomial_offsets <- cpp_configuration(data_big, parameters_default)

## Fixed-effect fit ----
n_years <- get_n_years(data_4_model)
parameters_fixed_effects <- parameters_default |>
  rows_update(
    tibble::tibble(
      fleet = "fleet1",
      label = "log_Fmort",
      timing = seq_len(n_years),
      value = log(om_output[["f"]])
    ),
    by = c("fleet", "label", "timing")
  ) |>
  rows_update(
    tibble::tibble(
      fleet = "survey1",
      label = c("inflection_point", "slope", "log_q"),
      value = c(1.5, 2, log(om_output[["survey_q"]][["survey1"]]))
    ),
    by = c("fleet", "label")
  ) |>
  rows_update(
    tibble::tibble(
      label = "log_devs",
      timing = 2:n_years,
      value = om_input[["logR.resid"]][-1]
    ),
    by = c("label", "timing")
  ) |>
  rows_update(
    tibble::tibble(
      module_name = "Maturity",
      label = c("inflection_point", "slope"),
      value = c(om_input[["A50.mat"]], om_input[["slope.mat"]])
    ),
    by = c("module_name", "label")
  ) |>
  rows_update(
    tibble::tibble(
      label = "log_init_naa",
      age = seq_len(get_n_ages(data_4_model)),
      value = log(om_output[["N.age"]][1, ])
    ),
    by = c("label", "age")
  ) |>
  # Recruitment deviations are fixed effects, and their log_sd is held
  # constant at the operating-model value.
  mutate(
    estimation_type = if_else(
      label == "log_devs" & module_type == "BevertonHolt",
      "fixed_effects",
      estimation_type
    )
  ) |>
  rows_update(
    tibble::tibble(
      module_name = "Recruitment",
      label = "log_sd",
      estimation_type = "constant",
      value = log(om_input[["logR_sd"]])
    ),
    by = c("module_name", "label")
  )

fit <- parameters_fixed_effects |>
  initialize_fims(data = data_4_model) |>
  fit_fims(optimize = TRUE)
obj <- get_obj(fit)
opt <- get_opt(fit)
sdreport <- get_sdreport(fit)
fit_values <- cpp_parameters(obj, parameters_fixed_effects) |>
  mutate(
    estimate = unname(opt[["par"]]),
    standard_error = unname(sqrt(diag(sdreport[["cov.fixed"]])))
  )
# Derived quantities whose standard errors support management advice.
derived_names <- c(
  "spawning_biomass", "spawning_biomass_ratio", "biomass",
  "expected_recruitment"
)
derived <- tibble::tibble(
  name = names(sdreport[["value"]]),
  value = unname(sdreport[["value"]]),
  standard_error = unname(sdreport[["sd"]])
) |>
  filter(name %in% derived_names) |>
  mutate(position = seq_len(n()), .by = name)
fixed_effects_fit <- list(
  data = data_zero_offsets,
  parameters = parameters_fixed_effects,
  values = fit_values,
  objective = opt[["objective"]],
  max_gradient = max(abs(obj[["gr"]](opt[["par"]]))),
  derived = derived
)
clear()

###############################################################################
# Save
###############################################################################
integration_cpp_reference <- list(
  cpp_sha = cpp_sha,
  cpp_version = as.character(utils::packageVersion("FIMS")),
  session = list(
    r = R.version.string,
    platform = R.version[["platform"]],
    tmb = as.character(utils::packageVersion("TMB")),
    matrix = as.character(utils::packageVersion("Matrix"))
  ),
  default = default,
  von_bertalanffy = von_bertalanffy,
  double_logistic = double_logistic,
  age_specific = age_specific,
  selectivity_by_year = selectivity_by_year,
  log_r = log_r,
  normal = normal,
  in_numbers = in_numbers,
  inputs_by_year = inputs_by_year,
  missing_compositions = missing_compositions,
  ageing_error = ageing_error,
  multinomial_offsets = multinomial_offsets,
  fixed_effects_fit = fixed_effects_fit
)

fixture_file <- file.path(
  "tests", "testthat", "fixtures", "integration_cpp_reference.RDS"
)
# xz makes the file about a third of the default gzip size.
if (reference_changed(integration_cpp_reference, fixture_file)) {
  saveRDS(integration_cpp_reference, file = fixture_file, compress = "xz")
}
