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
methods::setOldClass(Classes = "sessionInfo")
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
    estimates = "data.frame",
    convergence = "data.frame",
    session_info = "sessionInfo"
  )
)

# methods::setMethod: printers ----
# TODO: add `get_report`, `get_opt`, etc. to the list of available slots in show()?
methods::setMethod(
  f = "show",
  signature = "FIMSFit",
  definition = function(object) {
    # A fit saved by an older version of FIMS can lack newer slots.
    slots <- Filter(
      function(name) methods::.hasSlot(object, name),
      methods::slotNames(object)
    )
    cli::cli_inform(c(
      "i" = "The object is of the class FIMSFit v.{get_version(object)}",
      "i" = "The slots can be accessed using {.fn get_*} functions, e.g.,",
      "*" = "{.fn get_estimates}",
      "*" = "{.fn get_obj}",
      "*" = "{.fn get_version}",
      "i" = "The following slots are available: {slots}.",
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
    # Fits saved by older versions of FIMS have no session_info slot.
    session_bullets <- character(0)
    if (methods::.hasSlot(x, "session_info")) {
      packages <- c(
        x@session_info[["otherPkgs"]], x@session_info[["loadedOnly"]]
      )
      # sessionInfo() holds NA for a package whose files were removed.
      description_of <- function(name) {
        if (is.list(packages[[name]])) packages[[name]] else list()
      }
      version_of <- function(name) {
        version <- description_of(name)[["Version"]]
        if (is.null(version)) "unknown" else version
      }
      r_version <- x@session_info[["R.version"]]
      # remotes and pak record the commit of a package installed from
      # GitHub. pak records the version instead for a package installed
      # from CRAN or another repository, so only a git hash is shown.
      commit <- description_of("FIMS")[["RemoteSha"]]
      session_bullets <- c(
        "i" = paste0(
          "Fit with R ", r_version[["major"]], ".", r_version[["minor"]],
          ", RTMB ", version_of("RTMB"), " and TMB ", version_of("TMB")
        ),
        if (length(commit) == 1 && grepl("^[0-9a-f]{7,40}$", commit)) {
          c("i" = paste("FIMS commit:", commit))
        }
      )
    }
    # With a projection, spawning biomass is given in the 1st projection year
    # and after the last, NA from a year whose catch no F reaches, as in
    # get_estimates(). 1 line per projection year gives each fleet's Fmort
    # and its rule, with "none" for a fleet with no rule, whose F is 0.
    terminal_words <- "Terminal SB"
    projection_bullets <- character(0)
    model_data <- x@input[["model_data"]]
    if (utils::hasName(model_data, "projection") &&
      utils::hasName(x@report, "projection")) {
      projection <- model_data[["projection"]]
      labels <- projection[["labels"]]
      is_reached <- labels[["status"]] != "not reached"
      first_year <- projection[["model_years"]][1]
      terminal_words <- paste0(
        "SB in ", first_year, ", the 1st projection year"
      )
      terminal_sb <- vapply(x@report[["spawning_biomass"]], function(values) {
        values[projection[["years"]][1]]
      }, numeric(1))
      if (!all(is_reached[labels[["year"]] == first_year])) {
        terminal_sb[] <- NA
      }
      projected_sb <- vapply(x@report[["spawning_biomass"]], function(values) {
        utils::tail(values, 1)
      }, numeric(1))
      if (!all(is_reached)) {
        projected_sb[] <- NA
      }
      values <- signif(x@report[["projection"]], 3)
      is_fmort <- labels[["quantity"]] == "Fmort"
      lines <- vapply(unique(labels[["year"]]), function(year) {
        in_year <- is_fmort & labels[["year"]] == year
        paste0(
          year, ": Fmort ",
          paste0(
            labels[["fleet"]][in_year], " ", values[in_year], " (",
            labels[["rule"]][in_year], ")",
            collapse = ", "
          ),
          if (!all(is_reached[in_year])) ", catch not reached"
        )
      }, character(1))
      projection_bullets <- c(
        "i" = "Projection (Fmort by fleet, with its rule):",
        stats::setNames(lines, rep("*", length(lines))),
        "i" = "SB after the projection= {.val {projected_sb}}"
      )
    }
    cli::cli_inform(c(
      convergence_bullet,
      "i" = "FIMS model version: {.val {x@version}}",
      session_bullets,
      "i" = "Total run time was {.val {rt}} {ru}",
      "i" = "Number of parameters: {all_parameters_info}",
      "i" = "Maximum gradient= {.val {x@max_gradient}}",
      "i" = "Negative log likelihood (NLL):",
      "*" = "Marginal NLL= {.val {x@opt$objective}}",
      "*" = "Total NLL= {.val {x@report$jnll}}",
      "i" = paste0(terminal_words, "= {.val {terminal_sb}}"),
      projection_bullets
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
#' [get_report()] returns the model report, with every quantity the model
#' passes to `REPORT()`.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_report", function(x) standardGeneric("get_report"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_report", "FIMSFit", function(x) x@report)

#' @return
#' [get_obj()] returns the output from [RTMB::MakeADFun()]. The object holds
#' its own data, so its methods use the model that made the fit, also after
#' another model is set up. A fit read with [readRDS()], or sent to a
#' parallel worker, keeps the object without RTMB's tapes. For such a fit made
#' by [fit_fims()], [get_obj()] records the model again each time it is
#' called and sets it to the fit's estimates. It stops if the model cannot be
#' recorded again, as for a fit made by another version of FIMS, or if the
#' fit's input now gives a model with other parameters. It warns if the model
#' gives a different `jnll` than the fit's report. An object that
#' [fit_fims()] did not make is returned as it is. After [readRDS()], call its
#' `retape()` method before using it. [get_report()], [get_gradient()], and
#' [get_estimates()] return values stored during fitting, so they do not
#' evaluate the model again.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_obj", function(x) standardGeneric("get_obj"))

# fit_fims() stores this environment in each obj it makes. Each R session
# that loads FIMS has its own copy, and the copy in a fit read from a file or
# sent to a parallel worker is a different environment. So get_obj() can tell
# when an obj's tapes are gone. FIMSFit() stores FALSE in an obj that
# fit_fims() did not make.
fims_session <- new.env(parent = emptyenv())

#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_obj", "FIMSFit", function(x) {
  obj <- x@obj
  session <- obj[["env"]][["fims_session"]]
  if (isFALSE(session) || identical(session, fims_session)) {
    return(obj)
  }
  # RTMB's tapes are C++ objects that saveRDS() does not keep. Without them, a
  # model with random effects that was saved before its first evaluation
  # crashes R. fit_fims() records the model again with its own settings and
  # checks. obj$retape() would leave out the atomic matrix products, the stop
  # on R's coercion warning and the comparison with the report. The model code
  # reads the saved model data by name, so a fit saved by another version of
  # FIMS can stop here.
  get_obj_env <- environment()
  # FIMSFit() computed the fit's report at this point. Evaluating the model
  # later can move last.par.best.
  report_point <- obj[["env"]][["fims_report_point"]]
  if (is.null(report_point)) {
    report_point <- obj[["env"]][["last.par.best"]]
  }
  input <- x@input
  rebuilt_fit <- tryCatch(
    {
      # fit_fims() solves the reference points and the projection at the
      # point where it records the model, so a fit with them is recorded at
      # its estimates. A fit without them in its report, such as a failed
      # fit, is recorded without them.
      after_fit_names <- c("reference_points", "projection")
      if (any(utils::hasName(x@report, after_fit_names))) {
        input[["parameters"]] <- obj[["env"]][["parList"]](par = report_point)
      } else {
        input[["model_data"]][after_fit_names] <- NULL
      }
      # The fit warned for a target that no F reaches when it was made. A
      # target that the new model reaches differently is caught below.
      withCallingHandlers(
        do.call(
          fit_fims,
          c(
            list(input, optimize = FALSE),
            obj[["env"]][["fit_fims_arguments"]]
          )
        ),
        fims_target_not_reached = function(w) invokeRestart("muffleWarning")
      )
    },
    error = function(e) {
      cli::cli_abort(c(
        "x" = "The model of this fit could not be recorded again.",
        "i" = "The fit may have been made by another version of FIMS, or its
        input edited after the fit. Run {.fn initialize_fims} and
        {.fn fit_fims} again."
      ), parent = e, call = get_obj_env)
    }
  )
  rebuilt <- get_obj(rebuilt_fit)
  # The fit's input can be edited after the fit, so the new model must have
  # the parameters of the saved one before it takes the saved values.
  if (!identical(names(rebuilt[["env"]][["par"]]), names(obj[["env"]][["par"]])) ||
    !identical(rebuilt[["env"]][["random"]], obj[["env"]][["random"]])) {
    cli::cli_abort(c(
      "x" = "The fit's input gives a model with other parameters than the
      model that made the fit.",
      "i" = "The input may have been edited after the fit was made. Refit
      the model."
    ))
  }
  for (name in c("last.par", "last.par.best", "value.best")) {
    rebuilt[["env"]][[name]] <- obj[["env"]][[name]]
  }
  # The starting values are the fit's, wherever the model was recorded.
  rebuilt[["par"]] <- obj[["par"]]
  rebuilt[["env"]][["par"]] <- obj[["env"]][["par"]]
  rebuilt_report <- rebuilt[["report"]](report_point)
  # Reference points and the projection's values are not in jnll, so they are
  # compared on their own.
  differs <- function(name) {
    !isTRUE(all.equal(rebuilt_report[[name]], x@report[[name]]))
  }
  if (differs("jnll") || differs("reference_points") || differs("projection")) {
    cli::cli_warn(c(
      "!" = "The model recorded again for this fit gives a different
      {.val jnll}, reference points, or projection at the fit's estimates.",
      "i" = "FIMS or the fit's input may have changed since the fit was
      made. Refit the model."
    ))
  }
  rebuilt
})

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
#' stored during fitting, so the model is not evaluated again.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric("get_gradient", function(x) standardGeneric("get_gradient"))
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_gradient", "FIMSFit", function(x) x@gradient)

#' @return
#' [get_sdreport()] returns the list from [RTMB::sdreport()].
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
#' uncertainties from a fitted model. Module parameters are on the natural
#' scale under their tibble labels, such as `M` and `steepness`. The standard
#' error of a value estimated on a log or logit scale is moved to the natural
#' scale by the delta method. A process's own rows are named after its target
#' on the scale the process runs on, such as `log_q_sd`. The `year` column contains calendar
#' years; the `age` and `length` columns are the ages and length bins
#' from the data. `age` is `NA` if populations have different ages. `observed`
#' is `NA` for missing observations. The multinomial skips a composition year
#' with any missing bin, so `observed` and `estimated` are `NA` for every bin
#' of that year, and for every year of a fleet without composition data. The
#' proportions are reported as `agecomp_proportion` and
#' `lengthcomp_proportion`, and those of the retained or discarded catch as,
#' for example, `agecomp_retained_proportion` and
#' `lengthcomp_discarded_proportion`. `fitted_uncertainty` is the
#' `uncertainty` formula
#' of each observation's data row with the fitted values of its
#' distribution's parameters, such as an estimated sd, at 6 significant
#' digits. Joined back to the data in place of `uncertainty`, it gives a fit
#' close to this one with those parameters fixed. A process from
#' [add_process()] with `cbind()` adds 1 derived-quantity row per pair of its
#' parameters, such as `inflection_point:slope_correlation`, with the pair's
#' correlation and its delta-method standard error.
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
    # A FIMSFit saved before the table was kept in the fit, including one from
    # the C++ version of FIMS, has no estimates slot.
    if (!methods::.hasSlot(x, "estimates")) {
      cli::cli_abort(c(
        "x" = "{.arg x} has no {.field estimates} slot.",
        "i" = "Fits saved before FIMS kept the estimates in the fit cannot be
        read, including fits from the C++ version.",
        "i" = "Refit the model with {.fn fit_fims}."
      ))
    }
    x@estimates
  }
)

#' @return
#' [get_reference_points()] returns a tibble with 1 row per reference point
#' and quantity, from [add_reference_points()], with these columns:
#' * `reference_point`, such as `"unfished"`, `"spr_0.4"`, or
#'   `"biomass_fraction_0.4"`.
#' * `quantity`, such as `"F_apical"`, `"spawning_output"`, or
#'   `"yield_retained"`.
#' * `fleet`, and 1 column per partition axis, such as `sex`, each `NA`
#'   where summed.
#' * `estimated` and `uncertainty`, the estimate and its standard error.
#' * `residual`, SPR at the F found minus its target, on the `"spr"` row of
#'   each SPR target.
#' * `status`, on the rows of each SPR target: `"solved"`, or
#'   `"not reached"` when no F reaches the target, whose rows are then `NA`,
#'   with no standard error.
#'
#' It stops for a model without reference points, and for a fit that failed
#' before they were solved.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric(
  "get_reference_points",
  function(x) standardGeneric("get_reference_points")
)
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod(
  "get_reference_points",
  "FIMSFit",
  function(x) {
    model_data <- get_input(x)[["model_data"]]
    if (!utils::hasName(model_data, "reference_points")) {
      cli::cli_abort(c(
        "x" = "The model has no reference points.",
        "i" = "Add them with {.fn add_reference_points} before
        {.fn initialize_fims}."
      ))
    }
    axes <- names(model_data[["schedule"]][["categories"]])
    rows <- get_estimates(x)
    rows <- rows[rows[["module_name"]] %in% "ReferencePoints", ]
    if (nrow(rows) == 0) {
      cli::cli_abort(c(
        "x" = "The model's reference points were not solved.",
        "i" = "They are solved at the estimates after the optimizer
        succeeds, or at the starting values with {.code optimize = FALSE}."
      ))
    }
    table <- tibble::tibble(
      reference_point = rows[["module_type"]],
      quantity = rows[["label"]],
      fleet = rows[["fleet"]],
      rows[axes],
      estimated = rows[["estimated"]],
      uncertainty = rows[["uncertainty"]],
      residual = NA_real_,
      status = NA_character_
    )
    targets <- paste0("spr_", model_data[["reference_points"]][["spr_targets"]])
    residuals <- get_report(x)[["reference_point_residuals"]]
    is_spr <- table[["quantity"]] == "spr" &
      is.na(table[["fleet"]]) & table[["reference_point"]] %in% targets
    table[["residual"]][is_spr] <- residuals[
      match(table[["reference_point"]][is_spr], targets)
    ]
    # A target whose residual is NA was not reached.
    is_target <- table[["reference_point"]] %in% targets
    table[["status"]][is_target] <- dplyr::if_else(
      is.na(residuals[match(table[["reference_point"]][is_target], targets)]),
      "not reached", "solved"
    )
    # Points that average over a projection year whose catch no F reaches
    # are NA in get_estimates(), so their solves are not reached either.
    if (utils::hasName(model_data, "projection") &&
      reference_points_read_not_reached(
        model_data, model_data[["projection"]][["labels"]]
      )) {
      table[["residual"]] <- NA_real_
      table[["status"]][is_target] <- "not reached"
    }
    table
  }
)

#' @return
#' [get_projection()] returns a tibble with 1 row per projection year, fleet,
#' and quantity, from [add_projection()], with these columns:
#' * `year` and `fleet`, with a `fleet` of `NA` for a total catch, and 1
#'   column per partition axis, such as `sex`, each `NA` where summed.
#' * `quantity`: `"Fmort"`, the fleet's F, or `"catch"`, its catch.
#' * `rule`: the fleet's `type` in the `fishing` table, or `"none"` for a
#'   fleet with no row, whose F is 0.
#' * `target`: the `value` of the rule, on the row it sets.
#' * `unit` and `disposition` of the catch: those of a catch rule, or else
#'   the unit of the fleet's catch data, for all of the catch.
#' * `estimated` and `uncertainty`, the value and its standard error.
#' * `residual`: the log of the catch minus the log of its target, on the row
#'   of each catch target.
#' * `status`: `"set"` for a year with no catch target, `"solved"` for a
#'   year whose catch targets are reached, or `"not reached"` from a year
#'   whose catch no F reaches, where the values are `NA`.
#'
#' It stops for a model without a projection, and for a fit that failed
#' before the projection ran.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric(
  "get_projection",
  function(x) standardGeneric("get_projection")
)
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod(
  "get_projection",
  "FIMSFit",
  function(x) {
    model_data <- get_input(x)[["model_data"]]
    if (!utils::hasName(model_data, "projection")) {
      cli::cli_abort(c(
        "x" = "The model has no projection.",
        "i" = "Add it with {.fn add_projection} before {.fn initialize_fims}."
      ))
    }
    report <- get_report(x)
    if (!utils::hasName(report, "projection")) {
      cli::cli_abort(c(
        "x" = "The model's projection did not run.",
        "i" = "It runs at the estimates after the optimizer succeeds, or at
        the starting values with {.code optimize = FALSE}."
      ))
    }
    axes <- names(model_data[["schedule"]][["categories"]])
    rows <- get_estimates(x)
    rows <- rows[rows[["module_name"]] %in% "Projection", ]
    labels <- model_data[["projection"]][["labels"]]
    tibble::tibble(
      year = labels[["year"]],
      fleet = labels[["fleet"]],
      rows[axes],
      quantity = labels[["quantity"]],
      rule = labels[["rule"]],
      target = labels[["target"]],
      unit = labels[["unit"]],
      disposition = labels[["disposition"]],
      estimated = rows[["estimated"]],
      uncertainty = rows[["uncertainty"]],
      residual = report[["projection_residuals"]],
      status = labels[["status"]]
    )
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
#' [get_session_info()] returns the [utils::sessionInfo()] of the R session
#' that fit the model: the versions of R, FIMS, RTMB, TMB and the other loaded
#' packages, and the operating system. A FIMS installed from GitHub with
#' remotes or pak also records its commit, as `RemoteSha`. A fit used for
#' advice can then be rerun with the same software. The record also holds the
#' folders the packages were loaded from, which can include the user name.
#' @export
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setGeneric(
  "get_session_info",
  function(x) standardGeneric("get_session_info")
)
#' @rdname get_FIMSFit
#' @keywords fit_fims
methods::setMethod("get_session_info", "FIMSFit", function(x) {
  if (!methods::.hasSlot(x, "session_info")) {
    cli::cli_abort(c(
      "x" = "{.arg x} has no {.field session_info} slot.",
      "i" = "Fits saved by older versions of FIMS do not record the R
      session.",
      "i" = "Refit the model with {.fn fit_fims} to record it."
    ))
  }
  x@session_info
})

# methods::setValidity ----

methods::setValidity(
  Class = "FIMSFit",
  method = function(object) {
    errors <- character()

    # Check that obj is from RTMB::MakeADFun(). %in% rather than setequal()
    # because RTMB adds elements, e.g., force.update, to TMB's list.
    TMB_MakeADFun_names <- c(
      "par", "fn", "gr", "he", "hessian", "method", "retape", "env", "report",
      "simulate"
    )
    if (!all(TMB_MakeADFun_names %in% names(object@obj))) {
      errors <- c(
        errors,
        "obj must be a list returned from RTMB::MakeADFun() but it does not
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

#' Class constructors for class `FIMSFit` and associated child classes
#'
#' Create an object with the class of `FIMSFit` after running a FIMS model. This
#' is typically done within [fit_fims()] but it can be create manually by the
#' user if they have used their own bespoke code to fit a FIMS model.
#'
#' @inheritParams fit_fims
#' @param obj An object returned from [RTMB::MakeADFun()].
#' @param opt An object returned from an optimizer, typically from
#'   [stats::nlminb()], used to fit the model.
#' @param sdreport An object of the `sdreport` class as returned from
#'   [RTMB::sdreport()].
#' @param run_time A vector of at least length one, where all entries are of the
#'   `timediff` class and at least one is named "time_total".
#' @param version The version of FIMS that was used to optimize the model. If
#'   [fit_fims()] was not used to optimize the model, then the default is to
#'   use the current version of the package that is loaded.
#' @param convergence A data frame with one row per convergence check, as
#'   returned by [get_convergence()]. [fit_fims()] fills it in. The default has
#'   no rows, which means no checks were run.
#' @param session_info The R session that fit the model, from
#'   [utils::sessionInfo()]. The default is the current session.
#'
#' @return
#' An object with an S4 class of `FIMSFit` is returned. The object will have the
#' following slots:
#'   \describe{
#'     \item{\code{input}:}{
#'       A list containing the model setup in the same form it was passed.
#'     }
#'     \item{\code{obj}:}{
#'       A list returned from [RTMB::MakeADFun()].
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
#'       `RTMB::sdreport(obj)`.
#'     }
#'     \item{\code{run_time}:}{
#'       The length of time it took to run the model if it was optimized.
#'     }
#'     \item{\code{version}:}{
#'       The package version of FIMS used to fit the model or at least the
#'       version used to create this output, which will not always be the same
#'       if you are running this function yourself.
#'     }
#'     \item{\code{estimates}:}{
#'       A tibble of estimates, derived quantities and fits to data. See
#'       [get_estimates()].
#'     }
#'     \item{\code{convergence}:}{
#'       A tibble with the result of each convergence check. See
#'       [get_convergence()].
#'     }
#'     \item{\code{session_info}:}{
#'       The [utils::sessionInfo()] of the session that fit the model. See
#'       [get_session_info()].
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
  convergence = convergence_tibble(character(0), character(0)),
  session_info = utils::sessionInfo()
) {
  # Determine the number of parameters
  n_total <- length(obj[["env"]][["last.par.best"]])
  n_fixed_effects <- length(obj[["par"]])
  n_random_effects <- n_total - n_fixed_effects
  number_of_parameters <- c(
    fixed_effects = n_fixed_effects,
    random_effects = n_random_effects
  )
  rm(n_total, n_fixed_effects, n_random_effects)

  # get_obj() never records again an obj that fit_fims() did not make, such
  # as one a user builds with RTMB::MakeADFun(). It compares a model it
  # records again with the report below at the point the report used.
  if (is.environment(obj[["env"]])) {
    if (is.null(obj[["env"]][["fims_session"]])) {
      obj[["env"]][["fims_session"]] <- FALSE
    }
    obj[["env"]][["fims_report_point"]] <- obj[["env"]][["last.par.best"]]
  }

  # Compute the full per-parameter gradient vector once at construction time.
  # max_gradient and the estimates table below use it, so obj$gr() is only
  # ever called here.
  # as.numeric() is required because obj$gr() returns a matrix (1xn) in some
  # call patterns, which would fail the "numeric" slot type check.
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

  # Get the report
  report <- obj[["report"]](obj[["env"]][["last.par.best"]])
  check_tape_matches_report(obj, report, sdreport)

  # Build the get_estimates() table once, so get_estimates() only reads the
  # slot.
  estimates <- estimates_table(input, obj, report, gradient_vector, sdreport)

  # Name the sdreport's parameters by their parameter ids
  sdreport <- name_by_parameter_id(sdreport, input[["parameter_table"]])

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
    estimates = estimates,
    convergence = convergence,
    session_info = session_info
  )
  fit
}

#' Stop when the tape and the plain-R report disagree
#'
#' RTMB computes the report by running the model in R with ordinary numbers,
#' while the objective, its derivatives and the standard errors come from the
#' tape. A function that turns a parameter value into an ordinary number
#' while RTMB records the model, with no warning or with the warning hidden,
#' gives a wrong value on the tape only. A constant parameter is an AD value
#' too. This compares, at `obj$env$last.par.best`, the taped joint negative
#' log-likelihood with the report's `jnll`, and each sdreport value with the
#' same quantity in the report.
#'
#' @param obj The output of RTMB::MakeADFun().
#' @param report The output of `obj$report()` at `obj$env$last.par.best`.
#' @param sdreport The output of RTMB::sdreport(), or an empty list.
#' @return `TRUE`, invisibly, when they agree.
#' @noRd
check_tape_matches_report <- function(obj, report, sdreport) {
  best_point <- obj[["env"]][["last.par.best"]]
  taped <- list(jnll = obj[["env"]][["f"]](best_point, order = 0))
  plain <- list(jnll = report[["jnll"]])
  if (length(sdreport) > 0) {
    # sdreport() estimates the random effects again at its fixed effects, so
    # the report is run at the same point as the sdreport values. Every
    # quantity with a standard error is also in the report, so one missing
    # from the report counts as a difference.
    sdreport_point <- best_point
    sdreport_point[obj[["env"]][["lfixed"]]()] <- sdreport[["par.fixed"]]
    sdreport_point[obj[["env"]][["random"]]] <- sdreport[["par.random"]]
    sdreport_report <- obj[["report"]](sdreport_point)
    values <- sdreport[["value"]]
    for (name in unique(names(values))) {
      taped[[name]] <- values[names(values) == name]
      # The schedule core reports a population quantity pooled, then by
      # category. Only the pooled value has standard errors.
      plain[[name]] <- utils::head(
        unlist(sdreport_report[[name]], use.names = FALSE),
        length(taped[[name]])
      )
    }
  }
  # The tape repeats the plain-R arithmetic, so the 2 agree to rounding error.
  # A value fixed on the tape usually differs by far more.
  tolerance <- sqrt(.Machine[["double.eps"]])
  differs <- vapply(names(taped), function(name) {
    taped_value <- as.numeric(taped[[name]])
    plain_value <- as.numeric(plain[[name]])
    if (length(taped_value) != length(plain_value) ||
      !identical(is.na(taped_value), is.na(plain_value))) {
      return(TRUE)
    }
    finite <- is.finite(taped_value) & is.finite(plain_value)
    infinite_differs <- !finite & !is.na(plain_value) &
      taped_value != plain_value
    any(infinite_differs) ||
      any(abs(taped_value[finite] - plain_value[finite]) >
        tolerance * pmax(abs(plain_value[finite]), 1))
  }, logical(1))
  if (any(differs)) {
    cli::cli_abort(c(
      "x" = "The recorded model and the report, which RTMB computes in plain
      R, give different values of {.val {names(taped)[differs]}}.",
      "i" = "This usually means a function turned a parameter value into an
      ordinary number while RTMB recorded the model. R gave no warning, or
      the warning was hidden, such as by {.fn suppressWarnings}. See Step 1
      in {.file vignettes/adding-new-module.Rmd}.",
      "i" = "Run {.code devtools::test(filter = \"call_module\")} to check
      each module function against plain R."
    ))
  }
  invisible(TRUE)
}

#' Fit a FIMS model (BETA)
#'
#' @param input Input list as returned by [initialize_fims()]. Which values
#'   are estimated, held constant or shared comes from the `estimation_type`
#'   and `map_group` columns of the parameter tibble, which [initialize_fims()]
#'   turns into `input[["map"]]`, 1 factor per model parameter. Rows of the
#'   same parameter (module, fleet and label) with the same `map_group` share
#'   1 estimate, so they must have identical starting values. The same
#'   `map_group` in 2 parameters does not share a value between them.
#' @param get_sd A boolean specifying if the [RTMB::sdreport()] should be
#'   calculated? It is skipped when `optimize = FALSE` or [stats::nlminb()]
#'   fails. It is also skipped when the maximum gradient is above 0.01 or not
#'   finite, because standard errors far from the optimum are not meaningful.
#' @param save_sd A logical, with the default `TRUE`, indicating whether the
#'   sdreport is returned in the output. If `FALSE`, the slot for the report
#'   will be empty.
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
#' @param control A list of optimizer settings passed to [stats::nlminb()].
#'   The default is a list of 3: `eval.max = 10000`,
#'   `iter.max = 10000`, and `trace = 0`.
#' @param filename Character string giving a file name to save the fitted
#'   object as an RDS object. Defaults to NULL. Not yet implemented: any
#'   other value gives a warning and nothing is saved.
#' @param getReportCovariance A logical passed to [RTMB::sdreport()], with the
#'   default `FALSE`. Standard errors of all parameters and derived quantities
#'   are calculated either way. If `TRUE`, the full covariance matrix of the
#'   derived quantities is also calculated and stored as `cov` in the
#'   `sdreport`; it grows with the square of the number of derived quantities
#'   and can use several GB of memory. If `FALSE`, `cov` is `NA`. This
#'   argument is used only when the sdreport is calculated (see `get_sd`).
#' @param report_age_to_length_conversion_derived A logical, with the default
#'   `FALSE`. If `TRUE`, the report includes the growth-derived
#'   age-to-length conversion for every fleet and year in
#'   `age_to_length_conversion_derived`. Each fleet's conversion is at the
#'   time of its compositions, such as the midpoint of its fishing window, so
#'   it can differ from the start-of-year `growth_mean_LAA`. It is large, so
#'   it is left out by default.
#' @param jacobian A logical, with the default `FALSE`. Use `TRUE` only for
#'   MCMC. Each prior on a natural value, such as `M ~ normal(0.2, 0.05)` in
#'   [add_priors()], then adds the log Jacobian of its transformation, such
#'   as log(M) for M estimated on the log scale, so the sampler draws M from
#'   that prior. A prior on the scale the model estimates, such as
#'   `log(M) ~ normal(log(0.2), 0.2)`, needs none. A multivariate normal
#'   prior, such as `cbind(M, growth_coefficient) ~ dmvnorm(...)`, adds the
#'   log Jacobian of every natural value it scores, such as M of each sex.
#'   With `FALSE`, the estimates maximize the likelihood times the prior on
#'   the natural value.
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
#'
#' [get_estimates()] keeps every parameter row and gives shared values the
#' same estimate and standard error. Constant values keep their starting
#' values and have `NA` standard errors. Gradients are reported only on the
#' first row of each shared value. Parameter counts refer to the values that
#' are estimated. If all fixed effects are held constant, the random-effects
#' model is evaluated without an outer optimizer. If every value is held
#' constant, use `optimize = FALSE`.
#'
#' With [add_reference_points()], the model is fitted without its reference
#' points. They are added after the fit, at the estimates, so they do not
#' change the estimates, and the sdreport gives their standard errors.
#'
#' For a target that no F reaches, `fit_fims()` warns, and the target's
#' reference points are `NA`. With `optimize = FALSE`, they are solved at the
#' starting values. [get_obj()] of a fit read from a file solves them again
#' at the fit's estimates.
#'
#' With [add_projection()], the model is fitted with the `Fmort` rows of the
#' projection years held at their values, and the projection is added after
#' the fit in the same way. Random effects of the projection years, such as
#' `log_r`, are found again with the projected F, and the standard errors use
#' the Hessian of the fixed effects from the fit. For a catch that no F reaches, `fit_fims()`
#' warns, and the projection is `NA` from that year on.
#'
#' A fit with random effects can need several GB of memory for a long time
#' series. While it runs, `fit_fims()` records each matrix product as 1 atomic
#' operation, with `RTMB::TapeConfig(atomic = "enable")`. This gives the same
#' values, to rounding, with less memory and faster gradients when there are
#' random effects. The setting is global to the R session, so it restores the
#' previous setting when it returns. To use less memory again, at the cost of
#' a slower gradient, compress the Hessian of the random effects before
#' calling `fit_fims()`, with
#' `TMB::config(tmbad.sparse_hessian_compress = 1, DLL = "RTMB")`. At the same
#' parameter values the objective, gradient, and standard errors are the same
#' to rounding, but the optimizer can stop at a slightly different point, so
#' the convergence checks can change. This setting lasts for the R session
#' and does not reach parallel workers.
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
                     getReportCovariance = FALSE,
                     report_age_to_length_conversion_derived = FALSE,
                     jacobian = FALSE) {
  rlang::check_number_whole(number_of_newton_steps, min = 0)
  rlang::check_bool(jacobian)
  if (!is.list(input) || is.null(input[["model_data"]]) ||
    is.null(input[["parameter_table"]])) {
    cli::cli_abort(c(
      "x" = "{.arg input} is not a model from {.fn initialize_fims}.",
      "i" = "Build it with {.code initialize_fims(parameters, data)}."
    ))
  }
  # Checked before the fit, which can take minutes, rather than after it.
  true_or_false <- c(
    get_sd = rlang::is_bool(get_sd), save_sd = rlang::is_bool(save_sd),
    optimize = rlang::is_bool(optimize)
  )
  if (!all(true_or_false)) {
    not_true_or_false <- names(true_or_false)[!true_or_false]
    cli::cli_abort(c(
      "x" = "{.arg {not_true_or_false}} {?is/are} not {.code TRUE} or
      {.code FALSE}.",
      "i" = "Set {.arg {not_true_or_false}} to {.code TRUE} or
      {.code FALSE}."
    ))
  }
  if (!is_single_number(number_of_loops) || number_of_loops < 0) {
    cli::cli_abort(c(
      "x" = "{.arg number_of_loops} is {.code {deparse(number_of_loops)}}.",
      "i" = "{.arg number_of_loops} must be 1 number >= 0."
    ))
  }
  not_parameters <- setdiff(names(input[["map"]]), names(input[["parameters"]]))
  if (length(not_parameters) > 0) {
    cli::cli_abort(c(
      "x" = "{.code input[[\"map\"]]} has {.val {not_parameters}}, which
      {?is not a model parameter/are not model parameters}.",
      "i" = "Hold values constant with {.var estimation_type} {.val constant}
      in the parameter tibble, and share 1 estimate with the {.var map_group}
      column, e.g., {.fn add_process} with {.code cut(year, ...)} for time
      blocks.",
      "i" = "Compare {.code names(input[[\"map\"]])} with
      {.code names(input[[\"parameters\"]])} to see which names do not match."
    ))
  }
  # Each level of a map factor is 1 estimate. A level with no values, as left
  # by `map[i] <- NA`, would be an estimate with no starting value, so unused
  # levels are dropped. A map entry that is not a factor is left for RTMB to
  # refuse.
  input[["map"]] <- lapply(input[["map"]], function(map) {
    if (is.factor(map)) droplevels(map) else map
  })
  # If the estimation_type of all parameters is constant, FIMS will abort if
  # optimize is set to TRUE
  n_estimated <- sum(!is.na(unlist(input[["map"]])))
  if (optimize && n_estimated == 0) {
    cli::cli_abort("FIMS must have at least one parameter to optimize.")
  }

  # The Hessian tape of the random effects grows with the square of the
  # number of years, because each recruitment deviation reaches every later
  # year. Atomic matrix products shrink it without changing values. The
  # setting is read whenever a tape is recorded, including in
  # RTMB::sdreport(), so it stays on for the whole fit. Hessian compression
  # shrinks the tape further but makes each gradient several times slower,
  # so it is left to the user.
  user_tape_config <- RTMB::TapeConfig()
  on.exit(RTMB::TapeConfig(user_tape_config), add = TRUE)
  RTMB::TapeConfig(atomic = "enable")

  model_data <- input[["model_data"]]
  # Standard errors of derived quantities are only needed for an sdreport.
  model_data[["adreport"]] <- get_sd
  model_data[["report_age_to_length_conversion_derived_tensor"]] <-
    isTRUE(report_age_to_length_conversion_derived)
  model_data[["jacobian"]] <- jacobian
  # RTMB records the model once, with parameters as AD values. Some base R
  # functions, such as as.integer(), turn an estimated value into an ordinary
  # number with only the warning below, and the tape keeps that number at
  # every parameter value. In R 4.6, which.max() and which.min() stop with
  # the error below instead, which does not say which value was the cause.
  # gettext() gives each message in the language R uses, so the match works
  # when R is not in English.
  dropped_value_warning <- gettext(
    "imaginary parts discarded in coercion",
    domain = "R"
  )
  unordered_value_error <- gettext("cannot xtfrm 'x'", domain = "R-base")
  fit_fims_env <- environment()
  stop_on_ordinary_number <- function(condition, message) {
    if (grepl(message, conditionMessage(condition), fixed = TRUE)) {
      cli::cli_abort(c(
        "x" = "A function turned an estimated value into an ordinary
        number while RTMB recorded the model.",
        "i" = "Use {.fn approx}, {.fn var}, {.fn as.integer},
        {.fn which.max} and {.fn which.min} only on data, not on
        parameters or values computed from them. See Step 1 in
        {.file vignettes/adding-new-module.Rmd}.",
        "i" = "Run {.code rlang::last_trace()} to see which function did
        this."
      ), call = fit_fims_env)
    }
  }
  record_model <- function(model_data, parameters) {
    obj <- withCallingHandlers(
      RTMB::MakeADFun(
        function(parameters) fims_model(parameters, model_data),
        parameters,
        map = input[["map"]],
        random = if (length(input[["random"]]) > 0) input[["random"]],
        silent = TRUE
      ),
      warning = function(condition) {
        stop_on_ordinary_number(condition, dropped_value_warning)
      },
      error = function(condition) {
        stop_on_ordinary_number(condition, unordered_value_error)
      }
    )
    # get_obj() uses these to record the model again for a fit read from a
    # file (see `fims_session`).
    obj[["env"]][["fims_session"]] <- fims_session
    obj[["env"]][["fit_fims_arguments"]] <- list(
      get_sd = get_sd,
      report_age_to_length_conversion_derived =
        report_age_to_length_conversion_derived,
      jacobian = jacobian
    )
    obj
  }
  # Reference points and the projection are solved at the estimates, so the
  # model is optimized without them and recorded again with them after the
  # fit (record_after_fit() below). The fit's input keeps the roots of their
  # solves and the bins with fish, which its report in plain numbers reads
  # (estimates_table()). A new fit finds them again at its own point.
  plain_results <- list(
    reference_points = c("log_multiplier_starts", "bins_with_fish"),
    # get_projection() reads the labels, and the model code does not.
    projection = c("log_multiplier_starts", "labels")
  )
  after_fit_settings <- list()
  for (name in names(plain_results)) {
    if (utils::hasName(model_data, name)) {
      after_fit_settings[[name]] <- model_data[[name]]
      # list(NULL) keeps the names, which the model code reads.
      after_fit_settings[[name]][plain_results[[name]]] <- list(NULL)
      model_data[[name]] <- NULL
    }
  }
  # The model data with the reference points and the projection, and their
  # roots in plain numbers at a point of the model.
  settings_at <- function(obj, point) {
    parameters <- obj[["env"]][["parList"]](par = point)
    with_settings <- model_data
    with_settings[names(after_fit_settings)] <- after_fit_settings
    at_point <- model_predictions(parameters, with_settings)
    for (name in names(after_fit_settings)) {
      for (result in plain_results[[name]]) {
        with_settings[[name]][[result]] <- at_point[[name]][[result]]
      }
    }
    list(parameters = parameters, model_data = with_settings)
  }
  # Records the model again at the point of obj, the estimates or the
  # starting values, with its reference points and projection. Each root
  # found there in plain numbers starts the Newton steps of the new tape,
  # which give its derivatives (reference_points() and project_year()). A
  # target that no F reaches warns here, and its root of NA gives it NA
  # values on the new tape, so the fit is kept. The reference points feed
  # only REPORT() and ADREPORT(), and the projection changes only the years
  # that no data inform, so the new tape has the objective of the fit, and
  # it takes the fit's point.
  record_after_fit <- function(obj, at) {
    recorded <- record_model(at[["model_data"]], at[["parameters"]])
    for (name in c("last.par", "last.par.best", "value.best")) {
      recorded[["env"]][[name]] <- obj[["env"]][[name]]
    }
    # The new tape is recorded at the fit's point, and keeps the starting
    # values of the 1st tape.
    recorded[["par"]] <- obj[["par"]]
    recorded[["env"]][["par"]] <- obj[["env"]][["par"]]
    # As for the 1st tape, the Hessian of the random effects is taped while
    # atomic matrix products are on.
    force(recorded[["env"]][["spHess"]])
    recorded
  }
  obj <- record_model(model_data, input[["parameters"]])
  # The map can be edited by name after initialize_fims(), so each row's map
  # level is read from the map used here. This comes after RTMB has checked
  # the map, so a map RTMB refuses gets RTMB's message.
  input[["parameter_table"]] <- levels_from_map(input)
  # The Hessian of the random effects is taped the first time it is used.
  # Taping it now, while atomic matrix products are on, means that a model
  # from optimize = FALSE keeps the small tape when it is evaluated later.
  force(obj[["env"]][["spHess"]])
  parameter_names <- parameter_labels(
    names(obj[["par"]]),
    input[["parameter_table"]]
  )
  random_effects_names <- parameter_labels(
    names(obj[["env"]][["last.par.best"]])[obj[["env"]][["random"]]],
    input[["parameter_table"]]
  )
  if (!optimize) {
    # The reference points and the projection are solved at the starting
    # values, where the other derived quantities are reported.
    if (length(after_fit_settings) > 0) {
      at <- settings_at(obj, obj[["env"]][["last.par.best"]])
      obj <- record_after_fit(obj, at)
      input[["model_data"]][names(after_fit_settings)] <-
        at[["model_data"]][names(after_fit_settings)]
    }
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
  fitted_obj <- obj
  if (length(after_fit_settings) > 0) {
    # The projection moves the random effects of its years, such as log_r,
    # which follow the projected spawning output. They are found again on
    # the new tape, and the roots at that point are the ones kept, so a
    # target that no F reaches warns there.
    finds_random_again <- utils::hasName(after_fit_settings, "projection") &&
      length(obj[["env"]][["random"]]) > 0
    at <- withCallingHandlers(
      settings_at(obj, obj[["env"]][["last.par.best"]]),
      fims_target_not_reached = function(condition) {
        if (finds_random_again) invokeRestart("muffleWarning")
      }
    )
    obj <- record_after_fit(obj, at)
    if (utils::hasName(after_fit_settings, "projection")) {
      objective <- obj[["fn"]](opt[["par"]])
      if (finds_random_again) {
        moved <- settings_at(obj, obj[["env"]][["last.par"]])
        # If the roots move, the model is recorded again from them, so the
        # Newton steps start at the root.
        starts <- function(at) {
          unlist(at[["model_data"]][["projection"]][["log_multiplier_starts"]])
        }
        if (!isTRUE(all.equal(starts(moved), starts(at), tolerance = 1e-10))) {
          at <- moved
          obj <- record_after_fit(obj, at)
          objective <- obj[["fn"]](opt[["par"]])
        }
        obj[["env"]][["last.par.best"]] <- obj[["env"]][["last.par"]]
        obj[["env"]][["value.best"]] <- objective
      }
      # No density of the fit reads a projection year
      # (check_projection_reads()), so the projection keeps the objective.
      keeps_objective <- isTRUE(
        all.equal(objective, opt[["objective"]], tolerance = 1e-8)
      )
      if (!keeps_objective) {
        cli::cli_warn(c(
          "!" = "With the projection, the objective at the estimates is
          {.val {objective}}, where the fit gave {.val {opt[['objective']]}}.",
          "i" = "The projection should not change the objective, so the
          estimates may not be those of the model with the projection. The
          standard errors are computed on the model with the projection."
        ))
      }
    }
    input[["model_data"]][names(after_fit_settings)] <-
      at[["model_data"]][names(after_fit_settings)]
  }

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

  time_sdreport <- NA
  if (get_sd && !gradient_failed) {
    t2 <- Sys.time()
    # With a projection, the Hessian of the fixed effects comes from the
    # fit's tape, as RTMB::sdreport() would compute it, so it does not find
    # the random effects again through the projection's solves for each
    # finite difference. Both tapes have the same objective, checked after
    # the fit.
    hessian_fixed <- NULL
    if (utils::hasName(after_fit_settings, "projection") && keeps_objective) {
      hessian_fixed <- stats::optimHess(
        opt[["par"]], fitted_obj[["fn"]], fitted_obj[["gr"]]
      )
    }
    sdreport <- RTMB::sdreport(
      obj,
      par.fixed = opt[["par"]],
      hessian.fixed = hessian_fixed,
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
  # The NLL check reads the report that FIMSFit() builds and the model data
  fit@convergence <- dplyr::bind_rows(
    mle_convergence,
    check_nll_convergence(opt, get_report(fit), input[["model_data"]]),
    sdreport_convergence
  )
  # The sdreport is dropped only after FIMSFit() has used it, so
  # get_estimates() still has the standard errors.
  if (!save_sd) {
    fit@sdreport <- list()
  }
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
    # A fit saved by an older version of FIMS can lack newer slots.
    Filter(function(y) methods::.hasSlot(x, y), slotNames(class(x))),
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
#' @param obj The RTMB object used for fitting.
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
    check_nll_convergence(get_opt(fit), get_report(fit), input[["model_data"]]),
    convergence_tibble(
      check = "sdreport",
      severity = "NOTE",
      message = "Hessian not checked because the optimization failed."
    )
  )
  fit
}

#' Name the sdreport's parameters, ending in the parameter id
#'
#' Each estimated value is named "<name>.<parameter id>", so the sdreport's
#' rows can be matched to get_estimates(). Values that share 1 estimate take
#' the id of the first.
#'
#' @param sdreport The sdreport, or an empty list.
#' @param parameter_table The `parameter_table` from initialize_fims().
#' @noRd
name_by_parameter_id <- function(sdreport, parameter_table) {
  if (length(sdreport) == 0) {
    return(sdreport)
  }
  fixed_names <- parameter_labels(
    names(sdreport[["par.fixed"]]),
    parameter_table
  )
  names(sdreport[["par.fixed"]]) <- fixed_names
  dimnames(sdreport[["cov.fixed"]]) <- list(fixed_names, fixed_names)
  if (length(sdreport[["par.random"]]) > 0) {
    names(sdreport[["par.random"]]) <- parameter_labels(
      names(sdreport[["par.random"]]),
      parameter_table
    )
  }
  sdreport
}

#' Label each estimated value by its parameter id
#'
#' The label is "<name>.<parameter id>", e.g., `"Fleet.fleet1.log_Fmort.6"`,
#' the same in the sdreport and the convergence checks. Values that share 1
#' estimate take the id of the first.
#'
#' @param rtmb_names RTMB parameter names, 1 per estimated value, in RTMB's
#'   order.
#' @param parameter_table The `parameter_table` from initialize_fims().
#' @noRd
parameter_labels <- function(rtmb_names, parameter_table) {
  # RTMB repeats a parameter's name for each estimated value, so the position
  # within the name is the map level stored in rtmb_level.
  level <- stats::ave(seq_along(rtmb_names), rtmb_names, FUN = seq_along)
  row <- match(
    paste(rtmb_names, level),
    paste(parameter_table[["rtmb_name"]], parameter_table[["rtmb_level"]])
  )
  paste(rtmb_names, parameter_table[["parameter_id"]][row], sep = ".")
}
