# Explicit reference refresh. Requires the official macOS ARM safe SS 3.30.26
# executable and r4ss. No downloads or writes outside a temporary run directory.
# Rscript inst/rtmb/generate-ss-fixture.R /path/to/ss3_osx_arm64
source("inst/rtmb/biology.R")
source("inst/rtmb/population.R")
source("inst/rtmb/fims-parity.R")
source("inst/rtmb/ss-parity.R")

ss_sha256 <- function(path) {
  # shasum is supplied by macOS; pass paths as quoted command arguments.
  line <- system2("shasum", c("-a", "256", shQuote(path)), stdout = TRUE)
  sub(" .*", "", line)
}

generate_ss_reference <- function(executable,
                                  input_dir = "inst/rtmb/fixtures/ss3-simple",
                                  modifications = "control.ss Exp_Decay changed from -999 to -998; all other inputs unchanged",
                                  extract = NULL) {
  expected_sha <- "83a050471a31dbab94be8bf407a7417e58bfddc583dfce0746759cfdc1e81bd2"
  executable <- normalizePath(executable, mustWork = TRUE)
  if (!identical(ss_sha256(executable), expected_sha)) {
    stop("Executable differs from the pinned official SS 3.30.26 macOS ARM safe build")
  }
  input_dir <- normalizePath(input_dir, mustWork = TRUE)
  inputs <- c("starter.ss", "control.ss", "data.ss", "forecast.ss")
  input_text <- setNames(lapply(file.path(input_dir, inputs), readLines), inputs)
  run_dir <- tempfile("fims-ss-parity-")
  dir.create(run_dir)
  original_dir <- getwd()
  on.exit(
    {
      setwd(original_dir)
      unlink(run_dir, recursive = TRUE)
    },
    add = TRUE
  )
  if (!all(file.copy(file.path(input_dir, inputs), run_dir))) stop("Input copy failed")
  setwd(run_dir)
  status <- system2(executable, c("-stopph", "0", "-nohess"),
    stdout = "run.log", stderr = "run.log"
  )
  if (status != 0L || !file.exists("Report.sso")) stop("SS run failed: ", paste(readLines("run.log"), collapse = "\n"))
  output <- r4ss::SS_output(run_dir,
    covar = FALSE, forecast = FALSE,
    verbose = FALSE, printstats = FALSE
  )
  if (!startsWith(output$SS_version, "3.30.26.00;_safe")) stop("Unexpected SS version")
  data <- r4ss::SS_readdat("data.ss", verbose = FALSE)
  control <- r4ss::SS_readctl("control.ss", datlist = data, verbose = FALSE)
  if (control$Exp_Decay != -998 || control$N_GP != 1 || control$N_platoon != 1 ||
    data$Nsexes != 2 || data$nseas != 1 || data$spawn_month != 1) {
    stop("Model is outside the restricted overlap")
  }
  if (control$GrowthModel != 1 || control$Growth_Age_for_L1 != 0 ||
    control$CV_Growth_Pattern != 0 || control$maturity_option != 1 ||
    control$fecundity_option != 1 || control$SR_function != 3) {
    stop("Unsupported growth, variability, maturity, fecundity, or SR option")
  }
  mg <- control$MG_parms
  value <- function(name) mg[name, "INIT"]
  if (value("Eggs_beta_Fem_GP_1") != 0) stop("Weight-dependent fecundity coefficient is unsupported")
  biology <- lapply(c("Fem", "Mal"), function(sex) {
    if (value(paste0("CV_young_", sex, "_GP_1")) !=
      value(paste0("CV_old_", sex, "_GP_1"))) {
      stop("Requires constant length CV")
    }
    l1 <- value(paste0("L_at_Amin_", sex, "_GP_1"))
    # In direct-offset mode SS copies fixed zero male L1 from female.
    if (sex == "Mal" && l1 == 0) l1 <- value("L_at_Amin_Fem_GP_1")
    l2 <- value(paste0("L_at_Amax_", sex, "_GP_1"))
    k <- value(paste0("VonBert_K_", sex, "_GP_1"))
    amin <- control$Growth_Age_for_L1
    amax <- control$Growth_Age_for_L2
    linf <- (l2 - l1 * exp(-k * (amax - amin))) / (1 - exp(-k * (amax - amin)))
    t0 <- amin + log(1 - l1 / linf) / k
    list(
      linf = linf, k = k, t0 = t0,
      length_cv = value(paste0("CV_young_", sex, "_GP_1")),
      weight_alpha = value(paste0("Wtlen_1_", sex, "_GP_1")),
      weight_beta = value(paste0("Wtlen_2_", sex, "_GP_1")),
      maturity_l50 = value("Mat50%_Fem_GP_1"),
      maturity_slope = -value("Mat_slope_Fem_GP_1"),
      fecundity_per_weight = value("Eggs_alpha_Fem_GP_1")
    )
  })
  spec <- list(
    ages = 0:data$Nages,
    length_edges = seq(data$minimum_size, data$maximum_size + data$binwidth,
      by = data$binwidth
    ),
    biology = biology,
    m = c(value("NatM_p_1_Fem_GP_1"), value("NatM_p_1_Mal_GP_1")),
    sex_fraction = c(value("FracFemale_GP_1"), 1 - value("FracFemale_GP_1")),
    r0 = exp(control$SR_parms["SR_LN(R0)", "INIT"]),
    steepness = control$SR_parms["SR_BH_steep", "INIT"],
    first_mature_age = control$First_Mature_Age,
    ss_spawning_offset = .1, recruitment_spawning = output$recruit$SpawnBio
  )
  # Extract each reference directly from SS output; predictions never populate it.
  reference <- list()
  for (sex in 1:2) {
    g <- output$endgrowth[output$endgrowth$Sex == sex, ]
    prefix <- paste0("sex", sex, "_")
    add <- function(name, values) reference[[paste0(prefix, name)]] <<- as.vector(values)
    add("length_begin", g$Len_Beg)
    add("length_mid", g$Len_Mid)
    add("sd_begin", g$SD_Beg)
    add("sd_mid", g$SD_Mid)
    add("weight_begin", g$Wt_Beg)
    add("weight_mid", g$Wt_Mid)
    # r4ss presents ALK rows in descending length, unlike the biology products.
    order_length <- order(as.numeric(dimnames(output$ALK)[[1]]))
    add("alk_begin", t(output$ALK[order_length, , sex]))
    add("alk_mid", t(output$ALK[order_length, , sex + 2L]))
    virgin <- output$natage[output$natage$Sex == sex & output$natage$Era == "VIRG" &
      output$natage[["Beg/Mid"]] == "B", ]
    if (nrow(virgin) != 1L) stop("Ambiguous virgin numbers")
    add("virgin_numbers", unlist(virgin[as.character(spec$ages)], use.names = FALSE))
  }
  female <- output$endgrowth[output$endgrowth$Sex == 1, ]
  reference$female_maturity <- female$Len_Mat
  reference$female_reproductive_output <- female[["Mat*Fecund"]]
  reference$weight_at_length <- output$biology$Wt_F
  reference$maturity_at_length <- output$biology$Mat
  reference$fecundity_at_length <- output$biology$Fec
  reference$b0 <- output$derived_quants["SSB_Virgin", "Value"]
  reference$spr0 <- output$recruit[["SSBpR(yr)"]][1]
  reference$expected_recruitment <- output$recruit$exp_recr
  list(
    schema_version = 1L, spec = spec, expected = reference, inputs = input_text,
    extension = if (is.null(extract)) NULL else extract(spec, output, data, control),
    provenance = list(
      release = "v3.30.26", ss_version = output$SS_version,
      executable_url = "https://github.com/nmfs-ost/ss3-source-code/releases/download/v3.30.26/ss3_osx_arm64",
      executable_sha256 = expected_sha,
      source_tag = "https://github.com/nmfs-ost/ss3-source-code/tree/v3.30.26",
      recruitment_source = "https://github.com/nmfs-ost/ss3-source-code/blob/25bab02/SS_recruit.tpl",
      upstream_model_commit = "236171c9bc084a4e380731ca446fc9220f5c8a46",
      upstream_model_url = "https://github.com/nmfs-ost/ss3-test-models/tree/236171c9bc084a4e380731ca446fc9220f5c8a46/models/Simple",
      modifications = modifications,
      arguments = c("-stopph", "0", "-nohess"),
      report_sha256 = ss_sha256("Report.sso"),
      input_sha256 = setNames(vapply(inputs, ss_sha256, character(1)), inputs),
      r4ss_version = as.character(utils::packageVersion("r4ss")),
      warnings = output$warn, run_log = readLines("run.log")
    )
  )
}
if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) != 1L) stop("Supply the path to the pinned SS executable")
  fixture <- generate_ss_reference(args[1])
  comparison <- ss_parity_comparison(ss_parity_predict(fixture$spec), fixture$expected)
  print(comparison, row.names = FALSE)
  if (!all(comparison$pass)) stop("SS comparison failed; fixture was not overwritten")
  saveRDS(fixture, "inst/rtmb/fixtures/ss-reference.rds", version = 3)
  write.csv(comparison, "inst/rtmb/fixtures/ss-comparison.csv", row.names = FALSE)
  dput(fixture$provenance, file = "inst/rtmb/fixtures/ss-provenance.R")
}
