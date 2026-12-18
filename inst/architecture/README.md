# FIMS architecture, design rules and decisions

This folder describes how FIMS is built and changed:

- This file covers the architecture and the rules.
- [inputs.md](inputs.md) gives the rules for the data and the parameter table.
- [decisions.md](decisions.md) lists the decisions made and the open ones.
- [architecture.R](architecture.R) draws [fims-architecture.pdf](fims-architecture.pdf).

A PR that changes what these files describe updates them in the same PR. Places where the code breaks a rule are listed under "Not yet true". Labels in brackets, such as \[Eric P4\], name the document a rule came from, listed under "Sources".

## Terms

- **RTMB** is an R package that records the model's arithmetic once, as a **tape**, then replays it to get exact derivatives for fitting. This is **automatic differentiation (AD)**. An **AD value** is a number on the tape, such as an estimated parameter or anything computed from one.
- A **core** is the code that turns parameters into predictions. FIMS has 2: the catch-at-age model (the default) and the schedule core, which runs events at set times in the year.
- An **axis** is 1 way to split the fish, such as sex or area. A **level** is a value on an axis, such as female, and a **category** has 1 level per axis, such as females in area 1.
- A **module type** is 1 part of the model, such as Selectivity, and a **form** is 1 shape of it, such as Logistic. A module type's **declaration** lists its owner (each fleet or the population), whether it is required, and which parameter labels, such as slope, may vary by year or age.
- A **lookup table** is a named list, fixed in the package source, that the code reads entries from by name.
- A **density** is a probability function that scores data, a prior or a process. A **process** lets 1 parameter vary around a mean, such as by year.
- A **PR** (pull request) is a proposed change to the code, reviewed before it merges. A branch's **head** is its latest commit.

## Architecture

Page 1 of the figure draws the schedule core: the user's code, the build, 1 evaluation on the tape with the fitting loop around it, and the report. Each layer in the table below has 1 box, with its name and main files. Bands 2 and 4 each hold 1 layer, so the band is its box. The figure does not draw the catch-at-age core, the default.

Page 2 shows what adding a form, a density, a data type or a module type touches, layer by layer, from `vignettes/adding-new-module.Rmd`, with a recent example of each.

Page 3 follows 1 parameter row, the female slope of a fleet's selectivity in a 2-sex model, from the parameter table through the build and the tape to `get_estimates()`. Tables 1, 2 and 6 are copied from the model's output, and tables 3 to 5 show what the code computes.

Page 4 shows the parts of a model in the order they run: the data, the parameters, the events of 1 year of the schedule core with what each computes, the objective function, and what follows `fit_fims()`.

Each layer owns 1 job and leaves the others' jobs alone. "Checked by" names what stops a change that breaks the "Must not" column. "Review" means nothing checks it automatically.

