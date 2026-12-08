# Explicit baseline refresh; requires an installed FIMS backend.
# Run in a fresh process from repository root. Optionally select a library:
# R_LIBS=/path/to/library Rscript inst/rtmb/generate-fims-fixture.R
# This overwrites fixtures/fims-reference.rds; inspect comparison before accepting.
source("inst/rtmb/biology.R")
source("inst/rtmb/population.R")
source("inst/rtmb/fleet.R")
source("inst/rtmb/modules.R")
source("inst/rtmb/engine.R")
source("inst/rtmb/fims-parity.R")
suppressPackageStartupMessages(library(FIMS))
suppressPackageStartupMessages(library(dplyr))

generate_reference <- function() {
  on.exit(FIMS::clear(), add = TRUE)
  data("data_big", package = "FIMS", envir = environment())
  template <- FIMSFrame(data_big)
  ages <- get_ages(template)
  n_years <- get_n_years(template)
  specs <- fims_parity_specs(ages, n_years)
  results <- lapply(specs, function(spec) {
    FIMS::clear()
    input <- data_big
    is_weight <- input$type == "weight_at_age"
    input$observed[is_weight] <- spec$weight[match(input$age[is_weight], spec$ages)]
    frame <- FIMSFrame(input)
    parameters <- setup_default_parameters(frame)
    # Initialization is fixed numerically before either backend is run.
    initial <- spec$r0 * exp(-cumsum(c(0, head(spec$m, -1))))
    initial[length(ages)] <- tail(initial, 1) / (1 - exp(-tail(spec$m, 1)))
    parameters <- parameters |> mutate(value = case_when(
      label == "log_rzero" ~ log(spec$r0),
      label == "logit_steep" ~ log((spec$steepness - .2) / (1 - spec$steepness)),
      label == "log_devs" ~ 0,
      label == "log_M" ~ log(spec$m[match(age, ages)]),
      label == "log_init_naa" ~ log(initial[match(age, ages)]),
      label == "proportion_female" ~ spec$proportion_female,
      module_name == "Maturity" & label == "inflection_point" ~ spec$maturity_a50,
      module_name == "Maturity" & label == "slope" ~ spec$maturity_slope,
      module_name == "Selectivity" & label == "inflection_point" ~ spec$selectivity_a50,
      module_name == "Selectivity" & label == "slope" ~ spec$selectivity_slope,
      label == "log_q" ~ log(spec$q),
      label == "log_Fmort" & fleet == "fleet1" ~ log(spec$f[timing]),
      label == "log_Fmort" & fleet == "survey1" ~ log(spec$survey_f),
      .default = value
    ))
    # optimize=FALSE evaluates values irrespective of their estimation metadata.
    fit <- parameters |>
      initialize_fims(data = frame) |>
      fit_fims(optimize = FALSE)
    report <- get_report(fit)
    fleet_order <- unique(na.omit(parameters$fleet))
    fleet_number <- match("fleet1", fleet_order)
    if (is.na(fleet_number)) stop("template has no fleet1")
    fields <- c(
      "numbers_at_age", "unfished_numbers_at_age", "spawning_biomass",
      "unfished_spawning_biomass", "proportion_mature_at_age"
    )
    reference <- lapply(report[fields], `[[`, 1L)
    # EWAA report omits direct weights: evaluate the C++ growth module itself.
    FIMS::clear()
    # Legacy EWAA's Rcpp evaluate() permits one evaluation per object.
    reference$weight_at_age <- vapply(spec$ages, function(age) {
      growth <- methods::new(FIMS::EWAAGrowth)
      growth$n_years$set(n_years)
      growth$ages[] <- spec$ages
      growth$weights[] <- rep(spec$weight, n_years + 1L)
      growth$evaluate(age)
    }, numeric(1))
    fleet_fields <- c(
      "catch_numbers_at_age", "catch_weight_at_age",
      "catch_weight", "index_weight"
    )
    reference <- c(reference, lapply(report[fleet_fields], `[[`, fleet_number))
    reference$mortality_Z <- report$mortality_Z[[1]]
    reference$recruitment <- report$numbers_at_age[[1]][
      seq(1L, length(report$numbers_at_age[[1]]), by = length(ages))
    ]
    list(spec = spec, input_data = input, parameters = parameters, expected = reference)
  })
  dll <- getLoadedDLLs()[["FIMS"]][["path"]]
  package_path <- find.package("FIMS")
  fingerprint_paths <- c(
    dll, file.path(package_path, "R", "FIMS.rdb"),
    file.path(package_path, "DESCRIPTION")
  )
  list(schema_version = 1L, provenance = list(
    generated_utc = format(Sys.time(), tz = "UTC", usetz = TRUE),
    package_version = as.character(packageVersion("FIMS")),
    package_path = package_path, built = packageDescription("FIMS")$Built,
    installed_md5 = tools::md5sum(fingerprint_paths),
    r_version = R.version.string,
    source_relationship = "Installed backend; version alone does not establish checkout equivalence."
  ), cases = results)
}
fixture <- generate_reference()
summary <- do.call(rbind, lapply(names(fixture$cases), function(name) {
  case <- fixture$cases[[name]]
  cbind(case = name, fims_parity_comparison(fims_parity_predict(case$spec), case$expected))
}))
print(summary, row.names = FALSE)
if (!all(summary$pass)) stop("FIMS comparison failed; reference was not overwritten")
saveRDS(fixture, "inst/rtmb/fixtures/fims-reference.rds", version = 3)
write.csv(summary, "inst/rtmb/fixtures/fims-comparison.csv", row.names = FALSE)
# Readable provenance supplements the exact saved inputs and reference outputs.
dput(fixture$provenance, file = "inst/rtmb/fixtures/fims-provenance.R")
