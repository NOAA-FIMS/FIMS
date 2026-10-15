# Developers: ----

# This file defines the parent class of FIMSFit and its potential children. The
# class is an S4 class with accessors and validators but no setters. For more
# details on how to create an S4 class in FIMS please see R/fimsframe.R

# TODO: ----

# TODO: Fix "no metadata object found to revise superClass" in sdreportOrList
# TODO: Write more validity checks for FIMSFit
# TODO: Better document the return of [get_estimates()], i.e., columns
# TODO: Make a helper function to add lower and upper CI for users in estimates

# methods::setClass: ----

# Need to use an S3 class for the following S4 class
methods::setOldClass(Classes = "package_version")
methods::setOldClass(Classes = "difftime")
methods::setOldClass(Classes = "sdreport")
# Join sdreport and list into a class in case the sdreport is not created
methods::setClassUnion("sdreportOrList", members = c("sdreport", "list"))

methods::setClass(
  Class = "FIMSFit",
  slots = c(
    input = "list",
    obj = "list",
    opt = "list",
    max_gradient = "numeric",
    gradient = "numeric",
    report = "list",
    sdreport = "sdreportOrList",
    number_of_parameters = "integer",
    run_time = "difftime",
    version = "package_version",
    model_output = "character",
    convergence = "data.frame"
  )
)

# methods::setMethod: printers ----
# TODO: add `get_report`, `get_opt`, etc. to the list of available slots in show()?
methods::setMethod(
  f = "show",
  signature = "FIMSFit",
  definition = function(object) {
    cli::cli_inform(c(
      "i" = "The object is of the class FIMSFit v.{get_version(object)}",
      "i" = "The slots can be accessed using {.fn get_*} functions, e.g.,",
      "*" = "{.fn get_model_output}",
      "*" = "{.fn get_obj}",
      "*" = "{.fn get_version}",
      "i" = "The following slots are available: {methods::slotNames(object)}.",
      "i" = "Use {.fn print} to see a summary of the fit."
    ))
  }
)

methods::setMethod(
  f = "print",
  signature = "FIMSFit",
  definition = function(x) {
    rt <- as.numeric(x@run_time[["time_total"]], units = "secs")
    ru <- "seconds"
    if (rt > 60 * 60 * 24) {
      rt <- rt / (60 * 60 * 24)
      ru <- "days"
    } else if (rt > 60 * 60) {
      rt <- rt / (60 * 60)
      ru <- "hours"
    } else if (rt > 60) {
      rt <- rt / 60
      ru <- "minutes"
    }

    number_of_parameters <- paste(
      names(x@number_of_parameters),
      x@number_of_parameters,
      sep = "="
    )
    total_parameters <- sum(x@number_of_parameters)
    all_parameters_info <- c(number_of_parameters, paste(
      "total",
      total_parameters,
      sep = "="
    ))
    div_digit <- cli::cli_div(theme = list(.val = list(digits = 5)))
    terminal_sb <- sapply(
      x@report[["spawning_biomass"]],
      function(y) utils::tail(y, 1)
    )
    # The overall status is the most severe check, so a failed check cannot be
    # missed at the top of the summary.
    convergence <- get_convergence(x)
    severity_levels <- c("OK", "NOTE", "WARN", "FAIL")
    convergence_status <- if (NROW(convergence) == 0) {
      "not checked"
    } else {
      severity_levels[max(match(convergence[["severity"]], severity_levels))]
    }
    flagged_checks <- convergence[["check"]][convergence[["severity"]] != "OK"]
    convergence_bullet <- stats::setNames(
      if (length(flagged_checks) > 0) {
        "Convergence: {.val {convergence_status}} from
        {.val {flagged_checks}}. Use {.code sanity_fims(fit)} to see each
        check."
      } else {
        "Convergence: {.val {convergence_status}}"
      },
      switch(convergence_status,
        "FAIL" = "x",
        "WARN" = "!",
        "OK" = "v",
        "i"
      )
    )
    cli::cli_inform(c(
      convergence_bullet,
      "i" = "FIMS model version: {.val {x@version}}",
      "i" = "Total run time was {.val {rt}} {ru}",
      "i" = "Number of parameters: {all_parameters_info}",
      "i" = "Maximum gradient= {.val {x@max_gradient}}",
      "i" = "Negative log likelihood (NLL):",
      "*" = "Marginal NLL= {.val {x@opt$objective}}",
      "*" = "Total NLL= {.val {x@report$jnll}}",
      "i" = "Terminal SB= {.val {terminal_sb}}"
    ))
    cli::cli_end(div_digit)
  }
)

# methods::setMethod: accessors ----

# Accessor functions for a FIMSFit object
# 1 methods::setGeneric() per slot but potentially >1 methods::setMethod() per methods::setGeneric()

#' Get a slot in a FIMSFit object
#'
#' There is an accessor function for each slot in the S4 class `FIMSFit`, where
#' the function is named `get_*()` and the star can be replaced with the slot
#' name, e.g., [get_input()]. These accessor functions are the preferred way
#' to access objects stored in the available slots.
#'
#' @param x Output returned from [fit_fims()].
#' @name get_FIMSFit
#' @seealso
#' * [fit_fims()]
#' * [setup_default_parameters()]
NULL