| Layer | Main files and functions | Owns | Must not | Checked by |
|---|---|---|---|---|
| Data | `R/fimsframe.R` (`FIMSFrame()`) | Reading and checking data rows, and the model ages from the `age_comp` and population `weight_at_age` rows. | Read parameters or run model code. | `FIMSFrame()` takes data only. |
| Parameter table | `R/setup_default_parameters.R`, `R/processes.R` (`add_process()`, `add_priors()`), `R/partition.R` (`add_partition()`, `add_recruitment_split()`), `R/transitions.R` (`add_transition()`) | Every value, its estimation type (constant, fixed effect, random effect or derived) and its axis columns. | Compute what the model computes. | Review |
| Build | `R/initialize_fims.R`, `transition_flows()` in `R/transitions.R`, `R/schedule.R` (`get_schedule()`), `R/densities.R`, `parameter_sets()` in `R/module_sets.R`, `initialize_parameters()` and `check_unique_rows()` in `R/parameters.R` | Input checks, matching rows to categories, the schedule of events, and finding each density's inputs by name and the positions it reads. Runs once, in plain R. | Run on the tape. | Review |
| Parameter assembly | `R/parameters.R` (`group_parameters()`, `assemble_split_parameters()`, `derive_parameters()`), `R/module_sets.R` (`module_sets()`, `set_value()`) | Turning the vector of estimated values into each module's parameters, in each evaluation on the tape. | Check inputs, or use a function that is unsafe on AD values. | Unsafe functions: lint test (`tests/testthat/test-lint-model-code.R`). Input checks: review. |
| Cores | `R/model.R` (`fims_model()`, `model_functions`), `R/catch_at_age.R` (`catch_at_age()`), `R/step_year.R` (`schedule_model()`) | Dynamics and expected values. RTMB tapes `fims_model()`, and `model_functions` picks the core. | Add likelihood terms, check inputs, or branch on a parameter value. | Branching: RTMB stops a comparison of AD values. Unsafe functions: lint test. The rest: review. |
| Schedule core | `R/events.R` (`event_functions`), `R/step_year.R` (`step_year()`) | Events at fractions of the year, run in order. Between events, numbers decline by exp(-Z dt), where dt is the time between events, and fleets take Baranov catch. Each population's state is 1 \[category, age\] matrix. | Name an axis or level. | Lint test ("the model code names no axis or level") |
| Module types and forms | `R/modules.R` (`module_declarations()`), `R/forms.R` (`fims_form()`), 1 file per module type, such as `R/selectivity.R` | Each file holds its table of forms and its declaration. A form is a function of its inputs, such as age, and its parameters, with no default values. | Read the population state or another module. | `tests/testthat/test-call_module.R` runs each form alone and checks that no module function changes anything outside itself. |
| Data types | `R/observations.R` (`observation_types()`), 1 `R/data_type_<type>.R` file per type | How each type is read, its layout, whether it is a composition or gets residuals, and optionally its own expected values. | Score its own likelihood. | Review |
| Densities | `R/distributions.R` (`fims_density()`, `density_functions`), `R/densities.R`, `model_likelihood()` in `R/model.R` | Turning observed and expected values into a log density, and simulation draws. | Know which model made the expected values. | Review |
| Report and output | `R/report.R` (`report_model()`), `R/output.R`, `R/fimsfit.R` (`fit_fims()`) | Reported values and standard errors from the tape, the report rerun in plain R after the fit, the `get_estimates()` table, and the R session that made each fit (`get_session_info()`). | Differ from the tape. | `check_tape_matches_report()`: `fit_fims()` stops if they differ. |

### Build checks

The checks of the build, in the 4 kinds the figure names. Each stops the build with a message, except the 3 that warn.

- **Structure:** estimation types the model knows (`check_estimation_types()`), the axis columns of the parameters and the data (`check_parameter_axes()`, `check_data_axes()`), a form on each row of a module type with a table of forms (`check_form_names()`), rows for each required module type of each fleet and the population (`check_module_rows()`), 1 row per value (`check_unique_rows()`), no rows that only the schedule core reads in a catch-at-age model (`check_catch_at_age_inputs()`), no density that reads a module's parameter as its mean or own parameter (`check_density_parameters()`), and no 2 data sets with the same expected values (`check_shared_expected_rows()`).
- **Rows:** values by year and age that match the model years and ages (`check_parameter_years()`, `check_parameter_ages()`, `check_fleet_parameter_sizes()`, `check_parameters_not_by_year()`), F that follows the catch rows (`check_fishing_rows()`, `check_fishing_columns()`, `check_missing_catch()`), constant rows of a prior (`check_prior_rows()`), derived rows that stay derived (`check_derived_rows()`), a process or prior for each random effect (`check_random_effect_densities()`), and an event for every input and every data set (`check_schedule()`). A fleet whose F is finer than its catch warns (`check_f_finer_than_catch()`), as does an estimated `log_Fmort` in a year with a catch of 0 (`check_initialize_inputs()`).
- **Values:** parameter values that are numbers (`check_initialize_inputs()`), recruitment shares that are constant, from 0 to 1 and sum to 1 (`check_recruitment_shares()`), constant schedule inputs with `NA` on every axis, a `spawning_fraction` from 0 up to 1 and a whole `recruitment_lag` (`read_schedule_inputs()`), 1 fraction per survey data set from 0 up to 1 (`new_component()` in `R/observations.R`), a constant `steep_max` above 0.2 (`check_steep_max()`), and a recruitment process that agrees with its parameters (`check_recruitment_process()`).
- **Module rules:** no Fleet `log_q` rows (`check_fleet_log_q_rows()`), no Population `log_M` or `log_init_naa` rows (`check_population_module_rows()`), the rows Equilibrium initial numbers read (`check_initial_numbers_rows()`), 1 Maturity form (`check_maturity_rows()`), Retention rows with 1 form per fleet and a constant `discard_mortality` from 0 to 1 (`check_retention_rows()`, which warns when no data inform retention), and for a q form that reads the index, no rows or survey data by axis level (`check_catchability_rows()`, `check_index_catchability_components()`).

