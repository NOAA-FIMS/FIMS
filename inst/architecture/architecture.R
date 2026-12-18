# The architecture of the schedule core, in 4 bands: the user's code in R,
# the build before taping, each evaluation on the RTMB tape, and the report.
# Each layer of the table in README.md has 1 box, titled with its name, with
# its main files in grey. Bands 2 and 4 each hold 1 layer, so the band is its
# box.
#
# Rebuild the PDF from the package root with
#   Rscript inst/architecture/architecture.R
# which writes inst/architecture/fims-architecture.pdf, or give the output
# folder as the argument:
#   Rscript inst/architecture/architecture.R path/to/folder
# Only base R and grid are used. A box whose text does not fit gives a
# warning.
#
# The schedule in band 3 is copied from get_schedule() for this example, the
# 2-sex, 2-area model with movement of vignette("fims-partition"), with
# spawning at 0.4 of the year and the survey at 0.5:
#
#   categories <- tidyr::expand_grid(
#     sex = c("female", "male"), area = c("west", "east")
#   )
#   fecundity_at_age <- data_big |>
#     dplyr::filter(type == "weight_at_age") |>
#     dplyr::cross_join(categories) |>
#     dplyr::mutate(
#       type = "fecundity_at_age",
#       observed = dplyr::if_else(sex == "female", observed, 0)
#     )
#   data <- data_big |>
#     dplyr::mutate(
#       sex = NA_character_, area = NA_character_,
#       fraction = dplyr::if_else(
#         fleet == "survey1" & type %in% c("index", "age_comp", "length_comp"),
#         0.5, NA_real_
#       )
#     ) |>
#     dplyr::bind_rows(fecundity_at_age) |>
#     FIMSFrame()
#   parameters <- setup_default_parameters(data) |>
#     add_partition(sex = c("female", "male"), area = c("west", "east")) |>
#     add_recruitment_split(
#       sex = c(female = 0.5, male = 0.5), area = c(west = 0.7, east = 0.3)
#     )
#   # 1 proportion_female row per category, as in the vignette.
#   parameters <- parameters |>
#     dplyr::filter(label != "proportion_female") |>
#     dplyr::bind_rows(
#       parameters |>
#         dplyr::filter(label == "proportion_female") |>
#         dplyr::select(-sex, -area) |>
#         dplyr::cross_join(categories) |>
#         dplyr::mutate(value = 1)
#     ) |>
#     add_transition(
#       transition_name = "Movement", axis = "area",
#       module_type = "AdditiveLogistic"
#     ) |>
#     dplyr::bind_rows(tibble::tibble(
#       module_name = "Population", label = "spawning_fraction", value = 0.4,
#       timing = NA_real_, estimation_type = "constant"
#     ))
#   get_schedule(parameters, data)

library(grid)

arguments <- commandArgs(trailingOnly = TRUE)
out_dir <- if (length(arguments) > 0) {
  arguments[1]
} else {
  file.path("inst", "architecture")
}

# The page is 100 by 100 native units: 1 unit is 0.075 in across and 0.1 in
# up.
fig_w <- 7.5
fig_h <- 10
# pdf() prints "-" as a minus sign, so a hyphen is written "\u00ad".
# hyphen() does this for text with no minus signs, such as file names.
hyphen <- function(text) gsub("-", "\u00ad", text, fixed = TRUE)

bands <- list(
  user = list(fill = "#EAF1FA", line = "#3D6AA2"),
  build = list(fill = "#ECF5EA", line = "#46824A"),
  run = list(fill = "#FCF3E4", line = "#A8701C"),
  report = list(fill = "#F2EEF8", line = "#6E52A0")
)
kind_col <- c(rates = "#A8701C", change = "#3D6AA2", observe = "#46824A")
text_col <- "#333333"
file_col <- "#777777"

# The branch and commit the figure is drawn from, or "" without git.
git_value <- function(git_arguments) {
  value <- tryCatch(
    suppressWarnings(system2("git", git_arguments,
      stdout = TRUE, stderr = FALSE
    )),
    error = function(error) character(0)
  )
  if (length(value) == 1 && is.null(attr(value, "status"))) value else ""
}