#' @return
#' [get_input()] returns the list that was used to fit the FIMS model, which
#' is the returned object from [setup_default_parameters()].
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_input", function(x) standardGeneric("get_input"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_input", "FIMSFit", function(x) x@input)

#' @return
#' [get_report()] returns the TMB report, where anything that is flagged as
#' reportable in the C++ code is returned.
#' The report includes a named numeric vector, `nll_components`, with one
#' entry per density, ordered by priors, random effects, then data.
#' Names use `<input_type>.<report_label>`, for example `data.fleet_1.catch`.
#' Data labels identify the fleet and data type; recruitment process labels
#' identify the recruitment parameter. Other densities default to
#' `<input_type>.density_<id>`. Set a custom label on a distribution with
#' `distribution$set_report_label("label")` before model registration.
#' Repeated names receive numeric suffixes (`.2`, `.3`, etc.). Densities
#' not included in the model have no entry. Values and ordering are unchanged.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_report", function(x) standardGeneric("get_report"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_report", "FIMSFit", function(x) x@report)

#' @return
#' [get_obj()] returns the output from [TMB::MakeADFun()]. Its methods can use
#' the FIMS model that is in memory instead of the model that made the fit.
#' This happens after [clear()], after another model is set up, or after the
#' fit is read with [readRDS()]. The methods then return wrong values without
#' an error. Use [get_report()], [get_gradient()], or [get_estimates()]
#' instead. These return values stored during fitting.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_obj", function(x) standardGeneric("get_obj"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_obj", "FIMSFit", function(x) x@obj)

#' @return
#' [get_opt()] returns the output from [nlminb()], which is the minimizer used
#' in [fit_fims()].
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_opt", function(x) standardGeneric("get_opt"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_opt", "FIMSFit", function(x) x@opt)

#' @return
#' [get_max_gradient()] returns the maximum gradient found when optimizing the
#' model.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_max_gradient", function(x) standardGeneric("get_max_gradient"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_max_gradient", "FIMSFit", function(x) x@max_gradient)

#' @return
#' [get_gradient()] returns the per-parameter gradient vector at the MLE as
#' stored during fitting. It reads a stored R vector, so it does not depend on
#' the FIMS model in memory.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_gradient", function(x) standardGeneric("get_gradient"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_gradient", "FIMSFit", function(x) x@gradient)

#' @return
#' [get_sdreport()] returns the list from [TMB::sdreport()].
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_sdreport", function(x) standardGeneric("get_sdreport"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_sdreport", "FIMSFit", function(x) x@sdreport)

#' @return
#' [get_convergence()] returns a tibble with one row per convergence check
#' run by [fit_fims()]: `check`, `severity` (`"OK"`, `"NOTE"` for a check that
#' did not run, `"WARN"`, or `"FAIL"`), `value`, `threshold`, `parameter`,
#' and `message`. It has no rows when the model was not optimized.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_convergence", function(x) standardGeneric("get_convergence"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_convergence", "FIMSFit", function(x) {
  # A FIMSFit without a convergence slot, e.g., read from an older saved file,
  # has no checks to return
  if (!methods::.hasSlot(x, "convergence")) {
    return(convergence_tibble(character(0), character(0)))
  }
  x@convergence
})

#' @return
#' [get_estimates()] returns a tibble of parameter values and their
#' uncertainties from a fitted model. The `year` column contains calendar
#' years; the `age` and `length` columns are the ages and length bins
#' from the data. `age` is `NA` if populations have different ages, and both
#' are `NA` for fits saved before they were added to the output. `observed` is
#' `NA` for missing observations. The likelihood skips a composition year with
#' any missing bin, so `observed` and `estimated` are `NA` for every bin of
#' that year, and for every year of a fleet without composition data. The
#' proportions are reported as `agecomp_proportion` and
#' `lengthcomp_proportion`.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_estimates", function(x) standardGeneric("get_estimates"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod(
  "get_estimates",
  "FIMSFit",
  function(x) {
    # Helper function
    add_unique_id <- function(data) {
      dplyr::group_by(data, .data$label) |>
        dplyr::mutate(
          unique_id = paste(
            .data$label,
            dplyr::if_else(
              is.na(.data$parameter_id),
              seq_len(dplyr::n()),
              .data$parameter_id
            ),
            sep = "_"
          )
        ) |>
        dplyr::ungroup()
    }
    # Extract the core TMB components (object, sdreport, optimization result)
    # from the fit object.
    obj <- get_obj(x)
    sdreport <- get_sdreport(x)
    opt <- get_opt(x)
    parameter_names <- get_obj(x)[["par"]] |>
      names()

    # Reshape the TMB output into a standardized data frame.
    # This serves as the "expected" result to compare against.
    tmb_output <- reshape_tmb_estimates(
      obj = obj,
      sdreport = sdreport,
      opt = opt,
      parameter_names = parameter_names,
      precomputed_gradient = get_gradient(x),
      mapping = get_input(x)[["tmb_mapping"]]
    ) |>
      add_unique_id()

    # Extract the model_output, which contains the JSON-like structure.
    model_output <- get_model_output(x)
    # Reshape the output from the JSON structure into a data frame.
    json_output <- reshape_json_estimates(model_output) |>
      add_unique_id()

    # Join the two outputs on parameter_id to compare and consolidate information.
    estimates <- dplyr::left_join(
      # There are more rows in json_estimates than tmb_estimates
      x = json_output,
      y = tmb_output |>
        dplyr::select(dplyr::all_of(c("unique_id", "uncertainty", "log_like_cv", "gradient"))),
      by = c("unique_id")
    ) |>
      dplyr::select(-dplyr::all_of("unique_id")) |>
      dplyr::relocate(dplyr::all_of("uncertainty"), .after = dplyr::all_of("estimation_type"))
  }
)