## Design rules

1. **Every fixed dimension and input is a user input.** It comes from data rows, constant parameter rows such as `steep_max` for steepness, or `add_*()` arguments, never from a constant in model code. A hidden value would fit a different model for the next stock without warning. \[Grant, Eric D3\]
2. **The parameter table and the data are the model.** Each `add_*()` function writes rows, so a saved table and the data rebuild the model. A default chosen from the data, such as Empirical maturity when `maturity_at_age` rows exist, is printed by `setup_default_parameters()`. \[Eric D3, tradeoffs\]
3. **Each extension point is 1 entry.** A form is 1 `fims_form()` entry, a density 1 `fims_density()` entry, a data type 1 file and 1 line in `observation_types()`, and a module type 1 file with its declaration. \[Eric P2 and D4, Andrea doc, notes rule 8\]
4. **Judge each change by what it costs to add** a form, a module type, or a data type such as close-kin mark-recapture or tagging data. A form is 1 entry, a data type 6 or 7 files by the steps in `vignettes/adding-new-module.Rmd`, and a module type 7 to 12 files. The target for a module type is its own file and a test file. \[Grant, Dec 14 notes\]
5. **Each module type states its own rules** in its declaration, and 1 generic check reads the declarations. \[Andrea deck slide 6\]
6. **Readability comes first.** Plain functions and explicit lists, read top to bottom. A reader starting at `get_schedule()` or `catch_at_age()` finds the M, F and recruitment equations in a few files. The test for this is open (O6 in [decisions.md](decisions.md)). \[Eric P1 to P4, tradeoffs, notes rule 11\]
7. **C++ FIMS guides style, not design.** Follow FIMS code style and names: tidyverse R, roxygen, the test templates and the names users know. A design choice is judged by readability (rule 6) and by what adding a form or module costs (rule 4), not by how C++ FIMS does it. \[Grant\]
8. **Check inputs once, before the model is taped.** `FIMSFrame()`, the `add_*()` functions and `initialize_fims()` check inputs in plain R. The taped model never branches on a parameter value. \[notes rule 10, Andrea deck\]
9. **Derivatives are part of correctness.** Estimated values stay on the tape, and a numerically stable form is never swapped for an algebraically equal one. \[Andrea doc, Eric P7\]
10. **Model code names no axis or level.** Sex, area and their levels come from the user's `add_partition()`. \[notes rule 3\]
11. **Functions get their inputs as arguments.** Nothing is kept in the R session between calls, and a misspelled name stops with an error. \[Eric P4 and P5, Andrea deck\]
12. **Leave files identical to C++ FIMS alone.** They are not tidied, so fixes made in C++ FIMS merge into them with few conflicts. The rule ends when v1.0 is released and the RTMB backend replaces C++ FIMS. \[Grant\]
13. **Documents describe the code as it is.** Vignettes, help pages and comments say what the code does and why, with no plan stages or bug history. \[Grant, Eric P1\]

## Coding rules