native <- function(value) unit(value, "native")

# The width, in inches, inside a box from x0 to x1, less its margins.
inner_width <- function(x0, x1) (x1 - x0) / 100 * fig_w - 0.12

# Lines are wrapped by their printed width, so no line runs past its box.
text_width <- function(text, fontsize) {
  convertWidth(
    grobWidth(textGrob(text, gp = gpar(fontsize = fontsize))),
    "in",
    valueOnly = TRUE
  )
}

# The printed height of lines of text, measured as text_width() measures
# their width.
text_height <- function(lines, fontsize, lineheight = 1.05) {
  convertHeight(
    grobHeight(textGrob(paste(lines, collapse = "\n"),
      gp = gpar(fontsize = fontsize, lineheight = lineheight)
    )),
    "in",
    valueOnly = TRUE
  )
}

wrap <- function(paragraphs, width, fontsize) {
  unlist(lapply(paragraphs, function(paragraph) {
    words <- strsplit(paragraph, " ", fixed = TRUE)[[1]]
    lines <- character(0)
    line <- words[1]
    for (word in words[-1]) {
      if (text_width(paste(line, word), fontsize) > width) {
        lines <- c(lines, line)
        line <- word
      } else {
        line <- paste(line, word)
      }
    }
    c(lines, line)
  }))
}

band <- function(y0, y1, title, col, file = NULL, note = NULL) {
  grid.roundrect(
    x = native(50), y = native((y0 + y1) / 2),
    width = native(98), height = native(y1 - y0),
    r = unit(0.08, "in"),
    gp = gpar(fill = col[["fill"]], col = col[["line"]], lwd = 1.2)
  )
  grid.text(title,
    x = native(2.5), y = native(y1) - unit(0.14, "in"),
    just = c("left", "center"),
    gp = gpar(fontsize = 9.5, fontface = "bold", col = col[["line"]])
  )
  line_y <- native(y1) - unit(0.27, "in")
  if (!is.null(file)) {
    grid.text(file,
      x = native(2.5), y = line_y, just = c("left", "center"),
      gp = gpar(fontsize = 7, col = file_col)
    )
    line_y <- line_y - unit(0.13, "in")
  }
  if (!is.null(note)) {
    grid.text(note,
      x = native(2.5), y = line_y, just = c("left", "center"),
      gp = gpar(fontsize = 7, fontface = "italic", col = text_col)
    )
  }
}

# A box with a bold title, optionally its files in grey, and wrapped body
# text. A layer box is white. A step inside a layer takes the band's fill.
# Returns the inches its text takes from the top, so more can be drawn below
# it.
box <- function(x0, x1, y0, y1, title, col, body = NULL, file = NULL,
                fill = "white", body_size = 7) {
  grid.roundrect(
    x = native((x0 + x1) / 2), y = native((y0 + y1) / 2),
    width = native(x1 - x0), height = native(y1 - y0),
    r = unit(0.05, "in"),
    gp = gpar(fill = fill, col = col[["line"]], lwd = 1)
  )
  left <- native(x0) + unit(0.06, "in")
  width <- inner_width(x0, x1)
  used <- 0.04
  title_lines <- wrap(title, width, 8)
  for (line in title_lines) {
    used <- used + 0.125
    grid.text(line,
      x = left, y = native(y1) - unit(used - 0.055, "in"),
      just = c("left", "center"),
      gp = gpar(fontsize = 8, fontface = "bold", col = "#222222")
    )
  }
  if (!is.null(file)) {
    for (line in wrap(file, width, 6.5)) {
      used <- used + 0.1
      grid.text(line,
        x = left, y = native(y1) - unit(used - 0.045, "in"),
        just = c("left", "center"),
        gp = gpar(fontsize = 6.5, col = file_col)
      )
    }
  }
  if (!is.null(body)) {
    lines <- wrap(body, width, body_size)
    used <- used + 0.03
    grid.text(paste(lines, collapse = "\n"),
      x = left, y = native(y1) - unit(used, "in"),
      just = c("left", "top"),
      gp = gpar(fontsize = body_size, col = text_col, lineheight = 1.05)
    )
    used <- used + text_height(lines, body_size)
  }
  height <- (y1 - y0) / 100 * fig_h
  if (used + 0.05 > height) {
    warning(
      "The text of the box \"", title, "\" needs ",
      round(used + 0.05, 2), " in, and the box is ", round(height, 2), " in.",
      call. = FALSE
    )
  }
  invisible(used)
}

