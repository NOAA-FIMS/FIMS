# FIMS architecture, design rules and decisions

This folder describes how FIMS is built and changed:

- This file covers the architecture and the rules.
- [inputs.md](inputs.md) gives the rules for the data and the parameter table.
- [decisions.md](decisions.md) lists the decisions made and the open ones.
- [architecture.R](architecture.R) draws [fims-architecture.pdf](fims-architecture.pdf).

A PR that changes what these files describe updates them in the same PR.

## Terms

- **RTMB** is an R package that records the model's arithmetic once, as a **tape**, then replays it to get exact derivatives for fitting. This is **automatic differentiation (AD)**. An **AD value** is a number on the tape, such as an estimated parameter or anything computed from one.
- A **core** is the code that turns parameters into predictions. FIMS has 1, the schedule core, which runs events at set times in the year.
- An **axis** is 1 way to split the fish, such as sex or area. A **level** is a value on an axis, such as female, and a **category** has 1 level per axis, such as females in area 1.
- A **module type** is 1 part of the model, such as Selectivity, and a **form** is 1 shape of it, such as Logistic. Each label has **rules**: whether it is read by age, such as `sel_at_age`, or is 1 value for every year, such as `R0`, whether each row covers 1 category, and the scale it is estimated on with the bounds of its natural value, such as `M` on the log scale, above 0. A form's labels have their rules in its `fims_form()` entry. A module type's **declaration** lists its owner (each fleet or the population), whether it is required, and the rules of its own labels, such as `discard_mortality`. These rules also give the mean of a process on the label, such as the stock-recruit curve for `log_r`.
- A **lookup table** is a named list, fixed in the package source, that the code reads entries from by name.
- A **density** is a probability function that scores data, a prior or a process. A **process** lets 1 parameter vary around a mean, such as by year.
- A **PR** (pull request) is a proposed change to the code, reviewed before it merges. A branch's **head** is its latest commit.

## Architecture

Page 1 of the figure draws the schedule core: the user's code, the build, 1 evaluation on the tape with the fitting loop around it, and the report. Each layer in the table below has 1 box, with its name and main files. Bands 2 and 4 each hold 1 layer, so the band is its box.

Page 2 shows what adding a form, a density, a data type or a module type touches, layer by layer, from `vignettes/adding-new-module.Rmd`, with a recent example of each.

Page 3 follows 1 parameter row, the female slope of a fleet's selectivity in a 2-sex model, from the parameter table through the build and the tape to `get_estimates()`. Tables 1, 2 and 6 are copied from the model's output, and tables 3 to 5 show what the code computes.

Page 4 shows the parts of a model in the order they run: the data, the parameters, the events of 1 year of the schedule core with what each computes, the objective function, and what follows `fit_fims()`.

Each layer owns 1 job and leaves the others' jobs alone. "Checked by" names what stops a change that breaks the "Must not" column. "Review" means nothing checks it automatically.

Each backend file in `R/` starts with a prefix for its layer: `setup`, `build` (the build and parameter assembly), `module`, `core`, `data_type`, `density` or `output`. There are 2 exceptions. `R/core_forms.R` is in the module layer, and its `core` makes it load before the `R/module_<type>.R` files whose tables of forms call `fims_form()` as the package loads. `R/module_sets.R` is in the build and parameter assembly. The files from C++ FIMS, such as `R/fimsframe.R`, the helpers `R/utils.R` and `R/clear.R`, and the test files keep their names.

