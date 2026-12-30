# add_process() and add_priors(): blocks, processes by year, age or axis
# level, and priors, written into the parameter tibble. The formula forms are
# listed in the add_process() help page.
#
# The helpers only write rows. initialize_fims() builds the map and the
# densities from the tibble, so a hand-edited tibble works the same way.
# Columns used: map_group (rows with the same integer share 1 estimate),
# re_structure (iid, ar1, rw, ar1_age or ar1_age_year on the target rows) and
# target_label (on the hyperparameter rows expected_mean, sd, rho, rho_age,
# rho_year and cholesky_correlation).
#
# Estimation status: "not_estimated" is accepted as another name for
# "constant", and `estimation_status` for `estimation_type`. Both are
# written as estimation_type.

#' Add blocks or a process to 1 parameter
#'
#' Rules:
#' 1. The left side of the formula is the target `label`, keyed by
#'    `module_name` and `fleet`, on the scale the model estimates it: `log(q)`
#'    for q, which is estimated on the log scale, `logit(sel_at_age)` for
#'    selectivity at age, and `inflection_point` for a label that is not
#'    transformed. Any other scale stops. The process, its `expected_mean`
#'    and its blocks are on that scale, and the `target_label` of its own
#'    rows names the target on that scale, such as `log_q`. A growth
#'    parameter is written the same way, such as `log(growth_coefficient)`.
#'    A process on an estimated `mean_length_old` is written
#'    `log(mean_length_old - mean_length_young)` (see Details). `cbind()` on
#'    the left names several targets whose deviations are correlated (see
#'    Details).
#' 2. 1 call per target. A second call is an error.
#' 3. Formula variables are the target's index columns: `year` (from
#'    `timing`) and `age`. A random term groups by `year`, `age` or
#'    `age:year`. With a partition, it can also group by axis levels, such as
#'    `(1 | area)` or `(1 | sex:year)` (see Details). Any other name in the
#'    fixed term, such as `SST` in `log(q) ~ 1 + SST`, is a covariate (see
#'    Details).
#' 4. With no random term, the fixed term says which rows share 1 estimate.
#'    With a random term, it defines the `expected_mean` the process values
#'    vary around, and each estimated row is its own process value. `0 +`,
#'    as in `log(q) ~ 0 + ar1(1 | year)`, leaves the `expected_mean` out, so
#'    the values vary around 0. The random term can group rows more coarsely
#'    than they are, such as 1 deviation per year shared by every age of M at
#'    age, or shared by both sexes. The deviations are then rows of their own
#'    (`deviation`), and each value of the target is its `expected_mean` plus
#'    the deviation of its group, so the target's rows are `derived`. The
#'    model computes each derived value, so its `value` is `NA`.
#'    [initialize_fims()] stops if a derived row has a number or another
#'    estimation type. Set start values on the `expected_mean` and
#'    `deviation` rows instead.
#' 5. `estimation_type` of the target's rows, or of its estimated rows when
#'    some are constant: "random_effects" (integrated, the default with a
#'    random term) or "fixed_effects" (penalized).
#' 6. `sd` and `rho` are lists with `value` and `estimation_type`.
#' 7. For `rw()`, the first estimated row (usually the first year or the
#'    first age) is a fixed effect and there is no `expected_mean`. That row
#'    has no density term, so `initialize_fims()` stops when it is a random
#'    effect. Set constant rows before `add_process()`, not after.
#' 8. Rows that share 1 estimate start from the mean of their values. With a
#'    random term, each `expected_mean` starts from the mean of the estimated
#'    values in its block, and the process values keep their own starting
#'    values.
#' 9. A constant row, such as `Fmort` at exp(-200) in a year with no catch,
#'    or the oldest age of `AgeSpecific` selectivity, is not part of the
#'    process. The process keeps it constant and leaves it out of its
#'    density, whatever its `distribution_type`. Blocks with no random term,
#'    and a random term shared across rows by age, axis level or flow, cannot
#'    mix constant and estimated rows.
#' 10. An AR1 process or random walk steps across constant rows. Across k
#'    steps the random walk SD is sd * sqrt(k), and the AR1 correlation is
#'    rho^k with conditional SD sd * sqrt((1 - rho^(2k)) / (1 - rho^2)). k is
#'    the difference of the years or ages. `initialize_fims()` warns when a
#'    process with constant rows estimates its mean, sd or rho, because the
#'    constant rows do not inform them.
#' 11. A process on 1 estimated value, or with an estimated mean for each
#'    estimated value, such as `log(q) ~ factor(year) + (1 | year)` or
#'    `log(q) ~ sex + (1 | sex)`, is allowed, but an estimated sd can then go
#'    to 0. `initialize_fims()` warns when such a process estimates its sd or
#'    rho with no prior on them, and points to [sanity_fims()]. With its mean,
#'    sd and rho constant, an
#'    iid or AR1 process on 1 value is a penalty on that value. A random walk
#'    on 1 value has no density term.
#' 12. A prior ([add_priors()]) still scores a constant value, so a
#'    likelihood profile, which holds the profiled value constant, keeps the
#'    prior. [run_fims_likelihood()] profiles only a parameter with 1 row,
#'    so it cannot profile a value of a process. `input[["map"]]` cannot
#'    change which values of a process are constant. Change `estimation_type`
#'    in the parameter tibble instead.
#'
#' @details
#' The formula describes 1 parameter, the target. Its right side has a fixed
#' term, a random term, or both:
#' - `log(q) ~ cut(year, c(-Inf, 10, 20, Inf))`: 3 time blocks.
#' - `inflection_point ~ cut(year, c(-Inf, 15, Inf)) + ar1(1 | year)`: an AR1
#'   process around 2 block means.
#' - `log(q) ~ 1 + (1 | year)`: an iid process around 1 mean.
#' - `log(M) ~ 1 + (1 | year)`: 1 M per year for every age. On M given by
#'   age, the 1 mean starts from the mean of the values given.
#' - `log(M) ~ cut(age, c(-Inf, 1, Inf)) + (1 | age:year)`: an iid process by
#'   age and year.
#' - `log(M) ~ 1 + ar1(0 + age | year)`: an AR1 process across the ages of
#'   each year, with the years independent, as the term is in glmmTMB.
#' - `log(M) ~ 1 + ar1(ar1(0 + age | year))`: the 2D AR1 by age and year. The
#'   outer `ar1()` links the years with an AR1 process too.
#' - `log(M) ~ factor(age) + (1 | year)` on M given by age: 1 mean per age, and
#'   1 deviation per year shared by every age, so each year's deviation
#'   scales M at every age by the same factor. To keep the M at age given,
#'   set the `expected_mean` rows constant. On M given by age and year, each
#'   mean starts from the mean over years.
#' - `log(q) ~ rw(1 | year)`: a random walk.
#' - `logit(sel_at_age) ~ rw(1 | age)`: a random walk from each age to the
#'   next, for `AgeSpecific` selectivity. `(1 | age)` and `ar1(1 | age)`
#'   give iid and AR1 processes by age.
#' - `log(growth_coefficient) ~ (1 | year)` with `module_name = "Growth"`,
#'   `estimation_type = "fixed_effects"` and a constant `sd`, as
#'   `sd = list(value = 0.1, estimation_type = "constant")`: log k of von
#'   Bertalanffy growth by year around 1 mean, with length carried along
#'   cohorts (see [setup_default_Growth()]). The mean and sd are on the log
#'   scale. As random effects, k by year can take a lot of memory to build,
#'   because k in 1 year changes the length keys of every later year.
#'
#' L1 is `mean_length_young` and L2 is `mean_length_old`. The scale of each
#' follows how both are estimated. An estimated L2 is L1 plus a difference
#' estimated on the log scale. Its process is on
#' `log(mean_length_old - mean_length_young)`, and `log(mean_length_old)`
#' stops. An estimated L1 below a constant L2 is on the logit scale, above 0
#' and below L2, and its process is on `logit(mean_length_young)`. Otherwise
#' L1 is on `log(mean_length_young)`. Set the estimation of both lengths
#' before `add_process()`. A process or blocks by year on L1 with an
#' estimated L2 need L2 by year too: add the process on L2 first, or give
#' `mean_length_old` 1 row per model year before `add_process()`. Rows that
#' share 1 estimate through `map_group` keep L2 - L1 the same every year, not
#' L2. To keep L2 the same, hold it constant, which puts L1 on the logit
#' scale. The `target_label` of the rows the process adds names the target
#' on its scale, such as `log_growth_coefficient` or
#' `log_difference_mean_length_old`.
#'
#' With a partition, the axes are variables too:
#' - `log(M) ~ sex`: 1 M per sex.
#' - `inflection_point ~ sex + (1 | year)`: 1 inflection point per sex, and 1
#'   deviation per year shared by both sexes, so the gap between them is the
#'   same every year. `(1 | sex:year)` gives each sex its own deviations.
#' - `logit_probability ~ from + (1 | from:year)` on a transition: 1 mean per
#'   level fish move from, and 1 deviation per from level and year. `from` and
#'   `to` are the levels of the transition's flows.
#' - `log(init_naa) ~ 1 + ar1(1 | age)` on initial numbers by sex: 1 deviation
#'   per age shared by both sexes, so both have 1 shape by age.
#' - `log(q) ~ 1 + (1 | area)` on a survey in 2 areas: 1 q per area, a
#'   shared mean plus an iid deviation for each area, the same in every year.
#'   `(1 | sex:area)` gives each category its own deviation.
#'
#' A random term shared across levels is iid, or an AR1 process by year or
#' by age alone. Levels have no order, so a random term by levels alone can
#' only be iid. Random walks across levels, and AR1 processes by level and
#' year, are not supported.
#'
#' With 2 or 3 levels, the data say little about the sd of their
#' deviations, and an estimated sd can go to 0. Hold it constant, for
#' example with `sd = list(value = 0.3, estimation_type = "constant")`. The
#' process then acts much like a prior on how far the levels differ: a
#' smaller sd pulls them closer together.
#'
#' These breaks fit data with years 1 to 30, as in `data_big`. When the data
#' use calendar years, `year` is a calendar year, e.g.,
#' `cut(year, c(-Inf, 2000, Inf))`.
#'
#' A fixed term is a function of the year, age and levels of each row, such
#' as `cut(year, breaks)`, so a vector of blocks in row order stops. To set
#' blocks from your own years, such as regime shifts, add a 0/1 covariate to
#' the data. `log(q) ~ 1 + late`, with `late` 1 after year 15, fits the same
#' as `log(q) ~ cut(year, c(-Inf, 15, Inf))`.
#'
#' A covariate, such as sea surface temperature (SST), has 1 value per year,
#' given as data rows with `type = "covariate"` and its name in `fleet` (see
#' [FIMSFrame()]). It adds 1 coefficient row, labeled by its name, on the
#' scale of the target and starting at 0:
#' - `log(q) ~ 1 + SST`: log q in each year is its mean plus the coefficient
#'   times the SST of that year.
#' - `log(q) ~ 1 + SST + ar1(1 | year)`: the same, plus an AR1 deviation by
#'   year for the variation SST does not explain.
#' - `log_devs ~ 0 + SST + (1 | year)` with `module_name = "Recruitment"`:
#'   each recruitment deviation is the coefficient times SST plus an iid
#'   deviation with mean 0.
#'
#' The target then has 1 `derived` row per year, and its deviations are rows
#' of their own (`deviation`), as in rule 4. The coefficient's
#' `target_label` names the target, such as `log_q`. Several covariates add
#' 1 coefficient each, as in `log(q) ~ 1 + SST + NAO`. FIMS uses the values
#' as given. Standardized values, with mean 0 and sd 1, make the
#' coefficient the change in the target, on its scale, for 1 sd of the
#' covariate. A covariate is a bare name: transform it, as `log(SST)` or
#' `scale(SST)`, in the data. The values are exact, so [initialize_fims()]
#' stops when a year of the target has none. With Equilibrium initial
#' numbers, `log_devs` start before the first model year, so the covariate
#' needs those years too. A covariate cannot be used with `rw()` or
#' `cbind()`, on a target with some constant values, on a growth parameter,
#' or on a target whose mean the model sets: `log_r`, `log_numbers_at_age`
#' and `log_survival_devs`. Covariates by age, and covariates with missing
#' years or measurement error, are not implemented.
#'
#' A process on `log_devs` with `module_name = "Recruitment"`, such as
#' `log_devs ~ 0 + ar1(1 | year)` or `log_devs ~ 0 + SST + (1 | year)`,
#' replaces the default recruitment process, with a message. The default is
#' an iid process with mean 0 and the default recruitment `sd` row. As for
#' `log_r`, the new process keeps the value and estimation type of that row
#' unless `sd` is given. A prior on that row stops. Add it after
#' `add_process()`, as `add_priors(log(log_devs_sd) ~ normal(...),
#' module_name = "Recruitment")`. With no random term, as
#' `log_devs ~ 0 + SST`, the process has no sd, so the row is removed, and
#' giving `sd` stops. Each deviation is then the covariate's effect alone.
#'
#' `cbind()` on the left puts 1 process on several parameters of 1 module
#' and fleet, whose deviations in each year are correlated:
#' - `cbind(inflection_point, slope) ~ 1 + (1 | year)`: each year's
#'   deviations of the 2 parameters from their means are bivariate normal.
#'   Each parameter has its own mean and its own `sd` row, as with 1 call
#'   per parameter.
#' - `cbind(log(mean_length_young), log(mean_length_old - mean_length_young),
#'   log(growth_coefficient)) ~ (1 | year)` with `module_name = "Growth"`:
#'   correlated deviations of L1, L2 and k, each on the scale the model
#'   estimates it on (rule 1). L1 by year needs L2 by year, so the process on
#'   L2 is written first.
#'
#' The correlations come from `cholesky_correlation` rows, 1 per pair of
#' parameters, such as `inflection_point:slope` in `target_label`. They start
#' at 0, where the process is the same as 1 iid process per parameter. A
#' row's value x is a free value of [RTMB::unstructured()], not a
#' correlation. With 2 parameters the correlation is `x / sqrt(1 + x^2)`, so
#' x = 0.75 is a correlation of 0.6. With 3 or more, the values of x fill
#' the lower triangle of a lower triangular L with 1s on its diagonal, and
#' the correlations are those of L L', so each pair's correlation depends on
#' every row: `RTMB::unstructured(3)$corr(x)` gives them for the 3 values of
#' x in the order add_process() writes them (a:b, a:c, b:c). The model
#' matches rows to pairs by `target_label`. [get_estimates()] reports x on
#' each row, and each pair's correlation, with its standard error, on a row
#' labeled `inflection_point:slope_correlation`. To set the correlations,
#' set the rows' `value` and `estimation_type` before [initialize_fims()]. A
#' prior on a row is a prior on x. Only `(1 | year)` is supported, so every
#' parameter needs 1 estimated value in each of the same years. `ar1()` and
#' `rw()` with `cbind()` are not supported. With 2 or more penalized (fixed
#' effects) parameters, [initialize_fims()] warns unless the correlation rows
#' are constant or have a prior. The prior's sd then sets how near 1 or -1
#' the estimate can go. In simulation tests with 30 years of data, yearly
#' fixed effects of other parameters, such as `Fmort`, pulled the
#' estimate of a correlation toward 1. Check an estimated correlation by
#' simulation, and give it a prior or hold it constant.
#'
#' An AR1 process across ages writes a `rho_age` row, and the 2D AR1 also a
#' `rho_year` row, each starting from `rho`. 2 values k ages and
#' j years apart then have correlation rho_age^k * rho_year^j.
#'
#' Their sd is the innovation sd: the sd of e, the part of each value that its
#' neighbors do not predict. With x the deviation from the mean in year y and
#' age a, x[y, a] = rho_age x[y, a - 1] + rho_year x[y - 1, a] -
#' rho_age rho_year x[y - 1, a - 1] + e. The sd of each value is then
#' sd / sqrt((1 - rho_age^2) * (1 - rho_year^2)). glmmTMB's `ar1()` gives the
#' sd of each value instead.
#'
#' Both forms work on any target with 1 row per year and age, such as `M`
#' or `log_survival_devs`. Each value must be estimated, with `NA` on every
#' axis. Other glmmTMB structures, such as `us()`, and `rw()` around
#' `0 + age | year` are not implemented.
#'
#' A process by age is for a target with 1 row per age and no years, such as
#' `sel_at_age`, `init_naa`, or the default `M`, which it gives 1 row per
#' age. Give `data` for the model's ages, e.g.,
#' `add_process(parameters, log(M) ~ 1 + (1 | age), module_name =
#' "NaturalMortality", data = data)`. Use `(1 | age:year)` for an iid process
#' by age and year.
#' With `estimation_type = "fixed_effects"` and a constant SD, a random walk
#' by age is a smoothness penalty on the differences between neighboring
#' ages. A penalty with weight w, `w * sum(diff(x)^2) / 2`, equals the
#' negative log density of a random walk with SD 1 / sqrt(w), up to a
#' constant.
#'
#' On `sel_at_age` the process is on the logit scale.
#' [GMACS](https://github.com/GMACS-project/GMACS_Assessment_code), the
#' size-structured model used for Alaska crab assessments, penalizes
#' differences in log selectivity instead. The 2 are close where selectivity
#' is small. Near 1, a small change in selectivity is a large logit
#' difference but almost no log difference, so the logit penalty is much
#' stronger there.
#'
#' `log_survival_devs ~ (1 | age:year)` with `module_name = "Population"` and
#' `data` adds survival process error. The survival of each cohort from 1
#' year to the next is exp(-Z) times exp(deviation), with Z the total
#' mortality. The deviations are normal with mean 0 and the process sd.
#' With every deviation at 0 the model is the one without them.
#' `ar1(0 + age | year)` correlates the deviations of neighboring ages in a
#' year, and `ar1(ar1(0 + age | year))` those of neighboring years too.
#'
#' The tibble has no rows for survival deviations, so `add_process()` writes
#' 1 per year from the 2nd model year and per age above the youngest, each 0.
#' The plus group, the oldest age, holds all older fish, and its deviation
#' multiplies its own survivors and the fish ageing into it. Each row has
#' `NA` on every axis, so every category has the same deviation. With
#' `(1 | age:year)`, set a row constant after `add_process()` to leave it out
#' of the process.
#'
#' There is no `expected_mean`, because a mean deviation would be confounded
#' with M. There is no bias correction either. That term, -sd^2/2, would
#' make the mean of exp(deviation) 1. Without it, a deviation of 0 gives the
#' median survival, as for recruitment `log_devs`.
#'
#' As random effects, survival deviations add 1 value per year and age, which
#' takes memory and time to fit. With an estimated sd, start from the
#' estimates of a fit without them. From the default start values, a fit to
#' `data_big` settled at a worse optimum.
#'
#' `log_r ~ (1 | year)` with `module_name = "Recruitment"` and `data` writes
#' recruitment another way. A random effect is an estimated value that the
#' model integrates out. By default the random effects are `log_devs`, the
#' log deviations of recruitment from the stock-recruit curve, normal with
#' mean 0 and the process sd. Recruitment is the curve times exp(`log_devs`).
#' With `log_r` the random effect is log recruitment itself, normal around
#' the log of the curve with the same sd. With Free initial numbers, these
#' are 2 ways to write the same model.
#'
#' The process replaces every `log_devs` row and the default recruitment
#' `sd` row, with a message. It writes 1 `log_r` row per year from the
#' 2nd model year, with value `NA`, and an `sd` row. `log_devs` and
#' `log_r` share 1 recruitment sd, so without `sd` the new row keeps the
#' value and estimation type of the default row. A given `sd` replaces them.
#' A prior on a removed row stops. Add it after `add_process()`, as
#' `add_priors(log(log_r_sd) ~ normal(...), module_name = "Recruitment")`.
#' There is no `expected_mean` row: the curve is the mean, also with
#' `ar1(1 | year)`. `rw(1 | year)` stops, because a random walk has no mean
#' and would not follow the curve.
#'
#' [initialize_fims()] starts each `NA` value of `log_r` at the curve. The
#' start is then the model with no recruitment deviations. A number given in
#' place of `NA` is kept. The tibble keeps `NA`.
#'
#' With Equilibrium initial numbers, the default `log_devs` rows up to the
#' first model year are the deviations of the cohorts in the first-year
#' numbers at age. `add_process()` removes them with a message. `log_r`
#' cannot give them, because the curve reads the spawning biomass of the
#' year before, and the model has none before the first year. Every cohort
#' deviation is then 0, so the first year starts at the unfished age
#' structure. With `log_devs`, the same model holds those rows constant at
#' 0. To estimate the first-year numbers at age, use
#' `setup_default_parameters(data, initial_numbers = "Free")`.
#'
#' `log_numbers_at_age ~ (1 | age:year)` with `module_name = "Population"`
#' and `data` writes survival process error as the states of a state-space
#' model, as in SAM and WHAM. The log numbers at each age above the
#' youngest, from the 2nd model year, are random effects, the states. Each
#' state is normal around the log of the numbers the model predicts from
#' the year before, N(a - 1, y - 1) exp(-Z(a - 1, y - 1)), with the process
#' sd. The prediction for the plus group adds its own survivors. The model
#' then carries the states forward in place of the predictions.
#' `ar1(0 + age | year)` and `ar1(ar1(0 + age | year))` correlate the
#' differences between the states and their predictions, as for survival
#' deviations.
#'
#' Without sexes or areas, a state is its prediction times exp(deviation),
#' so the states and `log_survival_devs` are 2 ways to write 1 model, with
#' the same sd. The states are much faster to fit, because each state
#' depends only on the states and recruitment of the year before. That
#' needs log recruitment itself as the random effects (`log_r`), in place
#' of `log_devs`: add `log_r ~ (1 | year)` first. With `log_devs`,
#' recruitment would come from the spawning biomass of the year before, so
#' each state would depend on the states of 2 years before, and
#' [initialize_fims()] stops. The states cannot be used with
#' `log_survival_devs`.
#'
#' The tibble has no rows for the states, so `add_process()` writes 1 per
#' category, year from the 2nd model year and age above the youngest, each
#' `NA`. [initialize_fims()] starts each `NA` value at its prediction, so the
#' start is the model with no process error. The youngest age comes from
#' `log_r`. With axes, each category has its own states, and the prediction
#' includes the fish that moved into the category. An AR1 needs a model with
#' 1 category.
#'
#' Fit the model without process error first, and start the states from its
#' estimates with [update_parameters()]. From the default start values, fits
#' to data simulated from `data_big` can reach a worse optimum.
#'
#' On `init_naa` the plus group is part of the process, so the step from
#' the age before it into the plus group is penalized like any other step. A
#' small SD pulls the numbers at those 2 ages toward each other.
#'
#' An estimated process SD on `sel_at_age` needs selectivity that is
#' not near 1 at most ages. Near 1, the data hardly inform the logit values,
#' so the SD and those values can drift together. For such a curve, hold the
#' SD constant with `sd = list(value = 0.5, estimation_type = "constant")`.
#'
#' @param parameters The parameter tibble.
#' @param formula `target ~ fixed term + random term`, or
#'   `cbind(target_1, target_2) ~ 1 + (1 | year)` for correlated deviations.
#'   See Details for the forms.
#' @param module_name,fleet Which module the target belongs to.
#' @param transition_name The transition the target belongs to, when
#'   `module_name` is `"Transition"`.
#' @param estimation_type,estimation_status Estimation type of the target's
#'   rows when there is a random term, or of its estimated rows when some are
#'   constant.
#' @param sd,rho Starting value and estimation type of the process SD (on the
#'   natural scale, > 0) and AR1 correlation (above -1 and below 1). Each
#'   rho of an AR1 process across ages starts from `rho`. Both describe the
#'   values of a random term, so `add_process()` stops when either is given
#'   and the formula has no random term, as in `log(M) ~ 1` or
#'   `log(q) ~ 1 + SST`. Only an AR1 term has a rho, so `add_process()` also
#'   stops when `rho` is given with a term that has no rho: an iid term such
#'   as `(1 | year)`, a random walk such as `rw(1 | year)`, or `cbind()`.
#' @param data A FIMSFrame or a data frame that FIMSFrame() accepts, read
#'   for the model ages when the formula uses age and the target has 1 row
#'   for all ages, such as the default `M`. Without it, the ages come from
#'   the rows of `parameters`. With Equilibrium initial numbers no row may
#'   have an age, and `add_process()` stops. `log_survival_devs`,
#'   `log_numbers_at_age` and `log_r` with no rows need it for the model
#'   years and ages.
#' @return The parameter tibble with the target's rows replaced and the
#'   process's hyperparameter rows added.
#' @keywords setup_default_parameters
#' @export
#' @examples
#' \dontrun{
#' parameters <- setup_default_parameters(FIMSFrame(data_big))
#' # An AR1 process on survey catchability
#' parameters |>
#'   add_process(log(q) ~ 1 + ar1(1 | year),
#'     module_name = "Catchability", fleet = "survey1"
#'   )
#' # Fishing mortality in 2 time blocks
#' parameters |>
#'   add_process(log(Fmort) ~ cut(year, c(-Inf, 15, Inf)),
#'     module_name = "Fleet", fleet = "fleet1"
#'   )
#' # Smooth age-specific survey selectivity: a penalized random walk by age.
#' # The oldest age stays constant and is left out of the random walk. The
#' # other ages can settle below it, and q then takes up the scale.
#' parameters |>
#'   dplyr::filter(!(module_name == "Selectivity" & fleet == "survey1")) |>
#'   dplyr::bind_rows(
#'     setup_default_Selectivity(
#'       data = FIMSFrame(data_big), fleet = "survey1",
#'       module_type = "AgeSpecific"
#'     )
#'   ) |>
#'   add_process(logit(sel_at_age) ~ rw(1 | age),
#'     module_name = "Selectivity", fleet = "survey1",
#'     estimation_type = "fixed_effects",
#'     sd = list(value = 0.5, estimation_type = "constant")
#'   )
#' # A survey in 2 areas: each area's log q is a shared mean plus an area
#' # deviation. The constant sd sets how far the 2 are expected to differ on
#' # the log scale. The survey index needs rows by area.
#' parameters |>
#'   add_partition(area = c("west", "east")) |>
#'   add_process(log(q) ~ 1 + (1 | area),
#'     module_name = "Catchability", fleet = "survey1",
#'     sd = list(value = 0.3, estimation_type = "constant")
#'   )
#' # Survival process error on numbers at age, with an sd of 0.2
#' parameters |>
#'   add_process(log_survival_devs ~ (1 | age:year),
#'     module_name = "Population", data = FIMSFrame(data_big),
#'     sd = list(value = 0.2, estimation_type = "constant")
#'   )
#' # Survival process error as the states of numbers at age, with log
#' # recruitment as the random effects, started from a fit without process
#' # error. data_big has almost no survival process error, so the sd is held.
#' data <- FIMSFrame(data_big)
#' with_log_r <- parameters |>
#'   add_process(log_r ~ (1 | year), module_name = "Recruitment", data = data)
#' fit <- with_log_r |>
#'   initialize_fims(data) |>
#'   fit_fims()
#' with_log_r |>
#'   add_process(log_numbers_at_age ~ (1 | age:year),
#'     module_name = "Population", data = data,
#'     sd = list(value = 0.1, estimation_type = "constant")
#'   ) |>
#'   update_parameters(fit)
#' # Log recruitment as random effects around the stock-recruit curve, with
#' # an AR1 process by year
#' parameters |>
#'   add_process(log_r ~ ar1(1 | year),
#'     module_name = "Recruitment", data = FIMSFrame(data_big),
#'     sd = list(value = 0.5, estimation_type = "fixed_effects")
#'   )
#' # Fishery selectivity whose inflection point and slope vary by year with
#' # correlated deviations. The correlation is estimated from 0.
#' parameters |>
#'   add_process(cbind(inflection_point, slope) ~ 1 + (1 | year),
#'     module_name = "Selectivity", fleet = "fleet1"
#'   )
#' # A covariate, here made-up standardized SST. It starts in year -9, the
#' # first recruitment deviation of the Equilibrium initial numbers.
#' sst <- data.frame(
#'   type = "covariate", fleet = "SST", timing = -9:30,
#'   observed = as.vector(scale(sin(-9:30 / 3)))
#' )
#' data_sst <- FIMSFrame(dplyr::bind_rows(data_big, sst))
#' # Survey log q that changes with SST, with AR1 deviations by year
#' setup_default_parameters(data_sst) |>
#'   add_process(log(q) ~ 1 + SST + ar1(1 | year),
#'     module_name = "Catchability", fleet = "survey1"
#'   ) |>
#'   initialize_fims(data_sst) |>
#'   fit_fims()
#' # Recruitment deviations that change with SST
#' setup_default_parameters(data_sst) |>
#'   add_process(log_devs ~ 0 + SST + (1 | year), module_name = "Recruitment")
#' }
add_process <- function(parameters,
                        formula,
                        module_name,
                        fleet = NA_character_,
                        transition_name = NA_character_,
                        estimation_type = "random_effects",
                        estimation_status = NULL,
                        sd = list(value = 1, estimation_type = "fixed_effects"),
                        rho = list(value = 0, estimation_type = "fixed_effects"),
                        data = NULL) {
  # Read before sd and rho are changed below, as missing() is only reliable
  # until then.
  is_sd_given <- !missing(sd)
  is_rho_given <- !missing(rho)
  if (!is.null(estimation_status)) {
    estimation_type <- estimation_status
  }
  if (!is.null(data) && !methods::is(data, "FIMSFrame")) {
    data <- FIMSFrame(data)
  }
  estimation_type <- standard_estimation_type(estimation_type)
  # The sd and rho lists take estimation_status or estimation_type, with
  # fixed effects by default.
  sd[["estimation_type"]] <- standard_estimation_type(
    sd[["estimation_status"]] %||% sd[["estimation_type"]] %||% "fixed_effects"
  )
  rho[["estimation_type"]] <- standard_estimation_type(
    rho[["estimation_status"]] %||% rho[["estimation_type"]] %||%
      "fixed_effects"
  )
  parameters <- add_process_columns(parameters)
  # The axes are formula variables, not covariates.
  axes <- partition_axes(parameters)
  left <- if (length(formula) == 3) formula[[2]]
  is_correlated <- is.call(left) && identical(left[[1]], as.name("cbind"))
  # The sd and rho belong to a random term, so without one write_process()
  # writes no sd or rho row. It writes rho rows only for an AR1 term
  # (process_rho_labels), and cbind() is iid only. Checked before any rows
  # are written or replaced.
  given_arguments <- c("sd", "rho")[c(is_sd_given, is_rho_given)]
  random_term <- if (length(given_arguments) > 0) {
    parse_process_formula(formula, axes)[["random"]]
  }
  if (length(given_arguments) > 0 && is.null(random_term)) {
    cli::cli_abort(c(
      "x" = "{.arg {given_arguments}} {?is/are} given, but the formula
      {.code {deparse1(formula)}} has no random term.",
      "i" = "{.arg sd} is the spread of the values of a random term, such as
      {.code (1 | year)}, around their mean, and {.arg rho} is their
      correlation in an AR1 term, such as {.code ar1(1 | year)}.",
      "i" = "Remove {.arg {given_arguments}}, or add a random term to the
      formula."
    ))
  }
  if (is_rho_given &&
    !random_term[["structure"]] %in% names(process_rho_labels)) {
    cli::cli_abort(c(
      "x" = "{.arg rho} is given, but the formula {.code {deparse1(formula)}}
      has no AR1 term.",
      "i" = "Only an AR1 term, such as {.code ar1(1 | year)}, has a
      {.arg rho}, the correlation between neighboring values. An iid term,
      such as {.code (1 | year)}, and a random walk, such as
      {.code rw(1 | year)}, have none.",
      "i" = if (is_correlated) {
        "{.code cbind()} takes only an iid term. The correlations between its
        targets are its {.val cholesky_correlation} rows. Remove {.arg rho}."
      } else {
        "Remove {.arg rho}, or use an AR1 term."
      }
    ))
  }
  if (is_correlated) {
    return(add_correlated_process(
      parameters, formula, module_name, fleet, transition_name,
      estimation_type, sd, rho, data
    ))
  }
  # Survival deviations and the states of numbers at age have no default
  # rows, and log_r replaces the default log_devs, so their processes write
  # their rows.
  if (identical(module_name, "Population") && length(formula) == 3 &&
    identical(formula[[2]], as.name("log_survival_devs"))) {
    parameters <- add_survival_deviation_rows(
      parameters, parse_process_formula(formula, axes), data
    )
  }
  if (identical(module_name, "Population") && length(formula) == 3 &&
    identical(formula[[2]], as.name("log_numbers_at_age"))) {
    parameters <- add_log_numbers_at_age_rows(
      parameters, parse_process_formula(formula, axes), data
    )
  }
  if (identical(module_name, "Recruitment") && length(formula) == 3 &&
    deparse1(formula[[2]]) %in% c("log_r", "log_devs")) {
    # log_devs and log_r are 2 ways to write 1 model with 1 recruitment sd.
    # Without `sd`, a process on either keeps the sd of the default
    # recruitment sd row, which it removes.
    is_default_sd <- parameters[["module_name"]] %in% "Recruitment" &
      parameters[["label"]] %in% "sd" & is.na(parameters[["target_label"]])
    keeps_sd <- !is_sd_given && sum(is_default_sd) == 1
    if (keeps_sd) {
      sd <- list(
        value = parameters[["value"]][is_default_sd],
        estimation_type = parameters[["estimation_type"]][is_default_sd]
      )
    }
    parameters <- if (identical(formula[[2]], as.name("log_r"))) {
      add_log_r_rows(
        parameters, parse_process_formula(formula, axes), data, keeps_sd
      )
    } else {
      replace_default_log_devs_process(
        parameters, keeps_sd,
        has_random = !is.null(parse_process_formula(formula, axes)[["random"]])
      )
    }
  }
  # The target is its label, with the link of the scale it is estimated on,
  # such as log(q) (check_process_link()). The scale of a growth parameter
  # follows how L1 and L2 are estimated (growth_process_label()).
  working_label <- NULL
  link <- NULL
  if (length(formula) == 3) {
    target <- formula_target(formula[[2]], "process")
    formula[[2]] <- as.name(target[["label"]])
    link <- target[["link"]]
    if (identical(module_name, "Growth")) {
      working_label <- growth_process_label(
        parameters, target[["label"]], link
      )
      link <- NULL
    }
  }
  process <- check_process(
    parameters, formula, module_name, fleet, estimation_type, sd, rho,
    transition_name, data, link
  )
  parameters <- write_process(parameters, process, estimation_type, sd, rho)
  if (!is.null(working_label)) {
    parameters <- growth_process_rows(parameters, process, working_label)
  }
  parameters
}