- **R only, on RTMB.** The package has no C++ code. DESCRIPTION imports RTMB (>= 3.0), the version the automated checks use, and TMB (>= 1.9.18). \[Kelli's email of 2026-12-10, tradeoffs\]
- **AD values stay on the tape.** Functions that turn an AD value into a plain number, such as `ifelse()` and `which.max()`, are used on data only. The lint test (`tests/testthat/test-lint-model-code.R`) says which functions it watches and why, and lists each use in every file that runs on the tape. \[Andrea deck, Eric P7\]
- **Guards while taping.** `fit_fims()` stops with an error if R warns that an AD value became a plain number. A function that fills a vector with AD values first sets `"[<-" <- RTMB::ADoverload("[<-")`, as `step_year()` does.
- **The tape is checked against plain R.** After a fit, `check_tape_matches_report()` compares the taped objective and `sdreport()` values with the report rerun in plain R. Tests repeat this for each module type of the catch-at-age model at values away from the start, and record a fresh tape there. \[Eric D12\]
- **Stable forms.** No `if()` on an AD value. Smooth `ad_max()` and `ad_fabs()` stand in for `max()` and `abs()` where a smooth derivative matters. Densities use RTMB's own functions, such as `RTMB::dnorm()`, and the multinomial is written with `lgamma()`. \[Andrea doc\]
- **Tidyverse style.** Code uses `|>` and `[[ ]]` for fields, with no `%>%`. Most `$` uses are in R code kept from C++ FIMS or are dplyr's `.data$` and `.env$`. Names are descriptive, with symbols only in equations. \[Eric D10 and D11\]
- **Errors teach.** Most `cli::cli_abort()` calls give an "x" line with the problem and an "i" line with what to do or where to look. \[Eric P6\]
- **Tests use known values.** New test files come from `FIMS:::use_testthat_template()`. Tests check values a reader can verify, such as 0.5 at the inflection point. \[Eric P9\]
- **Tests cover every entry.** `test-call_module.R` and `test-fims_density.R` loop over the tables of forms, growth forms, recruitment processes and densities, so a new entry is tested. The C++ reference test matches saved C++ FIMS results to 1e-10 at equal parameters, and the fitted objective to 1e-8. \[Eric D7 and D12\]
- **Identity checks for refactors.** A refactor gives the same objective, gradient and report as the commit before it, over a set of models on both cores. The scripts run outside the package and are not in the repository (O19). \[Grant\]
- **No new dependencies without the team's agreement.** \[CONTRIBUTING\]

## How changes are made

These are the rules for PRs into the `dev-rtmb-backend` branch. \[Grant\]

- **Small PRs.** A PR does 1 thing and aims for under 300 changed lines. Larger work goes up as a stack, each PR on the one below.
- **Git history.** Branches update by rebase, never with merge commits, and PRs into `dev-rtmb-backend` merge by fast-forward. Commit titles follow Conventional Commits, such as `feat(retention): add the Retention module type`, with `!` for a breaking change. A commit message says what the code does, not the old bug.
- **Full suite at the exact head.** Tests and identity checks come in the same PR as the change. A PR merges after the full test suite passes on its last commit, under R 4.6 and RTMB 3.0, the versions the automated checks use. R CMD check, which also builds the vignettes, is watched after the merge.
- **This folder on every new head.** After each push, rebase or merge, re-run `inst/architecture/architecture.R` and check each box against the code. If no box changes, the PR says so.
- **PR text for FIMS users.** PRs use the FIMS template's 3 headings and a scoped title, written for a fisheries scientist who fits models. Each new feature shows a short R example run on the branch, and a breaking change shows the user's code before and after. Reviewer evidence goes in a collapsed block.
- **Interface changes go to the team.** A change to what users type or see needs team agreement.
- **Problems found in C++ FIMS** are logged for their own PRs, not fixed in passing.

## Differences from the background documents

- **Events run from a table (Eric P4).** The year's events run in the order of a printed schedule and `event_functions`, because each model needs a set order for spawning, surveys and transitions.
- **Built before a 3rd use (Andrea deck slide 8, Defer, and the rule of three in Andrea's doc).** Axes, transitions, Catchability, NaturalMortality, InitialNumbers and Retention came early. Snow crab, plaice and the discards design the FIMS Council reviewed in 2025 use them. Ricker, Power q and WeightBased M have no case study.
- **Separate tables, not 1 `fims_module()` (Eric D4).** Forms, densities and data types each have their own table, and forms and densities their own constructor, because they share few fields.
- **Fleets link to populations through data (Eric D5, Andrea doc).** Eric has each fleet name its population, and Andrea's doc links each population to its fleets. Here catch rows and `Fmort_multiplier` rows say where a fleet fishes, so 1 fleet could catch from 2 populations once more than 1 is supported.
- **New defaults (tradeoffs: keep the user inputs).** Equilibrium initial numbers (#2069) and 1 `log_M` row (#2070) are new defaults, so every default fit changes. Equilibrium follows an open C++ FIMS PR, [#1942](https://github.com/NOAA-FIMS/FIMS/pull/1942).

## Not yet true

- **Design rule 1:**
  - `spawning_fraction` defaults to 0 and `recruitment_lag` to 1 in code, with no visible rows (`R/schedule.R`).
  - A survey's fraction of the year defaults to 0 in code (`R/observations.R`). The catch-at-age model reads the index and spawning at the start of the year.
  - F is not scaled when a fleet has no `Fmort_multiplier` row (`R/step_year.R`).
  - If some rows of a data set have an `uncertainty` formula and others do not, the rows without one use an sd of 1, or a multinomial sample size of 1, with no message (`R/parse_data_distribution.R`).
- **Design rule 3, module types:** a new module type touches both cores, the report, the checks in `initialize_fims()` and the setup defaults. Retention (#2076) changed 9 R files.
- **Design rule 3, forms:**
  - Growth forms are a separate list with default arguments (`growth_modules` in `R/growth.R`).
  - Transition forms are picked by name with `if`, on the tape (`transition_proportions()` in `R/transitions.R`), and Transition has no declaration.
  - Recruitment keeps 2 tables outside `fims_form()`: `recruitment_process_functions` and `recruitment_process_means` (`R/recruitment.R`).
- **Design rule 5:** the cores read module parameters by module name, such as `module_parameters[["Selectivity"]]` (`R/catch_at_age.R`). `initialize_fims()` calls checks for named modules.
- **Design rule 8:**
  - Some checks stop at their first problem, such as `check_module_rows()` (`R/modules.R`) and `check_form_names()` (`R/forms.R`). The partition, fishing, schedule, data-type and declaration checks collect every problem.
  - Size checks also run on the tape: `check_density_sizes()` (`R/model.R`), `category_age_matrix()` (`R/step_year.R`) and `check_growth_output()` (`R/growth.R`, called by both cores).
  - A parameter with only 1 row, given a year such as `timing = 5`, is not checked against the model years (`check_parameter_years()` in `R/initialize_fims.R`). Catchability `log_q` then ignores the year, and Selectivity `slope` stops the fit with "subscript out of bounds".
- **Errors teach:**
  - A data set with no `uncertainty` formula stops with base R's "attempt to select less than one element" (`initialize_likelihoods()` in `R/model_data.R`). Data with no `uncertainty` column stop with ".arg must be a character vector, expression, call, or formula." (`R/parse_data_distribution.R`).
  - An `NA` catch stops with a message that a `log_Fmort` row has no finite value, not that the catch is `NA` (`fishing_cells()` in `R/setup_default_parameters.R`).
- **Design rule 11:** the core is chosen by the session option `options(fims.core = "schedule")`, not an argument (E2). `run_fims_self_test()` refits with the option as it is set, not the core of the fit it is given. Biology, population and fleet predictions are plain lists, so a misspelled name returns `NULL` (`R/catch_at_age.R`).
- **Design rule 13:** `fims-input-data.Rmd` and `fims-partition.Rmd` contradict the code in 4 places. For example, `fims-input-data.Rmd` calls `uncertainty` the SD of the logged values, while the code needs a formula.
- **Notes rule 9** (history, equilibrium and projections use the same year step): unfished numbers per recruit are solved in closed form outside `step_year()` (`R/recruitment.R`). Projections run by adding years with -999 catch. There is no projection code of their own and no reference points.
- **Notes rule 2** (a model with no axes runs on the same code path): the default model runs `catch_at_age()`, and the schedule core is opt-in.
- **Notes rule 3** (model code never tests whether axes exist): `schedule_model()` and the schedule core's helpers branch on the number of categories or transitions in 5 places (`R/step_year.R`).
- **Notes rule 4** (each quantity stored by category): spawning output is kept only as the sum over categories (`R/events.R`).
- **Retained and discarded catch data:** `catch_retained` and `catch_discarded` data types are proposed in [Discussion 2083](https://github.com/NOAA-FIMS/FIMS/discussions/2083) and not built.
- **Eric P3** (names, not symbols): the schedule core's state names Z and F (`R/step_year.R`).
- **Eric D12** (a retape test for each model): `test-integration-retape.R` has no schedule-core case. No test loops over `transition_forms` or `event_functions`.

## Sources

- **Eric P1 to P9, D1 to D13:** the principles and decisions in Eric Ward's "Example FIMS RTMB design document" (2026-12-10).
- **Andrea doc:** Andrea Havron's "FIMS backend" document. **Andrea deck:** "Building a generic modeling system in R", with "Fix now" and "Defer" on slide 8.
- **Tradeoffs:** "RTMB for FIMS tradeoffs".
- **Notes rule N, Dec 14 notes:** Grant Adams's numbered rules and the team notes of the 2026-12-14 FIMS-RTMB Planning meeting.
- **Eric's review:** "FIMS RTMB backend: decision points" (2026-12-17), 20 decisions, cited in [decisions.md](decisions.md) as E1 to E20.
- **Kelli:** Kelli Johnson, FIMS project lead. **Grant:** a rule that is Grant Adams's alone.

These are Google Docs and slides shared within the FIMS-RTMB planning group. Ask a member for access.
