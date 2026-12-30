# Shared modules: 1 fleet reads another fleet's module
#
# A gear that fishes in 2 windows a year is 2 fleets (decisions.md,
# 2026-12-29), but it has 1 selectivity curve. add_shared_module() lets a
# fleet read the Selectivity, Catchability, or Retention of another fleet. The
# fleet that reads has no rows of that module type. It has 1 link row
# instead, with the other fleet's name in the `shared_from` column, so a
# saved tibble and the data rebuild the model, as with Partition rows.
#
# initialize_fims() reads the link rows out of the tibble before any check
# (read_shared_modules()). The model then gives the fleet that reads the
# other fleet's form and sets (share_modules()) and values
# (share_module_parameters()), under its own name. So model code that reads
# module_parameters[["Selectivity"]][[fleet]] reads the shared values with no
# change, and the rows of the fleet that owns them carry their processes,
# priors, map_group, and levels by axis to both fleets. Only a model with
# links has `shared_modules` in its model data, so the inputs of other models,
# such as the packaged fits, do not change.

# The links of a tibble with none.
no_shared_modules <- tibble::tibble(
  module_name = character(0), fleet = character(0), shared_from = character(0)
)

#' Let 1 fleet read another fleet's module
#'
#' A fleet can read the selectivity, catchability, or retention of another
#' fleet, so 2 fleets share 1 set of values. A fleet fishes in 1 window a
#' year, so a gear that fishes in spring and fall is 2 fleets. The 2 can read
#' 1 selectivity curve. A survey can read the selectivity of a fishery.
#'
#' The rows of `module_name` of `fleet` are removed, and 1 row is added in
#' their place, with `module_name`, `fleet`, and the other fleet's name in the
#' `shared_from` column. Its other columns are `NA`. `fleet` then reads every
#' value of the module from `shared_from`: its form, its values in each year,
#' age, and axis level, and any process or prior on them. Rows of 1 parameter
#' that share 1 estimate (`map_group`) do so for both fleets. Each fleet keeps
#' its own F, data, and fishing window, and its other modules.
#' [get_estimates()] lists the values once, under `shared_from`.
#'
#' The values are estimated or constant as the rows of `shared_from` say. A
#' fleet with no survey data, such as an index, has constant Catchability
#' rows by default ([setup_default_Catchability()]), so a survey that reads
#' them keeps q at its starting value.
#'
#' Give a process or prior on the shared values to `shared_from`, as `fleet`
#' has no rows of the module. `add_shared_module()` stops when the rows of
#' `fleet` it would remove carry a process or a prior, rather than dropping
#' them. `shared_from` must have its own rows of the module, so it cannot read
#' them from a 3rd fleet.
#'
#' @param parameters The parameter tibble.
#' @param module_name The module type `fleet` reads from `shared_from`:
#'   `"Selectivity"`, `"Catchability"`, or `"Retention"`.
#' @param fleet The name of the fleet that reads the module.
#' @param shared_from The name of the fleet whose rows it reads.
#' @return The parameter tibble with the link row in place of the rows of
#'   `module_name` of `fleet`.
#' @keywords setup_default_parameters
#' @export
#' @examples
#' \dontrun{
#' # survey1 reads the selectivity of fleet1, so the 2 have 1 curve.
#' parameters <- setup_default_parameters(FIMSFrame(data_big)) |>
#'   add_shared_module(
#'     module_name = "Selectivity", fleet = "survey1",
#'     shared_from = "fleet1"
#'   )
#' }
add_shared_module <- function(parameters, module_name, fleet, shared_from) {
  module_name <- rlang::arg_match(module_name, module_names_owned_by("fleet"))
  if (!rlang::is_string(fleet) || !rlang::is_string(shared_from)) {
    cli::cli_abort(c(
      "x" = "{.arg fleet} is {.val {fleet}} and {.arg shared_from} is
      {.val {shared_from}}.",
      "i" = "{.arg fleet} and {.arg shared_from} must each be 1 fleet name.",
      "i" = "Check the fleet names with {.code get_fleets(data)}."
    ))
  }
  # The rows the link replaces, including an earlier link of the fleet.
  is_replaced <- parameters[["module_name"]] %in% module_name &
    parameters[["fleet"]] %in% fleet
  target_label <- add_process_columns(parameters)[["target_label"]]
  if (any(is_replaced & !is.na(target_label))) {
    cli::cli_abort(c(
      "x" = "The {module_name} rows of fleet {.val {fleet}} have a process or
      a prior, which reading the module of {.val {shared_from}} would drop.",
      "i" = "Remove the process or prior first. A process or prior on the
      shared values goes on {.val {shared_from}}.",
      "i" = "Find the rows with {.code dplyr::filter(parameters, module_name
      == \"{module_name}\", fleet == \"{fleet}\", !is.na(target_label))}."
    ))
  }
  parameters <- dplyr::bind_rows(
    parameters[!is_replaced, ],
    tibble::tibble(
      module_name = module_name, fleet = fleet, shared_from = shared_from
    )
  )
  # The checks of initialize_fims(), so a wrong name stops here.
  read_shared_modules(parameters)
  parameters
}