#' Check a process request and find the rows it writes
#'
#' Stops with a message for any request the model cannot fit. The checks
#' need the target's rows by year and the time block of each row, so this
#' also returns them for write_process().
#'
#' @inheritParams add_process
#' @return A list with the `target` label, `is_target` (its rows in
#'   `parameters`), the parsed `formula_terms`, the target's `rows` (1 per
#'   year when the formula uses year) and the `group` (time block) of each
#'   row.
#' @noRd
check_process <- function(parameters, formula, module_name, fleet,
                          estimation_type, sd, rho,
                          transition_name = NA_character_, data = NULL,
                          link = NULL) {
  formula_terms <- parse_process_formula(formula, partition_axes(parameters))
  # The sd is estimated on the log scale and rho on the logit scale, which
  # are finite only for an sd above 0 and a rho between -1 and 1. They are
  # checked only when the formula uses them.
  random_term <- formula_terms[["random"]]
  if (!is.null(random_term) &&
    (!is_single_number(sd[["value"]]) || sd[["value"]] <= 0)) {
    cli::cli_abort(c(
      "x" = "The process sd is {.val {sd[['value']]}}.",
      "i" = "The sd must be 1 number > 0, because it is estimated on the log
      scale.",
      "i" = "Give it as {.code sd = list(value = 0.5)}."
    ))
  }
  if (isTRUE(random_term[["structure"]] %in% names(process_rho_labels)) &&
    (!is_single_number(rho[["value"]]) || abs(rho[["value"]]) >= 1)) {
    cli::cli_abort(c(
      "x" = "The process rho is {.val {rho[['value']]}}.",
      "i" = "rho must be 1 number above -1 and below 1, because it is
      estimated on the logit scale.",
      "i" = "Give it as {.code rho = list(value = 0.5)}."
    ))
  }
  target <- formula_terms[["target"]]
  is_target <- target_rows(
    parameters, target, module_name, fleet, transition_name
  )
  old_rows <- dplyr::filter(parameters, is_target)
  check_new_target(old_rows, target)
  # The rules are read by form, so a misspelled or missing form would give
  # the default rules.
  check_form_names(old_rows)
  # The rules of the target's label in its module type and form.
  target_rules <- parameter_rules(old_rows[1, ])
  transformation <- target_rules[["transformation"]]
  if (!is.null(link)) {
    check_process_link(target, link, transformation)
  }
  # The process runs on the scale the model estimates the target on, so its
  # own rows name the target by its working label, such as log_q.
  process_label <- working_label(old_rows[1, ], transformation)
  first_row <- which(is_target)[1]
  bounds <- c(
    bound_value(parameters, first_row, target_rules[["lower"]][[1]]),
    bound_value(parameters, first_row, target_rules[["upper"]][[1]])
  )

  # Some values constant and some estimated (e.g., Fmort in years with no
  # catch). Blocks would estimate the constant ones. A process keeps them
  # constant (see process_densities()). When every value is constant (e.g.,
  # the default M), the call is a request to estimate them.
  is_old_constant <- old_rows[["estimation_type"]] == "constant"
  has_mixed_rows <- any(is_old_constant) && !all(is_old_constant)
  count_by_estimation_type <- "Count the values by estimation type with
    {.code dplyr::filter(parameters, module_name == \"{module_name}\",
    label == \"{target}\") |> dplyr::count(fleet, estimation_type)}."
  covariates <- formula_terms[["covariates"]]
  if (length(covariates) > 0) {
    check_covariate_terms(
      covariates, target, random_term, target_rules[["process_mean"]]
    )
  }
  # growth_process_rows() starts each growth mean from the target's values on
  # the scale the model estimates them, which a covariate makes derived.
  if (length(covariates) > 0 && identical(module_name, "Growth")) {
    cli::cli_abort(c(
      "x" = "The formula for {.val {target}} has {cli::qty(length(covariates))}
      the covariate{?s} {.val {covariates}}.",
      "i" = "A covariate on a growth parameter is not implemented. Use a
      process with no covariate, such as
      {.code log(growth_coefficient) ~ 1 + (1 | year)}."
    ))
  }
  # A covariate makes every value derived: its mean plus the covariate's
  # effect, plus a deviation with a random term (write_deviation_process()).
  # So a constant value would not keep its value.
  if (length(covariates) > 0 && has_mixed_rows) {
    cli::cli_abort(c(
      "x" = "{.val {target}} has some constant values and some estimated, and
      its formula has a covariate.",
      "i" = "With a covariate, each value is its mean plus the covariate's
      effect, so a constant value would not keep its value. Constant values
      with a covariate are not implemented.",
      "i" = count_by_estimation_type
    ))
  }
  if (is.null(random_term) && has_mixed_rows) {
    cli::cli_abort(c(
      "x" = "{.val {target}} has some constant values and some estimated.",
      "i" = "Blocks would estimate the constant values. A process (a random
      term) keeps them constant.",
      "i" = count_by_estimation_type
    ))
  }
  if (has_prior(
    parameters, c(target, process_label), module_name,
    unique(old_rows[["fleet"]])
  )) {
    cli::cli_abort(c(
      "x" = "{.val {target}} has a prior, so it cannot also take a process.",
      "i" = "Add the process first, then put priors on its parameters, e.g.,
      {.code {process_label}_sd ~ normal(...)}."
    ))
  }
  variables <- c(formula_terms[["fixed_variables"]], formula_terms[["random_variables"]])
  uses_age <- "age" %in% variables
  # A label with 1 row for all ages, such as the default M, gets 1 row
  # per model age when the formula uses age, as a formula in year gives it 1
  # row per year. The ages come from the data when given. Otherwise they come
  # from the tibble, where with Equilibrium initial numbers no row may have
  # an age.
  if (uses_age && all(is.na(old_rows[["age"]])) &&
    target_rules[["by_age"]] %in% "each_or_all") {
    ages <- if (is.null(data)) all_ages(parameters) else get_ages(data)
    if (length(ages) == 0) {
      cli::cli_abort(c(
        "x" = "The formula for {.val {target}} uses age, but no row of the
        tibble has an age.",
        "i" = "Give the FIMSFrame as {.arg data}, so the ages come from it."
      ))
    }
    old_rows <- expand_by_age(old_rows, ages)
  }
  # Check a process by age before the rows are expanded by year and grouped,
  # so the message names the first problem to fix.
  random_variables <- formula_terms[["random_variables"]]
  is_by_age <- "age" %in% random_variables && !"year" %in% random_variables
  if ("age" %in% random_variables && any(is.na(old_rows[["age"]]))) {
    year_grouping <- paste(
      union(setdiff(random_variables, "age"), "year"),
      collapse = ":"
    )
    year_term <- if (random_term[["structure"]] == "iid") {
      paste0("(1 | ", year_grouping, ")")
    } else if (random_term[["structure"]] %in% c("ar1", "rw")) {
      paste0(random_term[["structure"]], "(1 | ", year_grouping, ")")
    } else {
      paste0("ar1(1 | ", year_grouping, ")")
    }
    cli::cli_abort(c(
      "x" = "{.val {target}} does not vary by age.",
      "i" = "Use {.code {year_term}}."
    ))
  }
  if (is_by_age && "year" %in% formula_terms[["fixed_variables"]]) {
    cli::cli_abort(c(
      "x" = "{.val {target}} has a process by age, so it cannot have a fixed
      term in year.",
      "i" = "A process by age is for a target with 1 row per age and no
      years.",
      "i" = "Use a fixed term in age, e.g., {.code cut(age, c(-Inf, 5, Inf))}."
    ))
  }
  # Axes of the partition are variables too, beside year and age. On a
  # transition, so are `from` and `to`, the levels of each flow.
  categories <- category_table(parameters)
  used_axes <- intersect(variables, names(categories))
  is_transition <- any(!is.na(old_rows[["to"]]))
  flow_variables <- intersect(variables, c("from", "to"))
  if (length(flow_variables) > 0 && !is_transition) {
    cli::cli_abort(c(
      "x" = "The formula for {.val {target}} uses {.val {flow_variables}}.",
      "i" = "{.code from} and {.code to} are the levels of a transition's
      flows, so only transition parameters can use them."
    ))
  }
  key_columns <- c(names(categories), if (is_transition) "to")
  # A formula in age only (e.g., age blocks on init_naa) keeps the rows
  # as they are. A formula in year, or with a covariate, which has 1 value
  # per year, needs 1 row per year.
  rows <- old_rows
  if ("year" %in% variables || length(covariates) > 0) {
    if (target_rules[["by_year"]] %in% "no") {
      cli::cli_abort(c(
        "x" = "{.val {target}} is not indexed by year in the model.",
        "i" = if (is.na(target_rules[["by_age"]])) {
          "It is 1 value for every year and age, so it takes no blocks or
          process."
        } else {
          "It can take blocks or a process by age only, e.g.,
          {.code {target} ~ cut(age, c(-Inf, 5, Inf))}."
        }
      ))
    }
    rows <- expand_by_year(
      old_rows, all_years(parameters),
      key_columns = intersect(key_columns, names(old_rows))
    )
  }
  if (length(used_axes) > 0) {
    rows <- expand_by_axes(rows, categories, used_axes, target)
  }
  # Rows by category or by flow, or a formula by axis, give each value a set
  # of levels, and rows by age give each value an age. A random term can
  # then group values more coarsely than the rows, so its deviations are rows
  # of their own. On M at age and year, (1 | year) gives 1 deviation per
  # year shared by every age, which scales M at every age by the same factor.
  # A label whose process mean is a model quantity, such as the states of
  # numbers at age, has 1 value per row, as the quantity has. A covariate
  # makes each value its mean plus the covariate's effect plus its
  # deviation, so its deviations are rows of their own too.
  has_levels <- length(used_axes) > 0 || is_transition ||
    any(!is.na(as.matrix(rows[intersect(key_columns, names(rows))])))
  shares_ages <- !"age" %in% formula_terms[["random_variables"]] &&
    all(!is.na(rows[["age"]]))
  has_quantity_mean <- !parameter_rules(rows[1, ])[["process_mean"]] %in%
    c(NA, "zero")
  is_deviation <- !is.null(random_term) && !has_quantity_mean &&
    (has_levels || shares_ages || length(covariates) > 0)
  # An AR1 process across ages scores the target as 1 [year, age] matrix
  # (check_age_year_grid()).
  is_across_ages <- isTRUE(
    random_term[["structure"]] %in% c("ar1_age", "ar1_age_year")
  )
  if (is_across_ages && (has_levels || has_mixed_rows)) {
    problem <- if (has_levels) {
      "rows by axis level"
    } else {
      "some constant values and some estimated"
    }
    cli::cli_abort(c(
      "x" = "{.val {target}} has {problem}.",
      "i" = "An AR1 process across ages, {.code ar1(0 + age | year)} or
      {.code ar1(ar1(0 + age | year))}, scores 1 estimated value per year and
      age, with {.code NA} on every axis.",
      "i" = if (!has_levels) count_by_estimation_type
    ))
  }
  if (is_deviation) {
    check_shared_random_term(
      random_term, target, c(names(categories), if (is_transition) c("from", "to"))
    )
  }
  # Every row of a process shared across rows is derived, its mean plus the
  # deviation of its group, so a constant row would lose its value.
  if (is_deviation && has_mixed_rows) {
    cli::cli_abort(c(
      "x" = "{.val {target}} has some constant values and some estimated, and
      its random term is shared across rows by age, axis level or flow.",
      "i" = "Each value of a shared random term is its mean plus a
      deviation, so a constant value would not keep its value. Constant
      values under a shared random term are not implemented.",
      "i" = count_by_estimation_type
    ))
  }
  flow_levels <- if (is_transition) flow_level_values(rows, categories)
  group <- evaluate_fixed_term(
    formula_terms[["fixed"]], rows, environment(formula), used_axes,
    categories, flow_levels
  )
  if (!uses_age && all(!is.na(rows[["age"]])) &&
    length(unique(rows[["value"]])) > 1) {
    cli::cli_inform(c(
      "i" = "{.val {target}} has rows by age with more than 1 value. The
      formula has no age term, so each block shares 1 value across ages."
    ))
  }

  process <- list(
    target = target, is_target = is_target, formula_terms = formula_terms,
    rows = rows, group = group, is_deviation = is_deviation,
    flow_axis = if (is_transition) unique(flow_levels[["axis"]]),
    process_label = process_label, transformation = transformation,
    bounds = bounds
  )
  if (is.null(formula_terms[["random"]])) {
    return(process)
  }
  process_structure <- formula_terms[["random"]][["structure"]]
  random_grouping <- formula_terms[["random"]][["grouping"]]
  groupings <- c(names(process_index_columns), "age:year")
  if (!is_deviation && !random_grouping %in% groupings) {
    # An axis of the model in the grouping would have made the process
    # shared across rows (is_deviation), so any variable other than year
    # or age is not an axis of the model. Reserved names, such as fleet or
    # length, cannot be axes, so the error does not suggest add_partition()
    # for them.
    not_axes <- setdiff(random_variables, names(process_index_columns))
    can_be_axes <- !any(not_axes %in% partition_reserved_names)
    cli::cli_abort(c(
      "x" = "The random term groups by {.val {random_grouping}}.",
      "i" = if (length(not_axes) > 0) {
        "{.val {not_axes}} {?is/are} not year, age or an axis of the model."
      },
      "i" = if (length(not_axes) > 0 && ncol(categories) == 0 && can_be_axes) {
        "The model has no axes. {.fn add_partition} adds them, and the
        schedule core ({.code options(fims.core = \"schedule\")}) reads them."
      } else if (length(not_axes) > 0 && ncol(categories) > 0) {
        "The model's axes are {.val {names(categories)}}."
      },
      "i" = "A random term groups by {.or {.val {groupings}}}. With axes, it
      can also group by levels, such as {.val area}, or by levels and year,
      such as {.val sex:year}."
    ))
  }
  # Rows by category or flow have 1 row per age within each set of levels.
  age_key <- rows[intersect(c("age", key_columns), names(rows))]
  if (is_by_age &&
    (any(!is.na(rows[["timing"]])) || anyDuplicated(age_key) > 0)) {
    can_drop_timing <- anyDuplicated(age_key) == 0
    cli::cli_abort(c(
      "x" = "{.val {target}} has a year in {.var timing} or more than 1 row
      per age, so it cannot take a process by age.",
      "i" = "A process by age needs 1 row per age and no years
      ({.var timing} of {.code NA}).",
      "i" = if (!target_rules[["by_year"]] %in% "no") {
        "Use {.code (1 | age:year)} for an iid process by age and year."
      },
      "i" = if (can_drop_timing) {
        "It has 1 row per age. If it does not vary by year, set its
        {.var timing} to {.code NA}."
      },
      "i" = "Count the rows by fleet, year and age with
      {.code dplyr::filter(parameters, module_name == \"{module_name}\",
      label == \"{target}\") |> dplyr::count(fleet, timing, age)}."
    ))
  }
  if (process_structure == "rw" && length(unique(group)) > 1) {
    cli::cli_abort(c(
      "x" = "A random walk has no mean, so it cannot have fixed blocks.",
      "i" = "Use {.code {target} ~ rw(1 | {random_grouping})} or a mean with an
      AR1 or iid process."
    ))
  }
  # The density leaves constant values out, so a block of only constant
  # values would have a mean that nothing informs.
  is_constant <- rows[["estimation_type"]] == "constant"
  if (process_structure != "rw" && any(!is_constant) &&
    !all(group %in% group[!is_constant])) {
    cli::cli_abort(c(
      "x" = "A block of {.val {target}} has only constant values.",
      "i" = "A process leaves constant values out of its density, so the mean
      of that block would not be estimable. Every block needs an estimated
      value.",
      "i" = "Compare the blocks with the estimation types with
      {.code dplyr::filter(parameters, module_name == \"{module_name}\",
      label == \"{target}\") |> dplyr::count(fleet, timing, age,
      estimation_type)}."
    ))
  }
  if (estimation_type == "fixed_effects" && sd[["estimation_type"]] != "constant") {
    cli::cli_warn(c(
      "!" = "The process on {.val {target}} is penalized (fixed effects) and
      its sd is estimated.",
      "i" = "The penalized objective is unbounded as the sd goes to 0."
    ))
  }
  process
}

#' Write the rows of a checked process request into the parameter tibble
#'
#' Time blocks alone become rows that share 1 estimate through `map_group`.
#' A random term makes the target's rows the process values and adds the
#' process's own rows (sd, expected_mean, rho). A covariate makes the
#' target's rows derived (write_deviation_process()). The process is on the
#' scale the model estimates the target on, so each mean is on that scale,
#' such as the mean of log q, and the own rows name the target by its
#' working label (`process_label`, such as log_q). The sd and rho rows hold
#' natural values.
#'
#' @inheritParams add_process
#' @param process The output of check_process().
#' @return The parameter tibble with the target's rows replaced and the
#'   process's own rows added.
#' @noRd
write_process <- function(parameters, process, estimation_type, sd, rho) {
  target <- process[["process_label"]]
  rows <- process[["rows"]]
  group <- process[["group"]]
  bounds <- process[["bounds"]]
  working_value <- to_working_scale(
    rows[["value"]], process[["transformation"]], bounds[1], bounds[2]
  )
  # Each block starts from the mean of its rows' values on the working scale,
  # so the rows that share 1 estimate start from the same value.
  block_mean <- stats::ave(working_value, group)

  if (is.null(process[["formula_terms"]][["random"]])) {
    # With a covariate, each value is its block's mean plus the covariate's
    # effect, which differs by year, so the rows cannot share 1 estimate.
    if (length(process[["formula_terms"]][["covariates"]]) > 0) {
      return(write_deviation_process(
        parameters, process, estimation_type, sd, rho, block_mean
      ))
    }
    # Fixed only: rows in the same group share 1 estimate.
    rows[["estimation_type"]] <- "fixed_effects"
    rows[["map_group"]] <- shared_groups(group)
    rows[["value"]] <- to_natural_scale(
      block_mean, process[["transformation"]], bounds[1], bounds[2]
    )
    return(replace_rows(parameters, process[["is_target"]], rows))
  }

  process_structure <- process[["formula_terms"]][["random"]][["structure"]]
  random_grouping <- process[["formula_terms"]][["random"]][["grouping"]]
  if (process[["is_deviation"]]) {
    return(write_deviation_process(
      parameters, process, estimation_type, sd, rho, block_mean
    ))
  }
  # Constant rows stay constant when some rows are estimated (see
  # process_densities()). When every row is constant, the call is a request
  # to estimate them all.
  is_constant <- rows[["estimation_type"]] == "constant"
  if (all(is_constant)) {
    is_constant[] <- FALSE
  }
  rows[["estimation_type"]][!is_constant] <- estimation_type
  rows[["map_group"]] <- NA_integer_
  rows[["distribution_type"]] <- "process"
  rows[["distribution"]] <- "Dnorm"
  rows[["re_structure"]] <- process_structure
  if (process_structure == "rw") {
    # A random walk has no mean, so its first estimated value has no density
    # term. As a random effect it would be improper, so it is a fixed effect.
    # A penalized walk (all fixed effects) is then a penalty on the
    # differences only, and the data determine the level.
    index <- rows[[process_index_columns[[random_grouping]]]]
    is_first <- !is_constant & index == min(index[!is_constant])
    rows[["estimation_type"]][is_first] <- "fixed_effects"
  }
  # Each expected_mean starts from the mean of the estimated values in its
  # block, as the density uses only those.
  estimated_value <- dplyr::if_else(is_constant, NA_real_, working_value)
  process_mean <- stats::ave(
    estimated_value, group,
    FUN = function(block_values) mean(block_values, na.rm = TRUE)
  )

  template <- process_template(rows, target)
  hyperparameters <- list(
    dplyr::mutate(template,
      label = "sd", value = sd[["value"]],
      estimation_type = sd[["estimation_type"]]
    )
  )
  # A random walk has no mean, and 0 in the formula leaves the mean out. A
  # label with a declared process_mean, such as log_survival_devs (0) or
  # log_r (the stock-recruit curve), has that mean and no expected_mean row
  # (process_densities()).
  if (process_structure != "rw" && process[["formula_terms"]][["has_mean"]] &&
    is.na(parameter_rules(rows[1, ])[["process_mean"]])) {
    hyperparameters[[2]] <- rows |>
      dplyr::mutate(
        label = "expected_mean", value = process_mean,
        estimation_type = "fixed_effects",
        map_group = shared_groups(group),
        re_structure = NA_character_, target_label = target
      )
  }
  # 1 rho row per AR1 of the process, each starting from rho.
  rho_labels <- process_rho_labels[[process_structure]]
  rho_rows <- lapply(rho_labels, function(rho_label) {
    dplyr::mutate(template,
      label = rho_label, value = rho[["value"]],
      estimation_type = rho[["estimation_type"]]
    )
  })
  replace_rows(
    parameters, process[["is_target"]],
    dplyr::bind_rows(rows, hyperparameters, rho_rows)
  )
}

# The rho rows of each AR1 process structure. ar1(1 | year) has 1 rho. The
# AR1 across ages, ar1(0 + age | year), has 1 rho for neighboring ages in a
# year, and the 2D AR1, ar1(ar1(0 + age | year)), 1 more for 1 age in
# neighboring years. The model estimates each on the logit scale, as
# logit_rho, logit_rho_age and logit_rho_year (process_rules).
process_rho_labels <- list(
  ar1 = "rho",
  ar1_age = "rho_age",
  ar1_age_year = c("rho_age", "rho_year")
)

#' The row a process's own parameters (sd, rho) start from
#'
#' 1 value for the whole process, so no year, age or flow, and no level in a
#' column that is not reserved, such as an axis or a data column FIMS does
#' not read.
#' @noRd
process_template <- function(rows, target) {
  template <- dplyr::slice(rows, 1) |>
    dplyr::mutate(
      age = NA, timing = NA, estimation_type = "fixed_effects",
      map_group = NA_integer_, re_structure = NA_character_,
      target_label = target, distribution_type = "process",
      distribution = "Dnorm"
    )
  level_columns <- c(setdiff(names(template), partition_reserved_names), "to")
  template[intersect(level_columns, names(template))] <- NA
  template
}

#' Write a process whose values are derived
#'
#' A random term shared across rows, or a covariate, makes the target's rows
#' derived: each value is its expected_mean, plus each covariate's
#' coefficient times the covariate in its year, plus the deviation of its
#' group (derive_parameters()). The model computes each derived value, so
#' its row's value is NA, and a number there would be ignored
#' (check_derived_rows()). The deviations are 1 row per group of the random
#' term, such as 1 per year or 1 per area, with NA on the year, age and axes
#' the group does not split, so a deviation covers every value of them. The
#' deviations have mean 0, and sd (and rho for an AR1) are the process's own
#' rows, as for any process. With covariates and no random term there are no
#' deviations, and each value is its mean plus the covariates' effects.
#'
#' Each covariate's coefficient is 1 row labeled by the covariate's name,
#' with the target in `target_label`, so its flat label is such as
#' log_q_SST. It starts at 0, where the covariate has no effect, and is a
#' fixed effect.
#' @noRd
write_deviation_process <- function(parameters, process, estimation_type,
                                    sd, rho, block_mean) {
  target <- process[["process_label"]]
  rows <- process[["rows"]]
  random <- process[["formula_terms"]][["random"]]
  covariates <- process[["formula_terms"]][["covariates"]]
  # With covariates and no random term, the means are not part of a process
  # density.
  own_distribution_type <- if (is.null(random)) NA_character_ else "process"
  own_distribution <- if (is.null(random)) NA_character_ else "Dnorm"
  # With 0 in the formula, each value is its deviation and the covariates'
  # effects, around a constant 0.
  has_mean <- process[["formula_terms"]][["has_mean"]]
  means <- dplyr::mutate(rows,
    label = "expected_mean", value = if (has_mean) block_mean else 0,
    estimation_type = if (has_mean) "fixed_effects" else "constant",
    map_group = shared_groups(process[["group"]]),
    re_structure = NA_character_, target_label = target,
    distribution_type = own_distribution_type,
    distribution = own_distribution
  )
  rows <- dplyr::mutate(rows,
    value = NA_real_, estimation_type = "derived",
    map_group = NA_integer_, re_structure = NA_character_,
    distribution_type = NA_character_, distribution = NA_character_
  )
  template <- process_template(rows, target)
  # The template's axis columns are all NA, which bind to any type, but
  # not when no row is left, so a formula with no covariate writes no
  # coefficient rows.
  coefficients <- if (length(covariates) > 0) {
    dplyr::mutate(template[rep(1, length(covariates)), ],
      label = covariates, value = 0, estimation_type = "fixed_effects",
      distribution_type = NA_character_, distribution = NA_character_
    )
  }
  if (is.null(random)) {
    return(replace_rows(
      parameters, process[["is_target"]],
      dplyr::bind_rows(rows, means, coefficients)
    ))
  }
  # Each grouping variable is a column of the rows: year is timing
  # (process_index_columns), and from is the axis the transition moves along.
  grouping <- strsplit(random[["grouping"]], ":")[[1]]
  grouping_columns <- grouping
  is_index <- grouping %in% names(process_index_columns)
  grouping_columns[is_index] <- process_index_columns[grouping[is_index]]
  grouping_columns[grouping == "from"] <- process[["flow_axis"]]
  groups <- dplyr::distinct(rows[grouping_columns])
  deviations <- template[rep(1, nrow(groups)), ]
  deviations[grouping_columns] <- groups
  deviations <- dplyr::mutate(deviations,
    label = "deviation", value = 0,
    estimation_type = .env[["estimation_type"]],
    re_structure = random[["structure"]]
  )
  hyperparameters <- list(
    means,
    coefficients,
    deviations,
    dplyr::mutate(template,
      label = "sd", value = sd[["value"]],
      estimation_type = sd[["estimation_type"]]
    )
  )
  # 1 rho row per AR1 of the process, each starting from rho, as in
  # write_process(). The deviations of ar1(0 + age | year) are 1 per year and
  # age, so they are scored as 1 [year, age] matrix, as the target's values
  # are without a covariate.
  rho_rows <- lapply(
    process_rho_labels[[random[["structure"]]]],
    function(rho_label) {
      dplyr::mutate(template,
        label = rho_label, value = rho[["value"]],
        estimation_type = rho[["estimation_type"]]
      )
    }
  )
  replace_rows(
    parameters, process[["is_target"]],
    dplyr::bind_rows(c(list(rows), hyperparameters, rho_rows))
  )
}

#' Write 1 process on several targets whose deviations are correlated
#'
#' `cbind(inflection_point, slope) ~ 1 + (1 | year)` writes an iid process on
#' each target, as add_process() does for 1 target, and then 1
#' cholesky_correlation row per pair of targets. process_densities() reads
#' those rows and scores the targets together (dmvnorm). Without them, the
#' targets have separate iid processes.
#' @inheritParams add_process
#' @noRd
add_correlated_process <- function(parameters, formula, module_name, fleet,
                                   transition_name, estimation_type, sd, rho,
                                   data) {
  target_terms <- as.list(formula[[2]])[-1]
  targets <- vapply(target_terms, deparse1, character(1))
  check_correlated_formula(
    formula, target_terms, targets, partition_axes(parameters), module_name
  )
  check_one_correlated_process(parameters, module_name, fleet, transition_name)
  is_growth <- identical(module_name, "Growth")
  # Each target is its label, with the link of the scale it is estimated on,
  # such as log(q). The process rows, and so the correlation rows, name it by
  # its working label. growth_process_label() checks a growth parameter.
  target_parts <- lapply(target_terms, formula_target, "process")
  labels <- vapply(target_parts, `[[`, character(1), "label")
  links <- lapply(target_parts, `[[`, "link")
  if (!is_growth) {
    check_correlated_module(parameters, labels, module_name, fleet)
  }
  processes <- vector("list", length(targets))
  # Each target is written as 1 call would write it. L1 by year needs L2 by
  # year (growth_process_label()), and the process on L2 gives L2 rows by
  # year, so L2 goes first, as add_process() on L2 before L1 would.
  for (index in order(labels != "mean_length_old")) {
    link <- links[[index]]
    if (is_growth) {
      targets[[index]] <- growth_process_label(
        parameters, labels[[index]], link
      )
      link <- NULL
    }
    target_formula <- formula
    target_formula[[2]] <- as.name(labels[[index]])
    process <- check_process(
      parameters, target_formula, module_name, fleet, estimation_type, sd,
      rho, transition_name, data, link
    )
    if (!is_growth) {
      targets[[index]] <- process[["process_label"]]
    }
    process[["owner"]] <- unique(parameter_owner(
      dplyr::filter(parameters, process[["is_target"]])
    ))
    processes[[index]] <- process
    parameters <- write_process(parameters, process, estimation_type, sd, rho)
    if (is_growth) {
      parameters <- growth_process_rows(parameters, process, targets[[index]])
    }
  }
  owner <- check_correlated_targets(processes, module_name)
  # 1 row per pair of targets, in the order RTMB::unstructured() reads its
  # free values: the lower triangle of the correlation matrix, by column.
  # Each starts at 0, no correlation.
  pairs <- which(lower.tri(diag(length(targets))), arr.ind = TRUE)
  pair_labels <- paste(
    targets[pairs[, "col"]], targets[pairs[, "row"]],
    sep = ":"
  )
  last_target <- target_rows(
    parameters, labels[length(labels)], module_name, fleet, transition_name
  )
  template <- process_template(
    dplyr::filter(parameters, last_target), NA_character_
  )
  correlations <- dplyr::mutate(template[rep(1, length(pair_labels)), ],
    label = "cholesky_correlation", value = 0, target_label = pair_labels
  )
  # The correlation rows go after the last row of the process.
  is_process_row <- parameters[["module_name"]] == module_name &
    parameter_owner(parameters) %in% owner &
    (parameters[["target_label"]] %in% targets |
      (is.na(parameters[["target_label"]]) &
        parameters[["label"]] %in% labels))
  last <- max(which(is_process_row))
  dplyr::bind_rows(
    dplyr::slice(parameters, seq_len(last)), correlations,
    dplyr::slice(parameters, -seq_len(last))
  )
}

#' Stop unless a formula with cbind() is 1 FIMS can fit: an iid process by
#' year on at least 2 different labels
#' @param target_terms The arguments of cbind().
#' @param targets The arguments of cbind() as text.
#' @param axes The axes of the partition, which are formula variables.
#' @param module_name The module, for the message on covariates, which no
#'   growth parameter takes.
#' @noRd
check_correlated_formula <- function(formula, target_terms, targets, axes,
                                     module_name) {
  is_label <- vapply(target_terms, function(term) {
    is.name(term) || identical(term, length_difference) ||
      (is.call(term) && length(term) == 2 && is.name(term[[2]]))
  }, logical(1))
  if (length(targets) < 2 || !all(is_label) || anyDuplicated(targets) > 0) {
    cli::cli_abort(c(
      "x" = "{.code cbind()} names {.val {targets}}.",
      "i" = "A correlated process needs at least 2 different targets, each a
      label or its link, such as {.code cbind(inflection_point, slope)} or
      {.code cbind(log(q), power)}. An estimated {.val mean_length_old} is
      written {.code {deparse1(length_difference)}}."
    ))
  }
  formula_terms <- parse_process_formula(formula, axes)
  random_term <- formula_terms[["random"]]
  if (length(formula_terms[["covariates"]]) > 0) {
    cli::cli_abort(c(
      "x" = "A correlated process with the covariate{?s}
      {.val {formula_terms[['covariates']]}} is not supported.",
      "i" = if (identical(module_name, "Growth")) {
        "A covariate on a growth parameter is not implemented."
      } else {
        "Give each target its own call to add a covariate."
      }
    ))
  }
  if (!formula_terms[["has_mean"]]) {
    cli::cli_abort(c(
      "x" = "A correlated process with 0 is not supported.",
      "i" = "Its density reads an {.val expected_mean} for each target. Leave
      out 0, or set the {.val expected_mean} rows constant after
      {.fn add_process}."
    ))
  }
  if (is.null(random_term)) {
    cli::cli_abort(c(
      "x" = "{.code cbind()} on the left needs a random term, such as
      {.code (1 | year)}.",
      "i" = "Blocks have no deviations to correlate. Give each target its own
      call."
    ))
  }
  if (random_term[["structure"]] != "iid") {
    cli::cli_abort(c(
      "x" = "A correlated process with {.code {random_term[['structure']]}()}
      is not supported.",
      "i" = "Use {.code (1 | year)} for deviations that are iid across years
      and correlated across targets."
    ))
  }
  if (random_term[["grouping"]] != "year") {
    cli::cli_abort(c(
      "x" = "A correlated process groups by
      {.val {random_term[['grouping']]}}.",
      "i" = "Only {.code (1 | year)} is supported, with 1 deviation per target
      in each year."
    ))
  }
  invisible(targets)
}

#' Stop when the module and fleet already have a correlated process
#'
#' The correlation rows of 1 module and fleet are read as 1 process
#' (correlated_processes()), so a 2nd call with cbind() would make rows that
#' cannot be read.
#' @noRd
check_one_correlated_process <- function(parameters, module_name, fleet,
                                         transition_name) {
  owner <- dplyr::coalesce(fleet, transition_name)
  # A multivariate normal prior's correlation rows are not a process.
  is_correlation <- parameters[["label"]] %in% "cholesky_correlation" &
    parameters[["distribution_type"]] %in% "process" &
    parameters[["module_name"]] %in% module_name &
    parameter_owner(parameters) %in% owner
  if (!any(is_correlation)) {
    return(invisible(parameters))
  }
  paired <- unique(unlist(strsplit(
    parameters[["target_label"]][is_correlation], ":",
    fixed = TRUE
  )))
  on_owner <- if (is.na(owner)) {
    ""
  } else {
    cli::format_inline(" on {.val {owner}}")
  }
  cli::cli_abort(c(
    "x" = "{.val {module_name}}{on_owner} already has a correlated process, on
    {.val {paired}}.",
    "i" = "A module and fleet can have 1 correlated process. Name all of its
    targets in 1 {.code cbind()}.",
    "i" = "To keep 2 groups of targets uncorrelated, put each group together
    in {.code cbind()} and hold the {.val cholesky_correlation} rows that pair
    targets of different groups at 0."
  ))
}

#' Stop when a target of cbind() is not a parameter of the module and fleet
#'
#' 1 call names 1 module and fleet, so a correlation across modules, such as
#' selectivity and catchability, cannot be written.
#' @noRd
check_correlated_module <- function(parameters, targets, module_name, fleet) {
  in_module <- parameters[["module_name"]] == module_name &
    (is.na(fleet) | parameters[["fleet"]] %in% fleet) &
    is.na(parameters[["target_label"]])
  not_found <- setdiff(targets, parameters[["label"]][in_module])
  if (length(not_found) == 0) {
    return(invisible(targets))
  }
  on_fleet <- if (is.na(fleet)) {
    ""
  } else {
    cli::format_inline(" on {.val {fleet}}")
  }
  cli::cli_abort(c(
    "x" = "{.val {not_found}} {?is not a parameter/are not parameters} of
    {.val {module_name}}{on_fleet}.",
    "i" = "The targets of {.code cbind()} must be parameters of 1 module and
    fleet, given by {.arg module_name} and {.arg fleet}. A correlation across
    modules is not supported.",
    "i" = "Check the labels with {.code dplyr::distinct(parameters,
    module_name, fleet, label)}."
  ))
}

#' Stop unless the targets of a correlated process have 1 owner, the same
#' years, and every value estimated
#'
#' The density pairs the targets' values year by year, so each target needs a
#' value in each of the same years. A constant value would leave its year's
#' other values with nothing to pair with.
#' @param processes The output of check_process() for each target, with the
#'   `owner` (parameter_owner()) of its rows.
#' @return The targets' owner.
#' @noRd
check_correlated_targets <- function(processes, module_name) {
  targets <- vapply(processes, `[[`, character(1), "target")
  owners <- vapply(processes, `[[`, character(1), "owner")
  if (length(unique(owners)) > 1) {
    cli::cli_abort(c(
      "x" = "The targets of {.code cbind()} belong to {.val {owners}}.",
      "i" = "The targets of a correlated process must belong to 1 fleet or
      transition. Give {.arg fleet}."
    ))
  }
  is_deviation <- vapply(processes, `[[`, logical(1), "is_deviation")
  if (any(is_deviation)) {
    cli::cli_abort(c(
      "x" = "{.val {targets[is_deviation]}} {?has/have} rows by age, axis
      level or flow, so {?its/their} deviations would be shared across rows.",
      "i" = "A correlated process needs 1 value per year for each target.
      Shared deviations are not supported with {.code cbind()}."
    ))
  }
  is_mixed <- vapply(processes, function(process) {
    is_constant <- process[["rows"]][["estimation_type"]] == "constant"
    any(is_constant) && !all(is_constant)
  }, logical(1))
  if (any(is_mixed)) {
    cli::cli_abort(c(
      "x" = "{.val {targets[is_mixed]}} {?has/have} some constant values and
      some estimated.",
      "i" = "A correlated process pairs the targets' values year by year, so
      every value must be estimated.",
      "i" = "Count the values by estimation type with
      {.code dplyr::filter(parameters, module_name == \"{module_name}\",
      label %in% {deparse1(targets)}) |> dplyr::count(label,
      estimation_type)}."
    ))
  }
  check_correlated_rows(
    lapply(processes, `[[`, "rows"), targets, c("timing", "age"), module_name
  )
  owners[[1]]
}

#' Stop unless the targets of a correlated process have values for the same
#' years and ages
#'
#' @param target_rows A list with the rows of each target, in year order.
#' @param targets The targets' labels.
#' @param columns The columns that say which value a row is.
#' @noRd
check_correlated_rows <- function(target_rows, targets, columns, module_name) {
  keys <- lapply(target_rows, function(rows) {
    do.call(paste, c(unname(as.list(rows[columns])), sep = "|"))
  })
  is_same <- vapply(keys, identical, logical(1), keys[[1]])
  if (all(is_same)) {
    return(invisible(targets))
  }
  cli::cli_abort(c(
    "x" = "{.val {targets[!is_same]}} {?has/have} values for other years or
    ages than {.val {targets[1]}}.",
    "i" = "A correlated process pairs the targets' values year by year, so
    each target needs 1 value in each of the same years.",
    "i" = "Count the values by year with {.code dplyr::filter(parameters,
    module_name == \"{module_name}\", label %in% {deparse1(targets)}) |>
    dplyr::count(label, timing, age)}."
  ))
}

#' Add a prior on 1 parameter or on several together, or a penalty on a
#' model quantity
#'
#' `log(q) ~ normal(mean = log(0.5), sd = 0.2)`. The prior's mean is written as
#' a constant expected_mean row, and its other parameters as constant rows by
#' the names the distribution uses, such as a `log_sd` row with the log of
#' the sd. Each row's `target_label` is the parameter's name in the model.
#' [initialize_fims()] stops if a row is not constant, as an estimated prior
#' sd would shrink toward 0.
#'
#' A prior on a parameter with 1 value per year, age or category applies to
#' each value, and its rows have `NA` on every axis. Values that share 1
#' estimate, such as a time block, are scored once, so the prior's weight does
#' not depend on how many years share the estimate. Constant values are scored
#' too, which adds a constant to the objective but does not change the
#' estimates.
#'
#' A prior can use any distribution of the data's `uncertainty` column except
#' `dmultinom`, written the same way, such as
#' `inflection_point ~ dlnorm(meanlog = log(2), sdlog = 0.5)`.
#' [fims_distributions] lists them. `normal(mean = , sd = )` is
#' `dnorm(mean = , sd = )`. [initialize_fims()] stops when the distribution
#' cannot score a value of the target, such as a lognormal prior on a value
#' of 0 or less.
#'
#' Any parameter can take a prior, on its natural value or on the scale the
#' model estimates it:
#' - A module parameter by its tibble label, such as `steepness` or `q`, for
#'   a prior on the natural value. For MCMC, [fit_fims()] with
#'   `jacobian = TRUE` adds the log Jacobian of the transformation, so the
#'   prior is a density of the natural value. Its mean is on the natural
#'   scale too, so [initialize_fims()] stops on a mean outside the bounds of
#'   the value, such as `M ~ normal(mean = log(0.2), sd = 0.2)`, as M cannot be
#'   below 0. A lognormal prior takes `meanlog`, which is on the log scale.
#' - The same label with the link of its scale, such as `log(q)` or
#'   `logit(steepness)`, for a prior on the scale the model estimates it,
#'   which needs no Jacobian. Any other link stops.
#' - A growth parameter the same way. L1 is `mean_length_young`, L2 is
#'   `mean_length_old` and k is `growth_coefficient`. Examples are
#'   `growth_coefficient ~ normal(mean = 0.2, sd = 0.05)` on k and
#'   `log(mean_length_young) ~ normal(mean = log(280), sd = 0.1)` on log L1.
#'   When L2 is estimated, the model estimates log(L2 - L1), and a prior on
#'   that scale is `log(mean_length_old - mean_length_young) ~ ...`. An
#'   estimated L1 below a constant L2 is on the logit scale, above 0 and
#'   below L2. Set the estimation of both lengths before a prior on the log
#'   or logit of a length.
#' - A process's own parameter by the name [get_estimates()] shows, such as
#'   `log_q_sd` for the sd of a process on `log(q)`,
#'   `log_growth_coefficient_sd` for one on `log(growth_coefficient)`, or
#'   `sd` for recruitment. Add a link for a prior on its log, such as
#'   `log(log_q_sd)`.
#' - An estimated likelihood parameter by its Data label, such as
#'   `index_log_sd`.
#'
#' A multivariate normal prior scores 2 or more targets together, such as M
#' and the von Bertalanffy growth coefficient k, with a mean and covariance
#' from FishLife:
#' `cbind(log(M), log(growth_coefficient)) ~ dmvnorm(mean = prior_mean,
#' sigma = prior_sigma)`, with `module_name = c("NaturalMortality",
#' "Growth")`. Each target is named as above, and `mean` and `sigma` are on
#' the scales `cbind()` names. Their values are in the order of `cbind()`.
#'
#' A constant target is scored too, as in a prior on 1 target. With M
#' constant and k estimated, the prior acts on k as its density given M,
#' plus a constant.
#'
#' Names are not needed, but any names of `mean`, or of the rows and columns
#' of `sigma`, must be the targets as `cbind()` writes them, in its order,
#' such as `c("log(M)", "log(growth_coefficient)")`. So a mean from FishLife,
#' whose names differ, is renamed or given to [unname()].
#'
#' To correlate the values of 1 parameter by year, by age, or across the
#' levels of an axis, such as q by area, use [add_process()].
#'
#' With axes ([add_partition()]), the values each category reads, 1 of each
#' target, are 1 draw from the prior, so M by sex gives 1 draw per sex.
#' Values that share 1 estimate, through `NA` on an axis or `map_group`, are
#' 1 value. A value that several categories share, such as 1 k for both
#' sexes, is scored once, and each M is scored given k. So with a
#' correlation rho between log M and log k, the 2 sexes' log M have a prior
#' correlation of rho^2, such as 0.25 for rho = 0.5.
#'
#' Each value of a target must go with 1 value of every target with as many
#' values or fewer. M by sex and 1 k meet this. M by sex and q by area do
#' not, and [initialize_fims()] stops.
#'
#' The prior writes an `expected_mean` and a `log_sd` row for each target,
#' with the distribution "Dmvnorm", and 1 `cholesky_correlation` row per
#' pair of targets in the first target's module. Each correlation row names
#' its pair, such as
#' `NaturalMortality.log_M:Growth.log_growth_coefficient`. It holds the
#' value a correlated process stores (see [add_process()]), so both use 1
#' density. That value is not the correlation itself: with 2 targets, a
#' value x is a correlation of x / sqrt(1 + x^2), so a correlation of 0.5 is
#' stored as 0.577. [get_estimates()] reports the pair's correlation on a
#' row labeled with the pair and `_prior_correlation`. With
#' `jacobian = TRUE`, [fit_fims()] adds the log Jacobian of every natural
#' value the prior scores, such as M of each sex in
#' `cbind(M, growth_coefficient)`.
#'
#' `add_priors()` also adds a penalty on a model quantity: a term in the
#' objective that pulls the quantity toward the mean you give. Give
#' `module_name = "Population"` and the years it scores in `years`, such as
#' `spawning_biomass ~ normal(mean = 50000, sd = 10000)` with `years = 2010`.
#' The quantities are:
#' - By year: `spawning_biomass`, `spawning_biomass_ratio` (depletion, the
#'   spawning biomass over the unfished spawning biomass of the first year),
#'   `biomass`, `expected_recruitment`, `unfished_biomass`,
#'   `unfished_spawning_biomass` and, in the schedule core, `spawning_output`.
#' - By year and age: `numbers_at_age` and `unfished_numbers_at_age`, which
#'   also need the ages in `ages`.
#'
#' Each year, or each year and age, is 1 value, with its own expected_mean
#' and log_sd rows that hold it in `timing` and `age`. The penalty reads the
#' total over every category, such as both sexes, so its rows have no fleet or
#' axis level. A 2nd call on the same quantity adds other values with their
#' own mean and sd. For a quantity by age, the rows of all calls form 1 grid
#' of years and ages, so a 2nd call gives the same ages in other years, or
#' the same years at other ages. [initialize_fims()] stops on a year that is
#' not a model year.
#'
#' [run_modified_data_fims()] drops the rows after a retrospective peel's last
#' year, so the peel drops the penalty in those years. In [get_estimates()],
#' the penalty's expected_mean rows hold the log density of each value in
#' `likelihood`.
#'
#' A normal penalty is the same as 1 more observation of the quantity with a
#' known sd. The quantity is not a parameter, so no Jacobian is added. To give
#' the penalty a CV, set sd to the mean times the CV.
#'
#' A lognormal prior or penalty scores x with `dlnorm()`, which includes
#' -log(x). With no other data, it pulls the value toward the lognormal's
#' mode, exp(meanlog - sdlog^2), not its median, exp(meanlog). That is 4%
#' lower at an sdlog of 0.2 and 22% lower at 0.5.
#'
#' @inheritParams add_process
#' @param formula `target ~ normal(mean = , sd = )`, or `target ~` another
#'   distribution with its arguments. Each argument is 1 number, and the
#'   distribution scores the target on the scale the left side names. Or
#'   `cbind(target_1, target_2) ~ dmvnorm(mean = , sigma = )`, with 1 mean
#'   per target and a covariance matrix.
#' @param module_name,fleet Which module and fleet the target belongs to.
#'   For a prior with `cbind()`, 1 value shared by all targets, or 1 per
#'   target in the order of `cbind()`.
#' @param years,ages For a penalty, the years it scores, and for a quantity
#'   by age, the ages. A prior on a parameter scores each of its values and
#'   takes neither.
#' @return The parameter tibble with the prior's rows added.
#' @keywords setup_default_parameters
#' @export
#' @examples
#' \dontrun{
#' parameters <- setup_default_parameters(FIMSFrame(data_big)) |>
#'   dplyr::mutate(estimation_type = dplyr::if_else(
#'     label == "steepness", "fixed_effects", estimation_type
#'   ))
#' # A normal prior on steepness
#' parameters |>
#'   add_priors(steepness ~ normal(mean = 0.75, sd = 0.1),
#'     module_name = "Recruitment"
#'   )
#' # A normal prior on steepness on the logit scale it is estimated on
#' parameters |>
#'   add_priors(
#'     logit(steepness) ~ normal(mean = logit(0.2, 1, 0.75), sd = 0.5),
#'     module_name = "Recruitment"
#'   )
#' # A penalty on depletion in the last year, 30, at 0.4 with an sd of 0.05
#' parameters |>
#'   add_priors(spawning_biomass_ratio ~ normal(mean = 0.4, sd = 0.05),
#'     module_name = "Population", years = 30
#'   )
#' # A multivariate normal prior on log M and log k, such as from FishLife.
#' # Data with no weight at age give von Bertalanffy growth.
#' data_von_bertalanffy <- FIMSFrame(
#'   dplyr::filter(data_big, type != "weight_at_age")
#' )
#' prior_mean <- c(log(0.25), log(0.18))
#' prior_sigma <- matrix(c(0.04, 0.03, 0.03, 0.09), 2)
#' setup_default_parameters(data_von_bertalanffy) |>
#'   # Estimate M, which is constant by default, so the prior acts on M and k.
#'   dplyr::mutate(estimation_type = dplyr::if_else(
#'     label == "M", "fixed_effects", estimation_type
#'   )) |>
#'   add_priors(
#'     cbind(log(M), log(growth_coefficient)) ~
#'       dmvnorm(mean = prior_mean, sigma = prior_sigma),
#'     module_name = c("NaturalMortality", "Growth")
#'   )
#' }
add_priors <- function(parameters, formula, module_name, fleet = NA_character_,
                       years = NULL, ages = NULL) {
  parameters <- add_process_columns(parameters)
  if (length(formula) == 3 && is.call(formula[[2]]) &&
    identical(formula[[2]][[1]], as.name("cbind"))) {
    if (!is.null(years) || !is.null(ages)) {
      cli::cli_abort(c(
        "x" = "{.arg years} or {.arg ages} is given for a prior on
        {.code {deparse1(formula[[2]])}}.",
        "i" = "They pick the values of a model quantity, such as
        {.val spawning_biomass}. A prior on parameters scores each of their
        values."
      ))
    }
    return(add_multivariate_prior(parameters, formula, module_name, fleet))
  }
  # The target is its natural label, or its link on the scale it is
  # estimated on, such as log(M).
  left <- formula_target(formula[[2]], "prior")
  target <- left[["label"]]
  if (module_name %in% "Population" && target %in% prior_quantities) {
    if (left[["link"]] != "identity") {
      cli::cli_abort(c(
        "x" = "The prior is on {.code {deparse1(formula[[2]])}}.",
        "i" = "A prior on a function of a model quantity, such as its log, is
        not supported. Use {.code dlnorm()} on the quantity, or
        {.code normal()} with an sd of the mean times a CV."
      ))
    }
    if (!all(is.na(fleet))) {
      cli::cli_abort(c(
        "x" = "The penalty on {.val {target}} names the fleet
        {.val {fleet}}.",
        "i" = "A penalty reads the population total over every fleet and
        category, so it takes no {.arg fleet}."
      ))
    }
    prior <- read_prior(formula[[3]], target, environment(formula))
    return(add_quantity_prior(parameters, target, prior, years, ages))
  }
  if (!is.null(years) || !is.null(ages)) {
    cli::cli_abort(c(
      "x" = "{.arg years} or {.arg ages} is given for a prior on
      {.val {target}}, a parameter.",
      "i" = "They pick the values of a model quantity, such as
      {.val spawning_biomass}. A prior on a parameter scores each of its
      values."
    ))
  }
  target <- prior_target(parameters, left, module_name, fleet)
  prior <- read_prior(formula[[3]], target[["label"]], environment(formula))
  check_new_prior(parameters, target, module_name)
  template <- prior_template(parameters, target, prior[["distribution"]])
  parameter_rows <- Map(function(row_label, row_value) {
    dplyr::mutate(template, label = row_label, value = row_value)
  }, names(prior[["rows"]]), prior[["rows"]])
  dplyr::bind_rows(
    parameters,
    dplyr::mutate(template, label = "expected_mean", value = prior[["mean"]]),
    unname(parameter_rows)
  )
}

# The model quantities a prior can name, with module_name "Population": the
# population quantities by year, and by year and age (R/core_model.R).
prior_quantities <- c(
  population_quantities_by_year, population_quantities_by_year_age
)

#' Write the rows of a penalty on a model quantity
#'
#' A model quantity, such as spawning biomass, has no rows of its own, so the
#' penalty's rows say which of its values are scored: 1 expected_mean row and
#' 1 row per density parameter, such as log_sd, for each year, or each year
#' and age, in `timing` and `age`. quantity_prior_density() reads the
#' quantity there.
#'
#' @inheritParams add_priors
#' @param target The quantity's name.
#' @param prior The output of read_prior().
#' @noRd
add_quantity_prior <- function(parameters, target, prior, years, ages) {
  is_by_age <- target %in% population_quantities_by_year_age
  is_whole <- function(values) {
    is.numeric(values) && length(values) > 0 && all(is.finite(values)) &&
      all(values == round(values)) && anyDuplicated(values) == 0
  }
  if (!is_whole(years)) {
    cli::cli_abort(c(
      "x" = "{.arg years} is {.val {deparse1(years)}} for the penalty on
      {.val {target}}.",
      "i" = "A penalty scores a model quantity in the years given in
      {.arg years}, whole numbers on the scale of the data's {.var timing},
      such as {.code years = 2010}."
    ))
  }
  if (is_by_age && !is_whole(ages)) {
    cli::cli_abort(c(
      "x" = "{.arg ages} is {.val {deparse1(ages)}} for the penalty on
      {.val {target}}.",
      "i" = "{.val {target}} has 1 value per year and age, so the penalty
      needs the ages it scores in {.arg ages}, such as {.code ages = 3}."
    ))
  }
  if (!is_by_age && !is.null(ages)) {
    cli::cli_abort(c(
      "x" = "{.arg ages} is given for the penalty on {.val {target}}.",
      "i" = "{.val {target}} has 1 value per year. Only
      {.val {population_quantities_by_year_age}} take {.arg ages}."
    ))
  }
  values <- expand.grid(
    timing = as.integer(years), age = if (is_by_age) ages else NA_real_
  )
  is_mean_row <- parameters[["distribution_type"]] %in% "prior" &
    parameters[["module_name"]] %in% "Population" &
    parameters[["target_label"]] %in% target &
    parameters[["label"]] %in% "expected_mean"
  scored <- dplyr::semi_join(
    values, parameters[is_mean_row, ],
    by = c("timing", "age")
  )
  if (nrow(scored) > 0) {
    cli::cli_abort(c(
      "x" = "{.val {target}} already has a penalty in
      {cli::qty(nrow(scored))}year{?s} {.val {unique(scored[['timing']])}}.",
      "i" = "Each value of a model quantity takes 1 penalty. Give the other
      years, or remove the rows with {.code dplyr::filter(parameters,
      !target_label %in% \"{target}\")}."
    ))
  }
  earlier_distribution <- unique(parameters[["distribution"]][is_mean_row])
  if (!all(earlier_distribution %in% prior[["distribution"]])) {
    cli::cli_abort(c(
      "x" = "The penalty on {.val {target}} is {.code {prior[['family']]}},
      and an earlier call's is {.val {earlier_distribution}}.",
      "i" = "Every call on 1 quantity uses the same distribution."
    ))
  }
  # The mean and sd of a quantity by age are read as 1 matrix by year and age
  # (shape_parameter()), so the rows of every call need each age in each
  # year.
  cells <- dplyr::bind_rows(
    parameters[is_mean_row, c("timing", "age")], values
  )
  is_grid <- nrow(cells) == length(unique(cells[["timing"]])) *
    length(unique(cells[["age"]]))
  if (is_by_age && !is_grid) {
    earlier <- parameters[is_mean_row, ]
    cli::cli_abort(c(
      "x" = "The penalty on {.val {target}} would score years
      {.val {sort(unique(cells[['timing']]))}} and ages
      {.val {sort(unique(cells[['age']]))}}, but not each age in each
      year.",
      "i" = "The rows of every call on a quantity by age form 1 grid of
      years and ages. Give the ages {.val {sort(unique(earlier[['age']]))}}
      in other years, or the years
      {.val {sort(unique(earlier[['timing']]))}} at other ages."
    ))
  }
  # The mean, then each density parameter, such as log_sd, for every value.
  row_values <- c(list(expected_mean = prior[["mean"]]), prior[["rows"]])
  rows <- lapply(row_values, function(value) {
    tibble::tibble(values, value = value)
  })
  rows <- dplyr::bind_rows(rows, .id = "label") |>
    dplyr::mutate(
      module_name = "Population", estimation_type = "constant",
      distribution_type = "prior", distribution = prior[["distribution"]],
      target_label = target
    )
  dplyr::bind_rows(parameters, rows)
}

#' Read a prior's density and its values
#'
#' The prior is a call to a density of the uncertainty column
#' (data_families()) with its argument names there, or to `normal()`, which
#' is `dnorm()`. Its parameters become rows by the names the log density uses
#' (`values` in the density's formula), such as log_sd for the sd. The
#' density's check runs on the prior's own parameters here. The values it
#' scores are checked when the model is built (check_prior_values()), on
#' the scale the model estimates them.
#'
#' @param prior The right side of the add_priors() formula.
#' @param target The target's name, for messages.
#' @param environment Where the formula was written, for variables in it.
#' @return A list with `family`, `distribution` (for the distribution column,
#'   such as "Dnorm"), `mean` and `rows` (by the log density's names, such as
#'   `log_sd`).
#' @noRd
read_prior <- function(prior, target, environment) {
  families <- data_families()
  name <- if (is.call(prior)) deparse1(prior[[1]]) else ""
  family <- if (name == "normal") "dnorm" else name
  if (family == "dmvnorm") {
    cli::cli_abort(c(
      "x" = "The prior on {.val {target}} is {.code dmvnorm()}.",
      "i" = "A multivariate normal prior is on 2 or more targets, named in
      {.code cbind()}, such as {.code cbind(log(M), log(growth_coefficient))
      ~ dmvnorm(mean = , sigma = )}."
    ))
  }
  if (!family %in% names(families)) {
    cli::cli_abort(c(
      "x" = "The prior is {.code {deparse1(prior)}}.",
      "i" = "A prior can be {.code normal(mean = , sd = )} or a distribution
      of the {.var uncertainty} column: {.or {.code {names(families)}}}."
    ))
  }
  family_formula <- families[[family]][["formula"]]
  # A prior's rows hold the parameters a fit estimates, so a density with a
  # parameter that is never estimated cannot be a prior.
  unused <- unfitted_parameters(family_formula)
  if (length(unused) > 0) {
    cli::cli_abort(c(
      "x" = "{.code {family}} cannot be a prior, because its {.arg {unused}}
      {?is/are} not estimated.",
      "i" = "Use another distribution, such as
      {.code {target} ~ normal(mean = , sd = )}."
    ))
  }
  argument_names <- c(
    family_formula[["expected"]], family_formula[["parameters"]]
  )
  usage <- paste0(name, "(", paste(argument_names, "= ", collapse = ", "), ")")
  unknown <- setdiff(names(prior[-1]), c(argument_names, ""))
  if (length(unknown) > 0) {
    cli::cli_abort(c(
      "x" = "The prior on {.val {target}} gives {.arg {unknown}}.",
      "i" = "Give it as {.code {target} ~ {usage}}."
    ))
  }
  # Match the arguments as R would, so normal(log(0.5), 0.2) works too.
  signature <- function() NULL
  formals(signature) <- stats::setNames(
    rep(alist(argument = ), length(argument_names)), argument_names
  )
  prior_arguments <- as.list(match.call(signature, prior))[-1]
  # The arguments may name variables from where the formula was written.
  values <- lapply(stats::setNames(nm = argument_names), function(argument) {
    value <- eval(prior_arguments[[argument]], environment)
    if (!is_single_number(value)) {
      cli::cli_abort(c(
        "x" = "The prior {argument} of {.val {target}} is
        {.code {deparse1(prior_arguments[[argument]])}}.",
        "i" = "The prior {argument} must be 1 number.",
        "i" = "Give it as {.code {target} ~ {usage}}."
      ))
    }
    value
  })
  parameters <- values[family_formula[["parameters"]]]
  # The density's own check of the prior's parameters, such as a positive
  # sd, before they are written as rows, so log() of a negative sd is never
  # taken. There are no target values to check yet.
  check <- families[[family]][["check"]]
  if (!is.null(check)) {
    problems <- stats::na.omit(check(NA_real_, parameters))
    if (length(problems) > 0) {
      cli::cli_abort(c(
        "x" = "The {.code {name}} prior on {.val {target}} has
        {problems[[1]]}.",
        "i" = "The prior's parameters must be values {.code {name}}
        allows."
      ))
    }
  }
  rows <- family_formula[["values"]](lapply(parameters, list))
  list(
    family = family,
    distribution = paste0(
      toupper(substring(family, 1, 1)), substring(family, 2)
    ),
    mean = values[[family_formula[["expected"]]]],
    rows = rows
  )
}

#' The target a prior formula names
#'
#' @param parameters The parameter tibble.
#' @param left The label and link of the left side of the formula, such as
#'   `log(M)` (formula_target()).
#' @inheritParams add_priors
#' @return A list with `label`, the prior's target_label, `is_target`, the
#'   target's rows, `labels`, the target's natural and working flat labels,
#'   and `fleets`, the fleets of its rows.
#' @noRd
prior_target <- function(parameters, left, module_name, fleet) {
  target <- left[["label"]]
  is_target <- prior_target_rows(parameters, target, module_name, fleet)
  first_row <- dplyr::slice(parameters, which(is_target)[1])
  transformation <- target_transformation(parameters, first_row)
  check_prior_link(target, left[["link"]], transformation)
  # The prior's target_label is the target's working flat label for a prior
  # on the working scale, such as log_M or log_q_log_sd, and its natural flat
  # label otherwise.
  target_labels <- c(
    target,
    flat_label(dplyr::mutate(
      first_row,
      label = working_label(first_row, transformation)
    ))
  )
  if (left[["link"]] != "identity") {
    target <- target_labels[2]
  }
  list(
    label = target, is_target = is_target, labels = target_labels,
    fleets = unique(parameters[["fleet"]][is_target])
  )
}

#' Stop when a prior's target already has a prior
#'
#' @param parameters The parameter tibble.
#' @param target The output of prior_target().
#' @param module_name The target's module.
#' @noRd
check_new_prior <- function(parameters, target, module_name) {
  is_repeated <- has_prior(
    parameters, target[["labels"]], module_name, target[["fleets"]]
  )
  if (is_repeated) {
    cli::cli_abort(c(
      "x" = "{.val {target[['label']]}} already has a prior.",
      "i" = "Use 1 call per target."
    ))
  }
  invisible(TRUE)
}

#' The row a prior's own rows are made from
#'
#' @param parameters The parameter tibble.
#' @param target The output of prior_target().
#' @param distribution The `distribution` column, such as "Dnorm".
#' @noRd
prior_template <- function(parameters, target, distribution) {
  template <- dplyr::slice(parameters, which(target[["is_target"]])[1]) |>
    dplyr::mutate(
      age = NA, timing = NA, estimation_type = "constant",
      map_group = NA_integer_, re_structure = NA_character_,
      target_label = target[["label"]], distribution_type = "prior",
      distribution = .env[["distribution"]]
    )
  # The prior scores every value of its target, so its rows have NA in every
  # column that is not reserved, such as an axis, which covers every level.
  template[setdiff(names(template), partition_reserved_names)] <- NA
  template
}

#' Write 1 multivariate normal prior on several targets
#'
#' `cbind(log(M), log(growth_coefficient)) ~ dmvnorm(mean = prior_mean,
#' sigma = prior_sigma)` writes an expected_mean and a log_sd row for each
#' target, as a normal prior does, with the distribution "Dmvnorm". It then
#' writes 1 cholesky_correlation row per pair of targets in the first
#' target's module and owner, in the order RTMB::unstructured() reads its
#' free values. A
#' pair's `target_label` names its 2 targets by flat name, such as
#' "NaturalMortality.log_M:Growth.log_growth_coefficient", because the
#' targets can be in 2 modules. multivariate_prior_densities() reads the rows
#' as 1 density.
#' @inheritParams add_priors
#' @noRd
add_multivariate_prior <- function(parameters, formula, module_name, fleet) {
  target_terms <- as.list(formula[[2]])[-1]
  terms <- vapply(target_terms, deparse1, character(1))
  n_targets <- length(terms)
  if (n_targets < 2) {
    cli::cli_abort(c(
      "x" = "{.code cbind()} names {.val {terms}}.",
      "i" = "A multivariate normal prior needs 2 or more targets. For 1
      target, write {.code {terms} ~ normal(mean = , sd = )}."
    ))
  }
  if (!length(module_name) %in% c(1, n_targets) ||
    !length(fleet) %in% c(1, n_targets)) {
    cli::cli_abort(c(
      "x" = "{.code cbind()} names {n_targets} targets, with
      {length(module_name)} {.arg module_name} and {length(fleet)}
      {.arg fleet} value{?s}.",
      "i" = "Give 1 {.arg module_name} and 1 {.arg fleet} shared by all
      targets, or 1 per target in the order of {.code cbind()}."
    ))
  }
  module_name <- rep_len(module_name, n_targets)
  fleet <- rep_len(fleet, n_targets)
  targets <- lapply(seq_len(n_targets), function(index) {
    target <- prior_target(
      parameters, formula_target(target_terms[[index]], "prior"),
      module_name[index], fleet[index]
    )
    # Each category reads 1 value of each target. A target with values by
    # year or age has several values in a category, and the prior would
    # score 1 of them. A constant target is scored, as in a prior on 1
    # target.
    rows <- dplyr::filter(parameters, target[["is_target"]])
    if (any(!is.na(rows[["timing"]]) | !is.na(rows[["age"]]))) {
      cli::cli_abort(c(
        "x" = "{.code {terms[index]}} has values by year or age.",
        "i" = "A multivariate normal prior scores 1 value of each target in
        each category.",
        "i" = "To link the values of 1 parameter by year, use
        {.fn add_process}, such as {.code log(M) ~ 1 + (1 | year)}."
      ))
    }
    check_new_prior(parameters, target, module_name[index])
    target
  })
  # 1 parameter named twice, such as cbind(M, log(M)), would be scored as 2
  # values. Its 2 terms find the same rows.
  target_row <- vapply(targets, function(target) {
    which(target[["is_target"]])[1]
  }, integer(1))
  if (anyDuplicated(target_row) > 0) {
    cli::cli_abort(c(
      "x" = "{.code cbind()} names {.val {terms}}, and
      {.val {terms[target_row %in% target_row[duplicated(target_row)]]}} are
      the same parameter.",
      "i" = "Name each parameter once."
    ))
  }
  prior <- read_multivariate_prior(formula[[3]], terms, environment(formula))
  templates <- lapply(targets, function(target) {
    prior_template(parameters, target, "Dmvnorm")
  })
  target_names <- vapply(templates, function(template) {
    flat_name(template, template[["target_label"]])
  }, character(1))
  # A pair's target_label joins its 2 flat names with ":", and
  # multivariate_prior_densities() splits it there.
  has_colon <- grepl(":", target_names, fixed = TRUE)
  if (any(has_colon)) {
    colon_fleets <- vapply(templates[has_colon], function(template) {
      template[["fleet"]][1]
    }, character(1))
    cli::cli_abort(c(
      "x" = "The fleet {.val {unique(colon_fleets)}} has a {.val :} in its
      name.",
      "i" = "The correlation rows of a multivariate normal prior name their 2
      targets joined by {.val :}, so a fleet in the prior cannot have one.",
      "i" = "Rename the fleet in the data, such as {.val survey_1}."
    ))
  }
  target_rows <- lapply(seq_len(n_targets), function(index) {
    dplyr::mutate(templates[[index]][c(1, 1), ],
      label = c("expected_mean", "log_sd"),
      value = c(prior[["mean"]][index], prior[["log_sd"]][index])
    )
  })
  # The lower triangle of the correlation matrix, by column: a:b, a:c, b:c.
  pairs <- which(lower.tri(diag(n_targets)), arr.ind = TRUE)
  correlations <- dplyr::mutate(templates[[1]][rep(1, nrow(pairs)), ],
    label = "cholesky_correlation",
    value = prior[["cholesky_correlation"]],
    target_label = paste(
      target_names[pairs[, "col"]], target_names[pairs[, "row"]],
      sep = ":"
    )
  )
  dplyr::bind_rows(parameters, target_rows, correlations)
}

#' Read a multivariate normal prior's mean and covariance
#'
#' `sigma` becomes 1 sd per target and the free values of
#' RTMB::unstructured() for its correlation matrix R. unstructured() makes R
#' the correlation matrix of L L', with L lower triangular with 1s on its
#' diagonal, from the lower triangle of L by column. The Cholesky factor of R
#' with each row divided by its diagonal value is such an L.
#'
#' @param prior The right side of the add_priors() formula.
#' @param terms The targets as `cbind()` names them, which the names of
#'   `mean` and `sigma`, if any, must be.
#' @param environment Where the formula was written, for variables in it.
#' @return A list with the `mean`, the `log_sd` and the
#'   `cholesky_correlation` free values.
#' @noRd
read_multivariate_prior <- function(prior, terms, environment) {
  usage <- "dmvnorm(mean = , sigma = )"
  name <- if (is.call(prior)) deparse1(prior[[1]]) else ""
  if (name != "dmvnorm") {
    cli::cli_abort(c(
      "x" = "The prior on {.code cbind()} is {.code {deparse1(prior)}}.",
      "i" = "A prior on 2 or more targets is {.code {usage}}."
    ))
  }
  unknown <- setdiff(names(prior[-1]), c("mean", "sigma", ""))
  if (length(unknown) > 0) {
    cli::cli_abort(c(
      "x" = "The {.code dmvnorm()} prior gives {.arg {unknown}}.",
      "i" = "Give it as {.code {usage}}."
    ))
  }
  arguments <- as.list(match.call(function(mean, sigma) NULL, prior))[-1]
  if (!all(c("mean", "sigma") %in% names(arguments))) {
    cli::cli_abort(c(
      "x" = "The {.code dmvnorm()} prior leaves out
      {.arg {setdiff(c('mean', 'sigma'), names(arguments))}}.",
      "i" = "Give it as {.code {usage}}."
    ))
  }
  mean <- eval(arguments[["mean"]], environment)
  sigma <- eval(arguments[["sigma"]], environment)
  check_multivariate_prior_values(mean, sigma, terms)
  standard_deviation <- sqrt(diag(sigma))
  lower <- t(chol(sigma / outer(standard_deviation, standard_deviation)))
  # Element [i, j] divided by the diagonal value of row i.
  unit_lower <- lower / diag(lower)
  list(
    mean = unname(mean),
    log_sd = unname(log(standard_deviation)),
    cholesky_correlation = unit_lower[lower.tri(unit_lower)]
  )
}

#' Stop unless a multivariate normal prior's mean and covariance fit its
#' targets
#'
#' Names are read only as a check, so a mean in another order than
#' `cbind()` stops rather than being read against the wrong target.
#'
#' @param mean,sigma The prior's mean and covariance.
#' @param terms The targets as `cbind()` names them.
#' @noRd
check_multivariate_prior_values <- function(mean, sigma, terms) {
  n_targets <- length(terms)
  shape <- "{.arg mean} is {n_targets} numbers and {.arg sigma} is a
  {n_targets} by {n_targets} matrix, 1 row and column per target of
  {.code cbind()}, in its order."
  if (!is.numeric(mean) || length(mean) != n_targets ||
    !all(is.finite(mean)) || !is.matrix(sigma) || !is.numeric(sigma) ||
    !identical(dim(sigma), c(n_targets, n_targets)) ||
    !all(is.finite(sigma))) {
    cli::cli_abort(c(
      "x" = "The {.code dmvnorm()} prior on {.code {terms}} has a
      {.arg mean} of length {.val {length(mean)}} and a {.arg sigma} of size
      {.val {NROW(sigma)}} by {.val {NCOL(sigma)}}.",
      "i" = shape,
      "i" = "Every value must be a finite number."
    ))
  }
  given_names <- list(names(mean), rownames(sigma), colnames(sigma))
  is_misnamed <- vapply(given_names, function(given) {
    !is.null(given) && !identical(unname(given), terms)
  }, logical(1))
  if (any(is_misnamed)) {
    cli::cli_abort(c(
      "x" = "The {.code dmvnorm()} prior names its targets
      {.val {unique(unlist(given_names[is_misnamed]))}}.",
      "i" = "Names of {.arg mean}, and of the rows and columns of
      {.arg sigma}, are the targets as {.code cbind()} names them, in its
      order: {.val {terms}}.",
      "i" = "Rename them, or remove them with {.fn unname}."
    ))
  }
  if (!isSymmetric(unname(sigma))) {
    cli::cli_abort(c(
      "x" = "The {.arg sigma} of the {.code dmvnorm()} prior is not
      symmetric.",
      "i" = "A covariance matrix has {.code sigma[i, j] == sigma[j, i]}."
    ))
  }
  is_positive_definite <- !inherits(
    tryCatch(chol(sigma), error = function(error) error), "error"
  )
  if (!is_positive_definite) {
    cli::cli_abort(c(
      "x" = "The {.arg sigma} of the {.code dmvnorm()} prior is not positive
      definite.",
      "i" = "A covariance matrix has a positive variance for every target and
      correlations that fit together, so {.code chol(sigma)} works.",
      "i" = "Check its eigenvalues with {.code eigen(sigma)[[\"values\"]]}."
    ))
  }
  invisible(TRUE)
}

#' The tibble rows a prior's target names
#'
#' See add_priors() for how targets are named. A target that has its own
#' process (e.g., log_devs) cannot also take a prior.
#' @noRd
prior_target_rows <- function(parameters, target, module_name, fleet) {
  in_module <- parameters[["module_name"]] == module_name &
    (is.na(fleet) | parameters[["fleet"]] %in% fleet)
  is_prior_row <- parameters[["distribution_type"]] %in% "prior" &
    !is.na(parameters[["target_label"]])
  is_target <- in_module & flat_label(parameters) == target & !is_prior_row
  if (!any(is_target)) {
    check_working_target(parameters, target, in_module & !is_prior_row)
  }
  # Labels are natural, so a prior on k is `growth_coefficient ~ ...` on k,
  # or `log(growth_coefficient) ~ ...` on the log scale it is estimated on,
  # not `log_growth_coefficient ~ ...`. EWAA has no growth parameters.
  if (module_name == "Growth") {
    growth <- dplyr::filter(
      parameters, in_module, is.na(.data[["target_label"]])
    )
    growth_type <- unique(stats::na.omit(growth[["module_type"]]))
    check_growth_has_parameters(growth_type, target, "prior")
    check_old_growth_label(target, growth_scales(growth), "prior")
  }
  check_target_rows(parameters, is_target, target, module_name, fleet)
  # The process on the target names it by its working label (add_process()).
  first_row <- dplyr::slice(parameters, which(is_target)[1])
  process_label <- working_label(
    first_row, target_transformation(parameters, first_row)
  )
  # A transition is found by its name, which add_priors() does not take.
  if (module_name == "Transition") {
    cli::cli_abort(c(
      "x" = "Priors on transition parameters are not supported.",
      "i" = "Fix the transition's values, or estimate them with no prior."
    ))
  }
  # Derived values are a mean plus a deviation, so a prior on them would
  # score a sum of parameters. Put it on the mean instead.
  if (any(parameters[["estimation_type"]][is_target] %in% "derived")) {
    cli::cli_abort(c(
      "x" = "{.val {target}} is derived from its process's mean and
      deviations, so it cannot take a prior.",
      "i" = "Put a prior on the process's parameters instead, e.g.,
      {.code {process_label}_expected_mean ~ normal(...)}."
    ))
  }
  hyperparameter_labels <- c(
    "expected_mean", "sd", "rho", "rho_age", "rho_year",
    "cholesky_correlation"
  )
  if (any(parameters[["distribution_type"]][is_target] %in% "process") &&
    !any(parameters[["label"]][is_target] %in% hyperparameter_labels)) {
    cli::cli_abort(c(
      "x" = "{.val {target}} has a process, so it cannot also take a prior.",
      "i" = "Put a prior on the process's parameters instead, e.g.,
      {.code {process_label}_sd ~ normal(...)}."
    ))
  }
  is_target
}

#' Stop when a prior names its target by its working name
#'
#' Labels are natural, so `log_q_log_sd`, the name of the sd of a process on
#' log_q on the scale the model estimates it, is written `log(log_q_sd)`.
#'
#' @param parameters The parameter tibble.
#' @param target The name the prior gives.
#' @param is_candidate The rows of the module and fleet that a prior can
#'   target.
#' @noRd
check_working_target <- function(parameters, target, is_candidate) {
  working_flat_label <- flat_label(dplyr::mutate(
    parameters,
    label = working_label(parameters)
  ))
  is_working <- is_candidate & working_flat_label == target
  if (!any(is_working)) {
    return(invisible(TRUE))
  }
  row <- dplyr::slice(parameters, which(is_working)[1])
  natural_label <- flat_label(row)
  transformation <- parameter_rules(row)[["transformation"]]
  cli::cli_abort(c(
    "x" = "The prior formula names {.val {target}}, the name of
    {.val {natural_label}} on the {transformation} scale.",
    "i" = "Write {.code {transformation}({natural_label}) ~ ...} for a prior
    on that scale, or {.code {natural_label} ~ ...} for a prior on
    {.val {natural_label}}."
  ))
}

#' Stop when a prior names its target on a scale the model does not use
#'
#' A prior is on the natural value, `M ~ ...`, or on the scale the model
#' estimates it, `log(M) ~ ...`.
#'
#' @param target The target's label.
#' @param link The link the formula writes.
#' @param transformation The scale the model estimates the target on
#'   (target_transformation()).
#' @noRd
check_prior_link <- function(target, link, transformation) {
  if (link %in% c("identity", transformation)) {
    return(invisible(TRUE))
  }
  working_formula <- paste(link_form(target, transformation), "~ ...")
  cli::cli_abort(c(
    "x" = "The prior formula names {.val {target}} on the {scale_name(link)}
    scale.",
    "i" = if (transformation == "identity") {
      "{.val {target}} is estimated on the natural scale. Write
      {.code {target} ~ ...}."
    } else {
      "{.val {target}} is estimated on the {scale_name(transformation)}
      scale. Write {.code {target} ~ ...} for a prior on {.val {target}}, or
      {.code {working_formula}} for a prior on that scale."
    }
  ))
}

#' The scale the model estimates a row on
#'
#' From the rules of its label, or for a growth value, from how L1 and L2
#' are estimated (growth_scales()).
#'
#' @param parameters The parameter tibble.
#' @param row 1 row of it.
#' @return "identity", "log", "logit" or "log_difference".
#' @noRd
target_transformation <- function(parameters, row) {
  if (row[["module_name"]] %in% "Growth" && is.na(row[["target_label"]])) {
    return(growth_scales(parameters)[[row[["label"]]]])
  }
  parameter_rules(row)[["transformation"]]
}

# Helpers ----------------------------------------------------------------------

# The rules of a process's own sd and rho rows (parameter_rules()), with the
# columns described in R/core_forms.R. Each is 1 value for the process, and
# holds a natural value, estimated on the log or logit scale.
process_rules <- tibble::tribble(
  ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower, ~upper,
  "sd", NA, NA, FALSE, "log", 0, Inf,
  "rho", NA, NA, FALSE, "logit", -1, 1,
  "rho_age", NA, NA, FALSE, "logit", -1, 1,
  "rho_year", NA, NA, FALSE, "logit", -1, 1
)

# An estimated L2 is estimated as log(L2 - L1), so L2 stays above L1
# (growth_to_working_scale()). A process or prior on it names that
# difference. This is the only formula target that is not 1 label.
length_difference <- quote(log(mean_length_old - mean_length_young))

#' The label and link of the left side of a process or prior formula
#'
#' `q` is the label q, and `log(q)` is q on the log scale.
#' `log(mean_length_old - mean_length_young)` is mean_length_old on the
#' log_difference scale. An old label, such as `log_q`, stops, so its value
#' is never read on the natural scale.
#'
#' @param left The left side of the formula.
#' @param formula_type "process" or "prior", for the message.
#' @return A list with the `label` and its `link`: "identity", "log",
#'   "logit" or "log_difference".
#' @noRd
formula_target <- function(left, formula_type) {
  if (identical(left, length_difference)) {
    return(list(label = "mean_length_old", link = "log_difference"))
  }
  is_link <- is.call(left) && length(left) == 2 && is.name(left[[2]]) &&
    deparse1(left[[1]]) %in% c("log", "logit")
  if (!is.name(left) && !is_link) {
    cli::cli_abort(c(
      "x" = "The left side of the {formula_type} formula is
      {.code {deparse1(left)}}.",
      "i" = "Write a label, such as {.code steepness}, or its log or logit,
      such as {.code log(q)}. A process or prior on an estimated
      {.val mean_length_old} is written
      {.code {deparse1(length_difference)} ~ ...}."
    ))
  }
  target <- if (is_link) {
    list(label = as.character(left[[2]]), link = deparse1(left[[1]]))
  } else {
    list(label = as.character(left), link = "identity")
  }
  renamed <- renamed_labels[
    renamed_labels[["old_label"]] == target[["label"]],
  ]
  if (nrow(renamed) > 0) {
    # The old label's prefix is the scale it is estimated on, such as logit
    # for logit_steep.
    link <- sub("_.*", "", renamed[["old_label"]])
    new_label <- renamed[["label"]]
    stop_old_label(
      target[["label"]], new_label, link_form(new_label, link), formula_type
    )
  }
  target
}

#' Stop on a formula that names an old label
#'
#' @param old_label The label the formula names, such as log_q.
#' @param label The natural label that replaced it, such as q.
#' @param working_form The left side that names the label on the scale it is
#'   estimated on, such as `log(q)` (link_form()).
#' @param formula_type "process" or "prior".
#' @noRd
stop_old_label <- function(old_label, label, working_form, formula_type) {
  cli::cli_abort(c(
    "x" = "The {formula_type} formula names {.val {old_label}}.",
    "i" = "{.val {old_label}} is now written {.code {working_form}}.",
    "i" = if (formula_type == "prior") {
      "For a prior on {.val {label}} itself, write {.code {label} ~ ...}."
    }
  ))
}

#' The left side of a formula that names a label on a scale
#'
#' `log(q)` for q on the log scale, the label itself on the natural scale,
#' and `log(mean_length_old - mean_length_young)` for mean_length_old on the
#' log_difference scale.
#'
#' @param label The label.
#' @param link "identity", "log", "logit" or "log_difference".
#' @noRd
link_form <- function(label, link) {
  switch(link,
    identity = label,
    log_difference = deparse1(length_difference),
    paste0(link, "(", label, ")")
  )
}

#' The name of a scale in messages
#' @param link "identity", "log", "logit" or "log_difference".
#' @noRd
scale_name <- function(link) {
  switch(link,
    identity = "natural",
    log_difference = deparse1(length_difference),
    link
  )
}

#' Stop when a process names its target on another scale than the model
#'
#' A process runs on the scale the model estimates its target on, so the
#' formula writes that link: `log(q) ~ ...` for q, which is estimated on the
#' log scale, and `inflection_point ~ ...` for a label that is not
#' transformed.
#'
#' @param target The target's label.
#' @param link The link the formula writes.
#' @param transformation The scale the model estimates the target on.
#' @noRd
check_process_link <- function(target, link, transformation) {
  if (link == transformation) {
    return(invisible(TRUE))
  }
  right_formula <- link_form(target, transformation)
  cli::cli_abort(c(
    "x" = "The process formula names {.val {target}} on the
    {scale_name(link)} scale.",
    "i" = "{.val {target}} is estimated on the {scale_name(transformation)}
    scale, and its process runs on that scale.",
    "i" = "Write {.code {right_formula} ~ ...}."
  ))
}

#' Is a value 1 finite number?
#' @noRd
is_single_number <- function(value) {
  is.numeric(value) && length(value) == 1 && is.finite(value)
}

#' "not_estimated" is another name for "constant"
#' @noRd
standard_estimation_type <- function(estimation_type) {
  dplyr::if_else(estimation_type == "not_estimated", "constant", estimation_type)
}

#' Split a process formula into its target, fixed term, covariates and random
#' term
#'
#' A bare name on the right that is not a formula variable (year, age, an
#' axis of the partition, or the from and to levels of a transition) is a
#' covariate, such as `SST` in `log(q) ~ 1 + SST + (1 | year)`. Each
#' covariate adds its coefficient times its value in each year to the mean.
#' The fixed term is then the rest: `1`, or 1 term that sets blocks.
#'
#' @param formula The process formula.
#' @param level_variables The axes of the partition, which are formula
#'   variables, not covariates.
#' @noRd
parse_process_formula <- function(formula, level_variables = character(0)) {
  if (length(formula) != 3) {
    cli::cli_abort(c(
      "x" = "The formula has no target on the left.",
      "i" = "Write it as {.code log(q) ~ cut(year, c(-Inf, 10, Inf))}."
    ))
  }
  # The terms of the right side joined by `+`, as a list.
  split_plus <- function(formula_part) {
    if (is.call(formula_part) && identical(formula_part[[1]], as.name("+"))) {
      return(c(split_plus(formula_part[[2]]), split_plus(formula_part[[3]])))
    }
    list(formula_part)
  }
  right_terms <- split_plus(formula[[3]])
  # 0 leaves out the estimated mean, as it leaves out the intercept in R
  # model formulas.
  is_zero <- vapply(right_terms, identical, logical(1), 0)
  right_terms <- right_terms[!is_zero]
  is_random <- vapply(right_terms, is_random_term, logical(1))
  if (sum(is_random) > 1) {
    cli::cli_abort(c(
      "x" = "The formula has {sum(is_random)} random terms.",
      "i" = "Use 1 random term per parameter."
    ))
  }
  formula_variables <- c(
    names(process_index_columns), "from", "to", level_variables
  )
  is_covariate <- !is_random & vapply(right_terms, function(term) {
    is.name(term) && !as.character(term) %in% formula_variables
  }, logical(1))
  covariates <- vapply(right_terms[is_covariate], as.character, character(1))
  if (anyDuplicated(covariates) > 0) {
    cli::cli_abort(c(
      "x" = "The formula names the covariate
      {.val {unique(covariates[duplicated(covariates)])}} more than once.",
      "i" = "Name each covariate once."
    ))
  }
  fixed <- right_terms[!is_random & !is_covariate]
  if (length(fixed) > 1) {
    cli::cli_abort(c(
      "x" = "Additive fixed terms (e.g., {.code cut(age) + cut(year)}) need a
      design matrix, not a map, and are not supported.",
      "i" = "Use an interaction ({.code :}).",
      "i" = covariate_name_hint
    ))
  }
  has_mean <- !any(is_zero)
  if (!has_mean && length(fixed) > 0) {
    cli::cli_abort(c(
      "x" = "The formula has 0 and the fixed term
      {.code {deparse1(fixed[[1]])}}.",
      "i" = "0 leaves out the mean that the fixed term would estimate. Use
      one or the other."
    ))
  }
  if (!has_mean && !any(is_random) && length(covariates) == 0) {
    cli::cli_abort(c(
      "x" = "The formula has 0 and no random term.",
      "i" = "0 leaves out the mean of a process, such as
      {.code log(q) ~ 0 + ar1(1 | year)}."
    ))
  }
  fixed <- if (length(fixed) == 0) 1 else fixed[[1]]
  random <- if (any(is_random)) parse_random_term(right_terms[[which(is_random)]])
  list(
    target = as.character(formula[[2]]),
    has_mean = has_mean,
    fixed = fixed,
    fixed_variables = all.vars(fixed),
    covariates = covariates,
    random = random,
    random_variables = if (!is.null(random)) strsplit(random[["grouping"]], ":")[[1]]
  )
}

#' Is a formula term a random term: `(1 | g)`, `ar1(1 | g)` or `rw(1 | g)`?
#'
#' glmmTMB's other covariance structures around a `|` term, such as
#' `us(0 + age | year)`, are random terms too, so add_process() stops on them
#' with a message rather than reading them as a fixed term. Around anything
#' else, such as `exp(x)`, the call is a fixed term.
#' @noRd
is_random_term <- function(formula_term) {
  if (!is.call(formula_term) || !is.name(formula_term[[1]])) {
    return(FALSE)
  }
  wrapper <- as.character(formula_term[[1]])
  if (wrapper %in% c("(", "ar1", "rw")) {
    return(TRUE)
  }
  wrapper %in% unsupported_random_structures && length(formula_term) == 2 &&
    is.call(formula_term[[2]]) &&
    identical(formula_term[[2]][[1]], as.name("|"))
}

# glmmTMB's covariance structures that add_process() does not fit.
unsupported_random_structures <- c(
  "us", "cs", "diag", "toep", "ou", "hetar1", "rr", "homdiag", "exp", "gau",
  "mat"
)

# The tibble column that each grouping variable of a random term indexes.
# `year` is the `timing` column. Any other variable is its own column.
process_index_columns <- c(year = "timing", age = "age")

#' (1 | year) gives iid, ar1(1 | year) AR1, and rw(1 | year) a random walk,
#' and the same by age. (1 | area) gives iid deviations by axis level.
#'
#' ar1(0 + age | year) means what it does in glmmTMB: an AR1 correlation
#' across the ages of each year, with the years independent (re_structure
#' "ar1_age"). An ar1() around it links the years with an AR1 process too, so
#' ar1(ar1(0 + age | year)) is the 2D AR1 by age and year (re_structure
#' "ar1_age_year"). Both group by age and year, as (1 | age:year) does. Their
#' sd is the innovation sd, not the sd of each value that glmmTMB reports.
#'
#' Whether a grouping's other variables are axes of the model is checked with
#' the parameter tibble (check_process(), check_shared_random_term()).
#' @noRd
parse_random_term <- function(formula_term) {
  wrapper <- as.character(formula_term[[1]])
  inner <- formula_term[[2]]
  is_ar1 <- function(term) is.call(term) && identical(term[[1]], as.name("ar1"))
  # `0 + age | year`, the ages of each year as in glmmTMB. `0 + factor(age)`
  # is the same term, as age is a factor there.
  is_age_within_year <- function(term) {
    is.call(term) && identical(term[[1]], as.name("|")) &&
      deparse1(term[[2]]) %in% c("0 + age", "0 + factor(age)") &&
      identical(term[[3]], as.name("year"))
  }
  if (is_ar1(formula_term) && is_age_within_year(inner)) {
    return(list(structure = "ar1_age", grouping = "age:year"))
  }
  if (is_ar1(formula_term) && is_ar1(inner) &&
    is_age_within_year(inner[[2]])) {
    return(list(structure = "ar1_age_year", grouping = "age:year"))
  }
  # Other glmmTMB structures, a term around another random term, and () or
  # rw() around 0 + age | year are terms that FIMS does not fit.
  if (wrapper %in% unsupported_random_structures || is_random_term(inner) ||
    is_age_within_year(inner)) {
    term_text <- deparse1(formula_term)
    is_across_ages <- grepl("0 + age | year", term_text, fixed = TRUE) ||
      grepl("0 + factor(age) | year", term_text, fixed = TRUE)
    cli::cli_abort(c(
      "x" = "The random term {.code {term_text}} is not implemented.",
      "i" = if (is_across_ages) {
        "Across the ages of each year, a process is
        {.code ar1(0 + age | year)}, with the years independent, or
        {.code ar1(ar1(0 + age | year))}, with the years linked by an AR1
        process too. Other structures around such a term, such as
        {.code us()} or {.code rw()}, are not implemented."
      } else {
        "Random terms are {.code (1 | year)}, {.code ar1(1 | year)} or
        {.code rw(1 | year)}, or the same by age. By age and year, they are
        {.code (1 | age:year)}, {.code ar1(0 + age | year)} or
        {.code ar1(ar1(0 + age | year))}."
      }
    ))
  }
  process_structure <- switch(wrapper,
    "(" = "iid",
    ar1 = "ar1",
    rw = "rw"
  )
  bar <- inner
  if (!is.call(bar) || !identical(bar[[1]], as.name("|")) ||
    !identical(bar[[2]], 1)) {
    cli::cli_abort(c(
      "x" = "The random term {.code {deparse(formula_term)}} is not understood.",
      "i" = "Write random terms as {.code (1 | year)}, {.code ar1(1 | year)} or
      {.code rw(1 | year)}, or the same by age, such as
      {.code rw(1 | age)}. By age and year, write {.code (1 | age:year)},
      {.code ar1(0 + age | year)} or {.code ar1(ar1(0 + age | year))}."
    ))
  }
  random_grouping <- paste(deparse(bar[[3]]), collapse = "")
  has_index <- any(
    names(process_index_columns) %in% strsplit(random_grouping, ":")[[1]]
  )
  if (process_structure != "iid" && has_index &&
    !random_grouping %in% names(process_index_columns)) {
    cli::cli_abort(c(
      "x" = "{.code {process_structure}()} cannot group by
      {.val {random_grouping}}.",
      "i" = "An AR1 process or random walk is 1 series, by year or by age.
      By age and year, {.code ar1(0 + age | year)} is an AR1 process across
      the ages of each year, and {.code ar1(ar1(0 + age | year))} links the
      years too. 1 series per level is not implemented.",
      "i" = "Use {.code (1 | {random_grouping})} for an iid process."
    ))
  }
  list(structure = process_structure, grouping = random_grouping)
}

#' The tibble rows of a process's target, by label, module and fleet or
#' transition
#' @noRd
target_rows <- function(parameters, target, module_name, fleet,
                        transition_name = NA_character_) {
  is_target <- parameters[["label"]] == target &
    parameters[["module_name"]] == module_name &
    (is.na(fleet) | parameters[["fleet"]] %in% fleet) &
    is.na(parameters[["target_label"]])
  if (module_name == "Transition") {
    names <- unique(parameters[["transition_name"]][is_target])
    if (is.na(transition_name) && length(names) > 1) {
      cli::cli_abort(c(
        "x" = "{.val {target}} is in more than 1 transition:
        {.val {names}}.",
        "i" = "Give {.arg transition_name}."
      ))
    }
    is_target <- is_target & (is.na(transition_name) |
      parameters[["transition_name"]] %in% transition_name)
  }
  check_target_rows(parameters, is_target, target, module_name, fleet)
  is_target
}

#' Stop when a random term shared across levels is not one FIMS fits
#'
#' Its grouping variables must be year, age, axes of the partition, or the
#' flow levels of a transition. Its deviations are iid, or an AR1 process by
#' year or by age alone (parse_random_term()), which is 1 series. Levels
#' have no order, so a grouping by levels alone can only be iid.
#' @noRd
check_shared_random_term <- function(random_term, target, level_variables) {
  grouping <- strsplit(random_term[["grouping"]], ":")[[1]]
  unknown <- setdiff(grouping, c("year", "age", level_variables))
  if (length(unknown) > 0) {
    cli::cli_abort(c(
      "x" = "The random term on {.val {target}} groups by
      {.val {unknown}}.",
      "i" = "It can group by year, age or {.val {level_variables}}, alone or
      together."
    ))
  }
  if (random_term[["structure"]] != "iid" &&
    !any(grouping %in% names(process_index_columns))) {
    cli::cli_abort(c(
      "x" = "{.code {random_term[['structure']]}()} on {.val {target}} groups
      by levels alone: {.val {random_term[['grouping']]}}.",
      "i" = "Levels have no order, so an AR1 process or random walk cannot
      step from 1 level to the next.",
      "i" = "Use {.code (1 | {random_term[['grouping']]})} for iid deviations
      by level."
    ))
  }
  if (random_term[["structure"]] == "rw") {
    cli::cli_abort(c(
      "x" = "{.code rw()} on {.val {target}}, shared across its ages, axis
      levels or flows.",
      "i" = "A random walk across levels is not supported. Use
      {.code (1 | {random_term[['grouping']]})} or
      {.code ar1(1 | {random_term[['grouping']]})}."
    ))
  }
  invisible(grouping)
}

#' Stop for a covariate term the model cannot fit
#'
#' A covariate's coefficient is a row labeled by the covariate's name, with
#' the target's working label in `target_label`, as a process's own rows
#' are (write_deviation_process()). So a covariate cannot share a name with
#' those rows or with a column FIMS reserves.
#'
#' @param covariates The covariate names in the formula.
#' @param target The target label.
#' @param random_term The parsed random term, or NULL.
#' @param process_mean The `process_mean` of the target's label.
#' @noRd
check_covariate_terms <- function(covariates, target, random_term,
                                  process_mean) {
  reserved <- intersect(
    covariates, c(process_own_labels, partition_reserved_names)
  )
  if (length(reserved) > 0) {
    cli::cli_abort(c(
      "x" = "The covariate name{?s} {.val {reserved}} {?is/are} a name FIMS
      reserves.",
      "i" = "A covariate's coefficient is a row labeled by its name, beside
      the process's own rows, such as {.val sd}. Give the covariate another
      name, in the data and in the formula."
    ))
  }
  # log_r varies around the stock-recruit curve, the states of numbers at
  # age around the numbers predicted from the year before, and survival
  # deviations around 0, as a mean would be confounded with M.
  if (!is.na(process_mean)) {
    cli::cli_abort(c(
      "x" = "The formula for {.val {target}} has
      {cli::qty(length(covariates))}the covariate{?s} {.val {covariates}},
      but the model sets its mean.",
      "i" = switch(target,
        log_r = "Put the covariate on the recruitment deviations instead, as
        {.code log_devs ~ 0 + SST + (1 | year)}.",
        log_survival_devs = "Survival deviations vary around 0. A covariate
        on survival is a covariate on M, as {.code log(M) ~ 1 + SST}.",
        "A covariate adds to a mean that is a parameter."
      )
    ))
  }
  # A random walk has no mean, and its deviations are not shared across
  # rows (check_shared_random_term()).
  if (isTRUE(random_term[["structure"]] == "rw")) {
    cli::cli_abort(c(
      "x" = "The formula for {.val {target}} has a covariate and a random
      walk.",
      "i" = "A random walk with a covariate is not implemented. Use
      {.code (1 | year)} or {.code ar1(1 | year)} for the variation the
      covariate does not explain."
    ))
  }
  invisible(covariates)
}

# A process's own rows on the scale the user writes and the scale the model
# estimates (process_rules), and its mean and deviations. A covariate's
# coefficient shares their target_label, so no covariate can have these
# names.
process_own_labels <- c(
  "expected_mean", "deviation", "sd", "rho", "rho_age", "rho_year",
  "log_sd", "logit_rho", "logit_rho_age", "logit_rho_year",
  "cholesky_correlation"
)

# The stops on a fixed term that may hold a covariate, such as log(SST),
# end with this hint, as only a bare name is a covariate.
covariate_name_hint <- "A covariate is a bare name, such as {.code SST} in
{.code log(q) ~ 1 + SST}. Transform it in the data, before {.fn FIMSFrame}."

# The stops on a fixed term that reads a vector of its own, such as
# factor(block_id), end with this hint. Blocks given as 0/1 covariate rows
# are tied to the years in the data, not to the order of the rows.
block_covariate_hint <- "To set blocks from your own years, add a 0/1
covariate to the data, such as {.code late} in {.code log(q) ~ 1 + late}."

#' The flow levels of each transition row: the axis it moves along, and its
#' `from` and `to` levels
#'
#' The axis is the one with a level on the row and the `to` level among its
#' levels (transition_key_flows()).
#' @noRd
flow_level_values <- function(rows, categories) {
  axes <- names(categories)
  axis <- vapply(seq_len(nrow(rows)), function(row) {
    match_axis <- axes[vapply(axes, function(axis) {
      !is.na(rows[[axis]][row]) && rows[["to"]][row] %in% categories[[axis]]
    }, logical(1))]
    if (length(match_axis) != 1) {
      cli::cli_abort(c(
        "x" = "A transition row to {.val {rows[['to']][row]}} matches
        {length(match_axis)} axes with a level on the row.",
        "i" = "Each row needs its from level in the axis column of the axis it
        moves along, and a {.var to} level of that axis."
      ))
    }
    match_axis
  }, character(1))
  levels <- unique(categories[[axis[1]]])
  list(
    axis = axis,
    from = factor(
      vapply(seq_len(nrow(rows)), function(row) rows[[axis[row]]][row], character(1)),
      levels = levels
    ),
    to = factor(rows[["to"]], levels = levels)
  )
}

#' Stop when a target names no rows, or rows in more than 1 fleet when no
#' fleet is given
#' @noRd
check_target_rows <- function(parameters, is_target, target, module_name,
                              fleet) {
  if (!any(is_target)) {
    where <- if (is.na(fleet)) module_name else c(module_name, fleet)
    # q, M and init_naa are parameters of their own module types, not of the
    # fleet or the population.
    own_module <- c(
      q = "Catchability", M = "NaturalMortality",
      init_naa = "InitialNumbers"
    )[target]
    if (module_name %in% c("Fleet", "Population") && !is.na(own_module)) {
      cli::cli_abort(c(
        "x" = "There are no {.val {target}} rows for {.val {where}}.",
        "i" = "{.val {target}} is a parameter of the {own_module} module. Use
        {.code module_name = \"{own_module}\"}."
      ))
    }
    cli::cli_abort(c(
      "x" = "There are no {.val {target}} rows for {.val {where}}.",
      "i" = "Check the label, {.arg module_name} and {.arg fleet}, e.g., with
      {.code dplyr::distinct(parameters, module_name, fleet, label)}."
    ))
  }
  target_fleets <- unique(stats::na.omit(parameters[["fleet"]][is_target]))
  if (is.na(fleet) && length(target_fleets) > 1) {
    cli::cli_abort(c(
      "x" = "{.val {target}} is in more than 1 fleet: {.val {target_fleets}}.",
      "i" = "Give {.arg fleet}."
    ))
  }
  invisible(is_target)
}

#' Does a target already have a prior?
#'
#' @param fleets The fleets of the target's rows (NA for a population
#'   module).
#' @noRd
has_prior <- function(parameters, target, module_name, fleets) {
  any(
    parameters[["distribution_type"]] %in% "prior" &
      parameters[["target_label"]] %in% target &
      parameters[["module_name"]] == module_name &
      parameters[["fleet"]] %in% fleets
  )
}

#' Stop when a target already has a process, prior or blocks
#' @noRd
check_new_target <- function(rows, target) {
  # Derived rows are the values of a process shared across rows, whose own
  # rows (expected_mean, deviation) name the target.
  has_structure <- !is.na(rows[["distribution_type"]]) |
    !is.na(rows[["map_group"]]) | !is.na(rows[["re_structure"]]) |
    rows[["estimation_type"]] %in% "derived"
  if (any(has_structure)) {
    cli::cli_abort(c(
      "x" = "{.val {target}} already has a process, prior or blocks.",
      "i" = "Use 1 call per target."
    ))
  }
}

#' Every model year, from the first to the last `timing` in the tibble
#'
#' The Recruitment rows are left out, because the recruitment deviations of
#' Equilibrium initial numbers start before the first model year. The other
#' rows by year, such as Fmort, cover the model years.
#' @noRd
all_years <- function(parameters) {
  timing <- stats::na.omit(parameters[["timing"]][
    !parameters[["module_name"]] %in% "Recruitment"
  ])
  seq(min(timing), max(timing))
}

#' Every age in the tibble
#'
#' Rows by age, such as init_naa of Free initial numbers, cover the
#' model's ages. With Equilibrium initial numbers and the default M, no
#' row may have an age, and this returns none.
#' @noRd
all_ages <- function(parameters) {
  sort(unique(stats::na.omit(parameters[["age"]])))
}

#' 1 row per age for each row with no age, keeping values
#'
#' @noRd
expand_by_age <- function(rows, ages) {
  # Rows vary fastest, then the result is put in year and age order, the
  # order the model reads.
  expanded <- expand.grid(row = seq_len(nrow(rows)), age = ages)
  dplyr::slice(rows, expanded[["row"]]) |>
    dplyr::mutate(age = expanded[["age"]]) |>
    dplyr::arrange(.data[["timing"]], .data[["age"]])
}

#' 1 row per year for each row, keeping values
#'
#' Rows by age keep every age, as rows by age and year do. Rows with no age
#' by category or by flow keep 1 row each, so each set of levels gets its own
#' rows by year.
#' @noRd
expand_by_year <- function(rows, years, key_columns = character(0)) {
  if (all(!is.na(rows[["timing"]]))) {
    return(rows)
  }
  if (all(is.na(rows[["age"]]))) {
    rows <- if (length(key_columns) == 0) {
      dplyr::slice(rows, 1)
    } else {
      dplyr::distinct(rows, dplyr::across(dplyr::all_of(key_columns)),
        .keep_all = TRUE
      )
    }
  }
  # Rows vary fastest, so the result is in year order.
  expanded <- expand.grid(row = seq_len(nrow(rows)), timing = years)
  dplyr::slice(rows, expanded[["row"]]) |>
    dplyr::mutate(timing = expanded[["timing"]]) |>
    dplyr::arrange(.data[["timing"]], .data[["age"]])
}

#' 1 row per level of each axis a formula uses, keeping values
#'
#' Only combinations of levels that are categories of the partition get rows.
#' @noRd
expand_by_axes <- function(rows, categories, axes, target) {
  if (any(!is.na(as.matrix(rows[axes])))) {
    cli::cli_abort(c(
      "x" = "{.val {target}} already has rows by {.val {axes}}.",
      "i" = "A formula with an axis writes the rows by level itself. Start
      from rows with {.code NA} on the axis."
    ))
  }
  levels <- dplyr::distinct(categories[axes])
  expanded <- tidyr::expand_grid(
    row = seq_len(nrow(rows)), level = seq_len(nrow(levels))
  )
  dplyr::slice(dplyr::select(rows, -dplyr::all_of(axes)), expanded[["row"]]) |>
    dplyr::bind_cols(dplyr::slice(levels, expanded[["level"]]))
}

#' Evaluate the fixed term on each row: a group number per row
#' @noRd
evaluate_fixed_term <- function(fixed, rows, formula_environment,
                                axes = character(0),
                                categories = tibble::tibble(.rows = 1),
                                flow_levels = NULL) {
  if (identical(fixed, 1)) {
    return(rep(1L, nrow(rows)))
  }
  # A level that is not in the partition would match no row, so the formula
  # would give the same value to every level with no error.
  if (length(axes) > 0 || !is.null(flow_levels)) {
    levels <- unique(c(
      unlist(lapply(categories[axes], unique)),
      levels(flow_levels[["from"]])
    ))
    # The text constants in the term, such as "male" in `sex == "male"`.
    formula_text_constants <- function(term) {
      if (is.character(term)) {
        return(term)
      }
      if (!is.call(term)) {
        return(character(0))
      }
      unlist(lapply(as.list(term)[-1], formula_text_constants))
    }
    unknown <- setdiff(formula_text_constants(fixed), levels)
    if (length(unknown) > 0) {
      cli::cli_abort(c(
        "x" = "The formula names {.val {unknown}}, which {?is not a level/are
        not levels} of {.val {axes}}.",
        "i" = "The levels are {.val {levels}}."
      ))
    }
  }
  # `year`, `age` and the axes come from the rows, in the given order. Axes
  # are factors with their levels in partition order, so `factor(year):area`
  # is their interaction. Other names, such as a vector of breaks, come from
  # where the formula was written.
  evaluate_on <- function(order) {
    axis_values <- lapply(stats::setNames(axes, axes), function(axis) {
      factor(rows[[axis]][order], levels = unique(categories[[axis]]))
    })
    flows <- lapply(flow_levels[c("from", "to")], function(flow) flow[order])
    tryCatch(
      eval(
        fixed,
        c(
          list(year = rows[["timing"]][order], age = rows[["age"]][order]),
          axis_values, flows
        ),
        formula_environment
      ),
      error = function(condition) {
        cli::cli_abort(c(
          "x" = "The fixed term {.code {deparse1(fixed)}} stops:
          {conditionMessage(condition)}",
          "i" = covariate_name_hint
        ))
      }
    )
  }
  groups <- evaluate_on(seq_len(nrow(rows)))
  if (length(groups) != nrow(rows)) {
    cli::cli_abort(c(
      "x" = "The fixed term {.code {deparse1(fixed)}} gives {length(groups)}
      value{?s} for {nrow(rows)} parameter row{?s}.",
      "i" = "A fixed term sets blocks from year, age and the axes, as
      {.code cut(year, c(-Inf, 10, Inf))}.",
      "i" = block_covariate_hint,
      "i" = covariate_name_hint
    ))
  }
  # A term of each row's year, age and levels, such as cut(year, breaks),
  # gives each row its group in any row order. A term that reads a vector
  # from where the formula was written, such as factor(block_id) or
  # year * SST, does not, and would set blocks with no tie to the rows. The
  # rows are reordered 2 ways. A reversal misses a vector that reads the
  # same reversed, and a shift by 1 misses a vector that row values hide in
  # places, as in sex == "male" & late.
  n_rows <- nrow(rows)
  reorders <- list(rev(seq_len(n_rows)), c(seq_len(n_rows)[-1], 1L))
  reads_own_values <- any(vapply(reorders, function(order) {
    !identical(as.character(evaluate_on(order)), as.character(groups[order]))
  }, logical(1)))
  if (reads_own_values) {
    cli::cli_abort(c(
      "x" = "The fixed term {.code {deparse1(fixed)}} reads values that are
      not the year, age or levels of each row.",
      "i" = "A fixed term sets blocks from year, age and the axes, as
      {.code cut(year, c(-Inf, 10, Inf))}.",
      "i" = block_covariate_hint,
      "i" = covariate_name_hint
    ))
  }
  if (anyNA(groups)) {
    cli::cli_abort(c(
      "x" = "The fixed term gives NA for {sum(is.na(groups))} row{?s}.",
      "i" = "Check the {.code cut()} breaks cover every year and age in the
      target's rows."
    ))
  }
  # This usually means the breaks are outside the years, e.g., breaks 10 and
  # 20 with calendar years. A fixed term meant to give 1 group is written 1.
  if (length(unique(groups)) == 1) {
    cli::cli_abort(c(
      "x" = "The fixed term gives the same group for every row.",
      "i" = "Check the {.code cut()} breaks against the target's years (the
      {.var timing} column) and ages."
    ))
  }
  as.integer(droplevels(as.factor(groups)))
}

#' map_group from group numbers: NA when every row has its own value
#' @noRd
shared_groups <- function(group) {
  if (length(unique(group)) == length(group)) {
    return(rep(NA_integer_, length(group)))
  }
  as.integer(group)
}

#' Replace the target's rows, keeping the target's place in the tibble
#' @noRd
replace_rows <- function(parameters, is_target, new_rows) {
  first <- which(is_target)[1]
  before <- seq_len(first - 1)
  after <- setdiff(seq(first, nrow(parameters)), which(is_target))
  dplyr::bind_rows(
    dplyr::slice(parameters, before), new_rows, dplyr::slice(parameters, after)
  )
}