arrow_path <- function(x, y) {
  grid.lines(
    x = native(x), y = native(y),
    arrow = arrow(length = unit(0.07, "in"), type = "closed"),
    gp = gpar(col = "#555555", fill = "#555555", lwd = 1.3)
  )
}

# An italic label beside an arrow, or on a line with the band's fill behind
# it, so the line stops at the text.
arrow_label <- function(text, x, y, fill = NULL) {
  if (!is.null(fill)) {
    grid.rect(
      x = native(x), y = native(y),
      width = unit(text_width(text, 7) + 0.08, "in"), height = unit(0.13, "in"),
      just = c("left", "center"), gp = gpar(fill = fill, col = NA)
    )
    x <- x + 0.5
  }
  grid.text(text,
    x = native(x), y = native(y), just = c("left", "center"),
    gp = gpar(fontsize = 7, fontface = "italic", col = "#444444")
  )
}

# Band 3's year: a timeline of the event fractions, and the rows that
# get_schedule() prints for the example, from `top` down. The fraction of
# each event is on the timeline, and kind is its color, so the rows show
# order, name and run.
draw_schedule <- function(x0, x1, top, y0) {
  events <- data.frame(
    order = 1:8,
    fraction = c(0, 0, 0, 0, 0, 0.4, 0.5, 1),
    kind = c(
      "change", "change", "change", "rates", "observe", "observe",
      "observe", "observe"
    ),
    name = c(
      "ageing", "Movement", "recruitment (spawning y - 1)", "mortality",
      "fleet1", "spawning_output", "survey1", "fleet1"
    ),
    run = c(
      "ageing", "transition", "recruitment", "mortality", "survey",
      "spawning_output", "survey", "catch"
    )
  )
  tl_x0 <- x0 + 6
  tl_x1 <- x1 - 4
  tl_y <- top - 1.3
  fx <- function(f) tl_x0 + f * (tl_x1 - tl_x0)
  grid.lines(
    x = native(c(tl_x0, tl_x1)), y = native(c(tl_y, tl_y)),
    gp = gpar(col = "#333333", lwd = 1.2)
  )
  for (f in unique(events[["fraction"]])) {
    at <- events[events[["fraction"]] == f, ]
    grid.lines(
      x = native(c(fx(f), fx(f))), y = native(tl_y + c(-0.4, 0.4)),
      gp = gpar(col = "#333333", lwd = 1.2)
    )
    grid.text(format(f),
      x = native(fx(f)), y = native(tl_y - 1),
      gp = gpar(fontsize = 6.5, col = "#333333")
    )
    # The orders at 1 fraction sit side by side, centered on its tick.
    offsets <- (seq_len(nrow(at)) - (nrow(at) + 1) / 2) * 1.5
    for (i in seq_len(nrow(at))) {
      grid.text(at[["order"]][i],
        x = native(fx(f) + offsets[i]), y = native(tl_y + 1),
        gp = gpar(
          fontsize = 6.8, fontface = "bold", col = kind_col[[at[["kind"]][i]]]
        )
      )
    }
  }
  grid.text("fraction of the year",
    x = native(fx(0.75)), y = native(tl_y - 1),
    gp = gpar(fontsize = 6.5, fontface = "italic", col = file_col)
  )
  columns <- c(order = x0 + 3, name = x0 + 9, run = x0 + 27)
  row_h <- 0.95
  header_y <- tl_y - 2.1
  rows_y <- header_y - seq_len(nrow(events)) * row_h
  for (column in names(columns)) {
    grid.text(column,
      x = native(columns[[column]]), y = native(header_y),
      just = c("left", "center"),
      gp = gpar(fontsize = 6.5, fontface = "italic", col = file_col)
    )
    grid.text(events[[column]],
      x = native(columns[[column]]), y = native(rows_y),
      just = c("left", "center"),
      gp = gpar(
        fontsize = 6.5,
        col = if (column == "name") kind_col[events[["kind"]]] else text_col
      )
    )
  }
  if (min(rows_y) - row_h < y0) {
    warning("The schedule does not fit in the schedule core box.",
      call. = FALSE
    )
  }
}

