# Package index

## Data

Example datasets used in demonstrations and other package data.

- [`data_big`](https://NOAA-FIMS.github.io/FIMS/reference/data_big.md) :
  FIMS input data frame
- [`parameters_big`](https://NOAA-FIMS.github.io/FIMS/reference/parameters_big.md)
  : FIMS parameter tibble
- [`estimates_big_optimized`](https://NOAA-FIMS.github.io/FIMS/reference/estimates_big_optimized.md)
  : FIMS estimates for the example data
- [`fit_big_optimized`](https://NOAA-FIMS.github.io/FIMS/reference/fit_big_optimized.md)
  : FIMS fit using the example data
- [`fims_input_types`](https://NOAA-FIMS.github.io/FIMS/reference/fims_input_types.md)
  : Vector of acceptable FIMS input types
- [`fims_distributions`](https://NOAA-FIMS.github.io/FIMS/reference/fims_distributions.md)
  : Distribution parameter lookup table

## Run FIMS

Primary functions used when setting up or running a FIMS model.

- [`FIMSFrame()`](https://NOAA-FIMS.github.io/FIMS/reference/FIMSFrame.md)
  :

  Class constructors for `FIMSFrame` and associated child classes

- [`plot(`*`<FIMSFrame>`*`,`*`<missing>`*`)`](https://NOAA-FIMS.github.io/FIMS/reference/plot.md)
  :

  Plot a `FIMSFrame` object

- [`get_data()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFrame.md)
  [`get_fleets()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFrame.md)
  [`get_n_fleets()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFrame.md)
  [`get_n_years()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFrame.md)
  [`get_start_year()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFrame.md)
  [`get_end_year()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFrame.md)
  [`get_ages()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFrame.md)
  [`get_n_ages()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFrame.md)
  [`get_lengths()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFrame.md)
  [`get_n_lengths()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFrame.md)
  : Get a slot in a FIMSFrame object

- [`model_catch()`](https://NOAA-FIMS.github.io/FIMS/reference/model_.md)
  [`model_index()`](https://NOAA-FIMS.github.io/FIMS/reference/model_.md)
  [`model_age_comp()`](https://NOAA-FIMS.github.io/FIMS/reference/model_.md)
  [`model_length_comp()`](https://NOAA-FIMS.github.io/FIMS/reference/model_.md)
  [`model_weight_at_age()`](https://NOAA-FIMS.github.io/FIMS/reference/model_.md)
  [`model_age_to_length_conversion()`](https://NOAA-FIMS.github.io/FIMS/reference/model_.md)
  : Get a vector of data to be passed to a FIMS module from a FIMSFrame
  object

- [`setup_default_Fleet()`](https://NOAA-FIMS.github.io/FIMS/reference/setup_default_Fleet.md)
  : Set up default fleet parameters

- [`setup_default_Growth()`](https://NOAA-FIMS.github.io/FIMS/reference/setup_default_Growth.md)
  : Set up default growth parameters

- [`setup_default_Maturity()`](https://NOAA-FIMS.github.io/FIMS/reference/setup_default_Maturity.md)
  : Set up default maturity parameters

- [`setup_default_Population()`](https://NOAA-FIMS.github.io/FIMS/reference/setup_default_Population.md)
  : Set up default population parameters

- [`setup_default_Recruitment()`](https://NOAA-FIMS.github.io/FIMS/reference/setup_default_Recruitment.md)
  : Set up default recruitment parameters

- [`setup_default_Selectivity()`](https://NOAA-FIMS.github.io/FIMS/reference/setup_default_Selectivity.md)
  : Set up default selectivity parameters

- [`setup_default_parameters()`](https://NOAA-FIMS.github.io/FIMS/reference/setup_default_parameters.md)
  : Set up default parameters for a FIMS model

- [`initialize_data_distribution()`](https://NOAA-FIMS.github.io/FIMS/reference/initialize_data_distribution.md)
  : Set up a new distribution for a data type

- [`initialize_process_distribution()`](https://NOAA-FIMS.github.io/FIMS/reference/initialize_process_distribution.md)
  [`initialize_process_structure()`](https://NOAA-FIMS.github.io/FIMS/reference/initialize_process_distribution.md)
  : Set up a new distribution for a process

- [`lognormal()`](https://NOAA-FIMS.github.io/FIMS/reference/lognormal.md)
  [`multinomial()`](https://NOAA-FIMS.github.io/FIMS/reference/lognormal.md)
  : Distributions not available in the stats package

- [`initialize_fims()`](https://NOAA-FIMS.github.io/FIMS/reference/initialize_fims.md)
  : Initialize C++ modules via Rcpp for a FIMS model

- [`FIMSFit()`](https://NOAA-FIMS.github.io/FIMS/reference/FIMSFit.md) :

  Class constructors for class `FIMSFit` and associated child classes

- [`fit_fims()`](https://NOAA-FIMS.github.io/FIMS/reference/fit_fims.md)
  : Fit a FIMS model (BETA)

- [`get_input()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_report()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_obj()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_opt()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_max_gradient()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_gradient()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_sdreport()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_convergence()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_number_of_parameters()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_run_time()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_version()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  [`get_model_output()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
  : Get a slot in a FIMSFit object

- [`is.FIMSFit()`](https://NOAA-FIMS.github.io/FIMS/reference/is.FIMSFit.md)
  : Check if an object is of class FIMSFit

- [`sanity_fims()`](https://NOAA-FIMS.github.io/FIMS/reference/sanity_fims.md)
  : Check whether a fitted FIMS model is ready to use

- [`is_fims_verbose()`](https://NOAA-FIMS.github.io/FIMS/reference/is_fims_verbose.md)
  : Should FIMS be verbose?

## Diagnostics

Primary functions used when diagnosing a FIMS model.

- [`calculate_mohns_rho()`](https://NOAA-FIMS.github.io/FIMS/reference/calculate_mohns_rho.md)
  : Calculate Mohn's rho for retrospective analysis
- [`calculate_residuals()`](https://NOAA-FIMS.github.io/FIMS/reference/calculate_residuals.md)
  : Calculate residuals for the data in a FIMS estimates tibble
- [`plot_likelihood()`](https://NOAA-FIMS.github.io/FIMS/reference/plot_likelihood.md)
  : Plot Likelihood Profile
- [`residuals(`*`<FIMSFit>`*`)`](https://NOAA-FIMS.github.io/FIMS/reference/residuals.FIMSFit.md)
  : Residuals of a fitted FIMS model
- [`run_fims_likelihood()`](https://NOAA-FIMS.github.io/FIMS/reference/run_fims_likelihood.md)
  : Run Likelihood Profile
- [`run_fims_retrospective()`](https://NOAA-FIMS.github.io/FIMS/reference/run_fims_retrospective.md)
  : Run Retrospective Analysis
- [`run_modified_data_fims()`](https://NOAA-FIMS.github.io/FIMS/reference/run_modified_data_fims.md)
  : Modify data for a FIMS Model
- [`run_modified_pars_fims()`](https://NOAA-FIMS.github.io/FIMS/reference/run_modified_pars_fims.md)
  : Modify Parameters of a FIMS Model

## Package development

Primary functions used when developing FIMS package.

- [`remove_test_data()`](https://NOAA-FIMS.github.io/FIMS/reference/remove_test_data.md)
  : Remove test data
- [`run_gtest()`](https://NOAA-FIMS.github.io/FIMS/reference/run_gtest.md)
  : Run the google test suite
- [`run_r_integration_tests()`](https://NOAA-FIMS.github.io/FIMS/reference/run_r_integration_tests.md)
  : Run R integration tests
- [`run_r_unit_tests()`](https://NOAA-FIMS.github.io/FIMS/reference/run_r_unit_tests.md)
  : Run R unit tests
- [`setup_and_run_gtest()`](https://NOAA-FIMS.github.io/FIMS/reference/setup_and_run_gtest.md)
  : Setup and run the google test suite
- [`setup_gtest()`](https://NOAA-FIMS.github.io/FIMS/reference/setup_gtest.md)
  : Set up your local environment to run the google tests locally
- [`use_google_benchmark_template()`](https://NOAA-FIMS.github.io/FIMS/reference/use_google_benchmark_template.md)
  : Create tests/google_benchmark/benchmark\_\*.cpp and register it in
  CMakeLists.txt
- [`use_gtest_template()`](https://NOAA-FIMS.github.io/FIMS/reference/use_gtest_template.md)
  : Create tests/gtest/test\_\*.cpp test file and register it in
  CMakeLists.txt
- [`use_testthat_template()`](https://NOAA-FIMS.github.io/FIMS/reference/use_testthat_template.md)
  : Create tests/testthat/test-\*.R test file
- [`reshape_json_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/reshape_json_estimates.md)
  : Reshape JSON estimates
- [`reshape_tmb_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/reshape_tmb_estimates.md)
  : Reshape TMB estimates

## Exported C++ functions and classes

Links to the relevant doxygen documentation for the C++ code.

- [`Cpp_classes`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`AgeComp`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`AgeSpecificSelectivity`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`BevertonHoltRecruitment`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`CatchAtAge`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`DlnormDistribution`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`DmultinomDistribution`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`DnormDistribution`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`DoubleLogisticSelectivity`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`EWAAGrowth`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`VonBertalanffySchnuteGrowth`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`Fleet`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`Index`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`Catch`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`LengthComp`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`LogDevsRecruitmentProcess`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`LogRRecruitmentProcess`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`LogisticMaturity`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`LogisticSelectivity`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`Variable`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`VariableVector`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`Population`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`RealVector`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`SharedInt`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`SharedReal`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  [`SharedString`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_classes.md)
  : C++ Classes Exported via Rcpp
- [`Cpp_functions`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`clear`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`get_fixed`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`get_log`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`get_log_errors`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`get_log_warnings`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`get_parameter_names`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`get_random`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`get_random_names`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`inv_logit`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`log_error`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`log_info`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`log_warning`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`logit`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`set_fixed`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`set_log_throw_on_error`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`set_random`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  [`CreateTMBModel`](https://NOAA-FIMS.github.io/FIMS/reference/Cpp_functions.md)
  : C++ Functions Exported via Rcpp

## Model Tidying and Fit Evaluation

Functions used to extract, tidy, and evaluate model fit results.

- [`augment(`*`<FIMSFit>`*`)`](https://NOAA-FIMS.github.io/FIMS/reference/augment.FIMSFit.md)
  : Augment a FIMSFit object for use with yardstick
- [`get_fit_metrics()`](https://NOAA-FIMS.github.io/FIMS/reference/get_fit_metrics.md)
  : Compute yardstick metrics for a fitted FIMS model
- [`get_fit_stream()`](https://NOAA-FIMS.github.io/FIMS/reference/get_fit_stream.md)
  : Extract a single data stream from a FIMSFit augmented tibble
- [`glance(`*`<FIMSFit>`*`)`](https://NOAA-FIMS.github.io/FIMS/reference/glance.FIMSFit.md)
  : Glance at a FIMSFit object - one-row model summary
- [`tidy(`*`<FIMSFit>`*`)`](https://NOAA-FIMS.github.io/FIMS/reference/tidy.FIMSFit.md)
  : Tidy a FIMSFit object into a parameter-level tibble