| Layer | Main files and functions | Owns | Must not | Checked by |
|---|---|---|---|---|
| Data | `R/fimsframe.R` (`FIMSFrame()`) | Reading and checking data rows, and the model ages, years and population length bins, from the data or from `ages`, `years` and `length_bins` in `FIMSFrame()`. | Read parameters or run model code. | `FIMSFrame()` takes data only. |
| Parameter table | `R/setup_default_parameters.R`, `R/setup_processes.R` (`add_process()`, `add_priors()`), `R/setup_partition.R` (`add_partition()`, `add_recruitment_split()`), `R/setup_transitions.R` (`add_transition()`), `R/setup_shared_modules.R` (`add_shared_module()`) | Every value, its estimation type (constant, fixed effect, random effect or derived) and its axis columns. | Compute what the model computes. | Review |
| Build | `R/build_initialize_fims.R`, `read_shared_modules()` and `share_modules()` in `R/setup_shared_modules.R`, `transition_flows()` in `R/setup_transitions.R`, `R/build_schedule.R` (`get_schedule()`), `R/density_terms.R`, `parameter_sets()` in `R/module_sets.R`, `initialize_parameters()`, `check_unique_rows()` and `fill_process_means()` in `R/build_parameters.R` | Input checks, matching rows to categories, the schedule of events, finding each density's inputs by name and the positions it reads, and starting `NA` values at their process means. Runs once, in plain R. | Run on the tape. | Review |
| Parameter assembly | `R/build_parameters.R` (`group_parameters()`, `assemble_split_parameters()`, `derive_parameters()`, `natural_parameters()`), `R/module_sets.R` (`module_sets()`, `set_value()`), `share_module_parameters()` in `R/setup_shared_modules.R` | Turning the vector of estimated values into each module's parameters on the natural scale, in each evaluation on the tape. | Check inputs, or use a function that is unsafe on AD values. | Unsafe functions: lint test (`tests/testthat/test-lint-model-code.R`). Input checks: review. |
| Cores | `R/core_model.R` (`fims_model()`, `model_functions`), `R/core_schedule_step_year.R` (`schedule_model()`), `R/core_compositions.R` | Dynamics and expected values. RTMB tapes `fims_model()`, and `model_functions` picks the function of the model type. | Add likelihood terms, check inputs, or branch on a parameter value. | Branching: RTMB stops a comparison of AD values. Unsafe functions: lint test. The rest: review. |
| Schedule core | `R/core_schedule_events.R` (`event_functions`), `R/core_schedule_step_year.R` (`step_year()`, `apply_mortality_and_catch()`) | Events at fractions of the year, run in order. Between events, numbers decline by exp(-Z dt), where dt is the time between events, and fleets take Baranov catch. Rates change at each edge of a fishing window, and a pulse takes its fleets' catch at 1 time. Each population's numbers are 1 \[category, age\] matrix. With states of numbers at age, an event at the year boundary replaces the numbers above the youngest age with the states. | Name an axis or level. | Lint test ("the model code names no axis or level") |
| Module types and forms | `R/module_registry.R` (`module_declarations()`, `parameter_rules()`), `R/core_forms.R` (`fims_form()`), 1 file per module type, such as `R/module_selectivity.R` | Each file holds its table of forms and its declaration. A form is a function of its inputs, such as age, and its parameters, with no default values, plus its default rows and the rules of each label. | Read the population state or another module. | `tests/testthat/test-call_module.R` runs each form alone and checks that no module function changes anything outside itself. |
| Data types | `R/data_types.R` (`observation_types()`), 1 `R/data_type_<type>.R` file per type | How each type is read, its layout, whether it is a composition or gets residuals, and optionally its own expected values. Catch and composition rows with a `disposition` have their own entries, such as `catch_retained` or `age_comp_discarded`, in the file of their type, and so do shares of the catch, such as `catch_discarded_proportion`. | Score its own likelihood. | Review |
| Densities | `R/density_functions.R` (`fims_density()`, `density_functions`), `R/density_terms.R`, `model_likelihood()` in `R/core_model.R` | Turning observed and expected values into a log density, and simulation draws. | Know which model made the expected values. | Review |
| Report and output | `R/output_report.R` (`report_model()`), `R/output_estimates.R`, `R/fimsfit.R` (`fit_fims()`) | Reported values and standard errors from the tape, the report rerun in plain R after the fit, the `get_estimates()` table, and the R session that made each fit (`get_session_info()`). | Differ from the tape. | `check_tape_matches_report()`: `fit_fims()` stops if they differ. |

### Build checks

The checks of the build, in the 4 kinds the figure names, stop the build with a message. The warnings listed after them do not.