#' @return
#' [get_number_of_parameters()] returns a vector of integers specifying the
#' number of fixed-effect parameters and the number of random-effect parameters
#' in the model.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric(
  "get_number_of_parameters",
  function(x) standardGeneric("get_number_of_parameters")
)
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod(
  "get_number_of_parameters",
  "FIMSFit",
  function(x) x@number_of_parameters
)

#' @return
#' [get_run_time()] returns the amount of time it took to run the model in
#' seconds as a `difftime` object.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_run_time", function(x) standardGeneric("get_run_time"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_run_time", "FIMSFit", function(x) x@run_time)

#' @return
#' [get_version()] returns the `package_version` of FIMS that was used to fit
#' the model.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_version", function(x) standardGeneric("get_version"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_version", "FIMSFit", function(x) x@version)

#' @return
#' [get_model_output()] returns the finalized FIMS output as a JSON list.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_model_output", function(x) standardGeneric("get_model_output"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_model_output", "FIMSFit", function(x) x@model_output)

# methods::setValidity ----

methods::setValidity(
  Class = "FIMSFit",
  method = function(object) {
    errors <- character()

    # Check that obj is from TMB::MakeADFun()
    TMB_MakeADFun_names <- c(
      "par", "fn", "gr", "he", "hessian", "method", "retape", "env", "report",
      "simulate"
    )
    if (!setequal(names(object@obj), TMB_MakeADFun_names)) {
      errors <- c(
        errors,
        "obj must be a list returned from TMB::MakeADFun() but it does not
        appear to be so because it does not have the standard names."
      )
    }

    # Return
    if (length(errors) == 0) {
      return(TRUE)
    } else {
      return(errors)
    }
  }
)

# methods::setMethod: is.FIMSFit ----

#' Check if an object is of class FIMSFit
#'
#' @param x Returned list from [fit_fims()].
#' @keywords fit_fims
#' @export
is.FIMSFit <- function(x) {
  inherits(x, "FIMSFit")
}

# Constructors ----

# Restore full vectors, including fixed and shared map entries, from the best
# joint parameter vector. The named par argument includes random effects;
# parList's first argument accepts only the reduced fixed effects.
restore_tmb_parameters <- function(obj) {
  parameters <- obj[["env"]][["parList"]](par = obj[["env"]][["last.par.best"]])
  FIMS::set_fixed(parameters[["p"]])
  FIMS::set_random(parameters[["re"]])
  invisible(parameters)
}

# Apply TMB's factor map to names from FIMS's full parameter registry.
# TMB omits NA entries and returns one optimized parameter per factor level.
tmb_mapped_parameter_names <- function(parameter_names, map = NULL) {
  if (is.null(map)) {
    return(parameter_names)
  }
  if (!is.factor(map)) {
    cli::cli_abort("A TMB parameter map must be a factor.")
  }
  if (length(parameter_names) != length(map)) {
    cli::cli_abort(c(
      "x" = "A TMB parameter map must have one entry per FIMS parameter.",
      "i" = "Found {length(map)} map entries for {length(parameter_names)}
      parameters."
    ))
  }

  active_map <- droplevels(map)
  parameter_names[match(seq_len(nlevels(active_map)), as.integer(active_map))]
}

