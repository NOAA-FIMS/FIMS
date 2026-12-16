# SS input/output translation. Population dynamics live in the shared engine.
# Source modules.R and engine.R with the kernels first (or use load.R).
rtmb_ss_model <- function(s, t, validate = TRUE) {
  if (!is.null(t$target_catch) &&
    (length(t$catch_solver) != 1L || !t$catch_solver %in% c("ss_hybrid", "bounded_root"))) {
    stop("catch_solver must be ss_hybrid or bounded_root")
  }
  if (s$ages[1] != 0 || s$first_mature_age < 1) {
    stop("This January-settlement adapter requires nonreproductive age-zero recruits")
  }
  context <- biology_context(s$ages, s$length_edges, 0)
  if (identical(t$normal_cdf, "admb_13.2")) context$normal_cdf <- ss_cumd_norm
  groups <- list(
    female = rtmb_group(rtmb_biology_vb(s$biology[[1]], first_mature_age = s$first_mature_age), s$m[1]),
    male = rtmb_group(rtmb_biology_vb(s$biology[[2]], reproductive = FALSE), s$m[2])
  )
  fractions <- s$sex_fraction
  names(fractions) <- names(groups)
  mode <- if (is.null(t$target_catch)) "prescribed_f" else t$catch_solver
  values <- if (is.null(t$target_catch)) t$annual_f else t$target_catch
  rtmb_population_model(context, t$years, groups,
    rtmb_recruitment_bh(
      s$r0, s$steepness, fractions, t$sigma_r, t$deviations,
      t$bias_adjustment, s$ss_spawning_offset
    ),
    rtmb_fleet(
      rtmb_selectivity(
        "length_logistic", t$selectivity_l50,
        log(19) / t$selectivity_width95
      ), values, mode,
      max_f = if (is.null(t$max_f)) 2.95 else t$max_f,
      iterations = if (mode == "ss_hybrid") t$hybrid_iterations else 40L
    ),
    rtmb_timing("same_year", 0, .5, 0),
    units = list(
      length = "cm", weight = "kg", abundance = "SS numeric abundance",
      reproductive_output = "SS numeric spawning output"
    ), validate = validate
  )
}

ss_trajectory_predict <- function(biology_spec, trajectory_spec) {
  # Trusted legacy adapter: constructors are validated explicitly with
  # rtmb_ss_model() before taping; this call also supports AD parameters.
  model <- rtmb_ss_model(biology_spec, trajectory_spec, validate = FALSE)
  prediction <- rtmb_population(model)
  result <- list()
  fields <- c(
    numbers_begin = "numbers_begin", numbers_mid = "numbers_mid",
    catch_numbers = "catch_numbers_at_age", fishing_mortality = "fishing_mortality_at_age"
  )
  for (g in 1:2) {
    for (name in names(fields)) {
      # Legacy reports flatten year rows; the engine returns named Y x A x G arrays.
      matrix <- prediction[[fields[[name]]]][, , g, drop = FALSE]
      dim(matrix) <- c(length(model$years), length(model$context$ages))
      result[[paste0("sex", g, "_", name)]] <- as.vector(t(matrix))
    }
    result[[paste0("sex", g, "_selectivity")]] <- prediction$products[[g]]$selectivity
    result[[paste0("sex", g, "_selected_weight")]] <- prediction$products[[g]]$selected_weight
    result[[paste0("sex", g, "_final_older_numbers")]] <- unname(prediction$next_numbers[-1, g])
  }
  for (name in c(
    "spawning", "expected_recruitment", "bias_adjusted_recruitment", "recruitment",
    "catch_weight", "catch_numbers"
  )) {
    result[[name]] <- prediction[[name]]
  }
  if (!is.null(trajectory_spec$target_catch)) {
    result$annual_f <- prediction$annual_f
    result$catch_shortfall <- prediction$catch_shortfall
  }
  result
}
