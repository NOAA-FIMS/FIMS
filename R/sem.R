# The structural equation model (SEM): covariates and process deviations as
# 1 Gaussian Markov random field (GMRF)
#
# add_sem() writes 1 row per path into the parameter tibble (module_name
# "SEM", the path's name as the label, and its `from` and `to` nodes and
# `lag`) and moves each process it names into the SEM. A node is a
# covariate (add_covariate()) or a process by year (add_process()). The
# values of the nodes in every year are x, and the paths are P, with the
# effect of x_j on x_i in P[i, j]. With node SDs D,
#   x = P x + e, e ~ Normal(0, D^2),
# so x has the precision Q = t(I - P) D^-2 (I - P), which is sparse and is
# defined even when same-year paths form a cycle, as long as I - P is
# invertible, as in the dsem package (gmrf_parameterization "full"). With
# covariances (`<->` paths), e = t(G) u with u standard normal, and
# Q = t(I - P) solve(t(G) G) (I - P). constant_variance "marginal" and
# "diagonal" rescale I - P or G as dsem does (sem_rescale_variance()).
#
# A path from a node to itself with a lag of 1 is an AR1 correlation. It is
# estimated as logit_rho, as for an AR1 process from add_process(), and the
# node's first year has the stationary SD, as in ar1_process_lpdf(). The
# density differs from dsem's in that first year and for random walks, whose
# first year has no density.
#
# initialize_fims() reads the rows into 1 density (sem_density_spec(),
# resolve_sem_density()), whose nll_components label is "sem", and
# sem_log_density() scores it with RTMB::dgmrf().

#' Add paths to the structural equation model
#'
#' The structural equation model (SEM) links covariates ([add_covariate()])
#' and processes by year ([add_process()]). Each covariate or process is a
#' node, and each path is a linear effect of 1 node on another in the same
#' year (lag 0) or a later year. Together they form 1 multivariate normal
#' density, a Gaussian Markov random field (GMRF). It scores every node's
#' values in every year together, so a missing covariate year is estimated
#' from the other nodes.
#'
#' The density is that of \eqn{x = P x + e}, with
#' \eqn{e \sim N(0, D^2)}. Here \eqn{x} holds each node's values minus its
#' mean, or minus its first year's value for a random walk. \eqn{P} holds the
#' path coefficients, and the diagonal of \eqn{D} holds each node's SD. So
#' \eqn{x} has the precision
#' \deqn{Q = (I - P)^T D^{-2} (I - P).}
#' This is the density of dsem, except in the first year of a random walk or
#' of a node with an AR1 path (rule 4).
#'
#' The SEM, its paths and their text follow the dsem package by Jim Thorson
#' (Thorson et al. 2024). FIMS builds the precision as dsem does with
#' `gmrf_parameterization = "full"`.
#'
#' Each path is a row of the parameter tibble with `module_name` "SEM", its
#' name as the `label`, and `from`, `to` and `lag` columns. So
#' [add_priors()] puts a prior on a path with `module_name = "SEM"`. The
#' prior on an AR1 path (rule 3) is on the logit scale. It names the node's
#' fleet when the node has 1, such as
#' `add_priors(parameters, log_q_logit_rho ~ normal(0, 1),
#' module_name = "SEM", fleet = "survey1")`. [add_priors()] does not take a
#' transition. So the AR1 path of a transition's process, or of a node with
#' no fleet or transition, can take a prior only when no other node with
#' its label has an AR1 path. It then needs only `module_name = "SEM"`.
#'
#' Paths are written as in the dsem package, 1 per line:
#' `from -> to, lag, name` for an effect, or `first <-> second, 0, name`
#' for a covariance. A node's own SD is its `log_sd` row, so a node has no
#' `<->` line to itself.
#' - `from` and `to` are nodes. A covariate is its name, such as `SST`. A
#'   process by year is its label, such as `log_devs` for recruitment
#'   deviations, with its fleet or transition in brackets when it has 1,
#'   such as `log_q[survey1]`.
#' - `lag` is a whole number of years, 0 or more. With lag k, `from` in year
#'   t - k affects `to` in year t. So
#'   `SST -> log_devs, 1, SST_to_recruitment` is the effect of SST in year
#'   t - 1 on the recruitment deviation in year t. Year t is the deviation's
#'   year in [get_estimates()], the year the recruits enter the model.
#' - `<->` is a covariance between the innovations of 2 nodes in the same
#'   year, so its lag is 0. As in dsem, the innovations are \eqn{G^T u},
#'   with \eqn{u} standard normal, the SD of each node on the diagonal of
#'   \eqn{G}, and the coefficient of `first <-> second` in the row of
#'   `second` and the column of `first`. A fixed covariance with no name is
#'   labeled `<first>_with_<second>`.
#' - `name` is the path coefficient's label in the parameter tibble. It
#'   starts with a letter and has only letters, numbers and `_`. The
#'   coefficient starts at 0 and is estimated. A 4th field is its starting
#'   value. With `NA` as the name, the path is fixed at its starting value,
#'   such as `SST -> log_devs, 0, NA, 0.5`. A name that ends in `logit_rho`
#'   is refused on any path but an AR1 path (rule 3).
#' - A coefficient is the change in `to` for a change of 1 in `from`, on the
#'   scales in [get_estimates()].
#' - A line with only a node puts the node in the SEM with no path.
#' - Lines can be in 1 string or in several calls. Text after `#` is a
#'   comment.
#'
#' Rules:
#' 1. A node is a covariate from [add_covariate()] or a process with a
#'    random term by year, such as `log_devs` from
#'    [setup_default_parameters()] or `log_q` after
#'    `add_process(log_q ~ 1 + (1 | year), ...)`. Add each before
#'    `add_sem()` names it. A process by age and year, or by level and
#'    year, is not a node.
#' 2. A process in the SEM takes its variance only from the SEM. Its own
#'    density is not added, and its mean and SD are the node's mean and SD.
#'    A random walk process gets a path from the node to itself with a
#'    lag of 1, named after the node and `_rho`, such as `log_q_survey1_rho`,
#'    and fixed at 1. The SEM scores every value of a node, so every value
#'    of a process in the SEM must be estimated. [initialize_fims()] stops
#'    at a constant value, such as a `log_Fmort` of -200 in a year with no
#'    catch.
#' 3. A path from a node to itself with a lag of 1 is an AR1 path. Its
#'    coefficient is the correlation rho of an AR1 process. As in
#'    [add_process()], rho is estimated as `logit_rho`, so it is between -1
#'    and 1. The row is labeled `logit_rho`, with the node's label in
#'    `target_label` and its fleet or transition. So [get_estimates()]
#'    reports it as `<label>_logit_rho`, such as `log_q_logit_rho` for
#'    `log_q[survey1]`, and a path given another name is renamed, with a
#'    message. Its starting value is rho, between -1 and 1. For a random
#'    walk, use `rw(1 | year)`. An AR1 covariate ([add_covariate()]) has
#'    this path already. An AR1 process is not a node. Give the process
#'    `(1 | year)` instead and write its AR1 path, such as
#'    `log_q[survey1] -> log_q[survey1], 1, log_q_logit_rho`. With no other
#'    path, this is the density of the AR1 process. A path from a node to
#'    itself with a lag of 2 or more has no bounds.
#' 4. Every year of a node has the node's SD given its parents, as in dsem,
#'    except the first year of a random walk or of a node with an AR1 path.
#'    The first year of a node with an AR1 path has no value the year
#'    before. So it has the SD \eqn{\sigma / \sqrt{1 - \rho^2}} given its
#'    other parents, the stationary SD of an AR1 process. dsem gives it
#'    \eqn{\sigma}. rho rounds to 1 when `logit_rho` is above about 36.7,
#'    and to -1 when it is below about -38.1. There the SD is infinite and
#'    the density is not finite, as for an AR1 process. With
#'    `constant_variance` "marginal" or "diagonal", the first year has the
#'    node's SD, as in dsem.
#' 5. A path from a random walk passes on its value minus its first year's
#'    value. A path into a random walk acts on its step, its value minus its
#'    value the year before, and has no effect in its first year. A path has
#'    no effect in year t when `from` has no value in year t - k, such as
#'    before its first year.
#' 6. Each combination of `from`, `to` and `lag` is given once, and each
#'    pair of nodes has at most 1 `<->` line, in either order. Each path
#'    name is used once, except that an AR1 path is named by its node's
#'    label. So the AR1 paths of `log_q[survey1]` and `log_q[fleet1]` are
#'    both `log_q_logit_rho`, 2 parameters told apart by their fleets.
#'
#' Use [get_sem()] to print the paths.
#'
#' @param parameters The parameter tibble.
#' @param model The paths, as text with 1 path per line.
#' @param constant_variance What the SD of each node, its `log_sd` row,
#'   holds constant, as in dsem: "conditional" (the default), its SD given
#'   its parents; "marginal", its SD over all the paths, by rescaling the
#'   rows of \eqn{I - P}; or "diagonal", its SD over all the paths, by
#'   rescaling the diagonal of \eqn{G}. With covariances, "marginal" and
#'   "diagonal" differ, as in dsem. `NULL` keeps the SEM's setting. 1
#'   setting applies to the whole SEM.
#' @return The parameter tibble with the path rows added and the processes
#'   the paths name moved into the SEM.
#' @references
#' Thorson, J.T., Andrews, A.G., Essington, T.E., and Large, S.I. 2024.
#' Dynamic structural equation models synthesize ecosystem dynamics
#' constrained by ecological mechanisms. Methods in Ecology and Evolution
#' 15(4): 744-755. https://doi.org/10.1111/2041-210X.14289.
#'
#' Thorson, J.T. dsem: Dynamic structural equation models. R package version
#' 3.0.0. https://github.com/James-Thorson-NOAA/dsem.
#' @seealso [add_covariate()], [get_sem()]
#' @keywords setup_default_parameters
#' @export
#' @examples
#' \dontrun{
#' # data_big, years 1 to 30, with 2 covariates
#' years <- 1:30
#' data <- data_big |>
#'   dplyr::bind_rows(tibble::tibble(
#'     type = "covariate", fleet = rep(c("SST", "NGAO"), each = 30),
#'     timing = rep(years, 2), observed = c(10 + sin(years / 3), cos(years / 2)),
#'     unit = "index"
#'   )) |>
#'   FIMSFrame()
#' parameters <- setup_default_parameters(data) |>
#'   add_covariate(NGAO ~ ar1(1 | year)) |>
#'   add_covariate(SST ~ (1 | year)) |>
#'   add_sem("
#'     NGAO -> SST, 0, NGAO_to_SST
#'     SST -> log_devs, 1, SST_to_recruitment
#'   ")
#' get_sem(parameters)
#' }
add_sem <- function(parameters, model, constant_variance = NULL) {
  if (!is.null(constant_variance)) {
    constant_variance <- rlang::arg_match(
      constant_variance, sem_constant_variances
    )
  }
  parameters <- add_sem_columns(add_process_columns(parameters))
  lines <- parse_sem_text(model)
  for (node in unique(c(lines[["from"]], stats::na.omit(lines[["to"]])))) {
    parameters <- join_sem_node(parameters, node)
  }
  paths <- dplyr::filter(lines, !is.na(.data[["to"]]))
  is_fixed <- is.na(paths[["name"]])
  path_rows <- sem_path_rows(
    paths[["from"]], paths[["to"]], paths[["lag"]],
    dplyr::coalesce(
      paths[["name"]],
      sem_path_label(
        paths[["from"]], paths[["to"]], paths[["lag"]], paths[["arrow"]]
      )
    ),
    dplyr::coalesce(paths[["start"]], 0),
    dplyr::if_else(is_fixed, "constant", "fixed_effects"),
    paths[["arrow"]]
  )
  # A path given twice is refused first, so a random walk's own line read
  # back from get_sem() is not mistaken for an AR1 path that starts at 1.
  check_repeated_paths(parameters, path_rows)
  ar1_rows <- bound_ar1_paths(path_rows, parameters)
  check_path_names(parameters, ar1_rows)
  given_name <- path_rows[["label"]]
  is_renamed <- ar1_rows[["label"]] %in% "logit_rho" &
    path_rows[["estimation_type"]] != "constant" &
    given_name != flat_label(ar1_rows)
  if (any(is_renamed)) {
    cli::cli_inform(c(
      "i" = "A path from a node to itself with a lag of 1 is an AR1
      correlation, estimated as {.val logit_rho} between -1 and 1, as in
      {.fn add_process}. {.val {given_name[is_renamed]}} {?is/are} named
      {.val {flat_label(ar1_rows)[is_renamed]}}."
    ))
  }
  parameters <- dplyr::bind_rows(parameters, ar1_rows)
  if (is.null(constant_variance)) {
    return(parameters)
  }
  set_sem_constant_variance(parameters, constant_variance)
}