# The branch and commit the figure is drawn from, at the foot of a page.
draw_stamp <- function() {
  branch <- git_value(c("rev-parse", "--abbrev-ref", "HEAD"))
  commit <- git_value(c("rev-parse", "--short", "HEAD"))
  if (nzchar(branch) && nzchar(commit)) {
    grid.text(paste("Drawn from", hyphen(branch), "at", commit),
      x = native(97), y = native(1.1), just = c("right", "center"),
      gp = gpar(fontsize = 6.8, col = file_col)
    )
  }
}

draw <- function() {
  grid.newpage()
  pushViewport(viewport(xscale = c(0, 100), yscale = c(0, 100)))
  user <- bands[["user"]]
  build <- bands[["build"]]
  run <- bands[["run"]]
  report <- bands[["report"]]

  # 1. User code: the Parameter table and Data layers.
  band(88.2, 99.6, "1  User code in R", user)
  box(3, 54, 88.9, 97.3, "Parameter table",
    file = paste(
      "R/setup_default_parameters.R, R/partition.R, R/processes.R,",
      "R/transitions.R"
    ),
    body = paste(
      "setup_default_parameters() writes 1 row per value, with its estimation",
      "type. add_partition() adds 1 column per axis and 1 Partition row per",
      "category. add_recruitment_split(), add_transition(), add_process() and",
      "add_priors() add rows with axis columns."
    ),
    col = user
  )
  box(56, 97, 88.9, 97.3, "Data",
    file = "R/fimsframe.R",
    body = paste(
      "FIMSFrame() reads and checks the rows of each data type, with axis and",
      "key columns, timing and a survey's fraction of the year, and inputs",
      "such as weight, maturity and fecundity at age."
    ),
    col = user
  )
  arrow_path(c(50, 50), c(88.1, 86.4))
  arrow_label("initialize_fims()", 51.5, 87.25)

  # 2. Build: 1 layer, so the band is its box. Its steps run left to right,
  # with the checks before, between and after them.
  band(65.9, 86.3, "2  Build, once, before taping (plain R)", build,
    file = paste(
      "R/initialize_fims.R, R/transitions.R, R/schedule.R, R/parameters.R,",
      "R/module_sets.R, R/densities.R"
    )
  )
  box(3, 97, 78.1, 82.6, "Checks",
    body = paste(
      "4 kinds, listed in README.md: structure (axes, forms, estimation",
      "types, required modules), rows (sized by age and year, F follows the",
      "catch rows), values (shares sum to 1, fractions from 0 to 1) and",
      "module rules, such as no Fleet log_q. They run before, between and",
      "after the steps below, which run left to right."
    ),
    col = build, fill = build[["fill"]]
  )
  build_steps <- list(
    list(
      title = "Transitions", file = "transition_flows()",
      body = paste(
        "Each transition becomes its flows, pairs of categories that differ",
        "on 1 axis. 2 transitions cannot share a category."
      )
    ),
    list(
      title = "Schedule", file = "build_schedule()",
      body = paste(
        "Events sorted by fraction of the year, ties by a fixed order.",
        "get_schedule() prints it."
      )
    ),
    list(
      title = "Schedule check", file = "check_schedule()",
      body = paste(
        "Each event's inputs come from a module or an earlier event, and",
        "each data set has an event each year. Lists what is missing."
      )
    ),
    list(
      title = "Parameter list", file = "initialize_parameters()",
      body = paste(
        "Each row becomes a value of 1 flat list for RTMB, with the map",
        "(constant or shared values) and the random effects."
      )
    ),
    list(
      title = "Keys to categories", file = "parameter_sets()",
      body = paste(
        "Each row covers the categories of its levels, NA every level. The",
        "more specific row wins, and categories that read the same rows",
        "share 1 set."
      )
    ),
    list(
      title = "Density inputs", file = "resolve_densities()",
      body = paste(
        "Each prior, process and data set finds its values by name, and the",
        "positions it reads."
      )
    )
  )
  step_width <- 14.4
  for (i in seq_along(build_steps)) {
    x0 <- 3 + (i - 1) * (step_width + 1.52)
    do.call(box, c(
      list(
        x0 = x0, x1 = x0 + step_width, y0 = 66.2, y1 = 77.6,
        col = build, fill = build[["fill"]], body_size = 6.8
      ),
      build_steps[[i]]
    ))
    if (i > 1) arrow_path(c(x0 - 1.42, x0 - 0.1), c(71.9, 71.9))
  }
  arrow_path(c(14, 14), c(65.8, 63.9))
  arrow_label(
    paste(
      "fit_fims() tapes the model: RTMB::MakeADFun(function(parameters)",
      "fims_model(parameters, model_data), parameters, map, random)"
    ),
    15.5, 64.85
  )

  # 3. Run: 6 layers, and the fitting loop around them.
  band(18.6, 63.8, "3  Run, every evaluation, on the RTMB tape", run,
    note = "The schedule core, on with options(fims.core = \"schedule\")."
  )
  # The fitting loop: the negative log-likelihood and its gradient go to the
  # optimizer, and its next estimated values come back to the assembly.
  loop_y <- 58.75
  grid.lines(
    x = native(c(92, 95, 95, 14)), y = native(c(51, 51, loop_y, loop_y)),
    gp = gpar(col = "#555555", lwd = 1.3)
  )
  arrow_path(c(14, 14), c(loop_y, 57.7))
  grid.roundrect(
    x = native(52), y = native(loop_y), width = native(27),
    height = native(1.9), r = unit(0.06, "in"),
    gp = gpar(fill = "white", col = "#555555", lwd = 1)
  )
  grid.text("fit_fims(): nlminb(), then any Newton steps",
    x = native(52), y = native(loop_y),
    gp = gpar(fontsize = 7, fontface = "bold", col = "#222222")
  )
  arrow_label("estimated values", 20, loop_y, fill = run[["fill"]])
  arrow_label("negative log\u00adlikelihood and gradient", 69, loop_y,
    fill = run[["fill"]]
  )

  box(3, 24, 44.4, 57.6, "Parameter assembly",
    file = "R/parameters.R, R/module_sets.R",
    body = paste(
      "assemble_split_parameters(), derive_parameters(), then",
      "group_parameters() give each module its parameters. module_sets():",
      "categories that read the same rows share 1 set of values."
    ),
    col = run
  )
  arrow_path(c(14, 14), c(44.3, 43.3))
  box(3, 24, 24.3, 43.2, "Module types and forms",
    file = "R/modules.R, R/forms.R, R/<type>.R",
    body = paste(
      "Selectivity, Retention, Maturity and Growth run once per module",
      "set. NaturalMortality, Catchability and InitialNumbers run once per",
      "category, Recruitment once for the population, and each transition",
      "once. A form reads only its inputs, such as age, and its parameters."
    ),
    col = run
  )
  arrow_path(c(24.1, 27.2), c(40, 40))

  # Cores, with the schedule core and the expected values inside it.
  box(26, 68, 24.3, 57.6, "Cores",
    file = "R/model.R, R/step_year.R",
    body = "fims_model() runs schedule_model(), the schedule core.",
    col = run, body_size = 6.8
  )
  used <- box(27.3, 66.7, 31.3, 53.1, "Schedule core",
    file = "R/events.R, R/step_year.R",
    body = paste(
      "State: N[category, age], Z, and F and catch by fleet. step_year()",
      "runs the events in order. Between events, N \u00d7 exp(-Z dt), and",
      "Baranov catch by fleet over dt. Example: get_schedule() for 2",
      "sexes and 2 areas with movement, years 2\u00ad30."
    ),
    col = run, fill = "#FFFDF8", body_size = 6.8
  )
  draw_schedule(27.3, 66.7, 53.1 - used * 10 - 0.8, 31.3)
  arrow_path(c(47, 47), c(31.2, 30.5))
  box(27.3, 66.7, 24.8, 30.4, "Expected values",
    body = paste(
      "After the year loop: q for a form that reads the index",
      "(apply_index_catchability()) and a data type's own expected values",
      "(data_type_predictions())."
    ),
    col = run, fill = run[["fill"]], body_size = 6.8
  )
  arrow_path(c(68.1, 69.9), c(51, 51))

  box(70, 92, 44.4, 57.6, "Densities",
    file = "R/distributions.R, R/densities.R, R/model.R",
    body = paste(
      "model_likelihood() scores priors, processes, then data.",
      "density_inputs() reads each value at its positions from setup.",
      "1 fims_density() entry per family, such as dnorm. Processes skip",
      "constant rows."
    ),
    col = run
  )
  box(70, 92, 24.3, 43.2, "Data types",
    file = "R/observations.R, R/data_type_<type>.R",
    body = paste(
      "observation_types() has 1 entry per type: how it is read, its",
      "layout, whether it is a composition or gets OSA residuals, and",
      "optionally its own expected values."
    ),
    col = run
  )
  arrow_path(c(69.9, 66.8), c(28.6, 28.6))

  box(3, 97, 19, 23.8, "Guards while taping",
    body = c(
      paste(
        "The lint test (tests/testthat/test\u00adlint\u00admodel\u00adcode.R)",
        "lists each use of a function that turns an AD value into a",
        "plain number."
      ),
      paste(
        "\"[<\u00ad\" <\u00ad RTMB::ADoverload(\"[<\u00ad\")",
        "where a function fills a vector with AD values. fit_fims() stops if",
        "R warns that an AD value became a plain number."
      )
    ),
    col = run, fill = run[["fill"]], body_size = 6.8
  )
  arrow_path(c(14, 14), c(18.5, 16.3))
  arrow_label(
    paste(
      "obj$report() after the fit. fit_fims() stops if",
      "check_tape_matches_report() finds it differs from the tape."
    ),
    15.5, 17.4
  )

  # 4. Report and output: 1 layer, so the band is its box.
  band(2.4, 16.2, "4  Report and output, on plain numbers", report,
    file = "R/report.R, R/output.R, R/fimsfit.R"
  )
  box(3, 25.4, 2.9, 12.6, "By category",
    body = "Numbers, biomass, catch and expected values, with axis columns.",
    col = report, fill = report[["fill"]]
  )
  box(26.9, 49.3, 2.9, 12.6, "Pooled",
    body = paste(
      "Sums over categories of numbers, biomass and catch. M, F and Z:",
      "means weighted by numbers at age. Axis columns are NA. Standard errors",
      "for pooled population values only."
    ),
    col = report, fill = report[["fill"]], body_size = 6.8
  )
  box(50.8, 73.2, 2.9, 12.6, "Derived",
    body = paste(
      "Spawning biomass, unfished spawning biomass and their ratio, by",
      "category and pooled. Spawning output and unfished spawning output per",
      "recruit (phi_0) are not reported."
    ),
    col = report, fill = report[["fill"]], body_size = 6.8
  )
  box(74.7, 97, 2.9, 12.6, "After the fit",
    body = paste(
      "get_estimates(), simulate_fims(), run_fims_self_test() and",
      "get_session_info(). One\u00adstep\u00adahead (OSA) residuals:",
      "osa_residuals(), not exported."
    ),
    col = report, fill = report[["fill"]], body_size = 6.8
  )

  # Legend and the branch and commit the figure is drawn from.
  grid.text("Event kinds:",
    x = native(2.5), y = native(1.1), just = c("left", "center"),
    gp = gpar(fontsize = 6.8, col = text_col)
  )
  for (i in seq_along(kind_col)) {
    grid.text(names(kind_col)[i],
      x = native(10.5 + (i - 1) * 6), y = native(1.1),
      just = c("left", "center"),
      gp = gpar(fontsize = 6.8, fontface = "bold", col = kind_col[[i]])
    )
  }
  draw_stamp()
  popViewport()
}

grDevices::pdf(file.path(out_dir, "fims-architecture.pdf"),
  width = fig_w, height = fig_h, bg = "white",
  title = "FIMS architecture"
)
draw()
invisible(grDevices::dev.off())
