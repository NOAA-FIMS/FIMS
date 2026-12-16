# Run from the repository root:
# Rscript inst/rtmb/development-plan/probe-grant-backend.R [output.csv]
# This is a numeric semantic probe of pinned source, not a Grant package test.
# It reads git objects and evaluates only whitelisted function definitions.
# No branch, index, package installation or Grant source file is changed.
probe_grant_backend <- function() {
  grant_commit <- "dea5216f25ff8c4650df4bd2e5b38e3e5d797e61"
  grant <- new.env(parent = baseenv())
  selected <- list(
    "R/fims_math.R" = c("inv_logit", "logistic", "ad_fabs", "ad_max"),
    "R/growth.R" = c("von_bertalanffy_length_at_age", "growth_fraction", "weight_at_length"),
    "R/recruitment.R" = c("beverton_holt_recruitment", "log_devs_recruitment_process", "numbers_per_recruit"),
    "R/age_to_length_conversion.R" = "length_distribution",
    "R/distributions.R" = c("check_density_lengths", "lognormal_lpdf")
  )
  for (file in names(selected)) {
    source <- system2("git", c("show", paste0(grant_commit, ":", file)), stdout = TRUE)
    if (!is.null(attr(source, "status"))) stop("Fetch origin/dev-rtmb-backend before running this probe")
    found <- character()
    for (expression in parse(text = source)) {
      if (is.call(expression) && identical(expression[[1]], as.name("<-")) &&
          is.symbol(expression[[2]]) && as.character(expression[[2]]) %in% selected[[file]]) {
        stopifnot(is.call(expression[[3]]), identical(expression[[3]][[1]], as.name("function")))
        eval(expression, grant)
        found <- c(found, as.character(expression[[2]]))
      }
    }
    stopifnot(setequal(found, selected[[file]]))
  }
  ours <- new.env(parent = baseenv())
  sys.source("R/scientific_biology.R", ours)
  spec <- jsonlite::fromJSON("inst/model-specification/examples/reference-vb-biology.json")
  biology <- ours$.fims_biology_products(spec)
  ages <- spec$dimensions$ages
  m <- rep(.2, length(ages));r0 <- 1000;h <- .75;b0 <- 6000;s <- .4*b0;sigma <- .45
  result <- list()
  add <- function(metric, ours, theirs, interpretation) {
    result[[length(result)+1L]] <<- data.frame(metric=metric, ours=ours, grant=theirs,
      interpretation=interpretation, stringsAsFactors=FALSE)
  }
  ours_bh <- 4*h*r0*s/(b0*(1-h)+(5*h-1)*s)
  grant_bh <- grant$beverton_holt_recruitment(s,b0/r0,log(r0),log((h-.2)/(1-h)))
  stopifnot(abs(ours_bh-grant_bh)<1e-10)
  add("BH base curve at 0.4 B0",ours_bh,grant_bh,"Same base curve after explicit steepness-coordinate mapping")
  ours_npr <- exp(-.2*ages);ours_npr[length(ages)] <- ours_npr[length(ages)]/(1-exp(-.2))
  stopifnot(max(abs(ours_npr-grant$numbers_per_recruit(m)))<1e-12)
  add("unfished plus-group NPR max error",0,max(abs(ours_npr-grant$numbers_per_recruit(m))),"Compatible equilibrium primitive")
  # The same VB means at one point: this is not an estimable-coordinate map.
  reference_ages <- range(ages)
  grant_mean <- grant$von_bertalanffy_length_at_age(ages,
    biology$mean_length[1],utils::tail(biology$mean_length,1),.2,reference_ages[1],reference_ages[2])
  stopifnot(max(abs(biology$mean_length-grant_mean))<1e-10)
  add("VB mapped mean length max error",0,max(abs(biology$mean_length-grant_mean)),"Pointwise conversion works; free-parameter constraints and SD model still need compilation")
  grant_probability <- grant$length_distribution(biology$mean_length,biology$sd_length,spec$biology$length_edges)
  probability_error <- max(abs(biology$probability_length-grant_probability))
  stopifnot(probability_error>1e-12)
  add("length probability max difference",0,probability_error,"Grant adds smoothing/renormalization and a smooth SD guard; declare a profile/variant")
  grant_weight <- grant$weight_at_length(biology$length_centers,1e-5,3)
  add("weight-at-length max difference",0,max(abs(biology$weight_at_length-grant_weight)),"Smooth positive-length guard changes the numerical result")
  grant_logistic <- grant$logistic(40,.2,biology$length_centers)
  stopifnot(max(abs(grant_logistic-biology$maturity_at_length))<1e-14)
  add("logistic at common length points max error",0,max(abs(grant_logistic-biology$maturity_at_length)),"Same scalar equation; Grant's Maturity module currently supplies ages")
  joint_error <- max(abs(biology$reproductive_output-biology$mean_weight*biology$mature_fraction))
  stopifnot(joint_error>.01)
  add("joint reproductive product discrepancy",0,joint_error,"E[W*m] cannot be replaced by E[W]*E[m]")
  ours_recruit <- ours_bh*exp(-sigma^2/2)
  grant_recruit <- exp(grant$log_devs_recruitment_process(log(grant_bh),0))
  stopifnot(abs(ours_recruit-grant_recruit)>50)
  add("realized recruits with native u=0",ours_recruit,grant_recruit,"Ours: mean BH + bias correction; Grant: median BH + no correction")
  y <- 123;mu <- 100;sd <- .2
  ours_nll <- -stats::dlnorm(y,log(mu)-sd^2/2,sd,log=TRUE)
  grant_nll <- -grant$lognormal_lpdf(y,log(mu),log(sd))
  add("lognormal NLL with naive log(mu) mapping",ours_nll,grant_nll,"Grant density takes meanlog; arithmetic-mean prediction requires -sd^2/2")
  corrected <- -grant$lognormal_lpdf(y,log(mu)-sd^2/2,log(sd))
  stopifnot(abs(ours_nll-corrected)<1e-12)
  add("lognormal NLL with explicit meanlog correction",ours_nll,corrected,"Existing density primitive can be reused with the correct scientific expected value")
  answer <- do.call(rbind,result)
  arguments <- commandArgs(trailingOnly=TRUE)
  if(length(arguments)>1L) stop("usage: Rscript inst/rtmb/development-plan/probe-grant-backend.R [output.csv]")
  if(length(arguments)) utils::write.csv(answer,arguments[[1]],row.names=FALSE)
  print(answer,row.names=FALSE)
  cat("Pinned Grant source:",grant_commit,"\nNumeric-only probe; full package and AD execution were not tested.\n")
  invisible(answer)
}
probe_grant_backend()