# The constant_variance options of dsem, in its order.
sem_constant_variances <- c("conditional", "marginal", "diagonal")

#' Write the constant_variance of the SEM into its path rows
#'
#' The option is the `module_type` of every path row, NA for "conditional",
#' so the rows of an SEM without the option are unchanged.
#'
#' @param parameters The parameter tibble, with its path rows.
#' @param constant_variance 1 of sem_constant_variances.
#' @noRd
set_sem_constant_variance <- function(parameters, constant_variance) {
  is_path <- is_sem_path(parameters)
  if (!any(is_path) && constant_variance != "conditional") {
    cli::cli_inform(c(
      "i" = "The SEM has no paths, so {.code constant_variance =
      \"{constant_variance}\"} changes nothing and is not kept.",
      "i" = "Give {.arg constant_variance} in the call to {.fn add_sem} that
      adds paths, or in a later call."
    ))
  }
  parameters[["module_type"]][is_path] <- if (
    constant_variance == "conditional") {
    NA_character_
  } else {
    constant_variance
  }
  parameters
}

#' The constant_variance of the SEM, from its path rows
#'
#' A path row with NA, such as the AR1 path of a covariate added after the
#' option was set, takes the option of the other rows.
#'
#' @param parameters The parameter tibble or table, with its path rows.
#' @return 1 of sem_constant_variances.
#' @noRd
sem_constant_variance <- function(parameters) {
  options <- unique(stats::na.omit(
    parameters[["module_type"]][is_sem_path(parameters)]
  ))
  if (length(options) == 0) {
    return("conditional")
  }
  if (length(options) > 1 || !options %in% sem_constant_variances) {
    cli::cli_abort(c(
      "x" = "The SEM path rows have the {.var module_type}
      {.val {options}}.",
      "i" = "The {.var module_type} of the path rows is the SEM's
      {.arg constant_variance}: NA for {.val conditional}, or 1 of
      {.val {sem_constant_variances[-1]}} on every row.",
      "i" = "Set it with {.code add_sem(parameters, model,
      constant_variance = \"marginal\")}."
    ))
  }
  options
}

