# The architecture of the schedule core, in 4 bands: the user's code in R,
# the build before taping, each evaluation on the RTMB tape, and the report.
# The timeline shows 1 year of get_schedule() for an example model.
#
# Rebuild the PDF from the package root with
#   Rscript inst/architecture/architecture.R
# which writes inst/architecture/fims-architecture.pdf, or give the output
# folder as the argument:
#   Rscript inst/architecture/architecture.R path/to/folder
# Only base R and grid are used.

library(grid)

arguments <- commandArgs(trailingOnly = TRUE)
out_dir <- if (length(arguments) > 0) {
  arguments[1]
} else {
  file.path("inst", "architecture")
}

fig_w <- 6.5
fig_h <- 8.4
char_in <- 0.052 # average width of 1 character of 7.6 pt Helvetica
# pdf() prints "-" as a minus sign, so a hyphen is written "\u00ad".

bands <- list(
  user = list(fill = "#EAF1FA", line = "#3D6AA2"),
  build = list(fill = "#ECF5EA", line = "#46824A"),
  run = list(fill = "#FCF3E4", line = "#A8701C"),
  report = list(fill = "#F2EEF8", line = "#6E52A0")
)

x_in <- function(x) x / 100 * fig_w

band <- function(y0, y1, title, col) {
  grid.roundrect(
    x = unit(50, "native"), y = unit((y0 + y1) / 2, "native"),
    width = unit(98, "native"), height = unit(y1 - y0, "native"),
    r = unit(0.08, "in"),
    gp = gpar(fill = col[["fill"]], col = col[["line"]], lwd = 1.2)
  )
  grid.text(title,
    x = unit(2.5, "native"), y = unit(y1 - 1.4, "native"),
    just = c("left", "center"),
    gp = gpar(fontsize = 9.5, fontface = "bold", col = col[["line"]])
  )
}

box <- function(x0, x1, y0, y1, title, body, col, body_size = 7.6) {
  grid.roundrect(
    x = unit((x0 + x1) / 2, "native"), y = unit((y0 + y1) / 2, "native"),
    width = unit(x1 - x0, "native"), height = unit(y1 - y0, "native"),
    r = unit(0.05, "in"), gp = gpar(fill = "white", col = col[["line"]], lwd = 1)
  )
  grid.text(title,
    x = unit((x0 + x1) / 2, "native"), y = unit(y1 - 1.5, "native"),
    gp = gpar(fontsize = 8.3, fontface = "bold", col = "#222222")
  )
  # char_in is for 7.6 pt, and a character's width scales with the size.
  width_chars <- floor((x_in(x1 - x0) - 0.12) / (char_in * body_size / 7.6))
  lines <- unlist(lapply(body, strwrap, width = width_chars))
  grid.text(paste(lines, collapse = "\n"),
    x = unit((x0 + x1) / 2, "native"), y = unit(y1 - 3.0, "native"),
    just = c("center", "top"),
    gp = gpar(fontsize = body_size, col = "#333333", lineheight = 1.05)
  )
}

arrow_v <- function(x, y0, y1, label = NULL, col = "#555555") {
  grid.lines(
    x = unit(c(x, x), "native"), y = unit(c(y0, y1), "native"),
    arrow = arrow(length = unit(0.08, "in"), type = "closed"),
    gp = gpar(col = col, fill = col, lwd = 1.4)
  )
  if (!is.null(label)) {
    grid.text(label,
      x = unit(x + 1.5, "native"), y = unit((y0 + y1) / 2, "native"),
      just = c("left", "center"),
      gp = gpar(fontsize = 7.4, fontface = "italic", col = "#444444")
    )
  }
}

arrow_h <- function(x0, x1, y, col = "#555555", both = FALSE) {
  grid.lines(
    x = unit(c(x0, x1), "native"), y = unit(c(y, y), "native"),
    arrow = arrow(
      length = unit(0.07, "in"), type = "closed",
      ends = if (both) "both" else "last"
    ),
    gp = gpar(col = col, fill = col, lwd = 1.2)
  )
}

