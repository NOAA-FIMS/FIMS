# FIMS inputs

FIMS reads 2 inputs: the data, checked by `FIMSFrame()`, and the parameter table, made by `setup_default_parameters()` and changed by the `add_*()` functions. This page lists the rules of each in one place and says which rules stop or warn when broken. The vignettes show how to use them.

The terms core, axis, level, category, module type and form are defined under "Terms" in [README.md](README.md#terms).

## Data

Each row is 1 value. `FIMSFrame()` stops if the data lack `type`, `fleet`, `timing`, `observed` or `unit`, or have neither `age` nor `length`.

### Columns

| Column | Meaning | Rules |
|---|---|---|
| `type` | The data type, such as `catch` or `age_comp`. | An unknown type warns. |
| `fleet` | The fleet or survey. `NA` is the population, for weight, maturity and fecundity at age. | Every fleet needs catch, index or composition rows. `initialize_fims()` stops on a fleet name with a `.`. |
| `timing` | The year, a whole number on any scale, such as 1 to 30 or 1990 to 2019, or a time within it as a decimal year, such as 2020.5 for halfway through 2020. `as_timing()` gives the decimal year of a date. An index or a survey composition is read at its `timing`, a bare year at the start of the year, and its time can differ by year. An index of a fishery is read at its `timing` too, not over the fleet's window. A catch row starts its fleet's fishing window at `timing`. `FIMSFrame()` adds `year`, the year of each `timing`. | Only catch, index, and composition rows can have a time within the year, and other rows with one stop. A survey data set with 2 times in 1 year stops, and a survey's data not split by an axis must share 1 time each year, or the schedule core stops. A catch row within a year needs a `timing_end`. A composition or share of a fleet's catch takes the window of its catch, and a time that is not that window stops. A `fraction` column stops. The model years run from the first to the last year of every row except the at-age, ageing-error, and age-to-length rows, unless `years` is given to `FIMSFrame()`. Those rows stop outside a given `years`. |
| `age` | The age, a whole number. | The model ages run from the youngest to the oldest age of the `age_comp` and population `weight_at_age` rows, unless `ages` is given to `FIMSFrame()`. Those rows stop outside a given `ages`. |
| `length` | The lower edge of a length bin. The bin runs to the next edge. | |
| `observed` | The value. | See "Missing and special values" below. |
| `unit` | The unit of `observed`. | Catch and index take `mt` or `number`, 1 unit per fleet for index, and per fleet and `disposition` for catch. A share of the catch retained or discarded takes `proportion_mt` (of the catch weight) or `proportion_number` (of the fish caught), 1 per fleet and `disposition`, which need not match the unit of its catch in `mt` or `number`. Compositions take `number` or `proportion`, and proportions sum to 1 within 1e-3. Maturity and ageing error take `proportion`. `FIMSFrame()` stops on other units. |
| `uncertainty` | The density, as a formula such as `~dlnorm(meanlog = log_catch_expected, sdlog = 0.1)`. The families are `dnorm`, `dlnorm`, `dmultinom` and `dbeta`. A `dmultinom` formula can give `offset_expected` and `offset_observed`, each 1e-5 when left out. An offset of 0 turns it off. `dbeta` is the beta by its mean and precision, for a value inside 0 to 1 such as a share of the catch, and stops on a value of 0 or 1. For `ageing_error` rows, it holds the true age. | A number, a formula that does not parse, or an argument its family does not take, such as `shape1` for `dbeta`, stops. An offset below 0, infinite or NaN stops, and so do 2 values of an offset in 1 data set. An offset of `NA` is the same as leaving it out. An observed offset above 0 that differs from the expected offset warns. A `dbeta` formula with no `precision` stops in `initialize_fims()`, unless a Data row estimates it. |
| `timing_end` | The end of a catch row's fishing window, up to but not including this time. When it equals `timing`, the window is a pulse, a catch taken at 1 time. The column is optional. A catch row with no `timing_end` has a bare year in `timing` and covers the whole year. | Only catch rows take it, and compositions or shares of a catch when it ends their catch's window. A window that ends before it starts, or after the end of its year, stops: the end of 2020 is `timing_end = 2021`, and a window that crosses a year boundary is 1 catch row in each year. A fleet fishes in 1 window a year, and its retained and discarded catch rows and its rows by axis level share it, so 2 windows stop. A -999 catch row gives a window only when it gives a time. A year whose catch rows give no window, such as a year with only -999 catch or a year added with `years`, takes the fleet's window of the year before, or of its first year with a window when the gap comes first. The fleet's `Fmort` in a year is its total F for that year, applied inside the window. |
| `disposition` | The part of the catch a `catch`, `age_comp`, `length_comp` or `conditional_age_at_length` row measures: `NA` for all of it, `retained` for the part kept, or `discarded` for the part returned to the water, alive or dead. The column is optional. | Other types take `NA` only. Another value, or a type such as `catch_retained`, `age_comp_discarded` or `catch_discarded_proportion`, stops in `FIMSFrame()`, and so do compositions with a disposition of a fleet with no catch rows. Retained and discarded rows name their part's quantity in `uncertainty`, such as `log_catch_retained_expected` or `lengthcomp_discarded_proportion`, and shares name `catch_retained_proportion_expected` or `catch_discarded_proportion_expected`. `initialize_fims()` stops on the quantity of another part, or of an amount for a share. It is never an axis. |

### What a row holds, by type

| Type | Each row |
|---|---|
| `catch` | A fleet's catch in a year: all of it, kept and discarded, with `disposition` `NA`, or the part its `disposition` names. Retained catch is compared with retention at age times the catch, and discarded catch with the rest. With a share unit, the row is the share of the catch retained or discarded, from 0 to 1: the part over the catch, each summed over ages and over the categories the row covers. A fleet with no Retention rows keeps every fish, so `initialize_fims()` stops on its discarded catch and shares, and on catch and retained catch given in the same year. |
| `index` | A survey value in a year, compared with q times selectivity times numbers. |
| `age_comp`, `length_comp` | A count or proportion in 1 bin, for 1 fleet and year. It comes from the fleet's catch if the fleet has catch data, and from its survey otherwise. A retained or discarded composition comes from retention at age times the catch, or the rest. A fleet with no Retention rows stops in `initialize_fims()` on discarded compositions, or on compositions of all of its catch and of its retained catch in 1 year. |
| `conditional_age_at_length` | A count or proportion at 1 age, within 1 length bin and year, of all of the catch or the part its `disposition` names. |
| `weight_at_age` | Weight at age. `fleet = NA` is the population, used for biomass with EWAA growth. A growth form that models length gives the population weight instead, and `initialize_fims()` warns that these rows are not used. Rows with a fleet name give that fleet's catch and index weight in the years they cover, with any growth form, and are never the population's. |
| `maturity_at_age` | The proportion mature, from 0 to 1, with `fleet = NA`. |
| `fecundity_at_age` | The spawning output of 1 mature fish at age. |
| `ageing_error` | The probability that the true age, in `uncertainty`, is read as `age`. |
| `length_bin` | The lower edge of a bin. `fleet = NA` and `timing = NA` set the population bins. The model does not read them, and `initialize_fims()` warns that they are not used. `length_bins` in `FIMSFrame()` writes these rows, and stops if the data have them with other lengths. |
| `age_to_length_conversion` | An age's share in each length bin. With a growth module that models length, growth gives each fleet's shares instead, the normal length at age integrated over that fleet's own bins, and these rows are not used. |

### Missing and special values

- `observed = -999` is missing and adds nothing to the likelihood. `FIMSFrame()` adds -999 rows for the missing years of each catch, index, `age_comp` and `length_comp` data set a fleet has. A catch's -999 rows take a bare year and the fleet's window. Each `disposition` of catch or of a composition type is its own data set, and the proportions of each composition data set sum to 1.
- A survey's data not split by sex, area, or another axis must share 1 time each year, and that is the survey's time. In a year when they have no data, the survey takes the time of its index split by an axis, from its first level with data in partition order, such as female, when the levels differ. A survey whose data are all split by an axis takes the times of its first data set, its index first. In a year with none of these data, the survey's time is that of its missing index rows, -999 or `NA`, then of its other missing rows not split by an axis, so a survey kept only for its expected index is read at the time of its -999 rows. In a year with none of these rows, the survey takes its time in the year before, or in the next year with a time when the gap comes first.
- A data set not split by an axis is read at the survey's time in a year it has no data, such as a year with no `conditional_age_at_length`, which `FIMSFrame()` does not fill. `FIMSFrame()` shows the -999 rows it adds at that time. It can show another time when the rows that set the survey's time have 2 times that year, or when the survey's rows have values in a column that is not an axis, but the model reads them at the survey's time, which is the time they show in a year with no other survey rows. A data set split by an axis, such as an index by sex or age compositions by sex, is read at its own time.
- `NA` in `observed` is also missing in index rows and in compositions given as counts. An `NA` catch stops in `initialize_fims()` with a message about `Fmort`, so give an unknown catch as -999.
- In `age_comp` and `length_comp` rows, a year with some bin rows absent stops. In counts, a -999 or `NA` bin drops that whole year from the likelihood. In proportions, the other bins then usually no longer sum to 1, so `FIMSFrame()` stops. If they still do, the year is dropped, as for counts. Set every bin of the year to -999 to leave it out.
- `conditional_age_at_length` rows in proportions sum to 1 within each length bin, and `FIMSFrame()` does not check this. Counts (`number`) need not. It does not add -999 rows for their missing years. An absent age row is a count of 0, and a -999 or `NA` drops that length bin in that year.
- Weight, maturity, fecundity, ageing-error and age-to-length rows cannot be -999. `FIMSFrame()` stops on them.
- A catch of 0 means no fishing that year, and it is left out of the likelihood. A retained or discarded catch of 0 is left out too. `initialize_fims()` stops when a fleet's catch and its retained and discarded catch disagree in a year, such as a catch of 0 with retained catch above 0.
- A share of the catch retained or discarded is from 0 to 1, or -999, and `FIMSFrame()` warns on other values. Fit with `dbeta`, it stops on a share at or outside 0 and 1, so shares that reach 0 or 1 take `dnorm`. A share of 0 is data and stays in the likelihood. A share is not an amount, so the rules for a catch of 0 and for parts that contradict the catch do not read it. The warning for catch, retained catch and discarded catch in 1 year counts a share as its part, and so does the message for the catch with only 1 of its parts. A fleet with shares needs catch, retained catch or discarded catch in `mt` or `number`, or `FIMSFrame()` stops.
- A data set with no `uncertainty` formula stops in `initialize_fims()`, with an R error that does not say what is wrong.
- If some rows of a data set have an `uncertainty` formula and others do not, the rows without one use an sd of 1, or a multinomial sample size of 1. No message says so.
- `timing = NA` in weight, maturity, fecundity, ageing-error and age-to-length rows applies to every year. A row with a timing replaces it in that year.
- `fleet = NA` in ageing-error and age-to-length rows applies to every fleet. Each fleet and year reads the first match of: its fleet and year, its fleet with no timing, no fleet and its year, then no fleet and no timing.

Any other column is read only as an axis. See "Axes" below.

### Model dimensions

`FIMSFrame(data, ages = NULL, length_bins = NULL, years = NULL, model_type = "AgeStructured")` sets the model ages, population length bins, and years. Each left `NULL` comes from the data, as the Columns table says. `ages` and `years` take whole numbers that each add 1 to the one before, and `length_bins` takes the lower edges of at least 2 bins from smallest to largest. A year with no data, such as a year to project, gets -999 rows for each data set. A catch of 0 is not data either, as the likelihood leaves it out. `initialize_fims()` warns on a fixed effect estimated after the last year with data that no process, prior, or shared `map_group` informs. Retrospective peels count back from the last year with data, and every run leaves out the years after it. Printing the `FIMSFrame` object gives each dimension and where it came from.

With `model_type = "LengthStructured"`, the population length bins are the bins of the model, and the frame takes no ages. It stops on rows with an age, such as age compositions or weight at age, on data with no population length bins, and on a fleet bin edge that is not a population bin edge.

## Parameter table

Each row is 1 value. An `NA` in `age` or `timing` makes the row 1 value for every age or every year.

### Columns

| Column | Meaning |
|---|---|
| `module_name` | The module type, such as `Selectivity`. |
| `module_type` | The form, such as `Logistic`. A row of a form's label names its form, or `initialize_fims()` stops, as the rules of the row are in the form. A module type's own labels, such as `recruitment_lag`, need no form, and a process's or prior's own rows are read with their target. |
| `dimension` | What a Selectivity or Retention curve reads, `age` or `length`. A length-structured model reads only `length`. Other module types take `NA`. `setup_default_Selectivity()` and `setup_default_Retention()` write it. `initialize_fims()` stops on a missing column, on a dimension in a row of another module type, and on a fleet's curve rows that name no dimension, more than 1, or 1 the model type does not read. |
| `label` | The parameter, such as `inflection_point`. |
| `fleet` | The fleet the row belongs to. `NA` is the population. |
| `age`, `timing` | The age and year the row is for. |
| `length` | The lower edge of the length bin a row is for, in a length-structured model or a curve by length bin. |
| `value` | The starting value, or the value held when the row is constant. |
| `estimation_type` | How the value is found. See below. |
| `distribution_type`, `distribution` | `process`, `prior` or `data`, and the density, such as `Dnorm`. |

The column names come from C++ FIMS, so `module_name` holds the module type and `module_type` holds the form.

`initialize_fims()` stops on a `value` that is not finite. Derived rows are exempt, and so are the `weight_at_age` row of the EWAA (empirical weight-at-age) form and the `maturity_at_age` row of the Empirical form, which take their values from the data. An estimated row of a label whose process mean is a model quantity, such as `log_r` around the stock-recruit curve or `log_numbers_at_age` around the numbers predicted from the year before, may hold `NA`. `initialize_fims()` starts it at that mean and keeps any number given, and stops if the mean is not finite, as for a state of a category no fish reach. The tibble keeps `NA`. A constant row with `NA` stops. So does an `NA` row that shares 1 estimate (`map_group`), as its mean differs by year, or whose process has an `expected_mean` row, as the mean is then a parameter.

### Estimation types

`initialize_fims()` stops on any other estimation type, and reads `NA` as `constant`.

- `constant`: held at `value`.
- `fixed_effects`: estimated.
- `random_effects`: integrated out. It needs a process or a prior, and it cannot share a `map_group`.
- `derived`: the process mean plus its deviation. Its `value` is `NA`.

### Columns the add functions add

- `add_partition()`: 1 column per axis, and 1 `Partition` row per category.
- `add_process()` and `add_priors()`: `map_group`, `target_label` and `re_structure`.
  - Rows of 1 parameter with the same `map_group` share 1 estimate. `initialize_fims()` stops if their starting values differ.
  - `target_label` names the parameter that a mean, sd, correlation or deviation row belongs to. The `cholesky_correlation` row of a multivariate normal prior names its 2 targets by flat name, joined by `:`, such as `NaturalMortality.log_M:Growth.log_growth_coefficient`.
  - `re_structure` is `iid`, `ar1` or `rw`, or `ar1_age` for an AR1 process across ages (`ar1(0 + age | year)`), or `ar1_age_year` for the 2D AR1 that links the years too (`ar1(ar1(0 + age | year))`). Those 2 need 1 estimated row per year and age, with `NA` on every axis.
- `add_transition()`: `transition_name` and `to`.

### Scales and special values

- Every module value is on the natural scale, such as `M = 0.2` and `steepness = 0.75`. Each form's rules give the scale it is estimated on (`transformation`) and its bounds (`lower` and `upper`). For example, `M` is estimated on the log scale and must be above 0, and `steepness` is estimated on the logit scale, above 0.2 and below 1 for Beverton-Holt, and below `steep_max` for Ricker. `initialize_fims()` stops on a value outside its bounds, or on an old label such as `log_M`, and moves the values to the scale they are estimated on. The model moves them back once, before the forms read them. `get_estimates()` reports natural values, with delta-method standard errors.
- `log_devs`, `log_r`, `log_survival_devs`, `log_numbers_at_age`, `expected_mean` and `deviation` rows are on the scale they are estimated on.
- Growth values are on the natural scale, and `initialize_fims()` moves them to the scale they are estimated on. That scale is log, with 3 exceptions. `increment_intercept` and `increment_slope` of the increment forms are not transformed, as the slope is below 0 when growth slows with length. An estimated `mean_length_old` is estimated as the log of `mean_length_old - mean_length_young`. An estimated `mean_length_young` below a constant `mean_length_old` is on the logit scale, above 0 and below `mean_length_old`. The delta-method SDs and correlations, such as `log_sd_mean_length_young`, keep the scale their labels name and are not moved. A process or prior formula writes growth with the same links as other labels, such as `log(growth_coefficient) ~ ...`, and `log(mean_length_old - mean_length_young) ~ ...` for an estimated `mean_length_old`. `initialize_fims()` stops when a process or prior is on a scale its value is not estimated on.
- A process formula names its target on the scale it is estimated on, such as `log(q) ~ 1 + ar1(1 | year)`. A label that is not transformed, such as `inflection_point`, has no link. `add_process()` writes the target's rows and its `sd` and `rho` rows on the natural scale, and its `expected_mean` and `deviation` rows on the scale of the link. The `target_label` of these rows is the target on that scale, such as `log_q`. An AR1 process across ages writes `rho_age`, and the 2D AR1 also `rho_year`, each from the same correlation. Their sd is the innovation sd, not the sd of each value that glmmTMB reports. `initialize_fims()` warns when a process estimates `sd` or `rho` with no prior and has 1 estimated value, or an estimated mean for each, as in `log(q) ~ sex + (1 | sex)`.
- A prior formula names its scale: `M ~ normal(0.2, 0.05)` scores M, and `log(M) ~ normal(log(0.2), 0.2)` scores log M. `initialize_fims()` stops on a mean on the natural scale outside the bounds of the value, such as `M ~ normal(log(0.2), 0.2)`, apart from a bound that is a growth length. The `meanlog` of `dlnorm` is on the log scale and is not checked. The prior's own rows keep its density's labels, such as `log_sd`. `fit_fims(jacobian = TRUE)` adds the log Jacobian of each prior on a natural value, for MCMC. The default, `FALSE`, is for a fit.
- `add_process()` with `cbind()` writes 1 `cholesky_correlation` row per pair of targets, named by the pair in `target_label`, such as `inflection_point:slope`. Its value x is a free value of `RTMB::unstructured()`, not a correlation: with 2 targets the correlation is x / sqrt(1 + x^2). Every target needs 1 estimated value in each of the same years, and a constant value stops. With 2 or more penalized (fixed effects) targets, `initialize_fims()` warns unless the correlation rows are constant or have a prior. Without either, the objective has no lower bound as a correlation goes to 1 or -1. With a prior, its sd sets how near 1 or -1 the estimate can go. `get_estimates()` reports each pair's correlation.
- `add_priors()` with `cbind()` writes 1 multivariate normal prior. Each target gets an `expected_mean` and a `log_sd` row with the distribution "Dmvnorm". Each pair gets 1 `cholesky_correlation` row with `distribution_type = "prior"` in the first target's module, with the free value a correlated process uses. `add_priors()` and `initialize_fims()` stop on a target with values by year or age. `add_priors()` also stops on a target with a process or a prior, and on a fleet with `:` in its name. A constant target is scored, and the prior acts on the other targets given its value.
- With axes, the values each category reads, 1 of each target of a multivariate normal prior, are 1 draw. A value that several categories share is scored once, and each other value is scored given it. Each value of a target must go with 1 value of every target with as many values or fewer, or `initialize_fims()` stops. M by sex and 1 k pass, but M by sex and q by area stop.
- `Fmort` starts at `exp(-3)`, estimated. Where the fleet caught nothing, a catch of 0 or retained and discarded catch both 0, it is fixed at `exp(-200)`, which makes F effectively 0. A retained or discarded catch of 0 alone keeps it estimated, with a warning. A fleet with no catch data takes no fish. Its rows are constant at `exp(-200)`, and `initialize_fims()` stops if they are estimated, have a prior or take another value.
- Rows with `module_name = "Data"`, such as `index_log_sd`, replace a value in the `uncertainty` formula, so it can be estimated. A row for a multinomial offset stops, because the offsets are not estimated.
- `spawning_fraction` and `recruitment_fraction` (Population), `recruitment_lag` (Recruitment), and `transition_fraction` (Transition, from the argument of the same name of `add_transition()`) are schedule inputs. Each is constant, as 1 row or 1 row per year. `recruitment_fraction` may have axis levels, and gives each category that recruits enter 1 time, such as a spring and a fall settlement. The others have `NA` on every axis. `initialize_fims()` stops otherwise. With no row, the lag is 1 and each fraction is 0, the year boundary.
- `Recruitment` rows have `NA` on every axis, as all categories share 1 stock-recruit curve. `initialize_fims()` stops otherwise.
- `first_bin`, `last_bin`, and `bin_width` of a `DoubleNormal` curve are constant, as they tie the curve to the bins. Each `last_bin` of a fleet's curve, at any axis level, is above each of its `first_bin` values. `initialize_fims()` stops otherwise (`check_double_normal_rows()`).

## Which row a category reads

- `NA` on an axis covers every level. A category reads the most specific row that covers it.
- `initialize_fims()` stops when 2 rows cover a category and neither is more specific. For example, with sex and area axes, a row for females in every area and a row for both sexes in area 1 both cover females in area 1.
- Rows with different `timing` or `age` never cover the same value.
- `proportion_female`, `recruitment_proportion`, `init_naa` and `log_numbers_at_age` take 1 category per row. `initialize_fims()` stops otherwise.
- A level in a parameter column that is not an axis stops `initialize_fims()`, as every category would read the row. `Fmort` rows may keep the levels of data columns FIMS does not read (see "F and the catch rows").
- In the data, `NA` on an axis is the sum over its levels.

### Rows by age

Only the values the model reads by age take an `age`. `M`, `proportion_female` and `discard_mortality` take 1 row with no age or 1 per model age, `sel_at_age` and `init_naa` take 1 per model age, and `log_survival_devs` and `log_numbers_at_age` (Population) take 1 per age above the youngest, plus group included. `initialize_fims()` stops on a module row with an `age` for any other value, such as a selectivity inflection point, a transition parameter or a growth value, with or without axes. Process and prior rows are checked against their target. A penalty on `numbers_at_age` or `unfished_numbers_at_age` has no target rows, so its rows take the model ages it scores. EWAA growth reads weight at age from the `weight_at_age` data rows, so its row has no age.

In a length-structured model, the same values take 1 row per population length bin, with the lower edge of the bin in `length` and `NA` in `age`. Rows with an age stop, and so do `log_survival_devs` and `log_numbers_at_age`.

In an age-structured model, a curve by length bin, such as `sel_at_age` of `AgeSpecific` with `dimension = "length"`, takes 1 row per length bin of its fleet, with the lower edge of the bin in `length`. `initialize_fims()` stops on a missing or extra bin, on such rows for a fleet with no length bins, and on a process or prior on them. Retention's `asymptote` and `discard_mortality` are not part of its curve, so they are not read by length bin: `asymptote` is 1 value or 1 per year, and `discard_mortality` is by age.

### Rows by year

A parameter's rows are all `NA` in `timing` or all by year. Rows by year cover every model year, and `initialize_fims()` stops when they do not, except in these cases:

- Recruitment deviations (`log_devs`) cover every model year after the first. With an InitialNumbers form that reads cohort deviations, they start in the first model year or up to the number of ages minus 2 years before it, 1 for each cohort in the first-year numbers at age except the plus group.
- Log recruitment (`log_r`) covers every model year after the first, with either InitialNumbers form, as its mean, the stock-recruit curve, reads the spawning biomass of the year before. `add_process(log_r ~ (1 | year), module_name = "Recruitment", data = data)` replaces every `log_devs` row and the default recruitment `sd` row with `log_r` rows at `NA`, and its process has no `expected_mean` row. The process keeps the recruitment sd unless `sd` gives another. `ar1(1 | year)` also takes the curve as its mean, and `rw(1 | year)` stops. Under Equilibrium the cohort `log_devs` rows are removed with a message, so every cohort deviation is 0 and the first year starts at the unfished age structure.
- With axes, the `Fmort` rows of 1 set of levels cover only the years with catch at those levels.
- Survival deviations (`log_survival_devs`) cover every model year after the first, as the first year's numbers come from the initial numbers. `add_process(log_survival_devs ~ (1 | age:year), module_name = "Population", data = data)` writes them at 0, with `NA` on every axis, and their process has mean 0 and no `expected_mean` row. `ar1(0 + age | year)` correlates them across ages, and `ar1(ar1(0 + age | year))` across years too. `initialize_fims()` stops on survival deviations with another `re_structure`, an `expected_mean` row, or a level on an axis or a `map_group`.
- States of numbers at age (`log_numbers_at_age`) cover every model year after the first, with 1 row per category. `add_process(log_numbers_at_age ~ (1 | age:year), module_name = "Population", data = data)` writes them at `NA`. Their process mean is the log of the numbers predicted from the year before, with the plus group's own survivors added, and has no `expected_mean` row. `ar1(0 + age | year)` and `ar1(ar1(0 + age | year))` correlate the differences from that mean, in a model with 1 category. `initialize_fims()` stops on states with `log_devs` rows in Recruitment, with survival deviations, with another `re_structure` or with an `expected_mean` row.
- 1 row of a density's own parameter, a data sd or a process or prior row, is 1 value whatever its timing.
- A penalty on a model quantity, such as `spawning_biomass` from `add_priors(module_name = "Population")`, has its own rows only in the years it scores, with the year in `timing` and, for `numbers_at_age` and `unfished_numbers_at_age`, the age in `age`. Each expected_mean row is 1 scored value. The rows have no fleet or axis level, as the penalty reads the population total. `initialize_fims()` stops on a year that is not a model year, an age that is not a model age, an age on a quantity by year, or a fleet or axis level.

A module parameter with 1 row and a timing, such as Catchability `q` with `timing = 5`, stops unless that timing is the only model year. Give it `timing = NA` for 1 value in every year, or 1 row per model year.

Growth values of `VonBertalanffySchnute` can be given by year, except the reference ages and the delta-method SDs and correlations. Length is then carried along cohorts: year y's values grow each cohort from year y to y + 1. A catch or survey at fraction f of year y uses each cohort's length after f of a year of growth on year y's values, so k in year y shows in that year's catch. In year y, the ages up to the young reference age a1 are on year y's curve, and so is the youngest age above a1 when a1 is not a model age, such as 1.5 (`?setup_default_Growth`). `initialize_fims()` stops when `mean_length_young` varies by year and an estimated `mean_length_old` has 1 row, or the reverse with `mean_length_young` on the logit scale, because the 1 row's length would change every year.

Growth values of `LinearGammaIncrement` and `LinearNormalIncrement` can be given by year, except `recruit_mean_length`, its spread, and `recruit_max_length`. Year y's increment and spread move the fish from year y to y + 1, by that year's growth matrix in a length-structured model and along cohorts in an age-structured model. In the first year of an age-structured model, every age is grown from the youngest on the first year's values.

## Axes

- `add_partition()` names the axes, once per model.
- `add_partition()` refuses the names FIMS uses in its own tables, such as `year`, `season`, `fleet`, `timing`, `observed` and `disposition`. The full list is `FIMS:::partition_reserved_names`.
- `setup_default_parameters()` runs before `add_partition()`, so it splits the `Fmort` rows by every data column FIMS does not read, except the names `add_partition()` refuses. If such a column is not an axis and splits these rows, `initialize_fims()` stops. Otherwise the schedule core warns that the column is ignored. The check reads the `Fmort` rows, not the data, so a column only in the parameters stops too.
- For example, if a `source` column is filled only on a fleet's total catch row in 1 year, in a model with a west and an east area and a west catch row that year, `setup_default_parameters()` writes 1 `Fmort` row with `NA` on the area and 1 for the west. If `source` is then removed from the parameters but not the data, the model builds with these rows. East reads the F of the row with `NA` on the area, and the schedule core only warns that `source` is ignored.
- In the schedule core, `initialize_fims()` stops unless all of these hold:
  - Every axis has a data column.
  - Weight, maturity, age-to-length, ageing-error and length-bin rows take `NA` on every axis.
  - Every fecundity row has a level on every axis, and every category has fecundity rows.

## F and the catch rows

- `setup_default_parameters()` writes 1 `Fmort` row per year and set of axis levels in that year's catch rows with `disposition` `NA`, or in its retained and discarded catch rows when the fleet has no catch rows with `disposition` `NA`. So retained catch by sex, with catch of both sexes, gives 1 row a year. Shares of the catch write no rows. In a year with a total row (`NA` on the axis) and rows by level, only the rows by level get one.
- A year with no catch data, which `FIMSFrame()` fills with -999, gets 1 estimated `Fmort` over the categories the fleet fishes.
- A fleet with catch gets 1 constant `Fmort_multiplier` row of 1. The multiplier scales the fleet's F in each category. With no row, the schedule core does not scale F.
- In the schedule core, a fleet fishes a category when a catch row of any `disposition`, other than a share, that covers it is not -999 and the category's multiplier is above 0. A composition or share of a fleet's catch where it fishes no category would be 0 / 0, so `initialize_fims()` stops. `initialize_fims()` stops unless all of these hold:
  - Every category the fleet fishes has `Fmort` in every year.
  - No `Fmort` is estimated where the fleet does not fish.
  - Each `Fmort` value covers at least 1 category with a multiplier of 1.
  - A multiplier is constant, from 0 to 1, with no timing.

## The core

- `FIMSFrame(model_type = )` says what structures the population, `"AgeStructured"` (the default) or `"LengthStructured"`. `initialize_fims()` builds the schedule core for either and records the model type in the model data. `get_model_type(data)` and `get_input(fit)[["model_data"]][["model_type"]]` return it.
- Each event reads biology at its own time: a fleet's catch and its compositions at the midpoint of its fishing window, an index or a survey composition at the survey's time, and spawning at `spawning_fraction`. The fish of age a at the start of the year are a + f years old at fraction f, so `VonBertalanffySchnute` length and weight at age and `Logistic` maturity are computed at a + f. Weight, maturity, and fecundity at age given as data are the same at any time of the year, and so are selectivity and retention by age, and `AgeSpecific` natural mortality. Numbers, biomass, and natural mortality that scales with weight stay at the start of the year.
- In an age-structured model, a selectivity or retention curve by length, s(l), reaches each age through the normal length at age of growth at each event's time. Selectivity at age is E[s(L) | a], by 40-node Gauss-Hermite quadrature, and a curve by length bin sums its integral over the fleet's bins. Retention at age is E[s r] / E[s]. The selected, retained, and discarded fish each have their own weight at age, E[p W] / E[p], and age-to-length key, which the fleet's catch weight and compositions read. A fleet's own `weight_at_age` rows still give its catch weight. A curve by length with growth that gives no length at age, such as `EWAA`, stops.
- In a length-structured model, fish grow once a year, at the end of the year. An increment form gives m(L), the mean length after 1 year of growth from length L, and a spread of lengths around it. Row i of the growth matrix is the share of the fish of bin i that grow into each bin, from the spread at the midpoint of bin i. The share below the upper edge of bin i stays in bin i, and the last bin holds every fish above its lower edge, so fish do not shrink and each row sums to 1. Recruit sizes follow the same rule, in the bins up to the one whose lower edge is `recruit_max_length`, a constant that must be a lower edge of the population bins.
- In an age-structured model, the same form gives the mean and SD of length at each age. The recruits' lengths are grown 1 year at a time: each year, the mean of m(L), and the variance of m(L) plus the mean variance of the spread, over the normal length at age, by 10-point Gauss-Hermite quadrature.
- Recruits enter each category at its `recruitment_fraction`, and a transition with a `transition_fraction` moves fish at that time. A `Logistic` transition at fraction t moves p(a + t) of the fish of age a. Recruits are labeled by the year they enter, and the first year's are the youngest age of the initial numbers. Numbers at age are at the start of the year, so the numbers at the youngest age are 0 there when recruits enter within the year.
- Unfished numbers, `Equilibrium` initial numbers, and the spawning output per recruit that the stock-recruit curve reads come from 1 recruit stepped through the first year's events with no fishing (`per_recruit()`). The unfished history is a 2nd schedule of every year's events, with R0 recruits and no fleets or states.
