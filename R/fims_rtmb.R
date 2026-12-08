#' Load the experimental RTMB modeling tools
#'
#' Creates a fresh environment containing the experimental RTMB biology,
#' population, and assessment functions shipped with FIMS.
#'
#' @details
#' This interface is experimental and may change. RTMB is an optional dependency
#' and must be installed separately. Version 1.7 is the lowest validated RTMB
#' release. The standalone checks pass with RTMB 1.7, 1.8, and 1.9 paired with
#' TMB 1.9.20, and RTMB 2.0 paired with TMB 1.9.25. These are tested pairs;
#' arbitrary combinations have not been validated.
#'
#' Each call creates independent function bindings and does not reset the FIMS
#' object registry or change the backend used by existing fitting functions.
#' Loading the FIMS package still loads its usual compiled library. The RTMB
#' tools can also be sourced directly without loading FIMS; see the README and
#' module contracts in \code{system.file("rtmb", package = "FIMS")}.
#'
#' @return An environment containing the experimental constructors, kernels,
#'   prediction functions, and assessment helpers. Use \code{$} to access them.
#'   Model configurations and runtime parameters are ordinary R lists.
#' @export
#' @examples
#' if (requireNamespace("RTMB", quietly = TRUE) &&
#'     utils::packageVersion("RTMB") >= "1.7") {
#'   rtmb <- fims_rtmb()
#'   model <- with(rtmb, rtmb_population_model(
#'     biology_context(0:10, seq(0, 120, 2)),
#'     years = 2000:2004,
#'     groups = list(stock = rtmb_group(
#'       rtmb_biology_vb(biology_example_parameters()), mortality = 0.2
#'     )),
#'     recruitment = rtmb_recruitment_bh(1000, 0.75, c(stock = 1)),
#'     fleet = rtmb_fleet(
#'       rtmb_selectivity("age_logistic", location = 3, slope = 1),
#'       values = 0.2
#'     )
#'   ))
#'   prediction <- rtmb$rtmb_population(model)
#'   prediction$catch_weight
#' }
fims_rtmb <- function() {
  if (!requireNamespace("RTMB", quietly = TRUE) ||
      utils::packageVersion("RTMB") < "1.7") {
    stop("The experimental RTMB tools require RTMB >= 1.7. Install RTMB separately.",
      call. = FALSE
    )
  }
  path <- system.file("rtmb", package = "FIMS")
  loader <- file.path(path, "load.R")
  if (!nzchar(path) || !file.exists(loader)) {
    stop("The installed FIMS RTMB source directory is incomplete.", call. = FALSE)
  }
  tools <- new.env(parent = baseenv())
  sys.source(loader, envir = tools)
  tools$rtmb_load(path, envir = tools)
  # RTMB attaches this overload to the search path while taping. Our isolated
  # environment bypasses that path, so dispatch explicitly at evaluation time.
  tools$c <- function(...) RTMB::ADoverload("c")(...)
  tools
}