#' Read the links of add_shared_module() out of the parameter tibble
#'
#' @param parameters The parameter tibble.
#' @return A list with the `parameters` without the link rows or the
#'   `shared_from` column, and the links in `shared_modules`, 1 row per fleet
#'   and module type it reads: `module_name`, `fleet`, and `shared_from`.
#' @noRd
read_shared_modules <- function(parameters) {
  if (!"shared_from" %in% names(parameters)) {
    return(list(parameters = parameters, shared_modules = no_shared_modules))
  }
  is_link <- !is.na(parameters[["shared_from"]])
  links <- parameters[is_link, ]
  parameters <- parameters[!is_link, names(parameters) != "shared_from"]
  check_shared_modules(links, parameters)
  list(
    parameters = parameters,
    shared_modules = links[c("module_name", "fleet", "shared_from")]
  )
}

#' Check the links of add_shared_module()
#'
#' A link names a module type each fleet has, a fleet with other rows in the
#' tibble, and another fleet with its own rows of the module. A fleet reads
#' 1 module type from 1 fleet, and has no rows of its own. Its other columns
#' are NA, as the fleet reads every value of the module, at every level: a
#' level on a link row would be ignored.
#'
#' @param links The link rows.
#' @param parameters The other rows of the parameter tibble.
#' @noRd
check_shared_modules <- function(links, parameters) {
  find_links <- "Find the rows with {.code dplyr::filter(parameters,
    !is.na(shared_from))}."
  fleet_modules <- module_names_owned_by("fleet")
  wrong_modules <- unique(setdiff(links[["module_name"]], fleet_modules))
  if (length(wrong_modules) > 0) {
    cli::cli_abort(c(
      "x" = "A {.var shared_from} row has the {.var module_name}
      {.val {wrong_modules}}.",
      "i" = "A fleet can read only the module types each fleet has:
      {.val {fleet_modules}}.",
      "i" = find_links
    ))
  }
  other_columns <- setdiff(
    names(links), c("module_name", "fleet", "shared_from")
  )
  has_other <- vapply(other_columns, function(column) {
    any(!is.na(links[[column]]))
  }, logical(1))
  if (any(has_other)) {
    cli::cli_abort(c(
      "x" = "A {.var shared_from} row has a value in
      {.var {other_columns[has_other]}}.",
      "i" = "A fleet reads every value of the other fleet's module, at every
      level, so its row names only {.var module_name}, {.var fleet}, and
      {.var shared_from}. Write it with {.fn add_shared_module}.",
      "i" = find_links
    ))
  }
  for (link in seq_len(nrow(links))) {
    module_name <- links[["module_name"]][link]
    fleet <- links[["fleet"]][link]
    shared_from <- links[["shared_from"]][link]
    fleet_rows <- parameters[parameters[["fleet"]] %in% fleet, ]
    is_module <- parameters[["module_name"]] %in% module_name
    problem <- if (is.na(fleet)) {
      "A {.var shared_from} row has no {.var fleet}."
    } else if (fleet %in% shared_from) {
      "Fleet {.val {fleet}} reads its {module_name} from itself."
    } else if (sum(links[["module_name"]] == module_name &
      links[["fleet"]] %in% fleet) > 1) {
      "Fleet {.val {fleet}} reads its {module_name} from more than 1 fleet."
    } else if (nrow(fleet_rows) == 0) {
      "Fleet {.val {fleet}} reads its {module_name} from {.val {shared_from}},
      but has no other rows, so it is not a fleet of the model."
    } else if (any(fleet_rows[["module_name"]] %in% module_name)) {
      "Fleet {.val {fleet}} reads its {module_name} from {.val {shared_from}},
      but also has {module_name} rows of its own."
    } else if (shared_from %in% links[["fleet"]][
      links[["module_name"]] == module_name
    ]) {
      "Fleet {.val {fleet}} reads its {module_name} from {.val {shared_from}},
      which reads its own from another fleet. Name that fleet in
      {.var shared_from}."
    } else if (!any(is_module & parameters[["fleet"]] %in% shared_from)) {
      "Fleet {.val {fleet}} reads its {module_name} from {.val {shared_from}},
      which has no {module_name} rows."
    }
    if (!is.null(problem)) {
      cli::cli_abort(c(
        "x" = problem,
        "i" = "A fleet that reads a module from another fleet has 1 row of
        it, written by {.fn add_shared_module}, and the other fleet has its
        own rows.",
        "i" = find_links,
        "i" = "Check the fleet names with {.code get_fleets(data)}."
      ))
    }
  }
  invisible(TRUE)
}