#' Write each path from a node to itself with a lag of 1 as an AR1 path
#'
#' As for an AR1 process from add_process(), the row is labeled logit_rho,
#' with the node's label in target_label and its fleet or transition, and
#' its value is logit(-1, 1, rho). So an AR1 correlation has the same bounds,
#' name and first-year SD however it is written.
#'
#' @param path_rows The new path rows, with values on the scale of P.
#' @param parameters The parameter tibble, with the nodes in the SEM.
#' @return The path rows.
#' @noRd
bound_ar1_paths <- function(path_rows, parameters) {
  is_ar1 <- path_rows[["from"]] == path_rows[["to"]] &
    path_rows[["lag"]] == 1 & sem_arrow(path_rows) == "->"
  if (!any(is_ar1)) {
    return(path_rows)
  }
  start <- path_rows[["value"]][is_ar1]
  is_outside <- abs(start) >= 1
  if (any(is_outside)) {
    cli::cli_abort(c(
      "x" = "The path from {.val {path_rows[['from']][is_ar1][is_outside]}}
      to itself with a lag of 1 starts at {.val {start[is_outside]}}.",
      "i" = "This path is an AR1 correlation, rho, which is between -1 and
      1. Give a starting value between -1 and 1.",
      "i" = "For a random walk, use {.code rw(1 | year)} in
      {.fn add_covariate} or {.fn add_process}."
    ))
  }
  nodes <- sem_node_table(parameters)
  node_row <- match(path_rows[["from"]][is_ar1], nodes[["node"]])
  node_label <- nodes[["label"]][node_row]
  owner <- nodes[["owner"]][node_row]
  is_transition <- nodes[["module_name"]][node_row] %in% "Transition"
  path_rows[["label"]][is_ar1] <- "logit_rho"
  path_rows[["target_label"]][is_ar1] <- node_label
  path_rows[["fleet"]][is_ar1] <- dplyr::if_else(
    is_transition, NA_character_, owner
  )
  if (any(is_transition)) {
    path_rows[["transition_name"]] <- NA_character_
    path_rows[["transition_name"]][is_ar1] <- dplyr::if_else(
      is_transition, owner, NA_character_
    )
  }
  path_rows[["value"]][is_ar1] <- logit(-1, 1, path_rows[["value"]][is_ar1])
  path_rows
}

#' Print the structural equation model as path text
#'
#' Prints each path in the text form of [add_sem()], `from -> to, lag, name`,
#' in the order of the parameter tibble, with a path fixed at a value as
#' `from -> to, lag, NA, value`. Each node with no path follows on a line of
#' its own. An AR1 path is named `<label>_logit_rho`, its label in
#' [get_estimates()], so the AR1 paths of `log_q[survey1]` and
#' `log_q[fleet1]` are both printed as `log_q_logit_rho`. A fixed AR1 path's
#' value is printed as rho, not on the logit scale, to 15 significant
#' digits. A line where rho prints as 1 or -1 cannot be read back, as
#' [add_sem()] refuses it.
#'
#' To read the text back with [add_sem()], onto a tibble made by the same
#' calls to [add_covariate()] and [add_process()], replace each line of a
#' path that FIMS writes itself with the node alone:
#' - The path of an `ar1(1 | year)` or `rw(1 | year)` covariate to itself,
#'   such as `SST -> SST, 1, SST_logit_rho`. [add_covariate()] wrote it.
#' - The path of a random walk process to itself, such as
#'   `log_q[survey1] -> log_q[survey1], 1, NA, 1`. [add_sem()] writes it
#'   when it reads the node.
#'
#' [add_sem()] refuses these lines, as their paths are already in the SEM.
#' Keep every other line, including an AR1 path written in [add_sem()] for a
#' process with `(1 | year)`, such as
#' `log_q[survey1] -> log_q[survey1], 1, log_q_logit_rho`.
#'
#' The text does not carry a starting value back, only the value of a fixed
#' path. When the line of a fixed AR1 covariate path is replaced, the path is
#' estimated again from rho = 0. To fix it again, set its row, with label
#' `logit_rho` and the covariate's name in `target_label`, to
#' `value = logit(-1, 1, rho)` and `estimation_type = "constant"`.
#'
#' @param x A parameter tibble, or the output of [initialize_fims()].
#' @return The path text, invisibly.
#' @seealso [add_sem()]
#' @keywords fit_fims
#' @export
#' @examples
#' \dontrun{
#' parameters <- setup_default_parameters(FIMSFrame(data_big)) |>
#'   add_sem("log_devs")
#' get_sem(parameters)
#' }
get_sem <- function(x) {
  parameters <- if (tibble::is_tibble(x)) {
    x
  } else if (utils::hasName(x, "tibble")) {
    x[["tibble"]]
  }
  if (is.null(parameters)) {
    cli::cli_abort(c(
      "x" = "{.arg x} is {.cls {class(x)}}.",
      "i" = "Give the parameter tibble or the output of
      {.fn initialize_fims}."
    ))
  }
  parameters <- add_sem_columns(add_process_columns(parameters))
  paths <- dplyr::filter(parameters, is_sem_path(parameters))
  # An AR1 path is a logit_rho row. Its name is the one in get_estimates(),
  # and a fixed value is printed as rho, the value add_sem() reads.
  is_logit_rho <- paths[["label"]] %in% "logit_rho"
  paths[["value"]][is_logit_rho] <- inv_logit(
    -1, 1, paths[["value"]][is_logit_rho]
  )
  arrow_text <- paste0(" ", sem_arrow(paths), " ")
  path_text <- dplyr::if_else(
    paths[["estimation_type"]] %in% "constant",
    paste0(
      paths[["from"]], arrow_text, paths[["to"]], ", ", paths[["lag"]],
      ", NA, ", paths[["value"]]
    ),
    paste0(
      paths[["from"]], arrow_text, paths[["to"]], ", ", paths[["lag"]], ", ",
      flat_label(paths)
    )
  )
  nodes <- sem_node_table(parameters)
  lone_nodes <- setdiff(
    nodes[["node"]][nodes[["in_sem"]]], c(paths[["from"]], paths[["to"]])
  )
  constant_variance <- sem_constant_variance(paths)
  option_text <- if (constant_variance != "conditional") {
    paste("# constant_variance:", constant_variance)
  }
  text <- paste(c(path_text, lone_nodes, option_text), collapse = "\n")
  cat(text, "\n", sep = "")
  invisible(text)
}

# Path text -------------------------------------------------------------------

