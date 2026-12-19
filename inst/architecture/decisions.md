# FIMS decisions

Decisions on how FIMS is built, newest first, and the decisions still open. The architecture and rules they shape are in [README.md](README.md). A PR that makes or changes a decision adds or moves its row here.

## Decided

Rows decided by Grant alone stay open to the team's review until the team agrees (O12).

| Date | Decision | Who | Where recorded |
|---|---|---|---|
| 2026-12-20 | A `dmultinom` formula takes `offset_expected` and `offset_observed`, 1 value of each per data set, with the equations of C++ FIMS ([#1948](https://github.com/NOAA-FIMS/FIMS/pull/1948)). An offset the formula leaves out is 1e-5, as agreed in [#1619](https://github.com/NOAA-FIMS/FIMS/issues/1619), and 0 turns it off. This default is a value in the model code, an exception to design rule 1. An observed offset above 0 that differs from the expected offset warns, because the best fit then moves away from the observed proportions. | Grant | [#2121](https://github.com/NOAA-FIMS/FIMS/pull/2121) |
| 2026-12-19 | The C++ reference test compares the objective, gradient and every report of C++ FIMS at the starting values and at 1 perturbed point, for each C++ selectivity, growth and recruitment form, each likelihood family, ageing error and the Laplace approximation. q, M and the initial numbers keep their C++ FIMS defaults, and C++ FIMS is given multinomial offsets of 0, except in `multinomial_offsets`. `data-raw/integration_cpp_reference.R` records the values from 1 commit of C++ FIMS and is rerun at the last one. | Eric (proposed), Grant | [#2120](https://github.com/NOAA-FIMS/FIMS/pull/2120) (E14) |
| 2026-12-19 | FIMS depends on R 4.6 or later, the version the automated checks use. No older R is tested. | Eric (proposed), Grant | [#2116](https://github.com/NOAA-FIMS/FIMS/pull/2116) (O20) |
| 2026-12-19 | The identity checks for refactors are scripts in `tools/identity/`, run on the models of `core_configurations()` on both cores (catch-at-age and schedule). The folder is left out of the built package. | Eric (proposed), Grant | [#2115](https://github.com/NOAA-FIMS/FIMS/pull/2115) (O19) |
| 2026-12-19 | `initialize_fims()` warns, and points to `sanity_fims()`, when a process has 1 estimated value, or an estimated mean for each, as in `log_q ~ sex + (1 \| sex)`, and estimates its sd or rho with no prior on them. The values then give little or no information about the sd or rho. The fit still runs, as in glmmTMB (#2058). | Eric (proposed), Grant | [#2114](https://github.com/NOAA-FIMS/FIMS/pull/2114) (O21) |
| 2026-12-19 | TMB moves from Imports to Suggests (>= 1.9.18). RTMB installs it, no FIMS function calls it, and the tests call `TMB::config()`. | Eric (proposed), Grant | [#2113](https://github.com/NOAA-FIMS/FIMS/pull/2113) |
| 2026-12-19 | `max()`, `min()`, `abs()`, `floor()` and `order()` may be used on AD values, as the lint test allows. Where an estimated value can reach the point where the derivative of `max()` or `abs()` jumps, model code uses the smooth `ad_max()` or `ad_fabs()`. | Eric (proposed), Grant | [#2111](https://github.com/NOAA-FIMS/FIMS/pull/2111) |
| 2026-12-19 | The sd of `ar1(0 + age \| year)` and `ar1(ar1(0 + age \| year))` is the innovation sd, the sd of the part of each value that its neighbors do not predict, as in `ar1(1 \| year)`, WHAM and SAM. glmmTMB reports the sd of each value instead. `?add_process` gives the difference. | Grant | [#2119](https://github.com/NOAA-FIMS/FIMS/pull/2119) |
| 2026-12-19 | An AR1 process across the ages of each year is the glmmTMB term `ar1(0 + age \| year)`, with the years independent. The 2D AR1 by age and year is `ar1(ar1(0 + age \| year))`, with 1 rho by age and 1 by year, scored by `RTMB::dseparable()`. Both work on any value with 1 row per year and age, such as `log_M` or `log_survival_devs`. `us()`, `cs()` and `rw()` around such a term are not implemented. | Grant | [#2119](https://github.com/NOAA-FIMS/FIMS/pull/2119) |
| 2026-12-19 | Survival process error on numbers at age is 1 deviation row per year and age, `log_survival_devs` on Population, scored by the iid process of `add_process(log_survival_devs ~ (1 \| age:year))`, on both cores. With every deviation at 0 the model is the one without them. | Grant | [#2118](https://github.com/NOAA-FIMS/FIMS/pull/2118) |
| 2026-12-19 | `add_priors()` adds a penalty on a model quantity, such as spawning biomass in 2010 or depletion in the last year: a term in the objective that pulls the quantity toward the mean you give, scored through the densities as a prior is. The quantity is not a parameter, so no Jacobian is added. | Grant | [#2117](https://github.com/NOAA-FIMS/FIMS/pull/2117) |
| 2026-12-19 | Only the values the model reads by age, such as `log_M` and `logit_sel_at_age`, take an `age`. `initialize_fims()` stops on a row with an `age` for any other value, such as a growth value or a selectivity inflection point, in every model. Rows by age of such a value would be read as several values of 1 parameter, or an age on 1 row ignored, with no error. | Grant | [#2106](https://github.com/NOAA-FIMS/FIMS/pull/2106) |
| 2026-12-18 | This folder is public. It cites only sources any reader can open, such as PRs, issues and Discussions, and describes the code as it is. | Grant | [#2110](https://github.com/NOAA-FIMS/FIMS/pull/2110) |
| 2026-12-18 | With 2 or more penalized (fixed effects) targets of a correlated process, `initialize_fims()` warns unless every correlation row is constant or has a prior. A prior bounds the objective as a correlation goes to 1 or -1, and its sd sets how near 1 or -1 the estimate can go. | Grant | [#2105](https://github.com/NOAA-FIMS/FIMS/pull/2105) |
| 2026-12-18 | Correlated yearly deviations of several values are a multi-target formula in `add_process()`, such as `cbind(inflection_point, slope) ~ (1 \| year)`, scored by dmvnorm. Any correlation row may be held constant or given a prior, also with 3 or more targets, where a row is not the correlation of its pair. The rows are the free values of `RTMB::unstructured()`, and `get_estimates()` reports each pair's correlation. | Grant | [#2104](https://github.com/NOAA-FIMS/FIMS/pull/2104) |
| 2026-12-18 | A module parameter with 1 row and a timing stops, unless that timing is the only model year, as it is neither 1 value for every year nor 1 per year. 1 row of a density's own parameter (a data sd, or a process or prior row) is 1 value whatever its timing. | Grant | [#2102](https://github.com/NOAA-FIMS/FIMS/pull/2102) |
| 2026-12-17 | Growth values can vary by year, carried along cohorts: year y's values grow each cohort from year y to y + 1, not a new curve each year. The scales of #1697 and #1898 are kept, and a process or prior acts on the scale a value is estimated on. It is a starting point for the growth group to improve. | Grant | [#2100](https://github.com/NOAA-FIMS/FIMS/pull/2100), [#2101](https://github.com/NOAA-FIMS/FIMS/pull/2101) |
| 2026-12-17 | Each fit stores the `utils::sessionInfo()` of the session that made it: the versions of R, FIMS, RTMB, TMB and the other loaded packages, the operating system, and the FIMS commit of a GitHub install. `print()` shows the R, RTMB and TMB versions and the FIMS commit. | Grant | [#2093](https://github.com/NOAA-FIMS/FIMS/pull/2093) |
| 2026-12-17 | The rules of the data and the parameter table are listed in [inputs.md](inputs.md) and updated in the PR that changes them (O14). | Grant | [#2092](https://github.com/NOAA-FIMS/FIMS/pull/2092) |
| 2026-12-17 | A data column that is not an axis does not set F. If the `log_Fmort` rows that `setup_default_parameters()` made differ in it, the build stops and names it. Otherwise it is ignored, with a warning on the schedule core. Eric proposed a message only, but setup makes these rows before the axes are named. | Grant, from Eric's proposal | [#2091](https://github.com/NOAA-FIMS/FIMS/pull/2091) (E8) |
| 2026-12-17 | Each prior, process and data likelihood reads its values at positions set at setup, not by comparing lengths on the tape. | Eric (proposed), Grant | [#2090](https://github.com/NOAA-FIMS/FIMS/pull/2090) (E6) |
| 2026-12-17 | FIMS requires RTMB 3.0, the version the automated checks use. | Eric (proposed), Grant | [#2088](https://github.com/NOAA-FIMS/FIMS/pull/2088) |
| 2026-12-17 | Design rule 12, which leaves files identical to C++ FIMS alone, ends when v1.0 is released and the RTMB backend replaces C++ FIMS. | Grant | [#2087](https://github.com/NOAA-FIMS/FIMS/pull/2087) (O22) |
| 2026-12-17 | Readability, and what adding a form or module costs, decide design. C++ FIMS guides code style and names only (design rule 7). | Grant | [#2087](https://github.com/NOAA-FIMS/FIMS/pull/2087) (O7) |
| 2026-12-17 | The architecture, rules and decisions are kept in this folder and updated in the PR that changes them. | Eric (proposed), Grant | [#2087](https://github.com/NOAA-FIMS/FIMS/pull/2087) |
| 2026-12-16 | Fecundity-at-age rows follow the timing rules of weight and maturity at age. A missing year after the last model year and a row that names a fleet stop. Fecundity stays a data input, not a module type, until spawning biomass with 2 sexes is settled. | Grant | [#2082](https://github.com/NOAA-FIMS/FIMS/pull/2082) |
| 2026-12-16 | Maturity gains an Empirical form that reads the proportion mature at age from `maturity_at_age` data rows, the default when such rows exist. Rows with timing = NA apply to every year, and timed rows replace them in their year. | Grant | [#2081](https://github.com/NOAA-FIMS/FIMS/pull/2081) |
| 2026-12-16 | A prior can use any data density except the multinomial. A density is 1 table entry, not a module type. The prior `distribution` column keeps "Dnorm" and "Dlnorm" until O1 is settled. | Grant | [#2080](https://github.com/NOAA-FIMS/FIMS/pull/2080) |
| 2026-12-16 | Each data type is 1 file and 1 entry, with an optional hook for its own expected values. | Grant | [#2077](https://github.com/NOAA-FIMS/FIMS/pull/2077) |
| 2026-12-16 | Projection years use recruitment deviations around the stock-recruit curve, or the mean recruitment of chosen years, not the `log_r` form. | Grant | [Discussion 2084](https://github.com/NOAA-FIMS/FIMS/discussions/2084) |
| 2026-12-16 | v1.0 is released by September 30, 2027. | Kelli | [Discussion 2045](https://github.com/NOAA-FIMS/FIMS/discussions/2045) |
| 2026-12-16 | In the initial draft due January 6, 2027, age, length and year are not axes. The team weighs in after (O16). | Grant, with Kelli's agreement for the draft | [Discussion 2045](https://github.com/NOAA-FIMS/FIMS/discussions/2045), [#2078](https://github.com/NOAA-FIMS/FIMS/pull/2078) |
| 2026-12-16 | Ages FIMS cannot use stop with a message. The model ages come from the `age_comp` and population `weight_at_age` rows. | Grant | [#2075](https://github.com/NOAA-FIMS/FIMS/pull/2075) |
| 2026-12-15 | Retention is a module type with the selectivity forms. Catch data stay all catch. Reported F counts the fish that die, kept or discarded, and `discard_mortality` is fixed, 1 by default. | Grant | [#2076](https://github.com/NOAA-FIMS/FIMS/pull/2076) |
| 2026-12-15 | The default `log_M` is 1 row for all ages and years. For M by age, use 1 row per age instead. | Grant | [#2070](https://github.com/NOAA-FIMS/FIMS/pull/2070) |
| 2026-12-15 | NaturalMortality (AgeSpecific, WeightBased) and InitialNumbers (Equilibrium default, Free) become module types. | Grant | [#2066](https://github.com/NOAA-FIMS/FIMS/pull/2066), [#2068](https://github.com/NOAA-FIMS/FIMS/pull/2068), [#2069](https://github.com/NOAA-FIMS/FIMS/pull/2069) |
| 2026-12-15 | Ricker and Mean stock-recruit forms. Ricker uses `logit_steep` with a constant `steep_max` row, default 5. | Grant | [#2067](https://github.com/NOAA-FIMS/FIMS/pull/2067) |
| 2026-12-15 | Catchability is a module type with Linear (default) and Power forms. Analytical q is left out (O24). | Grant | [#2057](https://github.com/NOAA-FIMS/FIMS/pull/2057) |
| 2026-12-15 | Processes can vary by sex or area. Fits do not stop for possible non-identifiability, as in glmmTMB. | Grant | [#2058](https://github.com/NOAA-FIMS/FIMS/pull/2058) |
| 2026-12-14 | The backend moves from Grant's fork to NOAA-FIMS/FIMS. | FIMS-RTMB planning group | [#2049](https://github.com/NOAA-FIMS/FIMS/pull/2049) |
| 2026-12-13 | Each module type declares its forms, owner and label rules in its own file. Declarations, forms and densities are plain named lists, not S7 or R6 classes (O4), and FIMSFrame and FIMSFit stay S4. | Grant | [#2056](https://github.com/NOAA-FIMS/FIMS/pull/2056) |
| 2026-12-13 | Processes by age. Constant rows are left out of process densities, but priors score them. | Grant | [#2054](https://github.com/NOAA-FIMS/FIMS/pull/2054), [#2055](https://github.com/NOAA-FIMS/FIMS/pull/2055) |
| 2026-12-12 | F is estimated for each catch cell: a year plus the axis levels of that year's catch rows, so catch by area gives a fleet 1 F per area. `Fmort_multiplier` is a fixed input between 0 and 1. | Grant | [#2049](https://github.com/NOAA-FIMS/FIMS/pull/2049) |
| 2026-12-11 | Each population's numbers are 1 \[category, age\] matrix. The schedule core is added beside catch at age, opt-in while it is reviewed. | Grant | [#2049](https://github.com/NOAA-FIMS/FIMS/pull/2049) |
| 2026-12-10 | The FIMS backend moves to RTMB. | FIMS team | Kelli's weekly update of 2026-12-14 in [Discussion 1461](https://github.com/NOAA-FIMS/FIMS/discussions/1461#discussioncomment-20459537) |
| 2026-12-01 | Model parts are found by name: flat parameter names such as `Selectivity.fleet1.slope`, and quantity names declared per model type. Densities are 1 lookup table. | Grant | [#2049](https://github.com/NOAA-FIMS/FIMS/pull/2049) (first as PR 3 on Grant's fork) |
| 2026-11-28 | JSON output is removed. The `get_estimates()` table is stored in the fit, and jsonlite is no longer a dependency. | Grant | Commit b46857c48 |
| 2026-11-07 | The FIMS front end (FIMSFrame, the parameter table, `fit_fims()`, `get_estimates()`) and FIMS names are kept. | Grant | Kept in [#2049](https://github.com/NOAA-FIMS/FIMS/pull/2049) |

## Open

E1 to E20 are the decision points Eric Ward raised in a review of the backend on 2026-12-17, with Eric's preferred option under "Proposed" and timing under "When". O1 to O31 are the other open questions.

### Eric's review

| # | Decision | Proposed | When |
|---|---|---|---|
| E1 | Cores in v1.0 | The schedule core only, once it passes 4 gates: equivalence with the reference models and the C++ fixture, a cost limit (E17), readability (O6) and a schedule-core retape test. If cost or readability fails, keep both cores and share their equation functions. | After E14 and E17 |
| E2 | How the core and model type are chosen | Declared at setup, such as `setup_default_parameters(model_type = )`, and stored in the parameter table and the fit, in place of the session option. | Before the backend branch merges |
| E3 | The unfished run | A second schedule built at setup (M only, R0 recruitment, no fleet events), not a flag every event checks. Reference points and projections reuse it. | With E1 |
| E4 | Records by category | \[category, age, year\] arrays in place of lists of year-by-age matrices. | With E1 |
| E5 | Where checks run | Once at build, with a dry run of each form on plain numbers that reports every problem together. | With E1 |
| E6 | Matching density inputs | Store each source's index at build, so the taped code reads `value[index]` and nothing is inferred from lengths. | Done 2026-12-17 (see Decided) |
| E7 | Sentinel values (general FIMS, in part) | Accept NA for missing data at input. Later, remove -999 and the -200 `log_Fmort` rows inside the package. | NA at input by v1.0, the rest after |
| E8 | What makes an axis | Only declared axes. Other data columns are ignored with a message. | Done 2026-12-17 (see Decided) |
| E9 | Overlapping parameter rows | Keep "the more specific row wins, a tie stops", and add a summary of which row each category reads. | v1.0 |
| E10 | Model ages, years and length bins (general FIMS) | Inferred from the data and printed, with optional arguments to `FIMSFrame()`. `setup_default_parameters()` prints each default it chose, including the 3 changed defaults: equilibrium initial numbers (#2069), 1 `log_M` row (#2070) and q in Catchability (#2057). | v1.0 |
| E11 | Input transition matrices | Constant rows in the parameter table, written by a helper, with a check that each level's proportions sum to 1. #2062 adds an Empirical transition form that reads `transition_at_age` data rows instead. | Before #2062 merges |
| E12 | Column names (general FIMS) | Rename `module_name` to module and `module_type` to form, together with `estimation_status` and `not_estimated` ([#1907](https://github.com/NOAA-FIMS/FIMS/pull/1907)), in 1 breaking change. Whether "derived" stays an estimation type is open too. | Before the backend branch merges, with the team |
| E13 | Parameter scale for users (general FIMS) | Natural-scale setters, such as `q = 0.5` written as `log(0.5)` in the `log_q` row, and a natural-scale column in `get_estimates()`. Priors stay on the working scale. Kelli and Andrea want parameters and priors given on the natural scale, with the Jacobian handled by FIMS ([issue 431](https://github.com/NOAA-FIMS/FIMS/issues/431)). | v1.0, with the team |
| E14 | C++ reference before C++ development stops | Record C++ FIMS objective and gradient snapshots at fixed parameter values, for each form and likelihood family, with the 3 changed defaults (E10) set back in each test. | Done 2026-12-19 (see Decided) |
| E15 | Removing C++ | 1 release with both backends, then delete C++. | v1.0, with the team |
| E16 | Lint coverage of taped code | A file-name prefix for every file that runs on the tape, so the lint test reads them by pattern. Name prefixes for every file in the flat R/ folder are open too. | The test reads the data-type files by pattern and lists the other files by name. Prefixes before the backend branch merges |
| E17 | Performance gate | Measure peak memory, `sdreport()` time, taping and retaping, not only fit time, and agree a limit for each. | Before E1 |
| E18 | v1.0 scope (general FIMS) | The stage-1 case studies, plus 1 real assessment fitted end to end as the gate. Areas, transitions, retention, new data types and forms with no case study (Ricker, Power q, WeightBased M) are labeled experimental. | Before the v1.0 list, with the team |
| E19 | Age-only form contract (general FIMS, in part) | Decide now whether a form's first input is age or a neutral name that can hold length, and add a test-only toy model type. Build length-based models later. | v1.0 |
| E20 | Adding features | Scaffolds such as `use_fims_form()` and `use_fims_data_type()`, 1 entry shape for every table (Growth and Transition included), declarations that hold their table of forms, and a Collate field. Discuss user-added forms after v1.0. | Scaffolds by v1.0, user-added forms after |

### Other open questions

| # | Question | Notes |
|---|---|---|
| O1 | Priors as data rows ([Discussion 1943](https://github.com/NOAA-FIMS/FIMS/discussions/1943)) or through `add_priors()` | Andrea proposed data rows. Eric: keep `add_priors()`, since a prior targets a parameter. Related: E13. |
| O2 | Lookup by ID: a key table built at setup, or numeric IDs as in `variable_map` | Andrea: do it now. Eric: a key table by name is enough, with E6. |
| O3 | Quantities that declare their own dimensions | Andrea: do it now. The `quantities` field of a data type (#2077) is the only declaration. |
| O4 | Plain lists or S7 classes for modules | Plain lists since #2056. Andrea: leave it for later. |
| O5 | Where each module type's rules live, and whether lookup tables are allowed | Eric: lookup tables are fine when fixed in the package source and read directly, not by a string name. |
| O6 | The readability test for the 2026-12-23 review | Grant's draft: example models, and the M, F and recruitment equations within 3 or 4 files. Eric: a timed task for a new user on 1 agreed model. |
| O7 | Which design rule wins when readability (rule 6) and following C++ FIMS patterns (the former rule 7) conflict | Decided 2026-12-17 (see Decided). |
| O8 | What makes 1 population | Grant's proposal (2026-12-10): fish that can change from one category to another, such as by maturing or moving, or that share 1 stock-recruit curve ([Discussion 2045](https://github.com/NOAA-FIMS/FIMS/discussions/2045)). |
| O9 | Which quantities get standard errors ([issue 1241](https://github.com/NOAA-FIMS/FIMS/issues/1241)) | Only pooled population values get them. |
| O10 | Whether a constant row inside a random walk or AR1 anchors the process (#2058) | |
| O11 | OSA residuals for compositions ([issue 546](https://github.com/NOAA-FIMS/FIMS/issues/546)), and the residuals and columns stockplotr reads ([#1996](https://github.com/NOAA-FIMS/FIMS/pull/1996)) | |
| O12 | Whether #2057, #2069 and #2070, which change what users type or get, need a Discussion, and whether additions do too | Eric: treat interface changes in the Decided table as provisional until the team agrees. |
| O13 | Whether tools that read FIMS output, such as stockplotr, needed the JSON output (removed 2026-11-28) | Raised by Eric. |
| O14 | `validate_parameters()` and a data dictionary for the parameter table | Raised by Eric. [inputs.md](inputs.md) lists the columns and rules (2026-12-17). `validate_parameters()` is open. |
| O15 | Formulas stored as text, such as in `fitted_uncertainty` | A package such as distributional would be a new dependency. |
| O16 | Whether age, length and time become axes like sex and area in v1.0 or later ([Discussion 2045](https://github.com/NOAA-FIMS/FIMS/discussions/2045)) | Related: E19. |
| O17 | How spawning biomass and output are defined with a sex axis, and whether fecundity becomes a module type with forms ([#2004](https://github.com/NOAA-FIMS/FIMS/issues/2004), [#1854](https://github.com/NOAA-FIMS/FIMS/issues/1854)) | |
| O18 | The `log_sd` column of the data ([issue 1810](https://github.com/NOAA-FIMS/FIMS/issues/1810) asks to remove it) | |
| O19 | Committing the identity-check scripts to the repository | Decided 2026-12-19 (see Decided). |
| O20 | The minimum R version | Decided 2026-12-19 (see Decided). |
| O21 | A message for possible non-identifiability | Decided 2026-12-19 (see Decided). |
| O22 | When design rule 12 ends | Decided 2026-12-17 (see Decided). |
| O23 | Whether each fleet names its population, as Eric proposed, or catch rows say where a fleet fishes, as now | Catch rows and `Fmort_multiplier` rows say where a fleet fishes, so 1 fleet can catch from 2 populations when FIMS supports more than 1 population. Andrea proposed that each population name its fleets. |
| O24 | Analytical q, left out of #2057 | |
| O25 | What the data-type expected hook receives | Tagging and close-kin data need the type's own parameters, spawning output, values by category, and data with no fleet. |
| O26 | Whether a year with -999 catch counts toward where a fleet fishes | It does not. |
| O27 | Retained and discarded catch data ([Discussion 2083](https://github.com/NOAA-FIMS/FIMS/discussions/2083)) | |
| O28 | Projections, reference points and control rules ([Discussion 2084](https://github.com/NOAA-FIMS/FIMS/discussions/2084)) | |
| O29 | How a penalty on a model quantity is written | `years` and `ages` in `add_priors()` pick the values, 1 row each, and a 2nd call on a quantity adds values where a 2nd call on a parameter stops. The quantities are the population quantities by year and numbers at age, not F, fleet quantities or sums over years, and the year after the last model year is not scored. |
| O30 | The defaults of survival deviations | Mean 0 with no `expected_mean` row and no bias correction. Rows for every age above the youngest, plus group included, from the 2nd model year, and the deviation multiplies the summed plus group. `NA` on every axis gives each category the same deviation, and deviations by category are not included. In years with no data, such as added years with catch -999, the process goes on as random effects. An sd by group of ages is not included. |
| O31 | The defaults of the AR1 process across ages | `logit_rho_age` and `logit_rho_year` both start from `rho`. Every year and age needs 1 estimated value, so a constant value stops, where `ar1(1 \| year)` steps across it. Rows by axis level, and a correlation along cohorts, are not included. The sd was decided 2026-12-19 (see Decided). |