tmb_parameter_mapping <- function(input) {
  maps <- input[["map"]]
  if (!is.null(maps) &&
    (!is.list(maps) || (length(maps) > 0 &&
      (is.null(names(maps)) || anyDuplicated(names(maps)) ||
        any(!names(maps) %in% c("p", "re")))))) {
    cli::cli_abort("TMB maps must be a named list with entries p and/or re.")
  }

  mapping <- list()
  for (effect in c("p", "re")) {
    initial <- input[["parameters"]][[effect]]
    full_names <- if (effect == "p") {
      names(get_parameter_names(as.list(initial)))
    } else {
      names(get_random_names(as.list(initial)))
    }
    map <- maps[[effect]]
    if (effect %in% names(maps) && !is.factor(map)) {
      cli::cli_abort("A TMB parameter map must be a factor.")
    }
    reduced_names <- tmb_mapped_parameter_names(full_names, map)
    index <- if (is.null(map)) seq_along(initial) else as.integer(droplevels(map))
    for (level in seq_along(reduced_names)) {
      positions <- which(index == level)
      values <- initial[positions]
      if (!isTRUE(all(values == values[[1L]]))) {
        details <- vapply(positions, function(position) {
          sprintf(
            "Parameter %s: %s[%d], initial value = %s.",
            full_names[[position]], effect, position,
            format(initial[[position]], digits = 17)
          )
        }, character(1))
        cli::cli_abort(c(
          "Shared TMB map entries in {effect} must have identical starting values.",
          stats::setNames(details, rep("i", length(details))),
          "i" = "Use identical starting values to share a parameter, or NA map
          entries to hold parameters at their individual starting values."
        ))
      }
    }
    mapping[[effect]] <- list(
      full_names = full_names,
      reduced_names = reduced_names,
      index = index,
      initial = unname(initial)
    )
  }
  mapping
}

#' Class constructors for class `FIMSFit` and associated child classes
#'
#' Create an object with the class of `FIMSFit` after running a FIMS model. This
#' is typically done within [fit_fims()] but it can be create manually by the
#' user if they have used their own bespoke code to fit a FIMS model.
#'
#' @inheritParams fit_fims
#' @param obj An object returned from [TMB::MakeADFun()].
#' @param opt An object returned from an optimizer, typically from
#'   [stats::nlminb()], used to fit a TMB model.
#' @param sdreport An object of the `sdreport` class as returned from
#'   [TMB::sdreport()].
#' @param run_time A vector of at least length one, where all entries are of the
#'   `timediff` class and at least one is named "time_total".
#' @param version The version of FIMS that was used to optimize the model. If
#'   [fit_fims()] was not used to optimize the model, then the default is to
#'   use the current version of the package that is loaded.
#' @param convergence A data frame with one row per convergence check, as
#'   returned by [get_convergence()]. [fit_fims()] fills it in. The default has
#'   no rows, which means no checks were run.
#'
#' @return
#' An object with an S4 class of `FIMSFit` is returned. The object will have the
#' following slots:
#'   \describe{
#'     \item{\code{input}:}{
#'       A list containing the model setup in the same form it was passed.
#'     }
#'     \item{\code{obj}:}{
#'       A list returned from [TMB::MakeADFun()] in the same form it was passed.
#'     }
#'     \item{\code{opt}:}{
#'       A list containing the optimized model in the same form it was passed.
#'     }
#'     \item{\code{max_gradient}:}{
#'       The maximum gradient found when optimizing the model. The default is
#'       `NA`, which means that the model was not optimized.
#'     }
#'     \item{\code{report}:}{
#'       A list containing the model report from `obj[["report"]]()`.
#'     }
#'     \item{\code{sdreport}:}{
#'       An object with the `sdreport` class containing the output from
#'       `TMB::sdreport(obj)`.
#'     }
#'     \item{\code{run_time}:}{
#'       The length of time it took to run the model if it was optimized.
#'     }
#'     \item{\code{version}:}{
#'       The package version of FIMS used to fit the model or at least the
#'       version used to create this output, which will not always be the same
#'       if you are running this function yourself.
#'     }
#'     \item{\code{model_output}:}{
#'       The FIMS model output as a JSON string.
#'     }
#'     \item{\code{convergence}:}{
#'       A tibble with the result of each convergence check. See
#'       [get_convergence()].
#'     }
#'   }
#' @keywords fit_fims
#' @export
FIMSFit <- function(
  input,
  obj,
  opt = list(),
  sdreport = list(),
  run_time = c("time_total" = as.difftime(0, units = "secs")),
  version = utils::packageVersion("FIMS"),
  convergence = convergence_tibble(character(0), character(0))
) {
  mapping <- input[["tmb_mapping"]]
  if (is.null(mapping)) {
    mapping <- tmb_parameter_mapping(input)
    input[["tmb_mapping"]] <- mapping
  }
  # Determine the number of parameters
  n_total <- length(obj[["env"]][["last.par.best"]])
  n_fixed_effects <- length(obj[["par"]])
  n_random_effects <- n_total - n_fixed_effects
  number_of_parameters <- c(
    fixed_effects = n_fixed_effects,
    random_effects = n_random_effects
  )
  rm(n_total, n_fixed_effects, n_random_effects)

  # Compute the full per-parameter gradient vector once at construction time.
  # max_gradient is derived from it so obj$gr() is only ever called here.
  # Storing gradient_vec in the FIMSFit slot means get_estimates() and the
  # broom methods (tidy, augment, glance) can read from x@gradient instead of
  # calling obj$gr() again - which segfaults after clear() frees C++ memory.
  # as.numeric() is required because TMB's obj$gr() returns a matrix (1xn)
  # in some call patterns, which would fail the "numeric" slot type check.
  gradient_vector <- if (length(opt) > 0) {
    as.numeric(obj[["gr"]](opt[["par"]]))
  } else {
    rep(NA_real_, length(obj[["par"]]))
  }
  max_gradient <- if (length(opt) == 0) {
    NA_real_
  } else if (length(gradient_vector) == 0) {
    0
  } else {
    max(abs(gradient_vector))
  }

  parameter_names <- mapping[["p"]][["reduced_names"]]
  random_effects_names <- mapping[["re"]][["reduced_names"]]
  if (length(parameter_names) != length(obj[["par"]])) {
    cli::cli_abort(c(
      "x" = "TMB and FIMS produced different numbers of fixed parameters.",
      "i" = "TMB produced {length(obj[[\"par\"]])} parameters",
      "i" = "FIMS produced {length(parameter_names)} parameters"
    ))
  }
  names(obj[["par"]]) <- parameter_names
  if (length(opt) > 0) {
    names(opt[["par"]]) <- parameter_names
  }

  # Get the report
  report <- obj[["report"]](obj[["env"]][["last.par.best"]])
  parameters <- restore_tmb_parameters(obj)
  for (effect in c("p", "re")) {
    mapping[[effect]][["estimate"]] <- unname(parameters[[effect]])
  }
  input[["tmb_mapping"]] <- mapping

  if (length(sdreport) > 0) {
    # rename the sdreport
    names(sdreport[["par.fixed"]]) <- parameter_names
    dimnames(sdreport[["cov.fixed"]]) <- list(parameter_names, parameter_names)
    if (length(sdreport[["par.random"]]) > 0) {
      names(sdreport[["par.random"]]) <- random_effects_names
    }
  }

  model_output <- input[["model"]]$get_output()


  fit <- methods::new(
    "FIMSFit",
    input = input,
    obj = obj,
    opt = opt,
    max_gradient = max_gradient,
    gradient = gradient_vector,
    report = report,
    sdreport = sdreport,
    number_of_parameters = number_of_parameters,
    run_time = run_time,
    version = version,
    model_output = model_output,
    convergence = convergence
  )
  fit
}

