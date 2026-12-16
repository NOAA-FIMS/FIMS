# Rscript inst/rtmb/generate-ss-hybrid-fixture.R /path/to/ss3_osx_arm64
# Uses the original stored Simple biology inputs (F method 3, four hybrid steps).
source("inst/rtmb/generate-ss-trajectory-fixture.R")
source("inst/rtmb/catch-solver.R")
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L) stop("Supply the pinned SS executable")
fixture <- generate_ss_reference(args[1],
  modifications = "Pinned Simple inputs with only Exp_Decay -999 changed to -998; original hybrid F method 3, F_iter 4",
  extract = extract_ss_trajectory
)
prediction <- ss_trajectory_predict(fixture$spec, fixture$extension$spec)
# A shortfall is a diagnostic computed from rounded reported catch, not an
# independently printed SS quantity. Compare the actual catches and F instead.
comparison <- ss_parity_comparison(
  prediction[names(fixture$extension$expected)],
  fixture$extension$expected
)
print(comparison, row.names = FALSE)
if (!all(comparison$pass)) stop("Hybrid comparison failed; reference was not overwritten")
exact_spec <- fixture$extension$spec
exact_spec$catch_solver <- "bounded_root"
exact <- ss_trajectory_predict(fixture$spec, exact_spec)
fixture$extension$exact_solver_diagnostic <- list(
  annual_f = exact$annual_f, predicted_catch = exact$catch_weight,
  shortfall = exact$catch_shortfall
)
fixture$provenance$hybrid_source <- "https://github.com/nmfs-ost/ss3-source-code/blob/25bab02/SS_popdyn.tpl"
fixture$provenance$alk_source <- "https://github.com/nmfs-ost/ss3-source-code/blob/25bab02/SS_ALK.tpl"
fixture$provenance$normal_cdf_source <- "https://github.com/admb-project/admb/blob/admb-13.2/src/linad99/vcumdist.cpp"
saveRDS(fixture, "inst/rtmb/fixtures/ss-hybrid-reference.rds", version = 3)
write.csv(comparison, "inst/rtmb/fixtures/ss-hybrid-comparison.csv", row.names = FALSE)
dput(fixture$provenance, file = "inst/rtmb/fixtures/ss-hybrid-provenance.R")
annual <- data.frame(
  year = fixture$extension$spec$years,
  target_catch = fixture$extension$spec$target_catch,
  ss_f = fixture$extension$expected$annual_f, rtmb_hybrid_f = prediction$annual_f,
  exact_root_f = exact$annual_f,
  ss_catch = fixture$extension$expected$catch_weight,
  rtmb_hybrid_catch = prediction$catch_weight, exact_root_catch = exact$catch_weight,
  hybrid_shortfall = prediction$catch_shortfall, exact_root_shortfall = exact$catch_shortfall
)
write.csv(annual, "inst/rtmb/fixtures/ss-hybrid-years.csv", row.names = FALSE)