#' Split path text into lines and fields
#'
#' @param model The path text.
#' @return A tibble with 1 row per line: `from`, `to`, `lag`, `name` and
#'   `start`. A line with only a node has `to` NA.
#' @noRd
parse_sem_text <- function(model) {
  if (!is.character(model) || anyNA(model)) {
    cli::cli_abort(c(
      "x" = "{.arg model} is not text, or has an {.val NA}.",
      "i" = "Give the paths as text, 1 per line:
      {.code \"SST -> log_devs, 1, SST_to_recruitment\"}."
    ))
  }
  lines <- unlist(strsplit(model, "\n", fixed = TRUE))
  lines <- trimws(sub("#.*$", "", lines))
  lines <- lines[lines != ""]
  if (length(lines) == 0) {
    cli::cli_abort(c(
      "x" = "{.arg model} has no paths or nodes.",
      "i" = "Write 1 path per line: {.code from -> to, lag, name}."
    ))
  }
  dplyr::bind_rows(lapply(lines, parse_sem_line))
}

#' Read 1 line of path text
#' @noRd
parse_sem_line <- function(line) {
  fields <- trimws(strsplit(line, ",", fixed = TRUE)[[1]])
  if (length(fields) == 1 && !grepl("->|<-", fields)) {
    return(tibble::tibble(
      from = fields, to = NA_character_, lag = NA_real_,
      name = NA_character_, start = NA_real_, arrow = NA_character_
    ))
  }
  is_covariance <- grepl("<->", fields[1], fixed = TRUE)
  arrow_text <- if (is_covariance) "<->" else "->"
  arrow <- trimws(strsplit(fields[1], arrow_text, fixed = TRUE)[[1]])
  if ((!is_covariance && grepl("<", fields[1])) || length(arrow) != 2 ||
    !length(fields) %in% c(3, 4) || any(arrow == "")) {
    cli::cli_abort(c(
      "x" = "The SEM line {.val {line}} is not understood.",
      "i" = "Write 1 path per line as {.code from -> to, lag, name}, or a
      covariance as {.code first <-> second, 0, name}, with an optional
      starting value after the name."
    ))
  }
  if (is_covariance && arrow[1] == arrow[2]) {
    cli::cli_abort(c(
      "x" = "The SEM line {.val {line}} is the variance of
      {.val {arrow[1]}}.",
      "i" = "A node's SD is its {.val log_sd} row, so a {.code <->} line
      joins 2 different nodes."
    ))
  }
  lag <- suppressWarnings(as.numeric(fields[2]))
  if (is_covariance && !isTRUE(lag == 0)) {
    cli::cli_abort(c(
      "x" = "The covariance {.val {line}} has the lag {.val {fields[2]}}.",
      "i" = "A {.code <->} line is a covariance of 2 nodes in the same year,
      so its lag is 0."
    ))
  }
  if (is.na(lag) || lag < 0 || lag != round(lag)) {
    cli::cli_abort(c(
      "x" = "The lag of {.val {line}} is {.val {fields[2]}}.",
      "i" = "A lag is a whole number of years, 0 or more: the effect of
      {.val {arrow[1]}} in year t - lag on {.val {arrow[2]}} in year t."
    ))
  }
  if (lag == 0 && arrow[1] == arrow[2]) {
    cli::cli_abort(c(
      "x" = "The path {.val {line}} goes from a node to itself in the same
      year.",
      "i" = "Give the path a lag of 1 or more."
    ))
  }
  name <- if (fields[3] == "NA") NA_character_ else fields[3]
  start <- if (length(fields) == 4 && fields[4] != "NA") {
    suppressWarnings(as.numeric(fields[4]))
  } else {
    NA_real_
  }
  if (length(fields) == 4 && fields[4] != "NA" && !is.finite(start)) {
    cli::cli_abort(c(
      "x" = "The starting value of {.val {line}} is {.val {fields[4]}}.",
      "i" = "Give a number as the 4th field, the path's starting value."
    ))
  }
  if (is.na(name) && is.na(start)) {
    cli::cli_abort(c(
      "x" = "The path {.val {line}} has no name and no value.",
      "i" = "Give a fixed path a value as its 4th field, such as
      {.code SST -> log_devs, 0, NA, 0.5}."
    ))
  }
  if (!is.na(name) && !grepl("^[A-Za-z][A-Za-z0-9_]*$", name)) {
    cli::cli_abort(c(
      "x" = "The path name {.val {name}} is not valid.",
      "i" = "A path name is a label in the parameter tibble. It starts with a
      letter and has only letters, numbers and {.val _}."
    ))
  }
  # A path from a node to itself with a lag of 1 is an AR1 correlation,
  # estimated as logit_rho and named <label>_logit_rho (bound_ar1_paths()),
  # so no other path written here can have a name like it.
  is_ar1 <- !is_covariance && arrow[1] == arrow[2] && lag == 1
  if (!is_ar1 && !is.na(name) && grepl("logit_rho$", name)) {
    hint <- if (arrow[1] == arrow[2]) {
      "A path from a node to itself with a lag of {lag} is not an AR1
      correlation. Only a lag of 1 is, so give this path another name."
    } else {
      "Give this path another name. For the AR1 correlation of a node,
      write a path from the node to itself with a lag of 1, or use
      {.code ar1(1 | year)} in {.fn add_covariate}."
    }
    cli::cli_abort(c(
      "x" = "The path name {.val {name}} ends in {.val logit_rho}.",
      "i" = "In {.fn add_sem}, only an AR1 correlation, a path from a node to
      itself with a lag of 1, can have a name that ends in {.val logit_rho},
      as it is estimated on the logit scale.",
      "i" = hint,
      "i" = "Print the paths so far with {.fn get_sem}."
    ))
  }
  tibble::tibble(
    from = arrow[1], to = arrow[2], lag = lag, name = name, start = start,
    arrow = arrow_text
  )
}

#' Stop for a path that is given twice
#'
#' @param parameters The parameter tibble, with the SEM rows so far.
#' @param path_rows The new path rows.
#' @noRd
check_repeated_paths <- function(parameters, path_rows) {
  existing <- dplyr::filter(parameters, is_sem_path(parameters))
  new_keys <- sem_path_key(path_rows)
  repeated <- new_keys %in% sem_path_key(existing) | duplicated(new_keys)
  if (any(repeated)) {
    repeated_paths <- paste0(
      path_rows[["from"]][repeated], " ", sem_arrow(path_rows)[repeated], " ",
      path_rows[["to"]][repeated], ", ", path_rows[["lag"]][repeated]
    )
    cli::cli_abort(c(
      "x" = "The path{?s} {.val {repeated_paths}} {?is/are} given twice or
      already in the SEM.",
      "i" = "Give each combination of from, to and lag once, and each pair
      of nodes in a covariance ({.code <->}) once, in either order. An AR1
      covariate or a random walk in the SEM already has a path to itself
      with a lag of 1.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  invisible(TRUE)
}

#' Each path's arrow, `->` or `<->`
#'
#' A tibble from before covariances has no arrow column, and its paths are
#' all `->`.
#' @noRd
sem_arrow <- function(rows) {
  if (!"arrow" %in% names(rows)) {
    return(rep("->", nrow(rows)))
  }
  dplyr::coalesce(rows[["arrow"]], "->")
}

#' A key per path that is the same for 2 rows on the same entry
#'
#' A path is its from, to and lag. A covariance is its 2 nodes in either
#' order, as `first <-> second` and `second <-> first` are 1 covariance.
#' @noRd
sem_path_key <- function(rows) {
  is_covariance <- sem_arrow(rows) == "<->"
  first <- dplyr::if_else(
    is_covariance, pmin(rows[["from"]], rows[["to"]]), rows[["from"]]
  )
  second <- dplyr::if_else(
    is_covariance, pmax(rows[["from"]], rows[["to"]]), rows[["to"]]
  )
  paste(first, sem_arrow(rows), second, rows[["lag"]])
}

#' Stop for a path name that is used twice
#'
#' An AR1 path is named by its node, such as `SST_logit_rho` or
#' `survey1.log_q_logit_rho`, as its parameter is. So the AR1 paths of
#' `log_q[survey1]` and `log_q[fleet1]` have different names.
#'
#' @inheritParams check_repeated_paths
#' @noRd
check_path_names <- function(parameters, path_rows) {
  existing <- dplyr::filter(parameters, is_sem_path(parameters))
  new_names <- sem_path_name(path_rows)
  reused <- new_names %in% sem_path_name(existing) | duplicated(new_names)
  if (any(reused)) {
    cli::cli_abort(c(
      "x" = "The path name{?s} {.val {flat_label(path_rows)[reused]}} {?is/are}
      already used.",
      "i" = "Give each path its own name, its label in the parameter tibble.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  invisible(TRUE)
}

#' Path rows for the parameter tibble
#' @noRd
sem_path_rows <- function(from, to, lag, label, value, estimation_type,
                          arrow = "->") {
  tibble::tibble(
    module_name = "SEM", fleet = NA_character_, label = label,
    target_label = NA_character_, from = from, to = to,
    lag = as.numeric(lag), arrow = arrow, value = value,
    estimation_type = estimation_type, distribution_type = "sem"
  )
}

#' A path's name in the SEM module: its flat label, after its fleet or
#' transition when it has 1, as in its parameter name
#'
#' 2 path rows with the same name would be read as 1 parameter.
#' @noRd
sem_path_name <- function(rows) {
  owner <- parameter_owner(rows)
  dplyr::if_else(
    is.na(owner), flat_label(rows), paste(owner, flat_label(rows), sep = ".")
  )
}

#' Which rows are SEM paths
#'
#' A prior on a path is in the SEM module too, with the path's from, to and
#' lag, but its distribution_type is "prior".
#' @noRd
is_sem_path <- function(parameters) {
  parameters[["module_name"]] %in% "SEM" &
    parameters[["distribution_type"]] %in% "sem"
}

#' The label of a path with no name, from its nodes and lag
#'
#' Brackets are not allowed in a label, so `log_q[survey1]` is written
#' `log_q_survey1`. A covariance is labeled `<first>_with_<second>`.
#' @noRd
sem_path_label <- function(from, to, lag, arrow = "->") {
  dplyr::if_else(
    arrow == "<->",
    paste0(sem_label_part(from), "_with_", sem_label_part(to)),
    paste0(sem_label_part(from), "_to_", sem_label_part(to), "_lag", lag)
  )
}

#' A node's name with its brackets written as `_`
#' @noRd
sem_label_part <- function(node) {
  sub("_$", "", gsub("[][]", "_", node))
}

#' Add the from, to, lag and arrow columns of the path rows, when the tibble
#' does not have them
#' @noRd
add_sem_columns <- function(parameters) {
  defaults <- list(
    from = NA_character_, to = NA_character_, lag = NA_real_,
    arrow = NA_character_
  )
  for (column in names(defaults)) {
    if (!column %in% names(parameters)) {
      parameters[[column]] <- defaults[[column]]
    }
  }
  parameters
}

# Nodes -----------------------------------------------------------------------

#' A node's name: its label, with its fleet or transition in brackets
#' @noRd
sem_node_name <- function(label, owner) {
  dplyr::if_else(is.na(owner), label, paste0(label, "[", owner, "]"))
}

#' Every covariate and process in the tibble, as a possible node
#'
#' @param parameters The parameter tibble, with the process columns.
#' @return A tibble with 1 row per node: its `node` name, `module_name`,
#'   `owner` and `label`, whether it is already `in_sem`, whether it has 1
#'   value per year (`is_by_year`), and its `structure` ("iid", "ar1" or
#'   "rw").
#' @noRd
sem_node_table <- function(parameters) {
  is_value <- parameters[["distribution_type"]] %in% c("process", "sem") &
    !parameters[["label"]] %in% c("expected_mean", "log_sd", "logit_rho") &
    !parameters[["module_name"]] %in% "SEM"
  # A process shared across rows scores its deviation rows, which name the
  # target in target_label.
  label <- dplyr::if_else(
    parameters[["label"]] == "deviation", parameters[["target_label"]],
    parameters[["label"]]
  )
  owner <- parameter_owner(parameters)
  tibble::tibble(
    node = sem_node_name(label, owner), module_name = parameters[["module_name"]],
    owner = owner, label = label,
    distribution_type = parameters[["distribution_type"]],
    timing = parameters[["timing"]],
    re_structure = parameters[["re_structure"]]
  )[is_value, ] |>
    dplyr::summarize(
      in_sem = all(.data[["distribution_type"]] == "sem"),
      is_by_year = !anyNA(.data[["timing"]]) &&
        !anyDuplicated(.data[["timing"]]),
      structure = dplyr::coalesce(
        dplyr::first(stats::na.omit(.data[["re_structure"]])), "iid"
      ),
      .by = c("node", "module_name", "owner", "label")
    )
}

#' Put 1 node in the SEM
#'
#' A covariate is in the SEM from add_covariate(). A process's rows move
#' from its own density to the SEM (distribution_type "sem"), and a random
#' walk gets its path from the node to itself, fixed at 1.
#'
#' @param parameters The parameter tibble.
#' @param node The node's name.
#' @return The parameter tibble.
#' @noRd
join_sem_node <- function(parameters, node) {
  nodes <- sem_node_table(parameters)
  node_row <- nodes[nodes[["node"]] == node, ]
  if (nrow(node_row) == 0) {
    valid <- nodes[["node"]][nodes[["is_by_year"]]]
    valid_text <- if (length(valid) == 0) {
      "There are none."
    } else {
      cli::format_inline("They are {.val {valid}}.")
    }
    cli::cli_abort(c(
      "x" = "{.val {node}} is not a node of the model.",
      "i" = "A node is a covariate, by its name, or a process with a random
      term by year, by its label with its fleet or transition in brackets,
      such as {.val log_q[survey1]}. {valid_text}",
      "i" = "Give a process a random term by year with {.fn add_process}
      first, such as {.code add_process(log_q ~ 1 + (1 | year), ...)}."
    ))
  }
  if (nrow(node_row) > 1) {
    cli::cli_abort(c(
      "x" = "The node {.val {node}} is a process in more than 1 module:
      {.val {node_row[['module_name']]}}.",
      "i" = "A node's label, with its fleet or transition, names 1 process."
    ))
  }
  if (node_row[["in_sem"]]) {
    return(parameters)
  }
  if (!node_row[["is_by_year"]]) {
    cli::cli_abort(c(
      "x" = "The process on {.val {node}} does not have 1 value per year.",
      "i" = "A node has 1 value per year. A process by age and year, or by
      level and year, is not a node."
    ))
  }
  # An AR1 process is not moved into the SEM. The user writes the same model
  # as an iid process with a path from the node to itself
  # (bound_ar1_paths()).
  if (!node_row[["structure"]] %in% c("iid", "rw")) {
    cli::cli_abort(c(
      "x" = "The process on {.val {node}} is {.val {node_row[['structure']]}},
      which cannot be a node of the SEM.",
      "i" = "In the SEM, an AR1 correlation is a path from the node to
      itself with a lag of 1. It is estimated as {.val logit_rho}, with the
      stationary SD in the first year, as for an AR1 process.",
      "i" = "Give the process {.code (1 | year)} in {.fn add_process}, then
      add the path, such as {.code {node} -> {node}, 1,
      {node_row[['label']]}_logit_rho}."
    ))
  }
  owner <- parameter_owner(parameters)
  in_module <- parameters[["module_name"]] == node_row[["module_name"]] &
    owner %in% node_row[["owner"]] &
    parameters[["distribution_type"]] %in% "process"
  is_value <- in_module & (
    (parameters[["label"]] == node_row[["label"]] &
      is.na(parameters[["target_label"]])) |
      (parameters[["label"]] == "deviation" &
        parameters[["target_label"]] %in% node_row[["label"]]))
  # A process's own rows name it in target_label, except the recruitment
  # log_sd from setup_default_parameters() (process_densities()).
  is_own <- in_module &
    parameters[["label"]] %in% c("expected_mean", "log_sd") &
    (parameters[["target_label"]] %in% node_row[["label"]] |
      (is.na(parameters[["target_label"]]) &
        parameters[["module_name"]] == "Recruitment" &
        node_row[["label"]] %in% names(recruitment_process_means)))
  parameters[["distribution_type"]][is_value | is_own] <- "sem"
  if (node_row[["structure"]] == "iid") {
    return(parameters)
  }
  path <- sem_path_rows(
    node, node, 1, paste0(sem_label_part(node), "_rho"), 1, "constant"
  )
  check_repeated_paths(parameters, path)
  check_path_names(parameters, path)
  dplyr::bind_rows(parameters, path)
}

# The density -----------------------------------------------------------------

#' The density spec of the SEM
#'
#' Each node is the spec of a process from process_densities(), with the
#' rows whose distribution_type is "sem". Its values are cells of the GMRF,
#' 1 per year, except a random walk's first year: a random walk varies
#' around its first value, as in random_walk_process_lpdf(), so its cells
#' are its values in the later years minus the first. The template of
#' B = D^-1 (I - P) has an entry for each cell (the diagonal) and for each
#' path from a cell in year t - lag to a cell in year t. A cell of a node
#' with an AR1 path that has no cell the year before, the node's first year,
#' gets the stationary SD (sem_log_density()).
#'
#' @param parameter_table The parameter table from initialize_parameters().
#' @return A list with the SEM's density spec, or an empty list when there
#'   is no SEM.
#' @noRd
sem_density_spec <- function(parameter_table) {
  if (!any(parameter_table[["distribution_type"]] %in% "sem")) {
    return(list())
  }
  structures <- unique(stats::na.omit(parameter_table[["re_structure"]][
    parameter_table[["distribution_type"]] %in% "sem"
  ]))
  if (!all(structures %in% c("iid", "rw"))) {
    cli::cli_abort(c(
      "x" = "Rows in the SEM have the {.var re_structure}
      {.val {setdiff(structures, c('iid', 'rw'))}}.",
      "i" = "Give each node of the SEM an iid ({.val iid} or {.code NA}) or
      random walk ({.val rw}) structure. Write an AR1 correlation as a path
      from the node to itself with {.fn add_sem}."
    ))
  }
  nodes <- process_densities(parameter_table, distribution_type = "sem")
  nodes <- lapply(nodes, function(node) {
    c(node, sem_node_cells(parameter_table, node))
  })
  node_names <- vapply(nodes, `[[`, character(1), "node")
  is_random_walk <- vapply(nodes, `[[`, character(1), "structure") == "rw"
  paths <- sem_paths(parameter_table, node_names, node_names[is_random_walk])
  cells <- tibble::tibble(
    node = rep(seq_along(nodes), vapply(nodes, function(node) {
      length(node[["cell_years"]])
    }, integer(1))),
    year = unlist(lapply(nodes, `[[`, "cell_years"))
  )
  cell_key <- paste(cells[["node"]], cells[["year"]])
  row <- seq_len(nrow(cells))
  column <- row
  term <- rep(1L, nrow(cells))
  # An AR1 path is estimated as logit_rho, from a node to itself with a lag
  # of 1 (bound_ar1_paths(), write_covariate()).
  is_logit_rho <- paths[["label"]] %in% "logit_rho"
  is_ar1 <- is_logit_rho & paths[["from"]] == paths[["to"]] &
    paths[["lag"]] == 1
  stationary_cell <- integer(0)
  stationary_path <- integer(0)
  is_covariance <- paths[["arrow"]] == "<->"
  # G, the Cholesky-like factor of the covariance of the innovations as in
  # dsem, has each cell's SD on its diagonal and each covariance path from a
  # cell of `from` to the cell of `to` in the same year at
  # G[to cell, from cell]. Each entry is numbered by its value: 1 to the
  # number of cells for the SDs, then the number of cells plus the path.
  g_row <- seq_len(nrow(cells))
  g_column <- g_row
  g_value <- g_row
  for (path in seq_len(nrow(paths))) {
    child <- which(cells[["node"]] == match(paths[["to"]][path], node_names))
    parent <- match(
      paste(
        match(paths[["from"]][path], node_names),
        cells[["year"]][child] - paths[["lag"]][path]
      ),
      cell_key
    )
    if (is_covariance[path]) {
      g_row <- c(g_row, child[!is.na(parent)])
      g_column <- c(g_column, parent[!is.na(parent)])
      g_value <- c(g_value, rep(nrow(cells) + path, sum(!is.na(parent))))
      next
    }
    row <- c(row, child[!is.na(parent)])
    column <- c(column, parent[!is.na(parent)])
    term <- c(term, rep(path + 1L, sum(!is.na(parent))))
    if (is_ar1[path]) {
      stationary_cell <- c(stationary_cell, child[is.na(parent)])
      stationary_path <- c(stationary_path, rep(path, sum(is.na(parent))))
    }
  }
  # Matrix stores the entries by column, not in the order they are written,
  # so each is numbered first to find its place.
  template <- Matrix::sparseMatrix(
    i = row, j = column, x = seq_along(row), dims = rep(nrow(cells), 2)
  )
  entry <- template@x
  template@x <- rep(1, length(entry))
  g_template <- Matrix::sparseMatrix(
    i = g_row, j = g_column, x = seq_along(g_row), dims = rep(nrow(cells), 2)
  )
  g_entry <- g_template@x
  g_template@x <- rep(1, length(g_entry))
  constant_variance <- sem_constant_variance(parameter_table)
  # Under marginal or diagonal, as in dsem, the variances are rescaled after
  # the paths are applied, so the first year of an AR1 path keeps its SD.
  if (constant_variance != "conditional") {
    stationary_cell <- integer(0)
    stationary_path <- integer(0)
  }
  # A node's mean is a parameter, a population quantity or 0.
  expected_names <- Filter(is.character, lapply(nodes, `[[`, "expected"))
  list(list(
    distribution_type = "sem",
    nll_label = "sem",
    family = "sem",
    target = vapply(nodes, `[[`, character(1), "target"),
    positions = NULL,
    expected = unlist(expected_names),
    hyperparameters = list(
      log_sd = unname(unlist(lapply(nodes, function(node) {
        node[["hyperparameters"]][["log_sd"]]
      }))),
      path = paths[["name"]]
    ),
    is_logit_rho = is_logit_rho,
    stationary_cell = stationary_cell,
    stationary_path = stationary_path,
    fleet = NA_character_,
    nodes = nodes,
    template = template,
    entry_term = term[entry],
    entry_row = row[entry],
    g_template = g_template,
    g_entry = g_value[g_entry],
    g_entry_row = g_row[g_entry],
    has_covariance = any(is_covariance),
    constant_variance = constant_variance
  ))
}

#' A node's name and the years of its values and cells
#' @noRd
sem_node_cells <- function(parameter_table, node) {
  rows <- parameter_table[parameter_table[["name"]] == node[["target"]], ]
  label <- if (rows[["original_label"]][1] == "deviation") {
    rows[["target_label"]][1]
  } else {
    rows[["original_label"]][1]
  }
  name <- sem_node_name(label, parameter_owner(rows)[1])
  years <- rows[["timing"]]
  if (anyNA(years) || anyDuplicated(years) > 0 || any(!is.na(rows[["age"]]))) {
    cli::cli_abort(c(
      "x" = "The node {.val {name}} does not have 1 value per year.",
      "i" = "A node of the SEM has 1 row per year, with the year in
      {.var timing} and no age."
    ))
  }
  is_random_walk <- node[["family"]] == "rw"
  list(
    node = name,
    structure = if (is_random_walk) "rw" else "iid",
    cell_years = if (is_random_walk) years[-1] else years
  )
}

#' The SEM's paths, checked against its nodes
#'
#' The checks of add_sem() run again here, as the tibble can be edited by
#' hand. 2 paths with the same name would be read as 1 parameter, and 2
#' paths on the same pair of cells would be summed into 1 entry of the
#' template, with no message. A path from a node to itself with a lag of 1
#' that is not a logit_rho row would be scored with no bounds and without
#' the stationary first year. A random walk needs its own path, fixed at 1.
#'
#' @param parameter_table The parameter table.
#' @param node_names The names of the nodes.
#' @param random_walks The names of the nodes that are random walks.
#' @return A tibble with 1 row per path: its flat `name`, tibble `label`,
#'   `from`, `to`, `lag`, `value` and `estimation_type`.
#' @noRd
sem_paths <- function(parameter_table, node_names, random_walks) {
  paths <- parameter_table |>
    dplyr::filter(is_sem_path(parameter_table))
  paths[["arrow"]] <- sem_arrow(paths)
  paths <- dplyr::select(paths, dplyr::all_of(c(
    "name", "label", "from", "to", "lag", "arrow", "value", "estimation_type"
  )))
  unknown <- setdiff(c(paths[["from"]], paths[["to"]]), node_names)
  if (length(unknown) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {unknown}} {?is/are} named by SEM paths but {?is not a
      node/are not nodes} of the SEM.",
      "i" = "The nodes are {.val {node_names}}. {.fn add_sem} adds the nodes
      that its paths name.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  shared_names <- unique(paths[["name"]][duplicated(paths[["name"]])])
  if (length(shared_names) > 0) {
    cli::cli_abort(c(
      "x" = "More than 1 SEM path is named {.val {shared_names}}.",
      "i" = "Give each path its own name. Paths with the same name would be
      read as 1 parameter.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  is_bad_lag <- is.na(paths[["lag"]]) | paths[["lag"]] < 0 |
    paths[["lag"]] != round(paths[["lag"]]) |
    (paths[["lag"]] == 0 & paths[["from"]] == paths[["to"]])
  if (any(is_bad_lag)) {
    cli::cli_abort(c(
      "x" = "The SEM path{?s} {.val {paths[['name']][is_bad_lag]}} {?has/have}
      a lag that is not valid.",
      "i" = "Give each path a lag of 0 or more, and a path from a node to
      itself a lag of 1 or more.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  is_covariance <- paths[["arrow"]] == "<->"
  is_bad_arrow <- !paths[["arrow"]] %in% c("->", "<->")
  if (any(is_bad_arrow)) {
    cli::cli_abort(c(
      "x" = "The SEM path{?s} {.val {paths[['name']][is_bad_arrow]}}
      {?has/have} the arrow {.val {paths[['arrow']][is_bad_arrow]}}.",
      "i" = "Give each path the arrow {.val ->}, a path, or {.val <->}, a
      covariance.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  is_bad_covariance <- is_covariance &
    (!paths[["lag"]] %in% 0 | paths[["from"]] == paths[["to"]])
  if (any(is_bad_covariance)) {
    cli::cli_abort(c(
      "x" = "The SEM covariance{?s}
      {.val {paths[['name']][is_bad_covariance]}} {?is/are} not valid.",
      "i" = "A covariance ({.code <->}) joins 2 different nodes in the same
      year, with a lag of 0. A node's SD is its {.val log_sd} row.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  repeated <- duplicated(sem_path_key(paths))
  if (any(repeated)) {
    cli::cli_abort(c(
      "x" = "The SEM path{?s} {.val {paths[['name']][repeated]}} {?repeats/repeat}
      the from, to and lag of another path.",
      "i" = "Give each combination of from, to and lag once, and each pair
      of nodes in a covariance once, in either order.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  # add_sem() and add_covariate() write a path from a node to itself with a
  # lag of 1 as a logit_rho row (bound_ar1_paths()), except a random walk's
  # own path, which is fixed at 1. Without that path, a random walk's values
  # would be scored around its first year, not as steps. A node has at most
  # 1 such path after the check of repeated paths above, so a random walk
  # whose path was changed or removed has none fixed at 1.
  is_self_lag_1 <- paths[["from"]] == paths[["to"]] & paths[["lag"]] %in% 1 &
    !is_covariance
  is_logit_rho <- paths[["label"]] %in% "logit_rho"
  is_on_random_walk <- is_self_lag_1 & paths[["to"]] %in% random_walks
  is_random_walk_path <- is_on_random_walk & !is_logit_rho &
    paths[["estimation_type"]] %in% "constant" & paths[["value"]] %in% 1
  missing_walks <- setdiff(random_walks, paths[["to"]][is_random_walk_path])
  if (length(missing_walks) > 0) {
    cli::cli_abort(c(
      "x" = "The random walk{?s} {.val {missing_walks}} {?has/have} no path
      from the node to itself fixed at 1.",
      "i" = "A random walk's own path, from the node to itself with a lag of
      1, is constant at 1, not a {.val logit_rho} row, which is an AR1 path.
      {.code rw(1 | year)} in {.fn add_covariate} writes it, and {.fn add_sem}
      writes it for a random walk process.",
      "i" = "For a correlation between -1 and 1, give the node
      {.code (1 | year)} and an AR1 path in {.fn add_sem}, or use
      {.code ar1(1 | year)} in {.fn add_covariate}.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  is_unbounded <- is_self_lag_1 & !is_logit_rho & !is_on_random_walk
  if (any(is_unbounded)) {
    cli::cli_abort(c(
      "x" = "The SEM path{?s} {.val {paths[['name']][is_unbounded]}}
      {?goes/go} from a node to itself with a lag of 1 but {?is/are} not
      labeled {.val logit_rho}.",
      "i" = "This path is an AR1 correlation. {.fn add_sem} labels it
      {.val logit_rho}, with the node's label in {.var target_label}, so rho
      is between -1 and 1 and the node's first year has the stationary SD.
      Remove the row and write the path again with {.fn add_sem}.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  is_misplaced <- is_logit_rho & !is_self_lag_1
  if (any(is_misplaced)) {
    cli::cli_abort(c(
      "x" = "The SEM path{?s} {.val {paths[['name']][is_misplaced]}}
      {?is/are} labeled {.val logit_rho} but {?does/do} not go from a node to
      itself with a lag of 1.",
      "i" = "Only an AR1 path, from a node to itself with a lag of 1, is
      labeled {.val logit_rho}. Give the row another label.",
      "i" = "Print the paths with {.fn get_sem}."
    ))
  }
  paths
}

#' The SEM's density sources, looked up at setup
#'
#' Each node is resolved as a process density, and each path as a
#' parameter.
#'
#' @param spec The SEM's density spec, from sem_density_spec().
#' @inheritParams resolve_densities
#' @return The SEM's density for `model_data$densities`. Its `observed`,
#'   `expected` and `hyperparameters` list the sources of all nodes, so
#'   density_targets() and the checks of densities read it as any other.
#' @noRd
resolve_sem_density <- function(spec, name_table) {
  nodes <- lapply(spec[["nodes"]], function(node) {
    list(
      distribution_type = "sem",
      nll_label = node[["nll_label"]],
      family = node[["family"]],
      structure = node[["structure"]],
      observed = resolve_sources(node[["target"]], "target", node, name_table),
      expected = resolve_sources(
        node[["expected"]], "expected value", node, name_table
      ),
      hyperparameters = list(log_sd = resolve_sources(
        node[["hyperparameters"]][["log_sd"]], "log_sd", node, name_table
      ))
    )
  })
  paths <- resolve_sources(
    spec[["hyperparameters"]][["path"]], "path", spec, name_table
  )
  sources <- function(part) {
    unlist(lapply(nodes, `[[`, part), recursive = FALSE)
  }
  list(
    distribution_type = "sem",
    nll_label = spec[["nll_label"]],
    family = "sem",
    observed = sources("observed"),
    expected = sources("expected"),
    hyperparameters = list(
      log_sd = unlist(lapply(nodes, function(node) {
        node[["hyperparameters"]][["log_sd"]]
      }), recursive = FALSE),
      path = paths
    ),
    is_logit_rho = spec[["is_logit_rho"]],
    stationary_cell = spec[["stationary_cell"]],
    stationary_path = spec[["stationary_path"]],
    nodes = nodes,
    template = spec[["template"]],
    entry_term = spec[["entry_term"]],
    entry_row = spec[["entry_row"]],
    g_template = spec[["g_template"]],
    g_entry = spec[["g_entry"]],
    g_entry_row = spec[["g_entry_row"]],
    has_covariance = spec[["has_covariance"]],
    constant_variance = spec[["constant_variance"]]
  )
}

#' The cells and precision of the SEM
#'
#' The cells z are each node's values minus its mean (a random walk's later
#' values minus its first), in node order. With no covariance and the
#' "conditional" constant_variance, B = D^-1 (I - P) is the template
#' with each entry's term (1 on the diagonal, minus the path coefficient
#' elsewhere) divided by the SD of its row's cell, and Q = t(B) B. Building
#' Q from B keeps it symmetric and positive definite for any coefficients
#' that leave I - P invertible. Otherwise, Q = t(I - P) solve(t(G) G) (I - P)
#' as in dsem, after sem_rescale_variance(). Under "conditional", the first
#' cell of a node with an AR1 path has the SD sd / sqrt(1 - rho^2).
#'
#' The same code gives plain values outside a tape, for simulation.
#'
#' @param density The SEM's density, from resolve_sem_density().
#' @inheritParams density_inputs
#' @return A list with the cells `z` and the precision `Q`.
#' @noRd
sem_precision <- function(density, parameters, model, model_data) {
  # RTMB: lets c(x, value) and x[i] <- value keep AD values that depend on
  # parameters.
  "c" <- RTMB::ADoverload("c")
  "[<-" <- RTMB::ADoverload("[<-")
  cells <- list()
  log_sd <- list()
  for (node in density[["nodes"]]) {
    inputs <- density_inputs(node, parameters, model, model_data)
    values <- as.vector(inputs[["observed"]])
    node_log_sd <- inputs[["hyperparameters"]][["log_sd"]]
    if (node[["structure"]] == "rw") {
      # n years have n - 1 steps, so an SD by year would need a rule for
      # which year each step belongs to.
      if (length(node_log_sd) != 1) {
        cli::cli_abort(c(
          "x" = "The random walk {.val {node[['nll_label']]}} in the SEM has
          {.val {length(node_log_sd)}} SD values.",
          "i" = "A random walk has 1 SD for every step. Give 1 {.val log_sd}
          row with no {.var timing}.",
          "i" = "Count the rows with {.code dplyr::filter(parameters,
          label == \"log_sd\") |> dplyr::count(module_name, fleet,
          target_label)}."
        ))
      }
      deviation <- values[-1] - values[1]
    } else {
      deviation <- values - rep_len(as.vector(inputs[["expected"]]), length(values))
    }
    cells[[length(cells) + 1]] <- deviation
    log_sd[[length(log_sd) + 1]] <- rep_len(node_log_sd, length(deviation))
  }
  z <- do.call(c, cells)
  cell_sd <- exp(do.call(c, log_sd))
  coefficients <- Map(function(path, is_logit_rho) {
    coefficient <- density_source_value(
      path, density, parameters, model, model_data
    )
    # An AR1 path's rho is estimated as logit_rho, as in ar1_process_lpdf(),
    # so it stays between -1 and 1. The branch is on a setup flag, not on an
    # estimate.
    if (is_logit_rho) {
      coefficient <- inv_logit(-1, 1, coefficient)
    }
    coefficient
  }, density[["hyperparameters"]][["path"]], density[["is_logit_rho"]])
  # The first year of a node with an AR1 path has no value the year before,
  # so it has the stationary SD of an AR1 process, as in ar1_process_lpdf().
  # With other parents, it is the SD given them. rho rounds to 1 when
  # logit_rho is above about 36.7, and to -1 when it is below about -38.1.
  # There this SD is infinite, as in ar1_process_lpdf().
  stationary_cell <- density[["stationary_cell"]]
  if (length(stationary_cell) > 0) {
    rho <- do.call(c, coefficients[density[["stationary_path"]]])
    cell_sd[stationary_cell] <- cell_sd[stationary_cell] / sqrt(1 - rho^2)
  }
  terms <- do.call(c, c(list(1), lapply(coefficients, function(value) -value)))
  conditional <- density[["constant_variance"]] %in% c(NA, "conditional")
  if (!isTRUE(density[["has_covariance"]]) && conditional) {
    B <- RTMB::AD(density[["template"]])
    B@x <- terms[density[["entry_term"]]] / cell_sd[density[["entry_row"]]]
    return(list(z = z, Q = Matrix::t(B) %*% B))
  }
  # As in dsem, (I - P) z = G e with e standard normal, so the precision is
  # t(I - P) solve(t(G) G) (I - P). With no covariance and no rescaling, G
  # is diagonal and this is t(B) B above.
  i_minus_p <- RTMB::AD(density[["template"]])
  i_minus_p@x <- terms[density[["entry_term"]]]
  g_values <- do.call(c, c(list(cell_sd), coefficients))
  G <- RTMB::AD(density[["g_template"]])
  G@x <- g_values[density[["g_entry"]]]
  rescaled <- sem_rescale_variance(
    i_minus_p, G, density[["constant_variance"]],
    density[["entry_row"]], density[["g_entry"]], density[["g_entry_row"]]
  )
  V <- Matrix::t(rescaled[["G"]]) %*% rescaled[["G"]]
  A <- rescaled[["i_minus_p"]]
  list(z = z, Q = Matrix::t(A) %*% Matrix::solve(V) %*% A)
}

#' Rescale I - P and G for the constant_variance of dsem
#'
#' With "marginal", the rows of I - P are scaled so each cell's marginal
#' variance is its conditional variance, the diagonal of t(G) G. With
#' "diagonal", the diagonal of G is changed so each cell's marginal variance
#' is its SD squared. As in dsem's gmrf_project parameterization. Entries are
#' changed through the x slot, as RTMB has no elementwise product of sparse
#' AD matrices.
#'
#' @param i_minus_p,G Sparse matrices with the same entries as their
#'   templates.
#' @param constant_variance 1 of sem_constant_variances.
#' @param entry_row The row of each stored entry of I - P.
#' @param g_entry,g_entry_row The value and row of each stored entry of G.
#' @return A list with `i_minus_p` and `G`.
#' @noRd
sem_rescale_variance <- function(i_minus_p, G, constant_variance, entry_row,
                                 g_entry, g_entry_row) {
  "[<-" <- RTMB::ADoverload("[<-")
  if (constant_variance %in% c(NA, "conditional")) {
    return(list(i_minus_p = i_minus_p, G = G))
  }
  # Matrix::solve() dispatches to RTMB's method for AD values. base::solve()
  # would drop their class.
  inverse <- Matrix::solve(Matrix::as.matrix(i_minus_p))
  squared_inverse <- inverse * inverse
  if (constant_variance == "marginal") {
    # The column sums of G squared, the diagonal of t(G) G, from the x slot.
    g_column <- rep(seq_len(ncol(G)), diff(G@p))
    column_sum <- matrix(0, ncol(G), length(g_column))
    column_sum[cbind(g_column, seq_along(g_column))] <- 1
    conditional_variance <- column_sum %*% (G@x * G@x)
    marginal_variance <- Matrix::solve(squared_inverse, conditional_variance)
    i_minus_p@x <- i_minus_p@x / sqrt(marginal_variance[entry_row])
    G@x <- G@x / sqrt(conditional_variance[g_entry_row])
  } else {
    is_diagonal <- g_entry <= nrow(G)
    diagonal_row <- g_entry_row[is_diagonal]
    target_variance <- G@x[is_diagonal]^2
    target_variance <- target_variance[order(diagonal_row)]
    marginal_variance <- Matrix::solve(squared_inverse, target_variance)
    G@x[is_diagonal] <- sqrt(marginal_variance[diagonal_row])
  }
  list(i_minus_p = i_minus_p, G = G)
}

#' The log density of the SEM
#'
#' The cells z and precision Q come from sem_precision().
#'
#' @param density The SEM's density, from resolve_sem_density().
#' @inheritParams density_inputs
#' @return The log density, 1 value.
#' @noRd
sem_log_density <- function(density, parameters, model, model_data) {
  precision <- sem_precision(density, parameters, model, model_data)
  RTMB::dgmrf(precision[["z"]], 0, precision[["Q"]], log = TRUE)
}
