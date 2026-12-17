# Run in a fresh R process with the installed merged FIMS and isolated
# dependencies on R_LIBS. This script never sources checkout R files.
library(FIMS)
schema <- system.file("model-specification/schema/model-spec-v0.1.schema.json", package = "FIMS", mustWork = TRUE)
model <- system.file("model-specification/examples/reference-catch-at-age-iid.json", package = "FIMS", mustWork = TRUE)
request <- jsonlite::fromJSON(system.file("inference/targets/reference-catch-at-age-marginal-likelihood.json", package = "FIMS", mustWork = TRUE), simplifyVector = FALSE)
plan <- compile_inference_target(compile_scientific_model(read_model_specification(model, schema), schema), request, schema)
lowered <- FIMS:::.fims_lower_grant_schedule(plan, schema)
input <- FIMS:::.fims_initialize_grant_native(FIMS:::.fims_grant_native_inputs(lowered))
fit <- fit_fims(input, get_sd = TRUE, number_of_loops = 1,
  control = list(iter.max = 300, eval.max = 500, rel.tol = 1e-14, x.tol = 1e-12, sing.tol = 1e-20))
reference <- fit_rtmb_model(plan, schema = schema)
opt <- get_opt(fit)
trace <- input$scientific_provenance$native_coordinates
slots <- vapply(trace, function(x) which(names(opt$par) == x$rtmb_name), integer(1))
stopifnot(methods::is(fit, "FIMSFit"), opt$convergence == 0,
  max(abs(opt$par[slots] - reference$working_estimates)) < 1e-6,
  abs(opt$objective - reference$objective) < 1e-7,
  !"FIMS" %in% names(getLoadedDLLs()),
  identical(get_input(fit)$scientific_provenance$manifest$backend_revision,
    "e83663a4448e7baac252a806592de9fd415c8040"))
cat("Installed specification, scientific graph, reference fit and native FIMSFit agree.\n")
cat("No production FIMS C++ DLL loaded.\n")