#' Fit a FIMS model (BETA)
#'
#' @param input Input list as returned by [initialize_fims()]. An optional
#'   `map` entry is a named list of factors for `p` (fixed effects) and/or `re`
#'   (random effects), in the order of the corresponding `parameters` vector.
#'   Each factor must have one entry per parameter. `NA` holds a parameter at
#'   its starting value; repeated levels share one estimated value. Shared
#'   entries must have identical starting values; otherwise, the error lists
#'   each parameter's name, 1-based index in `p` or `re`, and initial value.
#'   Factor levels determine the
#'   reduced parameter order; unused levels are dropped. Levels in `p` and `re`
#'   are independent; sharing
#'   across these vectors is not supported.
#' @param get_sd A boolean specifying if the [TMB::sdreport()] should be
#'   calculated? It is skipped when `optimize = FALSE` or [stats::nlminb()]
#'   fails. It is also skipped when the maximum gradient is above 0.01 or not
#'   finite, because standard errors far from the optimum are not meaningful.
#' @param save_sd A logical, with the default `TRUE`, indicating whether the
#'   sdreport is returned in the output. If `FALSE`, the slot for the report
#'   will be empty. Not yet implemented.
#' @param number_of_loops A positive integer specifying the number of
#'   iterations of the optimizer that will be performed to improve the
#'   gradient. The default is three, leading to four total optimization steps.
#' @param optimize Optimize (TRUE, default) or (FALSE) build and return
#'   a list containing the obj and report slot.
#' @param number_of_newton_steps A non-negative integer specifying the maximum
#'   number of Newton steps to take after [stats::nlminb()] to improve the
#'   gradient. Each step uses the Hessian from [stats::optimHess()]. A step is
#'   kept only if it reduces the maximum absolute gradient and does not
#'   increase the objective by more than 1e-8. The loop stops at the first
#'   step that is not kept. The default is 0.
#' @param control A list of optimizer settings passed to [stats::nlminb()]. The
#'   the default is a list of length three with `eval.max = 1000`,
#'   `iter.max = 10000`, and `trace = 0`.
#' @param filename Character string giving a file name to save the fitted
#'   object as an RDS object. Defaults to 'fit.RDS', and a value of NULL
#'   indicates not to save it. If specified, it must end in .RDS. The file is
#'   written to folder given by `input[["path"]]`. Not yet implemented.
#' @param getReportCovariance A logical passed to [TMB::sdreport()], with the
#'   default `FALSE`. Standard errors of all parameters and derived quantities
#'   are calculated either way. If `TRUE`, the full covariance matrix of the
#'   derived quantities is also calculated and stored as `cov` in the
#'   `sdreport`; it grows with the square of the number of derived quantities
#'   and can use several GB of memory. If `FALSE`, `cov` is `NA`. This
#'   argument is used only when the sdreport is calculated (see `get_sd`).
#' @return
#' An object of class `FIMSFit` is returned, where the structure is the same
#' regardless if `optimize = TRUE` or not. The `uncertainty` column of
#' [get_estimates()] is filled only when the sdreport is calculated (see
#' `get_sd`). The result of each convergence check is stored on the object and
#' returned by [get_convergence()].
#' @seealso
#' * [FIMSFit()]
#' @details This function is a beta version still and subject to change
#'   without warning.
#' Mapped parameters are expanded to their full FIMS vectors for reporting.
#' Shared parameters receive the same estimate and standard error in
#' [get_estimates()]. Mapped-off parameters retain their starting values and
#' have `NA` standard errors. Gradients describe reduced fixed-effect
#' optimization variables and are reported only on the first full parameter
#' in each shared level. Parameter counts describe the reduced vectors.
#' With no active fixed effects, TMB evaluates the random-effects model without
#' running an outer optimizer. If no parameters remain active, use
#' `optimize = FALSE`.
#'
#' A fit with random effects can need several GB of memory for a long time
#' series. If FIMS was installed with TMB 1.9.18 or later, running
#' `TMB::config(tmbad.sparse_hessian_compress = 1, DLL = "FIMS")` after
#' loading FIMS and before `fit_fims()` uses less memory but takes longer.
#' With 60 years of data built from `data_big`, peak memory fell from 2.2 GB
#' to 0.6 GB and the fit took twice as long. At the same parameter values the
#' objective, gradient and standard errors are the same to about 1e-12, but
#' the optimizer can stop at a slightly different point, so the convergence
#' checks can change. The setting lasts for the R session and does not reach
#' parallel workers.
#' @keywords fit_fims
#' @export
fit_fims <- function(input,
                     get_sd = TRUE,
                     save_sd = TRUE,
                     number_of_loops = 3,
                     optimize = TRUE,
                     number_of_newton_steps = 0,
                     control = list(
                       eval.max = 10000,
                       iter.max = 10000,
                       trace = 0
                     ),
                     filename = NULL,
                     getReportCovariance = FALSE) {
  rlang::check_number_whole(number_of_newton_steps, min = 0)
  if (number_of_loops < 0) {
    cli::cli_abort("number_of_loops ({.par {number_of_loops}}) must be >= 0.")
  }
  # If the estimation_type of all parameters is not_estimated, FIMS will abort if
  # optimize is set to TRUE
  input[["tmb_mapping"]] <- tmb_parameter_mapping(input)
  for (effect in names(input[["map"]])) {
    input[["map"]][[effect]] <- droplevels(input[["map"]][[effect]])
  }
  parameter_names <- input[["tmb_mapping"]][["p"]][["reduced_names"]]
  random_effects_names <- input[["tmb_mapping"]][["re"]][["reduced_names"]]
  if (optimize && length(parameter_names) + length(random_effects_names) == 0) {
    cli::cli_abort("FIMS must have at least one parameter to optimize.")
  }

  obj <- TMB::MakeADFun(
    data = list(),
    parameters = input$parameters,
    map = input$map,
    random = "re",
    DLL = "FIMS",
    silent = TRUE
  )
  if (!optimize) {
    initial_fit <- FIMSFit(
      input = input,
      obj = obj,
      run_time = c("time_total" = as.difftime(0, units = "secs"))
    )
    return(initial_fit)
  }
  if (!is_fims_verbose()) {
    control$trace <- 0
  }
  ## optimize and compare
  cli::cli_inform(c("v" = "Starting optimization ..."))
  t0 <- Sys.time()
  opt <- try_nlminb(
    object = obj,
    control_list = control,
    starting_values = obj[["par"]]
  )

  if (is.null(opt)) {
    return(failed_fims_fit(input, obj))
  }

  gradient <- as.numeric(obj[["gr"]](opt[["par"]]))
  maxgrad0 <- maxgrad <- if (length(gradient) > 0) max(abs(gradient)) else 0
  if (number_of_loops > 0 && length(obj[["par"]]) > 0) {
    cli::cli_inform(c(
      "i" = "Restarting optimizer {number_of_loops} time{?s} to improve
            gradient."
    ))
    # control$trace is reset to zero regardless of verbosity because the
    # differences in values printed out using control$trace will be
    # negligible between these different runs and is not worth printing
    control$trace <- 0
    for (ii in 1:number_of_loops) {
      opt <- try_nlminb(
        object = obj,
        control_list = control,
        starting_values = opt[["par"]]
      )
      # Handle hard failures where try_nlminb did not return a list
      if (is.null(opt)) {
        cli::cli_inform(message = c(
          "!" = "{.fn nlminb} failed during loop {ii}.",
          "i" = "The model successfully converged before this loop.",
          "i" = "The failed results are being returned."
        ))
        return(failed_fims_fit(input, obj))
      }
      gradient <- as.numeric(obj[["gr"]](opt[["par"]]))
      maxgrad <- if (length(gradient) > 0) max(abs(gradient)) else 0
    }
    div_digit <- cli::cli_div(theme = list(.val = list(digits = 5)))
    cli::cli_inform(c(
      "i" = "Maximum gradient went from {.val {maxgrad0}} to
            {.val {maxgrad}} after {number_of_loops} steps."
    ))
    cli::cli_end(div_digit)
  }
  opt[["par"]] <- obj[["env"]][["last.par.best"]][obj[["env"]][["lfixed"]]()]
  opt[["objective"]] <- obj[["fn"]](opt[["par"]])
  gradient <- as.numeric(obj[["gr"]](opt[["par"]]))
  maxgrad <- if (length(gradient) > 0) max(abs(gradient)) else 0
  if (number_of_newton_steps > 0 && length(obj[["par"]]) > 0) {
    cli::cli_inform(c(
      "i" = "Running up to {number_of_newton_steps} Newton step{?s} to improve
            gradient."
    ))
    maxgrad_before_newton <- maxgrad
    number_of_kept_steps <- 0
    rejected_because <- NULL
    best_par <- obj[["env"]][["last.par.best"]]
    best_value <- obj[["env"]][["value.best"]]
    for (ii in seq_len(number_of_newton_steps)) {
      # obj[["he"]]() errors when the model has random effects, so the Hessian
      # comes from finite differences of obj[["gr"]].
      newton_step <- tryCatch(
        solve(
          stats::optimHess(opt[["par"]], fn = obj[["fn"]], gr = obj[["gr"]]),
          gradient
        ),
        error = function(err) NA_real_
      )
      new_par <- opt[["par"]] - newton_step
      if (!all(is.finite(new_par))) {
        rejected_because <- "no step could be computed from the Hessian"
        break
      }
      new_objective <- tryCatch(
        obj[["fn"]](new_par),
        error = function(err) NA_real_
      )
      # 1e-8 allows for round-off in the objective near a flat optimum.
      if (
        !isTRUE(
          is.finite(new_objective) &&
            new_objective <= opt[["objective"]] + 1e-8
        )
      ) {
        rejected_because <- "it raised the objective or made it non-finite"
        break
      }
      new_gradient <- tryCatch(
        as.numeric(obj[["gr"]](new_par)),
        error = function(err) NA_real_
      )
      new_maxgrad <- max(abs(new_gradient))
      if (!isTRUE(new_maxgrad < maxgrad)) {
        rejected_because <- "it did not lower the maximum gradient"
        break
      }
      opt[["par"]] <- new_par
      opt[["objective"]] <- new_objective
      gradient <- new_gradient
      maxgrad <- new_maxgrad
      # last.par holds the fixed effects and Laplace random-effect mode from
      # the gr() call at new_par.
      best_par <- obj[["env"]][["last.par"]]
      best_value <- new_objective
      number_of_kept_steps <- number_of_kept_steps + 1
    }
    # TMB moves last.par.best only when fn() lowers value.best, and the
    # optimHess(), fn(), and gr() calls above move last.par. Set both to the
    # last kept step, or to the nlminb() best if no step is kept, so report(),
    # get_estimates(), and sdreport() use the same fixed effects and
    # random-effect mode as opt[["par"]].
    obj[["env"]][["last.par"]] <- best_par
    obj[["env"]][["last.par.best"]] <- best_par
    obj[["env"]][["value.best"]] <- best_value
    cli::cli_inform(c(
      "i" = "Maximum gradient went from
            {.val {signif(maxgrad_before_newton, 3)}} to
            {.val {signif(maxgrad, 3)}} after {number_of_kept_steps} of
            {number_of_newton_steps} Newton step{?s}.",
      "i" = if (!is.null(rejected_because)) {
        "Newton step {number_of_kept_steps + 1} was not kept because
        {rejected_because}."
      }
    ))
  }
  time_optimization <- Sys.time() - t0
  cli::cli_inform(c("v" = "Finished optimization"))

  mle_convergence <- check_mle_convergence(
    opt,
    maxgrad,
    gradient = gradient,
    parameter_names = parameter_names
  )
  # Standard errors at a point far from the optimum are not meaningful, so
  # sdreport is skipped when the gradient fails. A failed convergence code with
  # a small gradient, e.g., a false convergence, still gets standard errors.
  gradient_failed <- any(
    mle_convergence[["check"]] == "max_gradient" &
      mle_convergence[["severity"]] == "FAIL"
  )

  restore_tmb_parameters(obj)

  time_sdreport <- NA
  if (get_sd && !gradient_failed) {
    t2 <- Sys.time()
    sdreport <- TMB::sdreport(
      obj,
      par.fixed = opt[["par"]],
      getReportCovariance = getReportCovariance
    )
    cli::cli_inform(c("v" = "Finished sdreport"))
    time_sdreport <- Sys.time() - t2
    sdreport_convergence <- check_sdreport_convergence(
      obj,
      opt,
      sdreport,
      parameter_names = parameter_names,
      random_effects_names = random_effects_names
    )
  } else {
    sdreport <- list()
    time_sdreport <- as.difftime(0, units = "secs")
    # Without this row a fit with no sdreport would look like it passed the
    # Hessian checks rather than skipped them.
    sdreport_convergence <- convergence_tibble(
      check = "sdreport",
      severity = "NOTE",
      message = if (gradient_failed) {
        "Hessian not checked because the maximum gradient failed."
      } else {
        "Hessian not checked because get_sd = FALSE."
      }
    )
  }

  run_time <- c(
    time_optimization = time_optimization,
    time_sdreport = time_sdreport,
    time_total = Sys.time() - t0
  )
  fit <- FIMSFit(
    input = input,
    obj = obj,
    opt = opt,
    sdreport = sdreport,
    run_time = run_time
  )
  # The NLL check reads the report and model output that FIMSFit() builds
  fit@convergence <- dplyr::bind_rows(
    mle_convergence,
    check_nll_convergence(opt, get_report(fit), get_model_output(fit)),
    sdreport_convergence
  )
  print(fit)
  if (!is.null(filename)) {
    cli::cli_warn(c(
      "i" = "Saving output to file is not yet implemented."
    ))
    # saveRDS(fit, file=file.path(input[["path"]], filename))
  }
  return(fit)
}