draw <- function() {
  grid.newpage()
  pushViewport(viewport(xscale = c(0, 100), yscale = c(0, 100)))

  # 1. User code
  band(84.5, 99.5, "1  User code in R", bands[["user"]])
  box(
    3, 33, 85.5, 96.5, "add_partition()",
    "Axes and their levels. Adds 1 Partition row per category to the parameters, 1 column per axis.",
    bands[["user"]]
  )
  box(
    35, 65, 85.5, 96.5, "Parameters and transitions",
    "add_process(), add_transition(), add_recruitment_split() and Fmort_multiplier rows, all with axis columns.",
    bands[["user"]]
  )
  box(
    67, 97, 85.5, 96.5, "Data, FIMSFrame()",
    "Rows of each data type, read by its own file, and inputs such as maturity or fecundity at age, with axis, key and disposition columns, timing and a survey's fraction of the year.",
    bands[["user"]],
    body_size = 7
  )
  arrow_v(50, 84.4, 82.6, "initialize_fims()")

  # 2. Build
  band(54.5, 82.5, "2  Build, once, before taping (plain R)", bands[["build"]])
  box(
    3, 51, 65.1, 79.5, "Checks",
    "Declared axes and forms. Required modules have rows. No repeated rows or data set names. Known estimation types. Values sized by age and year. Constant prior rows and schedule inputs. Recruit shares sum to 1. F follows the catch rows. No Fleet log_q, or Population log_M or log_init_naa. Retention discard_mortality constant, from 0 to 1. A q that reads the index has pooled survey data.",
    bands[["build"]]
  )
  box(
    53, 74, 65.1, 79.5, "Keys to categories",
    "Each row maps to rows of the category table. NA means shared (parameters) or summed (data).",
    bands[["build"]]
  )
  box(
    76, 97, 65.1, 79.5, "Transitions",
    "Each transition is its allowed (from, to) flows and the share that moves. P[to, from] is the documented view.",
    bands[["build"]]
  )
  box(
    3, 48, 54.9, 64.4, "Schedule",
    "Events sorted by fraction of the year, ties by a fixed phase order. 2 transitions cannot share a category. Kinds: rates, change, observe. get_schedule() prints it.",
    bands[["build"]]
  )
  box(
    52, 97, 54.9, 64.4, "Check pass",
    "Each event's inputs come from a module or an earlier event. Each data set has an event to read in every year. Stops and lists what is missing.",
    bands[["build"]]
  )
  arrow_h(48.2, 51.8, 59.65)
  arrow_v(50, 54.4, 52.6, "built schedule, flows, category table")

  # 3. Run
  band(18.5, 52.5, "3  Run, every evaluation, on the RTMB tape", bands[["run"]])
  box(
    3, 25, 38.5, 49.5, "State",
    "Per population: N[category, age], with Z, F and catch. Records are [year, age] by category.",
    bands[["run"]]
  )
  box(
    3, 25, 20.5, 37.5, "Biology by category",
    "M, q (applied after the year loop if it reads the index), maturity, fecundity, recruitment shares, retention. F \u00d7 Fmort_multiplier \u00d7 selectivity where a fleet fishes.",
    bands[["run"]]
  )
  box(
    75, 97, 36.5, 49.5, "Density registry",
    "1 entry each, made by fims_density(). Values read by name. OSA by data type and density. Processes skip constants.",
    bands[["run"]]
  )
  box(
    75, 97, 20.5, 34.75, "RTMB",
    "Negative log\u00adlikelihood, gradient, sdreport().",
    bands[["run"]]
  )
  arrow_v(86, 36.4, 34.85)

  # Year loop with a timeline of 1 year: get_schedule() for 2 sexes and 2
  # areas with movement, spawning at 0.4 of the year and survey1 at 0.5.
  grid.roundrect(
    x = unit(50, "native"), y = unit(35, "native"),
    width = unit(44, "native"), height = unit(29, "native"),
    r = unit(0.05, "in"),
    gp = gpar(fill = "white", col = bands[["run"]][["line"]], lwd = 1)
  )
  grid.text("For each year: step_year()",
    x = unit(50, "native"), y = unit(48, "native"),
    gp = gpar(fontsize = 8.3, fontface = "bold", col = "#222222")
  )
  grid.text("Example: get_schedule() for 2 sexes and 2 areas with movement",
    x = unit(50, "native"), y = unit(46.2, "native"),
    gp = gpar(fontsize = 7, fontface = "italic", col = "#444444")
  )
  tl_x0 <- 31
  tl_x1 <- 69
  tl_y <- 38
  fx <- function(f) tl_x0 + f * (tl_x1 - tl_x0)
  grid.lines(
    x = unit(c(tl_x0, tl_x1), "native"), y = unit(c(tl_y, tl_y), "native"),
    gp = gpar(col = "#333333", lwd = 1.3)
  )
  for (f in c(0, 1)) {
    grid.lines(
      x = unit(c(fx(f), fx(f)), "native"), y = unit(tl_y + c(-1, 1), "native"),
      gp = gpar(col = "#333333", lwd = 1.3)
    )
  }
  grid.text("0",
    x = unit(fx(0) - 1.2, "native"), y = unit(tl_y, "native"),
    just = c("right", "center"), gp = gpar(fontsize = 7.5, col = "#333333")
  )
  grid.text("1",
    x = unit(fx(1) + 1.2, "native"), y = unit(tl_y, "native"),
    just = c("left", "center"), gp = gpar(fontsize = 7.5, col = "#333333")
  )
  kind_col <- c(rates = "#A8701C", change = "#3D6AA2", observe = "#46824A")
  dot <- function(f, kind, dy = 0) {
    grid.points(
      x = unit(fx(f), "native"), y = unit(tl_y + dy, "native"),
      pch = 21, size = unit(0.09, "in"),
      gp = gpar(fill = kind_col[[kind]], col = "white", lwd = 0.8)
    )
  }
  label <- function(f, kind, text, dy, just = "center") {
    grid.lines(
      x = unit(c(fx(f), fx(f)), "native"),
      y = unit(tl_y + sign(dy) * c(1.2, abs(dy) - 1.6), "native"),
      gp = gpar(col = "#999999", lwd = 0.6)
    )
    grid.text(text,
      x = unit(fx(f) + switch(just,
        left = -0.6,
        right = -0.8,
        0
      ), "native"),
      y = unit(tl_y + dy, "native"), just = c(just, "center"),
      gp = gpar(fontsize = 7.5, col = kind_col[[kind]], lineheight = 0.95)
    )
  }
  # 5 events at fraction 0, 1 bead per kind, listed below in their order.
  dot(0, "change", 1.3)
  dot(0, "rates")
  dot(0, "observe", -1.3)
  grid.lines(
    x = unit(c(fx(0), fx(0)), "native"), y = unit(tl_y - c(2.0, 2.8), "native"),
    gp = gpar(col = "#999999", lwd = 0.6)
  )
  at_zero <- c(
    change = "(1\u00ad3) ageing, Movement, recruitment",
    rates = "(4) mortality",
    observe = "(5) fleet1 survey"
  )
  for (i in seq_along(at_zero)) {
    grid.text(at_zero[[i]],
      x = unit(fx(0) - 0.6, "native"), y = unit(tl_y - 3.5 - 1.45 * (i - 1), "native"),
      just = c("left", "center"),
      gp = gpar(fontsize = 7.5, col = kind_col[[names(at_zero)[i]]])
    )
  }
  dot(0.4, "observe")
  dot(0.5, "observe")
  dot(1, "observe")
  label(0.4, "observe", "spawning\noutput, 0.4", 4.2, just = "right")
  label(0.5, "observe", "survey1, 0.5", 3.4, just = "left")
  label(1, "observe", "fleet1 catch", 5.6, just = "right")
  grid.text(
    paste(
      "Between events: N \u00d7 exp(-Z dt) by category and age, catch",
      "by fleet with Baranov over dt. M and F are constant all year.",
      "Ties run in a set order, (1) to (5). Ageing, transitions and",
      "recruitment run at the end of the year before, printed at 0.",
      sep = "\n"
    ),
    x = unit(50, "native"), y = unit(29.2, "native"), just = c("center", "top"),
    gp = gpar(fontsize = 7.2, col = "#333333", lineheight = 1.05)
  )
  # legend of event kinds
  lx <- c(36, 48, 60)
  for (i in seq_along(kind_col)) {
    grid.points(
      x = unit(lx[i], "native"), y = unit(21.9, "native"),
      pch = 21, size = unit(0.08, "in"),
      gp = gpar(fill = kind_col[[i]], col = "white", lwd = 0.8)
    )
    grid.text(names(kind_col)[i],
      x = unit(lx[i] + 1.4, "native"), y = unit(21.9, "native"),
      just = c("left", "center"), gp = gpar(fontsize = 7.5, col = kind_col[[i]])
    )
  }
  arrow_h(25.2, 27.8, 43, both = TRUE)
  arrow_h(25.2, 27.8, 27)
  arrow_h(72.2, 74.8, 43)
  arrow_v(50, 18.4, 15.6, "obj$report(), after the fit")

  # 4. Report
  band(0.5, 15.5, "4  Report, on plain numbers", bands[["report"]])
  box(
    3, 33, 1.5, 12.5, "By category",
    "Numbers, biomass, catch and expected values, with axis columns.",
    bands[["report"]]
  )
  box(
    35, 65, 1.5, 12.5, "Pooled",
    "Sums over categories for numbers, biomass and catch. M, F and Z are means weighted by numbers at age. NA on every axis.",
    bands[["report"]]
  )
  box(
    67, 97, 1.5, 12.5, "Derived",
    "Spawning biomass, unfished spawning biomass and their ratio, by category and pooled. Spawning output and phi_0 are not reported.",
    bands[["report"]]
  )
  popViewport()
}

grDevices::pdf(file.path(out_dir, "fims-architecture.pdf"),
  width = fig_w, height = fig_h, title = "FIMS architecture"
)
draw()
invisible(grDevices::dev.off())