- **Structure:** estimation types the model knows (`check_estimation_types()`), the axis columns of the parameters and the data (`check_parameter_axes()`, `check_data_axes()`), a form on each row of a module type with a table of forms (`check_form_names()`), rows for each required module type of each fleet and the population (`check_module_rows()`), a fleet that reads another fleet's module with no rows of its own and from a fleet that has them (`check_shared_modules()`), 1 row per value (`check_unique_rows()`), no density that reads a module's parameter as its mean or own parameter (`check_density_parameters()`), no 2 data sets with the same expected values (`check_shared_expected_rows()`), and each part of the catch, and each share of it, compared with its own expected values (`check_catch_link()`, and `check_composition_link()` for compositions).
- **Rows:** values by year and age that match the model years and ages (`check_parameter_years()`, `check_parameter_ages()`, `check_values_not_by_age()`, `check_fleet_parameter_sizes()`, `check_parameters_not_by_year()`), F that follows the catch rows (`check_fishing_rows()`, `check_fishing_columns()`), constant rows of a prior (`check_prior_rows()`), 1 prior per parameter (`check_one_prior()`), a prior mean on the natural scale inside the bounds of its value (`check_prior_mean()`), a `dbeta` prior mean above 0 and below 1 (`check_prior_values()`), the rows of a multivariate normal prior and 1 value of each of its targets per category, with values that nest (`multivariate_prior_densities()`, `multivariate_prior_density()`, `multivariate_prior_draws()`), a penalty on a quantity the model makes, in model years and ages, with no fleet or axis level (`quantity_prior_density()`), derived rows that stay derived (`check_derived_rows()`), a process or prior for each random effect (`check_random_effect_densities()`), at least 1 estimated value in each process (`check_estimated_process()`), 1 estimated value per year and age in an AR1 process across ages (`check_age_year_grid()`), an event for every input and every data set (`check_schedule()`), a value for each parameter of a data density other than the sd of dnorm and dlnorm, such as the precision of `dbeta`, and no `Data` row for a parameter a fit never changes, such as a multinomial offset (`data_density_specs()`).
- **Values:** parameter values that are numbers, and no `options(fims.core)` other than `"schedule"` (`initialize_fims()`), old labels such as `log_M` (`check_renamed_labels()`), natural values inside the bounds of their rules (`check_natural_values()`), recruitment shares that are constant, from 0 to 1 and sum to 1 (`check_recruitment_shares()`), constant schedule inputs with `NA` on every axis, a `spawning_fraction` from 0 up to 1 and a whole `recruitment_lag` (`read_schedule_inputs()`), 1 fraction per survey data set from 0 up to 1 (`new_component()` in `R/data_types.R`), 1 value of each multinomial offset per data set (`multinomial_values()`), a constant `steep_max` above 0.2 (`check_steep_max()`), a recruitment process that agrees with its parameters (`check_recruitment_process()`), and retained and discarded catch that agree with the catch, and data that imply discards, and shares, only for fleets with Retention rows (`check_discard_data()`, and `check_discard_compositions()` for compositions).
- **Module rules:** no Fleet `q` rows (`check_fleet_log_q_rows()`), no Population `M` or `init_naa` rows (`check_population_module_rows()`), survival deviations with an iid or AR1 process by age and year, no `expected_mean` row and no axis level (`check_survival_deviation_rows()`), states of numbers at age with `log_r`, no survival deviations, an iid or AR1 process by age and year and no `expected_mean` row (`check_log_numbers_at_age_rows()`), the rows Equilibrium initial numbers read (`check_initial_numbers_rows()`), 1 Maturity form (`check_maturity_rows()`), Retention rows with 1 form per fleet and a constant `discard_mortality` from 0 to 1 (`check_retention_rows()`), and for a q form that reads the index, no rows or survey data by axis level (`check_catchability_rows()`, `check_index_catchability_components()`).

These warn and do not stop the build:

- A data column FIMS does not read, which is ignored (`check_data_axes()`).
- A fleet whose F is finer than its catch (`check_f_finer_than_catch()`).
- An estimated `Fmort` in a year with a catch of 0, with retained and discarded catch both 0, or with only a retained or discarded catch of 0 (`check_initialize_inputs()`).
- An estimated fixed effect in a year after the last year with data, such as `Fmort` in a year added to project, that no process, prior or shared `map_group` informs (`check_values_after_data()`).
- Catch, retained catch and discarded catch all above 0 for 1 fleet with Retention rows in 1 year, or a share in place of a part, at overlapping axis levels, which may count the catch twice (`check_discard_data()`). Compositions of all 3 parts of 1 type in 1 year, at overlapping axis levels, warn the same way (`check_discard_compositions()`).
- A process that leaves out constant values while its mean, sd or rho is estimated (`check_estimated_process()`).
- A process with 1 estimated value, or an estimated mean for each estimated value, as in `log(q) ~ sex + (1 | sex)`, that estimates its sd or rho with no prior on them. The values then give little or no information about the sd or rho (`check_estimated_process()`, which points to `sanity_fims()`).
- An estimated correlation with no prior, between parameters whose yearly deviations are fixed effects (`correlated_processes()`).
- An estimated Retention parameter that no data inform (`check_retention_rows()`).
- A multinomial observed offset above 0 that differs from the expected offset (`multinomial_values()`).
- Population length bins, which the model does not read (`initialize_model_data()`).
- Population weight-at-age or `age_to_length_conversion` rows, which are not used when growth models length (`initialize_model_data()`).
- Weight-at-age rows only under a fleet name with fixed `age_to_length_conversion` rows, as in data written for EWAA, when growth defaults to `VonBertalanffySchnute` (`setup_default_parameters()`).
- Length rows outside a fleet's length bins, which are ignored (`warn_length_rows_outside_bins()`).
- Both `log_devs` and `log_r` rows in Recruitment. The model uses `log_devs` (`recruitment_process_type()`).

## Design rules

1. **Every fixed dimension and input is a user input.** It comes from data rows, constant parameter rows such as `steep_max` for steepness, or `add_*()` arguments, never from a constant in model code. A hidden value would fit a different model for the next stock without warning. An exception is a multinomial offset that a `dmultinom` formula leaves out, which is 1e-5 (`decisions.md`).
2. **The parameter table and the data are the model.** Each `add_*()` function writes rows, so a saved table and the data rebuild the model. A default chosen from the data, such as Empirical maturity when `maturity_at_age` rows exist, is printed by `setup_default_parameters()`.
3. **Each extension point is 1 entry.** A form is 1 `fims_form()` entry, a density 1 `fims_density()` entry, a data type 1 file and 1 line in `observation_types()`, and a module type 1 file with its declaration.
4. **Judge each change by what it costs to add** a form, a module type, or a data type such as close-kin mark-recapture or tagging data. A form is 1 entry, a data type 6 or 7 files by the steps in `vignettes/adding-new-module.Rmd`, and a module type 6 to 11 files. The target for a module type is its own file and a test file.
5. **Each form and module type states its own rules:** a form in its `fims_form()` entry, and a module type in its declaration for its own labels. The build reads each row's rules by module type, form and label (`parameter_rules()`), so a new form or module type needs no edit to the checks.
6. **Readability comes first.** Plain functions and explicit lists, read top to bottom. A reader starting at `get_schedule()` or `schedule_model()` finds the M, F and recruitment equations in a few files. The test for this is open (O6 in [decisions.md](decisions.md)).
7. **C++ FIMS guides style, not design.** Follow FIMS code style and names: tidyverse R, roxygen, the test templates and the names users know. A design choice is judged by readability (rule 6) and by what adding a form or module costs (rule 4), not by how C++ FIMS does it.
8. **Check inputs once, before the model is taped.** `FIMSFrame()`, the `add_*()` functions and `initialize_fims()` check inputs in plain R. The taped model never branches on a parameter value.
9. **Derivatives are part of correctness.** Estimated values stay on the tape, and a numerically stable form is never swapped for an algebraically equal one.
10. **Model code names no axis or level.** Sex, area and their levels come from the user's `add_partition()`.
11. **Functions get their inputs as arguments.** Nothing is kept in the R session between calls, and a misspelled name stops with an error.
12. **Leave files identical to C++ FIMS alone.** They are not tidied, so fixes made in C++ FIMS merge into them with few conflicts. The rule ends when v1.0 is released and the RTMB backend replaces C++ FIMS.
13. **Documents describe the code as it is.** Vignettes, help pages and comments say what the code does and why, with no plan stages or bug history.

## Coding rules