# we create an as.list method for this new FIMSFit
methods::setMethod("as.list", signature(x = "FIMSFit"), function(x) {
  mapply(
    function(y) {
      # apply as.list if the slot is again an user-defined object
      # therefore, as.list gets applied recursively
      if (inherits(slot(x, y), "FIMSFit")) {
        as.list(slot(x, y))
      } else {
        # otherwise just return the slot
        slot(x, y)
      }
    },
    slotNames(class(x)),
    SIMPLIFY = FALSE
  )
})

# Helper function used within fit_fims
try_nlminb <- function(object, control_list, starting_values) {
  optimized <- tryCatch(
    {
      if (length(starting_values) == 0) {
        list(
          par = starting_values,
          objective = object[["fn"]](starting_values),
          convergence = 0L,
          message = "No fixed effects to optimize"
        )
      } else {
        with(
          object,
          nlminb(
            start = starting_values,
            objective = fn,
            gradient = gr,
            control = control_list
          )
        )
      }
    },
    error = function(e) {
      cli::cli_rule(left = "{.fun stats::nlminb} failure details")
      NULL
    }
  )

  # Handle soft failures where nlminb returns an object but the objective
  # value is not finite (e.g., Inf or NaN). In such cases, convergence and
  # message fields may be unreliable, so treat this as a failure and trigger
  # the fallback logic by setting opt to NULL.
  if (!is.null(optimized) && !is.finite(optimized[["objective"]])) {
    cli::cli_warn(c(
      "x" = "Optimization with {.fun stats::nlminb} returned a non-finite
      objective value."
    ))
    return(NULL)
  }

  return(optimized)
}

