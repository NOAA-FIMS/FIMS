# The architecture of the schedule core, in 4 bands: the user's code in R,
# the build before taping, each evaluation on the RTMB tape, and the report.
# Each layer of the table in README.md has 1 box, titled with its name, with
# its main files in grey. Bands 2 and 4 each hold 1 layer, so the band is its
# box. Page 2 shows what adding a form, a density, a data type or a module
# type touches, by layer. Page 3 follows 1 parameter row from the parameter
# table to get_estimates(). Page 4 shows the parts of a model, from the data
# and parameters through each model year to the objective function and
# output.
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
#       timing = dplyr::if_else(
#         fleet == "survey1" & type %in% c("index", "age_comp", "length_comp"),
#         timing + 0.5, timing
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
text_width <- function(text, fontsize, fontfamily = "") {
  convertWidth(
    grobWidth(textGrob(text,
      gp = gpar(fontsize = fontsize, fontfamily = fontfamily)
    )),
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
    file = "R/setup_*.R",
    body = paste(
      "setup_default_parameters() writes 1 row per value, with its estimation",
      "type. add_partition() adds 1 column per axis and 1 Partition row per",
      "category. add_recruitment_split(), add_transition(), add_process() and",
      "add_priors() add rows with axis columns. add_reference_points() adds",
      "choices that no module reads."
    ),
    col = user
  )
  box(56, 97, 88.9, 97.3, "Data",
    file = "R/fimsframe.R",
    body = paste(
      "FIMSFrame() reads and checks the rows of each data type, with axis,",
      "key, and disposition columns, timing and fishing windows, inputs such",
      "as weight, maturity, and fecundity at age, the model type (by age or",
      "length), and the model ages, years, and length bins."
    ),
    col = user
  )
  arrow_path(c(50, 50), c(88.1, 86.4))
  arrow_label("initialize_fims()", 51.5, 87.25)

  # 2. Build: 1 layer, so the band is its box. Its steps run left to right,
  # with the checks before, between and after them.
  band(65.9, 86.3, "2  Build, once, before taping (plain R)", build,
    file = paste(
      "R/build_initialize_fims.R, R/setup_transitions.R,",
      "R/setup_reference_points.R, R/build_schedule.R, R/build_parameters.R,",
      "R/module_sets.R, R/density_terms.R"
    )
  )
  box(3, 97, 78.1, 82.6, "Checks",
    body = paste(
      "4 kinds, listed in README.md: structure (axes, forms, estimation",
      "types, required modules), rows (sized by bin and year, F follows the",
      "catch rows), values (shares sum to 1, fractions from 0 to 1) and",
      "module rules, such as no Fleet q. They run before, between and",
      "after the steps below, which run left to right."
    ),
    col = build, fill = build[["fill"]]
  )
  build_steps <- list(
    list(
      title = "Transitions", file = "transition_flows()",
      body = paste(
        "Each transition becomes its flows, pairs of categories that differ",
        "on 1 axis, at its time. 2 on 1 category need different times."
      )
    ),
    list(
      title = "Schedule", file = "build_schedule()",
      body = paste(
        "Events sorted by fraction of the year, ties by a fixed order.",
        "Rates change at each edge of a fishing window."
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
        "Each row becomes a value of 1 flat list for RTMB, on its",
        "estimation scale, with the map (constant or shared values) and the",
        "random effects."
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
      title = "Density inputs",
      file = "resolve_densities(), fill_process_means()",
      body = paste(
        "Each prior, process and data set finds its values by name, and the",
        "positions it reads. NA log_r and states start at their means."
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
  band(18.6, 63.8, "3  Run, every evaluation, on the RTMB tape", run)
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
    file = "R/build_parameters.R, R/module_sets.R",
    body = paste(
      "assemble_split_parameters(), derive_parameters(),",
      "natural_parameters() and group_parameters() give each module its",
      "natural values. module_sets(): categories that read the same rows",
      "share 1 set."
    ),
    col = run
  )
  arrow_path(c(14, 14), c(44.3, 43.3))
  box(3, 24, 24.3, 43.2, "Module types and forms",
    file = "R/module_registry.R, R/core_forms.R, R/module_<type>.R",
    body = paste(
      "Selectivity and Retention run once per module set, and Maturity",
      "and Growth once per set and distinct event time.",
      "NaturalMortality, Catchability, and InitialNumbers run once per",
      "category, Recruitment once for the population, and each transition",
      "once. A form reads only its inputs, such as the bins, and its parameters."
    ),
    col = run
  )
  arrow_path(c(24.1, 27.2), c(40, 40))

  # Cores, with the schedule core and the expected values inside it.
  box(26, 68, 24.3, 57.6, "Cores",
    file = "R/core_model.R, R/core_schedule_step_year.R",
    body = "fims_model() runs schedule_model(), the schedule core.",
    col = run, body_size = 6.8
  )
  used <- box(27.3, 66.7, 31.3, 53.1, "Schedule core",
    file = "R/core_schedule_*.R, R/core_per_recruit.R",
    body = paste(
      "It carries N[category, age or length bin], Z, and F and catch by fleet.",
      "step_year() runs the events in order. Between events, N \u00d7",
      "exp(-Z dt), and",
      "Baranov catch by fleet over dt. per_recruit() steps 1 recruit",
      "through a year. Example: get_schedule() for 2 sexes and 2 areas",
      "with movement, years 2\u00ad30."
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
    file = "R/density_*.R, R/core_model.R",
    body = paste(
      "model_likelihood() scores priors, processes, then data.",
      "density_inputs() reads each value at its positions from setup.",
      "1 fims_density() entry per family, such as dnorm. Most processes",
      "skip constant rows."
    ),
    col = run
  )
  box(70, 92, 24.3, 43.2, "Data types",
    file = "R/data_types.R, R/data_type_<type>.R",
    body = paste(
      "observation_types() has 1 entry per type, and per type and",
      "disposition and share of it, such as age_comp_retained and",
      "catch_discarded_proportion: how it is read, its layout, whether it is",
      "a composition or gets OSA residuals, and optionally its own expected",
      "values."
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
    file = "R/output_report.R, R/output_estimates.R, R/fimsfit.R"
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
      "Spawning biomass, unfished spawning biomass, and their ratio, by",
      "category and pooled. get_reference_points(): F, SPR, biomass, and",
      "yield at SPR targets and MSY, and ratios by year."
    ),
    col = report, fill = report[["fill"]], body_size = 6.8
  )
  box(74.7, 97, 2.9, 12.6, "After the fit",
    body = paste(
      "get_estimates(), simulate_fims(), run_fims_self_test(),",
      "get_session_info(), and update_parameters().",
      "One\u00adstep\u00adahead (OSA) residuals: osa_residuals(), not exported."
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

# Page 2: what adding a form, a density, a data type or a module type
# touches, by layer of page 1, from vignette("adding-new-module"). Each cell
# is named by its kind: "edit" is a file to edit, "no_edit" says why no edit
# is needed, and "fact" is a count or an example.
adding_columns <- c(
  form = "A form", density = "A density", data_type = "A data type",
  module_type = "A module type"
)
adding_examples <- c(
  form = "such as Logistic selectivity", density = "such as a Student-t",
  data_type = "such as close-kin pairs", module_type = "such as Retention"
)
adding_rows <- list(
  list(
    layer = "Data", band = "user",
    data_type = c(edit = paste(
      "data-raw/fims_input_types.R: add the type and run it. FIMSFrame()",
      "warns about a type not in the list."
    ))
  ),
  list(
    layer = "Parameter table", band = "user",
    form = c(
      no_edit = "No edit: setup_default_<type>() writes the entry's rows."
    ),
    density = c(edit = paste(
      "A process structure: is_random_term() and parse_random_term() in",
      "R/setup_processes.R, for add_process(). New labels join",
      "prior_target_rows()."
    )),
    module_type = c(
      edit = "setup_default_<type>() in R/setup_default_parameters.R."
    )
  ),
  list(
    layer = "Build", band = "build",
    form = c(no_edit = paste(
      "No edit: initialize_fims() stops on a form not in the table. A rule",
      "of the form's own needs a check, as Ricker's check_steep_max()."
    )),
    density = c(edit = paste(
      "No edit for a data density. A process density with new labels",
      "joins the label lists in R/density_terms.R and",
      "R/build_initialize_fims.R."
    )),
    data_type = c(no_edit = paste(
      "No edit: the build reads the entry. A new disposition is the",
      "exception: its rules join the checks of catch and compositions."
    )),
    module_type = c(edit = paste(
      "A check in initialize_fims(), only for a rule its declaration cannot",
      "hold, as check_retention_rows()."
    ))
  ),
  list(
    layer = "Parameter assembly", band = "run",
    all = c(no_edit = "No edit for any of the 4.")
  ),
  list(
    layer = "Module types and forms", band = "run",
    form = c(edit = paste(
      "R/module_<type>.R: the function and 1 fims_form() entry with its",
      "default rows and rules: by age, scale, bounds."
    )),
    module_type = c(edit = paste(
      "R/module_<type>.R: its declaration and table of forms. 1 line in",
      "module_declarations() in R/module_registry.R."
    ))
  ),
  list(
    layer = "Cores", band = "run",
    form = c(no_edit = paste(
      "No edit: call_module() and evaluate_by_year() call it through the",
      "table."
    )),
    data_type = c(no_edit = paste(
      "No edit: the schedule core reads the entry, not its name. A new",
      "disposition is the exception."
    )),
    module_type = c(edit = paste(
      "Code in the schedule core to read its parameters and call its form:",
      "R/core_schedule_step_year.R."
    ))
  ),
  list(
    layer = "Data types", band = "run",
    data_type = c(edit = paste(
      "R/data_type_<type>.R: its reader, expected values and entry. 1 line",
      "in observation_types() in R/data_types.R."
    ))
  ),
  list(
    layer = "Densities", band = "run",
    density = c(edit = paste(
      "R/density_functions.R: <name>_lpdf(), <name>_draw() and 1",
      "fims_density() entry."
    )),
    data_type = c(edit = "A density, only if none in FIMS fits the data.")
  ),
  list(
    layer = "Report and output", band = "report",
    density = c(
      edit = "New process labels: parameter_rows() in R/output_estimates.R."
    ),
    module_type = c(edit = paste(
      "Its outputs, in model_quantities (R/core_model.R) and",
      "quantity_dimensions (R/output_report.R)."
    ))
  ),
  list(
    layer = "Tests to write", band = "tests",
    form = c(edit = paste(
      "A test file of known values, such as 0.5 at the inflection point. A",
      "value that must not be estimated, as Ricker's steep_max, is kept",
      "constant in the 2 tape tests."
    )),
    density = c(edit = paste(
      "Known values and a fit. A case in test-integration-retape.R and",
      "test-integration-tape-vs-r.R, which fail without one, and test",
      "values in test-call_module.R. A data family also edits",
      "test-fims_density.R and test-parse_data_distribution.R."
    )),
    data_type = c(edit = paste(
      "Known values and a fit. A case in test-integration-retape.R.",
      "test-check_observation_types.R lists the types by year, compositions",
      "and types with OSA residuals, so a new one of these joins its list."
    )),
    module_type = c(edit = paste(
      "A test file. Its file in model_files of test-lint-model-code.R. A",
      "branch in with_form() if its defaults give its form no effect, as",
      "Retention's do."
    ))
  ),
  list(
    layer = "Tests with no edit", band = "tests",
    form = c(no_edit = paste(
      "test-call_module.R, test-integration-retape.R and",
      "test-integration-tape-vs-r.R loop over the table. test-fims_form.R",
      "checks that each label has a rule."
    )),
    density = c(no_edit = paste(
      "The field checks of test-fims_density.R loop over the",
      "densities."
    )),
    data_type = c(no_edit = paste(
      "test-check_observation_types.R checks the entry. The lint test reads",
      "every data_type_ file."
    )),
    module_type = c(
      no_edit = "The tape tests run each form through with_form()."
    )
  ),
  list(
    layer = "Cost to add", band = "tests",
    form = c(fact = paste(
      "1 entry, with its equilibrium for a stock-recruit form. At least 2",
      "files, with its test. Growth and transition forms need more."
    )),
    density = c(fact = paste(
      "1 entry. At least 4 files, with its tests, or 7 for a data",
      "family."
    )),
    data_type = c(fact = paste(
      "6 or 7 files, or 1 more for a type in a list. A new disposition",
      "(#2140, #2141): about 15 R files."
    )),
    module_type = c(fact = paste(
      "At least 6 files. A rate the reference points read joins",
      "reference_inputs() in R/core_reference_points.R."
    ))
  ),
  list(
    layer = "Recent example", band = "tests",
    form = c(fact = paste(
      "Ricker and Mean (#2067): 3 R files, with help text in",
      "setup_default_Recruitment() and check_steep_max()."
    )),
    density = c(fact = paste(
      "dbeta, the beta for shares of the catch: 3 R files and 7 test",
      "files."
    )),
    data_type = c(fact = paste(
      "None since each type got its own file. The type in",
      "test-data_type_predictions.R needs no package edit."
    )),
    module_type = c(fact = "Retention (#2076): 9 R files and 6 test files.")
  )
)

# The height, in native units, of a cell whose wrapped text is drawn as
# box() draws a body: 0.07 in above the text and 0.06 in below it.
cell_height <- function(text, x0, x1, fontsize) {
  lines <- wrap(text, inner_width(x0, x1), fontsize)
  (0.13 + text_height(lines, fontsize)) * 100 / fig_h
}

# A cell with no box: grey italic for no edit, plain for a fact.
draw_cell_text <- function(text, x0, x1, top, kind, fontsize) {
  lines <- wrap(text, inner_width(x0, x1), fontsize)
  grid.text(paste(lines, collapse = "\n"),
    x = native(x0) + unit(0.06, "in"), y = native(top) - unit(0.07, "in"),
    just = c("left", "top"),
    gp = gpar(
      fontsize = fontsize, lineheight = 1.05,
      col = if (kind == "no_edit") file_col else text_col,
      fontface = if (kind == "no_edit") "italic" else "plain"
    )
  )
}

draw_adding <- function() {
  grid.newpage()
  pushViewport(viewport(xscale = c(0, 100), yscale = c(0, 100)))
  row_bands <- c(bands, list(tests = list(fill = "#F3F3F3", line = "#777777")))
  fontsize <- 6.8

  grid.text("What adding each piece touches",
    x = native(1.5), y = native(98.2), just = c("left", "center"),
    gp = gpar(fontsize = 12, fontface = "bold", col = "#222222")
  )
  intro <- wrap(
    paste(
      "The files to edit, by layer of page 1, from",
      "vignette(\"adding\u00adnew\u00admodule\"). Grey italic text says why",
      "no edit is needed."
    ),
    0.97 * fig_w, 7.5
  )
  grid.text(paste(intro, collapse = "\n"),
    x = native(1.5), y = native(96.9), just = c("left", "top"),
    gp = gpar(fontsize = 7.5, col = text_col, lineheight = 1.05)
  )

  column_width <- (99 - 18) / length(adding_columns)
  column_x0 <- 18 + (seq_along(adding_columns) - 1) * column_width
  column_x1 <- column_x0 + column_width - 0.8
  names(column_x0) <- names(column_x1) <- names(adding_columns)
  for (column in names(adding_columns)) {
    grid.text(adding_columns[[column]],
      x = native(column_x0[[column]] + 0.8), y = native(93.2),
      just = c("left", "center"),
      gp = gpar(fontsize = 9, fontface = "bold", col = "#222222")
    )
    grid.text(hyphen(adding_examples[[column]]),
      x = native(column_x0[[column]] + 0.8), y = native(91.8),
      just = c("left", "center"),
      gp = gpar(fontsize = 6.8, fontface = "italic", col = file_col)
    )
  }

  top <- 90.6
  for (row in adding_rows) {
    col <- row_bands[[row[["band"]]]]
    cells <- c(row[names(adding_columns)], list(all = row[["all"]]))
    cells <- cells[!vapply(cells, is.null, logical(1))]
    cell_x0 <- c(column_x0, all = column_x0[[1]])
    cell_x1 <- c(column_x1, all = column_x1[[length(column_x1)]])
    heights <- vapply(names(cells), function(column) {
      cell_height(
        hyphen(unname(cells[[column]])), cell_x0[[column]],
        cell_x1[[column]], fontsize
      )
    }, numeric(1))
    label_lines <- wrap(row[["layer"]], inner_width(1.5, 17), 8)
    height <- max(
      heights, (0.09 + length(label_lines) * 0.125) * 100 / fig_h
    )
    box(1.5, 17, top - height, top, row[["layer"]],
      col = col, fill = col[["fill"]]
    )
    for (column in names(cells)) {
      kind <- names(cells[[column]])
      text <- hyphen(unname(cells[[column]]))
      x0 <- cell_x0[[column]]
      x1 <- cell_x1[[column]]
      if (kind == "edit") {
        box(x0, x1, top - height, top, NULL,
          col = col, body = text, body_size = fontsize
        )
      } else {
        draw_cell_text(text, x0, x1, top, kind, fontsize)
      }
    }
    top <- top - height - 0.5
  }

  if (top < 2.4) {
    warning("The rows of page 2 do not fit.", call. = FALSE)
  }

  grid.roundrect(
    x = native(4), y = native(1.1), width = native(3.2),
    height = native(1.3), r = unit(0.03, "in"),
    gp = gpar(fill = "white", col = "#555555")
  )
  grid.text("a file to edit",
    x = native(6.2), y = native(1.1), just = c("left", "center"),
    gp = gpar(fontsize = 6.8, col = text_col)
  )
  draw_stamp()
  popViewport()
}

# Page 3: the life of 1 parameter row, the female slope of fleet1's
# selectivity. The model is the 2-sex model of vignette("fims-partition"),
# two_sex and data_two_sex, with 1 row added:
#   female_slope <- two_sex |>
#     dplyr::filter(
#       module_name == "Selectivity", fleet == "fleet1", label == "slope"
#     ) |>
#     dplyr::mutate(sex = "female", value = 1.5)
#   input <- dplyr::bind_rows(two_sex, female_slope) |>
#     initialize_fims(data_two_sex)
#   fit <- fit_fims(input)
# Each table is copied from input[["parameter_table"]],
# input[["model_data"]][["schedule"]][["sets"]] or get_estimates(fit).
row_steps <- list(
  list(
    band = "user", layer = "Parameter table",
    file = "setup_default_parameters(), add_partition()",
    table = c(
      "module_name fleet  label sex    value estimation_type",
      "Selectivity fleet1 slope NA     1.0   fixed_effects",
      "Selectivity fleet1 slope female 1.5   fixed_effects"
    ),
    text = paste(
      "add_partition() adds a sex column, NA on every row, and NA covers",
      "every level. The user adds the female row, and males still read the",
      "default row. Every value is on its natural scale, such as q, not",
      "log q."
    )
  ),
  list(
    band = "build", layer = "Build",
    file = "initialize_parameters() in R/build_parameters.R",
    table = c(
      "name                     axis_key   parameter_id rtmb_level",
      "Selectivity.fleet1.slope sex=NA     2            1",
      "Selectivity.fleet1.slope sex=female 3            2",
      "",
      "RTMB parameter Selectivity.fleet1.slope = c(1.0, 1.5)"
    ),
    text = paste(
      "Rows are named module.fleet.label and sorted by their levels. Each",
      "value gets an id. Estimated values get a map level, and the map fixes",
      "constant values. A label whose form's rules give it a log or logit",
      "scale, such as q, is checked against its bounds and moved to that",
      "scale as log_q. slope has none, so it stays as it is."
    )
  ),
  list(
    band = "build", layer = "Build",
    file = "parameter_sets() in R/module_sets.R",
    table = c(
      "category set reads",
      "female   1   position 2, the sex = female row",
      "male     2   position 1, the sex = NA row"
    ),
    text = paste(
      "Kept in the schedule of the model data. A category reads the rows",
      "whose levels cover it, and where 2 rows cover it, the more specific",
      "one. If neither is more specific, the build stops."
    )
  ),
  list(
    band = "run", layer = "Parameter assembly",
    file = "model_predictions() in R/core_model.R",
    table = c(
      "assemble_split_parameters() |> derive_parameters() |>",
      "  natural_parameters() |> group_parameters():",
      "module_parameters[[\"Selectivity\"]][[\"fleet1\"]][[\"slope\"]]",
      "  c(1.0, 1.5) at the start, AD values on the tape"
    ),
    text = paste(
      "Each evaluation starts from the optimizer's values. Split parameters",
      "are put back together, derived values computed, natural values such",
      "as q made from log_q, and the flat names grouped by module, owner",
      "and label. Model code finds a value by its name, not by an id. A",
      "prior on the row would read the value at the positions",
      "resolve_densities() set at the build."
    )
  ),
  list(
    band = "run", layer = "Module types and forms",
    file = "evaluate_by_year() in R/module_registry.R",
    table = c(
      "module_sets(): 2 sets of inflection_point and slope",
      "set 1, female: logistic_selectivity(x, 2, 1.5)",
      "set 2, male:   logistic_selectivity(x, 2, 1.0)"
    ),
    text = paste(
      "fleet_biology() runs the Logistic form once per set, through",
      "evaluate_by_year(), and each category reads its set's selectivity at",
      "age. Shown at the starting values."
    )
  ),
  list(
    band = "report", layer = "Report and output",
    file = "get_estimates() in R/fimsfit.R",
    table = c(
      "label sex    parameter_id input estimated uncertainty",
      "slope NA     2            1.0   0.992     0.411",
      "slope female 3            1.5   0.993     0.411"
    ),
    text = paste(
      "estimated is element rtmb_level of the RTMB parameter at the fit, and",
      "uncertainty its standard error from sdreport(). The data are pooled",
      "over sex, so the 2 slopes are about equal. Only males read the NA",
      "row. Every value is shown on the natural scale, and a value estimated",
      "on a log or logit scale, such as q, has a delta-method standard error."
    )
  )
)

draw_parameter_row <- function() {
  grid.newpage()
  pushViewport(viewport(xscale = c(0, 100), yscale = c(0, 100)))
  fontsize <- 7.6
  table_size <- 7.2
  grid.text("Life of 1 parameter row",
    x = native(1.5), y = native(98.2), just = c("left", "center"),
    gp = gpar(fontsize = 12, fontface = "bold", col = "#222222")
  )
  intro <- wrap(
    hyphen(paste(
      "The female slope of fleet1's selectivity, in the 2-sex model of",
      "vignette(\"fims-partition\") on the schedule core, from the parameter",
      "table to get_estimates(). Tables 1, 2 and 6 are copied from the",
      "model's output, and tables 3 to 5 show what the code computes."
    )),
    0.97 * fig_w, 7.5
  )
  grid.text(paste(intro, collapse = "\n"),
    x = native(1.5), y = native(96.9), just = c("left", "top"),
    gp = gpar(fontsize = 7.5, col = text_col, lineheight = 1.05)
  )

  label_x <- c(1.5, 19)
  detail_x <- c(20.5, 98.5)
  detail_width <- inner_width(detail_x[1], detail_x[2])
  top <- 92.2
  for (i in seq_along(row_steps)) {
    step <- row_steps[[i]]
    col <- bands[[step[["band"]]]]
    table_lines <- step[["table"]]
    if (any(text_width(table_lines, table_size, "mono") > detail_width)) {
      warning("A table of page 3 is wider than its box.", call. = FALSE)
    }
    text_lines <- wrap(hyphen(step[["text"]]), detail_width, fontsize)
    table_height <- text_height(table_lines, table_size, 1.1)
    detail_height <- (0.16 + table_height + text_height(text_lines, fontsize)) *
      100 / fig_h
    title <- paste0(i, "  ", step[["layer"]])
    label_width <- inner_width(label_x[1], label_x[2])
    label_height <- (0.13 + length(wrap(title, label_width, 8)) * 0.125 +
      length(wrap(step[["file"]], label_width, 6.5)) * 0.1) * 100 / fig_h
    height <- max(label_height, detail_height)

    box(label_x[1], label_x[2], top - height, top, title,
      col = col, file = step[["file"]], fill = col[["fill"]]
    )
    grid.roundrect(
      x = native(mean(detail_x)), y = native(top - height / 2),
      width = native(diff(detail_x)), height = native(height),
      r = unit(0.05, "in"), gp = gpar(fill = "white", col = col[["line"]])
    )
    grid.text(paste(table_lines, collapse = "\n"),
      x = native(detail_x[1]) + unit(0.06, "in"),
      y = native(top) - unit(0.07, "in"), just = c("left", "top"),
      gp = gpar(
        fontsize = table_size, fontfamily = "mono", col = "#222222",
        lineheight = 1.1
      )
    )
    grid.text(paste(text_lines, collapse = "\n"),
      x = native(detail_x[1]) + unit(0.06, "in"),
      y = native(top) - unit(0.12 + table_height, "in"),
      just = c("left", "top"),
      gp = gpar(fontsize = fontsize, col = text_col, lineheight = 1.05)
    )
    if (i < length(row_steps)) {
      arrow_path(c(10, 10), c(top - height - 0.1, top - height - 2.3))
    }
    top <- top - height - 2.4
  }
  if (top < 3) {
    warning("The steps of page 3 do not fit.", call. = FALSE)
  }

  draw_stamp()
  popViewport()
}

# Page 4: the parts of a model, from the data and parameters through each
# model year to the objective function and the output.

# The events of 1 year of the schedule core, in the order of the default
# schedule, at their fractions of the year.
structure_events <- list(
  list(
    title = "Ageing or growth", at = "at 0",
    text = paste(
      "Each age moves up 1. The plus group keeps its own survivors. Survival",
      "deviations, if any, then scale each age above the youngest. In a",
      "length\u00adstructured model, fish grow between length bins by the growth",
      "matrix instead."
    )
  ),
  list(
    title = "Transitions", at = "at 0 or their time",
    text = paste(
      "Fish move between levels of an axis, such as areas or maturity",
      "stages, by the proportion that takes each flow. At fraction t, age a",
      "reads a + t."
    )
  ),
  list(
    title = "Recruitment", at = "at 0 or their time",
    text = paste(
      "The stock\u00adrecruit curve at the spawning output of year y - lag,",
      "times exp(deviation), split among categories, each at its own time.",
      "A process on log_r estimates R around the curve instead. By length",
      "bin, recruits enter at 0, spread over the bins."
    )
  ),
  list(
    title = "States, if any", at = "at 0",
    text = paste(
      "With states of numbers at age, each age above the youngest takes",
      "exp(state). Each state is a random effect around the log of the",
      "numbers predicted from the year before."
    )
  ),
  list(
    title = "Mortality", at = "at window edges",
    text = paste(
      "Z = M + removal F of the fleets fishing, set at 0 and at each edge",
      "of a fishing window. F at age is F times selectivity, divided by the",
      "window length. Removal F is less when discarded fish survive."
    )
  ),
  list(
    title = "Spawning, surveys", at = "at their fractions",
    text = paste(
      "Spawning output sums proportion female \u00d7 N \u00d7 maturity \u00d7",
      "fecundity at age. A survey reads q \u00d7 selectivity \u00d7 N. Weight,",
      "length, and maturity at age are read at each event's time."
    )
  ),
  list(
    title = "Catch", at = "at window ends",
    text = paste(
      "Each fleet's Baranov catch, F / Z \u00d7 N \u00d7 (1 - exp(-Z dt)),",
      "taken between events and summed at the end of its window. A pulse",
      "takes its catch at 1 time. Catch reads weight and length at age at",
      "the window midpoint."
    )
  )
)

# Boxes of equal width side by side, from a list of the arguments of box().
box_row <- function(x0, x1, y0, y1, boxes, col, gap = 1) {
  width <- (x1 - x0 - gap * (length(boxes) - 1)) / length(boxes)
  for (i in seq_along(boxes)) {
    left <- x0 + (i - 1) * (width + gap)
    do.call(box, c(
      list(x0 = left, x1 = left + width, y0 = y0, y1 = y1, col = col),
      boxes[[i]]
    ))
  }
}

# The events of the year, top down from `top`, with a loop to the next year.
# Returns the bottom of the last event.
draw_events <- function(top, col) {
  row_h <- 2.8
  row_gap <- 0.6
  tops <- top - (seq_along(structure_events) - 1) * (row_h + row_gap)
  for (i in seq_along(structure_events)) {
    event <- structure_events[[i]]
    grid.roundrect(
      x = native(48), y = native(tops[i] - row_h / 2),
      width = native(90), height = native(row_h), r = unit(0.04, "in"),
      gp = gpar(fill = "white", col = col[["line"]])
    )
    grid.text(paste0(i, "  ", event[["title"]]),
      x = native(4), y = native(tops[i]) - unit(0.1, "in"),
      just = c("left", "center"),
      gp = gpar(fontsize = 7.5, fontface = "bold", col = "#222222")
    )
    grid.text(event[["at"]],
      x = native(4), y = native(tops[i]) - unit(0.22, "in"),
      just = c("left", "center"),
      gp = gpar(fontsize = 6.5, fontface = "italic", col = file_col)
    )
    lines <- wrap(event[["text"]], 5.3, 6.8)
    grid.text(paste(lines, collapse = "\n"),
      x = native(20), y = native(tops[i]) - unit(0.06, "in"),
      just = c("left", "top"),
      gp = gpar(fontsize = 6.8, col = text_col, lineheight = 1.05)
    )
    if (0.09 + text_height(lines, 6.8) > row_h / 10) {
      warning("The text of the event \"", event[["title"]], "\" does not fit.",
        call. = FALSE
      )
    }
    if (i > 1) arrow_path(c(10, 10), c(tops[i - 1] - row_h, tops[i]))
  }
  first <- tops[1] - row_h / 2
  last <- tops[length(tops)] - row_h / 2
  grid.lines(
    x = native(c(93, 95, 95, 93)), y = native(c(last, last, first, first)),
    arrow = arrow(length = unit(0.07, "in"), type = "closed"),
    gp = gpar(col = col[["line"]], fill = col[["line"]], lwd = 1.3)
  )
  grid.text("next year",
    x = native(96.3), y = native((first + last) / 2), rot = 90,
    gp = gpar(fontsize = 7, fontface = "italic", col = "#444444")
  )
  last - row_h / 2
}

draw_structure <- function() {
  grid.newpage()
  pushViewport(viewport(xscale = c(0, 100), yscale = c(0, 100)))
  user <- bands[["user"]]
  run <- bands[["run"]]
  report <- bands[["report"]]
  grid.text("How FIMS models a stock",
    x = native(1.5), y = native(98.2), just = c("left", "center"),
    gp = gpar(fontsize = 12, fontface = "bold", col = "#222222")
  )
  grid.text(
    paste(
      "From the data and parameters, through each year of the schedule core,",
      "to the objective function and the output."
    ),
    x = native(1.5), y = native(96.6), just = c("left", "center"),
    gp = gpar(fontsize = 7.5, col = text_col)
  )

  band(82.3, 95.3, "Observed data, by fleet and year", user,
    file = "FIMSFrame() in R/fimsframe.R, and 1 R/data_type_<type>.R per type",
    note = paste(
      "Inputs read as data: weight at age of the population or of a fleet,",
      "maturity and fecundity at age, ageing error, length bins and the",
      "age\u00adto\u00adlength conversion."
    )
  )
  box_row(3, 97, 82.9, 89.8, list(
    list(
      title = "Catch",
      body = paste(
        "Weight or numbers, in its window: all of it, or the part retained",
        "or discarded, as for its comps, or its share"
      )
    ),
    list(title = "Index", body = "Weight or numbers, at a time of the year"),
    list(title = "Age comp", body = "Proportions at age, through ageing error"),
    list(
      title = "Length comp",
      body = paste(
        "Proportions at length, through an age\u00adto\u00adlength key at",
        "the fleet's bins"
      )
    ),
    list(title = "Age at length", body = "Ages in each length bin")
  ), col = user)

  band(62.4, 81.1, "Parameters", user,
    file = paste(
      "R/setup_default_parameters.R, R/setup_partition.R,",
      "R/setup_transitions.R, R/setup_processes.R,",
      "R/setup_reference_points.R"
    )
  )
  box_row(3, 97, 70.4, 77.3, list(
    list(
      title = "Recruitment", file = "R/module_recruitment.R",
      body = paste(
        "R0 and steepness: BevertonHolt, Ricker or Mean. Deviations by",
        "year, as fixed or random effects."
      )
    ),
    list(
      title = "Biology",
      file = "R/module_<type>.R",
      body = paste(
        "M: AgeSpecific or WeightBased. Growth: EWAA or VonBertalanffySchnute.",
        "Maturity: Logistic or Empirical."
      )
    ),
    list(
      title = "Fleets",
      file = paste(
        "R/module_fleet.R, R/module_selectivity.R, R/module_catchability.R,",
        "R/module_retention.R"
      ),
      body = paste(
        "F by year. Selectivity: Logistic, DoubleLogistic or",
        "AgeSpecific. q: Linear or Power. Retention."
      )
    )
  ), col = user)
  box_row(3, 97, 63, 69.8, list(
    list(
      title = "Initial numbers", file = "R/module_initial_numbers.R",
      body = paste(
        "Equilibrium, from R0 and 1 recruit through the first year, or free",
        "numbers at age. With log_r, Equilibrium starts at the unfished age",
        "structure."
      )
    ),
    list(
      title = "Partition and transitions",
      file = "R/setup_partition.R, R/setup_transitions.R",
      body = paste(
        "Axes such as sex, area or maturity, and flows between levels:",
        "Logistic or AdditiveLogistic, at the year boundary or a fraction",
        "of the year."
      )
    ),
    list(
      title = "Priors and processes", file = "R/setup_processes.R",
      body = paste(
        "Priors, penalties on quantities, and processes of values or states:",
        "iid, AR1, 2D AR1 or random walk. cbind() correlates several",
        "values."
      )
    )
  ), col = user)
  arrow_path(c(10, 10), c(62.2, 60.4))
  arrow_label(
    "initialize_fims(): checks the inputs and builds the schedule", 11.2, 61.3
  )

  band(25.5, 60.2, "Each model year, in schedule order", run,
    file = paste(
      "step_year() in R/core_schedule_step_year.R, each event in",
      "R/core_schedule_events.R"
    )
  )
  grid.text(
    paste(
      "Year 1 starts from the initial numbers. Between events dt apart, N",
      "declines by exp(-Z dt) and fleets take their catch",
      "(apply_mortality_and_catch())."
    ),
    x = native(3), y = native(56.0), just = c("left", "center"),
    gp = gpar(fontsize = 6.8, col = text_col)
  )
  events_bottom <- draw_events(54.8, run)
  box(3, 97, 26.1, events_bottom - 0.8,
    "After the last year: expected values",
    body = paste(
      "Each data set sums the categories its rows cover, at its time of the",
      "year, through ageing error and the age\u00adto\u00adlength key.",
      "Retained and discarded catch, their comps and shares split the catch",
      "by retention at age. An unfished history runs beside the model, with",
      "no fishing (run_history() in R/core_schedule_step_year.R)."
    ),
    col = run, body_size = 6.8
  )

  arrow_path(c(10, 10), c(25.3, 23.7))
  band(14.8, 23.5, "Objective function", run,
    file = paste(
      "model_likelihood() in R/core_model.R, densities in",
      "R/density_functions.R, add_priors() and add_process() in",
      "R/setup_processes.R"
    )
  )
  box_row(3, 97, 15.4, 19.9, list(
    list(
      title = "Priors",
      body = paste(
        "On 1 value or several (dmvnorm), natural or as estimated.",
        "Penalties on model quantities"
      )
    ),
    list(
      title = "Processes",
      body = paste(
        "iid, AR1, 2D AR1 or random walk, by year, age or level. dmvnorm",
        "for correlated deviations"
      )
    ),
    list(
      title = "Data",
      body = "dnorm, dlnorm, dmultinom or dbeta on each data set"
    )
  ), col = run)

  arrow_path(c(10, 10), c(14.6, 13.4))
  band(2.4, 13.2, "fit_fims(), then output and diagnostics", report,
    file = paste(
      "R/fimsfit.R: RTMB::MakeADFun(), nlminb(), any Newton steps, a 2nd",
      "tape with any reference points, RTMB::sdreport(),",
      "check_tape_matches_report()"
    )
  )
  box_row(3, 97, 3, 9.6, list(
    list(
      title = "Estimates", file = "R/fimsfit.R, R/output_estimates.R",
      body = "get_estimates(): values and standard errors"
    ),
    list(
      title = "Reference points", file = "R/core_reference_points*.R",
      body = paste(
        "get_reference_points(): F, SPR, biomass, and yield at each point,",
        "ratios by year"
      )
    ),
    list(
      title = "Simulation", file = "R/output_simulate_fims.R",
      body = "simulate_fims() and run_fims_self_test()"
    ),
    list(
      title = "Retrospectives", file = "R/fims_retro.R",
      body = "run_fims_retrospective()"
    ),
    list(
      title = "Likelihood profiles", file = "R/fims_likelihood.R",
      body = "run_fims_likelihood()"
    )
  ), col = report)

  draw_stamp()
  popViewport()
}

grDevices::pdf(file.path(out_dir, "fims-architecture.pdf"),
  width = fig_w, height = fig_h, bg = "white",
  title = "FIMS architecture"
)
draw()
draw_adding()
draw_parameter_row()
draw_structure()
invisible(grDevices::dev.off())