- **R only, on RTMB.** The package has no C++ code. DESCRIPTION depends on R (>= 4.6.0) and imports RTMB (>= 3.0), the versions the automated checks use. TMB is installed with RTMB, and no FIMS function calls it, so it is in Suggests, for the tests.
- **AD values stay on the tape.** Functions that turn an AD value into a plain number, such as `ifelse()` and `which.max()`, are used on data only. The lint test (`tests/testthat/test-lint-model-code.R`) says which functions it watches and why, and lists each use in every file that runs on the tape.
- **Guards while taping.** `fit_fims()` stops with an error if R warns that an AD value became a plain number. A function that fills a vector with AD values first sets `"[<-" <- RTMB::ADoverload("[<-")`, as `step_year()` does.
- **The tape is checked against plain R.** After a fit, `check_tape_matches_report()` compares the taped objective and `sdreport()` values with the report rerun in plain R. Tests repeat this for each module type at values away from the start, and record a fresh tape there.
- **Stable forms.** No `if()` on an AD value. `max()`, `min()`, `abs()`, `floor()` and `order()` give the right value and derivative on the tape, so they may be used and the lint test does not watch them. The derivative of `max(a, b)` jumps where `a` equals `b`, and that of `abs(x)` jumps at 0. Where an estimated value can reach that point in a fit, such as the 1e-8 floor on a length or an sd, model code uses the smooth `ad_max()`, which is built on the smooth `ad_fabs()`. Densities use RTMB's own functions, such as `RTMB::dnorm()`, and the multinomial is written with `lgamma()`.
- **Tidyverse style.** Code uses `|>` and `[[ ]]` for fields, with no `%>%`. Most `$` uses are in R code kept from C++ FIMS or are dplyr's `.data$` and `.env$`. Names are descriptive, with symbols only in equations.
- **Errors teach.** Most `cli::cli_abort()` calls give an "x" line with the problem and an "i" line with what to do or where to look.
- **Tests use known values.** New test files come from `FIMS:::use_testthat_template()`. Tests check values a reader can verify, such as 0.5 at the inflection point.
- **Tests cover every entry.** `test-call_module.R` and `test-fims_density.R` loop over the tables of forms, growth forms, recruitment processes and densities, so a new entry is tested. The C++ reference test matches saved C++ FIMS results to 1e-10 for each C++ form and likelihood family, at the starting values and at 1 perturbed point. It matches the fitted objective to 1e-8. The von Bertalanffy model is the exception. Its weight at age is the mean weight over length at age by quadrature, where C++ FIMS averages over 1 mm bins, so its objective, likelihood components and reports are matched to 1e-5 and its gradient to 1e-4. C++ FIMS also floors the far-tail bins of its age-to-length key differently, so the reports built from the key are compared relative to their largest value.
- **Identity checks for refactors.** A refactor, a change that rewrites code without changing what it computes, gives the same objective, gradient and report as the commit before it, over the models of `core_configurations()`. The scripts in `tools/identity/` save these values for 2 source trees and compare them.
- **No new dependencies without the team's agreement.**

## How changes are made

These are the rules for PRs into the `dev-rtmb-backend` branch.

- **Small PRs.** A PR does 1 thing and aims for under 300 changed lines. Larger work goes up as a stack, each PR on the one below.
- **Git history.** Branches update by rebase, never with merge commits, and PRs into `dev-rtmb-backend` merge by fast-forward. Commit titles follow Conventional Commits, such as `feat(retention): add the Retention module type`, with `!` for a breaking change. A commit message says what the code does, not the old bug.
- **Full suite at the exact head.** Tests and identity checks come in the same PR as the change. A PR merges after the full test suite passes on its last commit, under R 4.6 and RTMB 3.0, the versions the automated checks use. R CMD check, which also builds the vignettes, is watched after the merge.
- **This folder on every new head.** After each push, rebase or merge, re-run `inst/architecture/architecture.R` and check each box against the code. If no box changes, the PR says so.
- **PR text for FIMS users.** PRs use the FIMS template's 3 headings and a scoped title, written for a fisheries scientist who fits models. Each new feature shows a short R example run on the branch, and a breaking change shows the user's code before and after. Reviewer evidence goes in a collapsed block.
- **Interface changes go to the team.** A change to what users type or see needs team agreement.
- **Problems found in C++ FIMS** are logged for their own PRs, not fixed in passing.