return_failed_nlminb <- function(object) {
  failed_nlminb_message <- c(
    "x" = "{.fun fit_fims} did not lead to a converged model.",
    "i" = "The resulting coefficients, probability values, or predictions are
    not accurate or stable and should not be used for management.",
    "i" = "A {.cls FIMSFit} object containing partial results is returned.",
    "i" = "Type the name of the variable you assigned it (e.g.,
           {.code fit <- ...}) to inspect the model inputs and configuration.",
    "i" = "Run {.code sanity_fims(fit)} to see each convergence check, or
           {.code get_convergence(fit)} for the same checks as a tibble.",
    "i" = "To check the starting values, run
           {.code fit_fims(optimize = FALSE)} and look at
           {.code get_report(fit)}."
  )
  cli::cli_warn(message = failed_nlminb_message)
  # Construct a fallback optimizer result with consistent structure, i.e.,
  # convergence = 1L indicates non-convergence
  return(list(
    run_time = c(
      time_optimization = as.difftime(0, units = "secs"),
      time_sdreport = as.difftime(0, units = "secs"),
      time_total = as.difftime(0, units = "secs")
    ),
    opt = list(
      par = object[["env"]][["last.par.best"]][object[["env"]][["lfixed"]]()],
      objective = NA_real_,
      convergence = 1L,
      message = "Optimization failed"
    )
  ))
}

#' Build the FIMSFit returned when nlminb fails
#'
#' @param input Input list as returned by [initialize_fims()].
#' @param obj The TMB object used for fitting.
#' @return
#' A FIMSFit object with the partial results and the convergence checks. The
#' report is from the last parameters nlminb tried, so the `"nll"` check names
#' the negative log-likelihood components that were not finite there.
#' @noRd
failed_fims_fit <- function(input, obj) {
  failed_nlminb_object <- return_failed_nlminb(obj)
  fit <- FIMSFit(
    input = input,
    obj = obj,
    opt = failed_nlminb_object[["opt"]],
    sdreport = list(),
    run_time = failed_nlminb_object[["run_time"]]
  )
  fit@convergence <- dplyr::bind_rows(
    convergence_tibble(
      check = "optimizer",
      severity = "FAIL",
      value = 1,
      threshold = 0,
      message = "nlminb failed or returned an objective that is not finite."
    ),
    check_nll_convergence(get_opt(fit), get_report(fit), get_model_output(fit)),
    convergence_tibble(
      check = "sdreport",
      severity = "NOTE",
      message = "Hessian not checked because the optimization failed."
    )
  )
  fit
}
