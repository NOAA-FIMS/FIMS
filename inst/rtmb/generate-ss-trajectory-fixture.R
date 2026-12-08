# Rscript inst/rtmb/generate-ss-trajectory-fixture.R /path/to/ss3_osx_arm64
# No downloads. Runs a prescribed-F model in a temporary directory.
source("inst/rtmb/generate-ss-fixture.R")
source("inst/rtmb/fleet.R")
source("inst/rtmb/modules.R")
source("inst/rtmb/engine.R")
source("inst/rtmb/ss-trajectory.R")

extract_ss_trajectory <- function(spec, output, data, control) {
  years <- seq(data$styr, data$endyr)
  if (!control$F_Method %in% c(2, 3) || control$do_recdev != 2 ||
    control$max_bias_adj != 1 || control$recdev_early_start != 0 ||
    min(years) < control$first_yr_fullbias_adj ||
    max(years) > control$last_yr_fullbias_adj ||
    control$SR_parms["SR_regime", "INIT"] != 0 ||
    control$SR_parms["SR_autocorr", "INIT"] != 0) {
    stop("Trajectory requires F method 2/3, zero regime/autocorrelation and full bias plateau")
  }
  if (control$F_Method == 2) {
    setup <- control$F_setup2
    if (nrow(setup) != length(years) || anyDuplicated(setup$year) ||
      any(setup$fleet != 1 | setup$seas != 1 | setup$phase >= 0) ||
      !setequal(setup$year, years)) {
      stop("Requires one fixed F input per year for fleet 1")
    }
  }
  if (control$size_selex_types[1, "Pattern"] != 1 ||
    any(control$size_selex_types[1, c("Discard", "Male", "Special")] != 0) ||
    control$age_selex_types[1, "Pattern"] != 11 ||
    any(as.numeric(control$age_selex_parms[1:2, "INIT"]) != range(spec$ages))) {
    stop("Requires sex-shared constant length logistic and all-age selection")
  }
  if (sum(control$recdev_input$recdev) != 0) stop("Input recdevs must sum to zero")
  deviations <- rep(0, length(years))
  if (any(!control$recdev_input$Year %in% years)) stop("Recdev outside historical years")
  deviations[match(control$recdev_input$Year, years)] <- control$recdev_input$recdev
  trajectory <- list(
    years = years, annual_f = if (control$F_Method == 2) setup$Fvalue[match(years, setup$year)] else NULL,
    sigma_r = control$SR_parms["SR_sigmaR", "INIT"],
    deviations = deviations, bias_adjustment = rep(1, length(years)),
    selectivity_l50 = control$size_selex_parms[1, "INIT"],
    selectivity_width95 = control$size_selex_parms[2, "INIT"]
  )
  if (control$F_Method == 3) {
    catches <- data$catch[data$catch$year %in% years, ]
    if (nrow(catches) != length(years) || anyDuplicated(catches$year) ||
      any(catches$fleet != 1 | catches$seas != 1)) {
      stop("Requires one biomass catch per year")
    }
    trajectory$target_catch <- catches$catch[match(years, catches$year)]
    trajectory$max_f <- control$maxF
    trajectory$catch_solver <- "ss_hybrid"
    trajectory$hybrid_iterations <- control$F_iter
    trajectory$normal_cdf <- "admb_13.2"
  }
  select_years <- function(frame) {
    frame <- frame[frame$Yr %in% years, , drop = FALSE]
    if (nrow(frame) != length(years) || anyDuplicated(frame$Yr)) stop("Ambiguous annual SS rows")
    frame[match(years, frame$Yr), , drop = FALSE]
  }
  flatten_ages <- function(frame, ages = spec$ages) {
    as.vector(t(as.matrix(frame[as.character(ages)])))
  }
  catch <- select_years(output$catch[output$catch$Fleet == 1, ])
  if (control$F_Method == 2 && any(abs(catch$F - trajectory$annual_f) > 1e-10)) {
    stop("SS realized F differs from declared fixed inputs")
  }
  reference <- list()
  for (sex in 1:2) {
    prefix <- paste0("sex", sex, "_")
    add <- function(name, value) reference[[paste0(prefix, name)]] <<- as.vector(value)
    numbers <- output$natage[output$natage$Sex == sex & output$natage$Era == "TIME", ]
    add("numbers_begin", flatten_ages(select_years(numbers[numbers[["Beg/Mid"]] == "B", ])))
    add("numbers_mid", flatten_ages(select_years(numbers[numbers[["Beg/Mid"]] == "M", ])))
    dead <- output$catage[output$catage$Sex == sex & output$catage$Fleet == 1 &
      output$catage$Type == "dead", ]
    add("catch_numbers", flatten_ages(select_years(dead)))
    fishing <- output$fatage[output$fatage$Sex == sex & output$fatage$Fleet == 1, ]
    add("fishing_mortality", flatten_ages(select_years(fishing)))
    selectivity <- output$ageselex[output$ageselex$Sex == sex & output$ageselex$Fleet == 1 &
      output$ageselex$Factor == "Asel2", ]
    # Biology/selectivity are fixed. Use the terminal-year output row.
    selectivity <- selectivity[selectivity$Yr == max(years), ]
    if (nrow(selectivity) != 1L) stop("Ambiguous fixed selectivity")
    add("selectivity", flatten_ages(selectivity))
    growth <- output$endgrowth[output$endgrowth$Sex == sex, ]
    add("selected_weight", growth[["SelWt:_1"]])
    final <- output$natage[output$natage$Sex == sex & output$natage$Yr == max(years) + 1 &
      output$natage[["Beg/Mid"]] == "B", ]
    if (nrow(final) != 1L) stop("Ambiguous next-year numbers")
    add("final_older_numbers", flatten_ages(final, spec$ages[-1]))
  }
  recruitment <- select_years(output$recruit)
  reference$spawning <- recruitment$SpawnBio
  reference$expected_recruitment <- recruitment$exp_recr
  reference$bias_adjusted_recruitment <- recruitment$bias_adjusted
  reference$recruitment <- recruitment$pred_recr
  reference$catch_weight <- catch$Exp
  reference$catch_numbers <- catch$dead_num
  if (control$F_Method == 3) reference$annual_f <- catch$F
  list(
    spec = trajectory, expected = reference,
    ss_reported_f = catch$F, ss_reported_deviations = recruitment$raw_dev,
    ss_reported_bias_adjustment = recruitment$biasadjuster
  )
}
if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) != 1L) stop("Supply the pinned SS executable")
  fixture <- generate_ss_reference(args[1],
    input_dir = "inst/rtmb/fixtures/ss3-trajectory",
    modifications = paste(
      "Relative to pinned Simple model: Exp_Decay -998; F method 2;",
      "31 fixed F detail rows; four zero-sum nonzero recruitment deviations"
    ),
    extract = extract_ss_trajectory
  )
  prediction <- ss_trajectory_predict(fixture$spec, fixture$extension$spec)
  comparison <- ss_parity_comparison(prediction, fixture$extension$expected)
  print(comparison, row.names = FALSE)
  if (!all(comparison$pass)) stop("Trajectory comparison failed; fixture was not overwritten")
  saveRDS(fixture, "inst/rtmb/fixtures/ss-trajectory-reference.rds", version = 3)
  write.csv(comparison, "inst/rtmb/fixtures/ss-trajectory-comparison.csv", row.names = FALSE)
  dput(fixture$provenance, file = "inst/rtmb/fixtures/ss-trajectory-provenance.R")

  annual <- data.frame(
    year = fixture$extension$spec$years,
    prescribed_f = fixture$extension$spec$annual_f,
    ss_spawning = fixture$extension$expected$spawning,
    rtmb_spawning = prediction$spawning,
    ss_recruitment = fixture$extension$expected$recruitment,
    rtmb_recruitment = prediction$recruitment,
    ss_catch_weight = fixture$extension$expected$catch_weight,
    rtmb_catch_weight = prediction$catch_weight
  )
  write.csv(annual, "inst/rtmb/fixtures/ss-trajectory-years.csv", row.names = FALSE)
}