#' The fleets that have a module type, with rows of their own or read from
#' another fleet
#'
#' @param parameters The parameter tibble without the link rows.
#' @param shared_modules The links (read_shared_modules()).
#' @param module_name The module type, such as "Retention".
#' @noRd
module_fleets <- function(parameters, shared_modules, module_name) {
  unique(c(
    parameters[["fleet"]][parameters[["module_name"]] %in% module_name],
    shared_modules[["fleet"]][shared_modules[["module_name"]] == module_name]
  ))
}

#' The fleet whose rows of a module type a fleet reads
#'
#' @param shared_modules The links (read_shared_modules()).
#' @param module_name The module type, such as "Retention".
#' @param fleet The fleet.
#' @return The fleet it reads the module from, or `fleet` itself.
#' @noRd
module_owner <- function(shared_modules, module_name, fleet) {
  owner <- shared_modules[["shared_from"]][
    shared_modules[["module_name"]] %in% module_name &
      shared_modules[["fleet"]] %in% fleet
  ]
  if (length(owner) == 0) fleet else owner
}

#' Give each fleet that reads a module the form and sets of the fleet it
#' reads it from
#'
#' The model finds a fleet's module values by its own name, such as
#' "Selectivity.survey1.slope". So the fleet that reads a module gets the
#' other fleet's form and the sets of its values under its own names, and
#' share_module_parameters() gives it the values.
#'
#' @param model_data The model data, before it is made a strict list.
#' @param shared_modules The links (read_shared_modules()).
#' @param parameter_table The parameter table from initialize_parameters().
#' @return The model data. With links, it has them in `shared_modules`.
#' @noRd
share_modules <- function(model_data, shared_modules, parameter_table) {
  if (nrow(shared_modules) == 0) {
    return(model_data)
  }
  sets <- model_data[["schedule"]][["sets"]]
  for (link in seq_len(nrow(shared_modules))) {
    module_name <- shared_modules[["module_name"]][link]
    fleet <- shared_modules[["fleet"]][link]
    shared_from <- shared_modules[["shared_from"]][link]
    module_type <- pascal_to_snake(module_name)
    model_data[["fleets"]][[fleet]][["module_types"]][[module_type]] <-
      model_data[["fleets"]][[shared_from]][["module_types"]][[module_type]]
    # The flat names and natural names of the other fleet's values, such as
    # "Catchability.survey1.log_q" and "Catchability.survey1.q", become
    # names of this fleet.
    rows <- parameter_table[
      parameter_table[["module_name"]] %in% module_name &
        parameter_table[["fleet"]] %in% shared_from,
    ]
    owner_names <- intersect(
      unique(c(rows[["name"]], rows[["natural_name"]])), names(sets)
    )
    owner_prefix <- paste(module_name, shared_from, "", sep = ".")
    names_read <- paste(
      module_name, fleet, substring(owner_names, nchar(owner_prefix) + 1),
      sep = "."
    )
    sets[names_read] <- sets[owner_names]
  }
  model_data[["schedule"]][["sets"]] <- sets
  model_data[["shared_modules"]] <- shared_modules
  model_data
}

#' Give each fleet that reads a module the values of the fleet it reads it
#' from
#'
#' The same values, not copies, so nothing more is recorded on the tape.
#'
#' @param module_parameters Parameters grouped by module (group_parameters()).
#' @param model_data The `model_data` element of initialize_fims().
#' @return `module_parameters`, with an entry for each fleet that reads a
#'   module.
#' @noRd
share_module_parameters <- function(module_parameters, model_data) {
  if (!utils::hasName(model_data, "shared_modules")) {
    return(module_parameters)
  }
  links <- model_data[["shared_modules"]]
  for (link in seq_len(nrow(links))) {
    module_name <- links[["module_name"]][link]
    module_parameters[[module_name]][[links[["fleet"]][link]]] <-
      module_parameters[[module_name]][[links[["shared_from"]][link]]]
  }
  module_parameters
}
