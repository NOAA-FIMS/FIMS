# Running diagnostics on a FIMS model

This vignette shows how to check a fitted FIMS model. It starts with the
data and the residuals of the fit, which only need the fitted model, and
then covers likelihood profiles and retrospective analyses, which refit
the model many times. Most of the figures come from
[{stockplotr}](https://nmfs-ost.github.io/stockplotr/):

| Diagnostic | Function | What it shows |
|----|----|----|
| Data | [`plot()`](https://rdrr.io/r/graphics/plot.default.html) on a `FIMSFrame` | Which fleets have which data in which years |
| Index fit | [`stockplotr::plot_index()`](https://rdrr.io/pkg/stockplotr/man/plot_index.html) | Observed and expected index with intervals |
| Index residuals | [`stockplotr::plot_joint_residuals()`](https://rdrr.io/pkg/stockplotr/man/plot_joint_residuals.html) | Residuals over time with a smoother; RMSE or SDNR |
| Index residuals | [`stockplotr::plot_runs_test()`](https://rdrr.io/pkg/stockplotr/man/plot_runs_test.html) | Runs test for non-random residuals and three-sigma limits |
| Composition fit | [`stockplotr::plot_composition_distribution()`](https://rdrr.io/pkg/stockplotr/man/plot_composition_distribution.html) | Observed and expected compositions |
| Composition residuals | [`stockplotr::plot_composition_residuals()`](https://rdrr.io/pkg/stockplotr/man/plot_composition_residuals.html) | Bubble plot of Pearson residuals by year and bin |
| Composition residuals | [`stockplotr::plot_composition_residual_distribution()`](https://rdrr.io/pkg/stockplotr/man/plot_composition_residual_distribution.html) | Q-Q plot of residuals; SDNR |
| Composition residuals | [`stockplotr::plot_composition_residual_pattern()`](https://rdrr.io/pkg/stockplotr/man/plot_composition_residual_pattern.html) | Bias by bin or year, with a runs test |
| Composition weights | [`stockplotr::plot_composition_francis()`](https://rdrr.io/pkg/stockplotr/man/plot_composition_francis.html) | Mean age or length over time; Francis (2011) weights |
| Composition weights | [`stockplotr::plot_composition_samples()`](https://rdrr.io/pkg/stockplotr/man/plot_composition_samples.html) | Input versus effective sample size; McAllister-Ianelli weights |
| Likelihood profile | [`plot_likelihood()`](https://NOAA-FIMS.github.io/FIMS/reference/plot_likelihood.md) | Change in likelihood, in total and by data type |
| Retrospective | [`stockplotr::plot_spawning_biomass()`](https://rdrr.io/pkg/stockplotr/man/plot_spawning_biomass.html) | Estimates from each peel; Mohn’s rho |

``` r

library(FIMS)
packageVersion("FIMS")
#> [1] '0.11.0.9000'
clear()
```

## Set up FIMS model

Following the [FIMS demo
vignette](https://noaa-fims.github.io/FIMS/articles/fims-demo.html), we
will set up a FIMS model and run it. This model will contain the all
years of data and will be our reference model (see section below for
more information about reference models). We need to run it initially to
get the MLE parameter estimates. For this example we are using the
dataset included in the FIMS package and creating a set of default
parameters.

``` r

# Load sample data
data("data_big")
# Prepare data for FIMS model
data_4_model <- FIMSFrame(data_big)

# Create parameters
parameters <- setup_default_parameters(data = data_4_model)
#> Empirical weight-at-age rows found. Growth defaults to "EWAA".

# Run the  model with optimization
base_model <- parameters |>
  initialize_fims(data = data_4_model) |>
  fit_fims(optimize = TRUE)
#> ✔ Starting optimization ...
#> ℹ Restarting optimizer 3 times to improve gradient.
#> ℹ Maximum gradient went from 0.00731 to 0.00034 after 3 steps.
#> ✔ Finished optimization
#> ✔ Finished sdreport
#> ✔ Convergence: "OK"
#> ℹ FIMS model version: 0.11.0.9000
#> ℹ Total run time was 55.83456 seconds
#> ℹ Number of parameters: fixed_effects=49, random_effects=29, and total=78
#> ℹ Maximum gradient= 0.00034
#> ℹ Negative log likelihood (NLL):
#> • Marginal NLL= 3236.90285
#> • Total NLL= 3170.4821
#> ℹ Terminal SB= 1728.51866

# Clear memory post-run
clear()
```

## Data available to the model

Before looking at the fit, it helps to see what data the model has.
Calling [`plot()`](https://rdrr.io/r/graphics/plot.default.html) on a
`FIMSFrame` shows which fleets have which types of data in which years,
using
[`stockplotr::plot_data_availability()`](https://rdrr.io/pkg/stockplotr/man/plot_data_availability.html).
Each panel is a type of data and each row is a fleet. In this example
the fishery (`fleet1`) has landings and age and length compositions, and
the survey (`survey1`) has an index and age and length compositions, in
every year.

``` r

plot(data_4_model)
```

![Grid of squares showing that landings, the index, and age and length
compositions are available in every year for the fishery and the
survey.](fims-diagnostics_files/figure-html/data-availability-1.png)

## Residuals

Residuals are the first place to look when checking whether a model fits
its data. This section uses the residual diagnostics in
[{stockplotr}](https://nmfs-ost.github.io/stockplotr/), which follow the
plots in `r4ss`, `ss3diags`, and `JABBA`. One-step-ahead (OSA) residuals
are not yet available in FIMS, so we use Pearson residuals for
compositions and log or standardized residuals for indices.

### Pearson residuals in FIMS

[`residuals()`](https://rdrr.io/r/stats/residuals.html) calculates
Pearson residuals for a fitted FIMS model, as it does for models fit
with [`lm()`](https://rdrr.io/r/stats/lm.html) and other modeling
functions. It returns a tibble with one row for every data observation,
the columns needed to identify it (e.g., `label`, `fleet`, `year`,
`age`, and `length`), `observed`, `expected`, and the residual in
`resids`. Residuals are calculated when you ask for them rather than
stored in the output of
[`get_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md).
If you only have the output of
[`get_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md),
e.g., saved to a file,
[`calculate_residuals()`](https://NOAA-FIMS.github.io/FIMS/reference/calculate_residuals.md)
adds the same `resids` column to it.
[`augment()`](https://generics.r-lib.org/reference/augment.html) also
returns the residuals, in `.resid`, next to the observed and predicted
values.

A Pearson residual is the observed value minus the expected value,
divided by the standard deviation implied by the likelihood. See
[`calculate_residuals()`](https://NOAA-FIMS.github.io/FIMS/reference/calculate_residuals.md)
for hose this is calculated for normal, lognormal, and multinomial data,
and when a residual is `NA`.

``` r

fit_residuals <- residuals(base_model)

fit_residuals |>
  dplyr::filter(!is.na(resids)) |>
  dplyr::count(label, fleet, distribution)
#> # A tibble: 6 × 4
#>   label               fleet   distribution     n
#>   <chr>               <chr>   <chr>        <int>
#> 1 agecomp_expected    fleet1  multinomial    360
#> 2 agecomp_expected    survey1 multinomial    360
#> 3 catch_expected      fleet1  log_normal      30
#> 4 index_expected      survey1 log_normal      30
#> 5 lengthcomp_expected fleet1  multinomial    660
#> 6 lengthcomp_expected survey1 multinomial    660
```

If the model and the data agree, Pearson residuals have a mean near zero
and a standard deviation near one. A standard deviation of the
normalized residuals (SDNR) well above one suggests the data are given
too much weight (the assumed variance is too small); well below one
suggests they are given too little.

The {stockplotr} plotting functions use a standard format that
[`stockplotr::convert_output()`](https://rdrr.io/pkg/stockplotr/man/convert_output.html)
creates from the output of
[`get_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md).
It splits each data point into an observed and a predicted row, e.g.,
`index_observed` and `index_predicted`. For compatibility with older
versions of the converter, copy the reported years to `year_i` while
retaining `year`.

``` r

output <- get_estimates(base_model) |>
  dplyr::mutate(year_i = .data[["year"]]) |>
  stockplotr::convert_output(models = "fims")
```

### Index of abundance

Start by looking at the fit itself.
[`stockplotr::plot_index()`](https://rdrr.io/pkg/stockplotr/man/plot_index.html)
shows the observed index as points with 95% intervals from the
observation error and the expected index as a line.

``` r

stockplotr::plot_index(output, interactive = FALSE)
```

![Observed survey index with error bars and the expected index as a
line, both declining over
time.](fims-diagnostics_files/figure-html/index-fit-1.png)

[`stockplotr::plot_joint_residuals()`](https://rdrr.io/pkg/stockplotr/man/plot_joint_residuals.html)
plots the log residuals, $`\log(o) - \log(p)`$, of every index over
time, with a loess smoother and the root mean square error (RMSE). With
several surveys the residuals of all indices are overlaid on one panel,
so a year in which every index misses in the same direction stands out.
A trend in the smoother points to a pattern the model is not capturing,
such as a change in catchability.

``` r

stockplotr::plot_joint_residuals(output, interactive = FALSE)
```

![Log residuals of the survey index by year as vertical lines from zero,
with the root mean square
error.](fims-diagnostics_files/figure-html/index-joint-residuals-1.png)

With `scaled = TRUE`, the log residuals are divided by the log-scale
standard error of each observation, giving standardized residuals and
the SDNR along with its critical value. These are close to, but not the
same as, the FIMS Pearson residuals in `resids`, which are calculated on
the natural scale. Here the SDNR is well below one: the residuals are
smaller than the observation error assumed for the survey would suggest.

``` r

stockplotr::plot_joint_residuals(
  output,
  scaled = TRUE,
  overlay = FALSE,
  interactive = FALSE
)
```

![Standardized residuals of the survey index by year with a loess
smoother and the SDNR, which is below its critical
value.](fims-diagnostics_files/figure-html/index-joint-residuals-scaled-1.png)

[`stockplotr::plot_runs_test()`](https://rdrr.io/pkg/stockplotr/man/plot_runs_test.html)
checks whether the signs of the log residuals are random over time
(Carvalho et al. 2017). The shaded band spans three-sigma limits; it is
green when the runs test passes ($`p \geq 0.05`$) and red when it fails,
and residuals outside the limits are filled red. Too few runs, i.e.,
long stretches of positive or negative residuals, suggest the model is
missing a trend in the data.

``` r

stockplotr::plot_runs_test(output, interactive = FALSE)
```

![Survey index residuals by year inside a green band, showing the runs
test passed.](fims-diagnostics_files/figure-html/index-runs-test-1.png)

### Age and length compositions

The composition plots in {stockplotr} accept the output of
[`residuals()`](https://rdrr.io/r/stats/residuals.html) directly. We
keep the multinomial data and rename `resids` to `pearson` so the plots
use the residuals FIMS has calculated. We also add the sample size of
each composition, `n`, which FIMS takes as the sum of the observations;
some plots use it for intervals and data weights. Most composition plots
accept `comp_type` (`"age"` or `"length"`) and `fleet` to plot one type
of composition or one fleet at a time.

``` r

composition <- fit_residuals |>
  dplyr::filter(distribution == "multinomial") |>
  dplyr::group_by(label, fleet, year) |>
  dplyr::mutate(n = sum(observed)) |>
  dplyr::ungroup() |>
  dplyr::rename(pearson = resids)
```

Aggregating the compositions across years, weighted by sample size,
gives an overview of the fit for each fleet.

``` r

stockplotr::plot_composition_distribution(
  composition,
  comp_type = "age",
  aggregate = TRUE
)
```

![Observed and expected age compositions summed across years for the
fishery and the survey; the expected values closely match the
observations.](fims-diagnostics_files/figure-html/composition-aggregate-1.png)

The bubble plot shows the Pearson residual of every bin in every year.
Filled bubbles are bins where more fish were observed than expected, and
open bubbles bins where fewer were observed. Look for diagonal lines of
bubbles of the same sign, which point to cohorts the model gets wrong,
and for blocks or stripes, which point to misfit in a group of years or
bins (e.g., selectivity). The largest residual in each panel is in its
label.

``` r

stockplotr::plot_composition_residuals(composition, comp_type = "age")
```

![Bubble plot of Pearson residuals of the age compositions for the
fishery and the survey by year and age, with no obvious
pattern.](fims-diagnostics_files/figure-html/composition-bubble-1.png)

[`stockplotr::plot_composition_residual_distribution()`](https://rdrr.io/pkg/stockplotr/man/plot_composition_residual_distribution.html)
compares the residuals of each fleet and type of composition to a
standard normal distribution in a Q-Q plot, and gives the SDNR in the
panel label. Points off the line in the tails show heavy tails or
outliers. In this example the age compositions have an SDNR near one, as
expected, while the length compositions have an SDNR well below one and
an S-shaped Q-Q plot: the length compositions are fit more closely than
a multinomial distribution with this sample size would predict.

``` r

stockplotr::plot_composition_residual_distribution(composition)
#> ℹ Both age and length compositions found; use `comp_type` to plot one type at a time.
```

![Q-Q plots of Pearson residuals for age and length compositions for
each fleet; age composition residuals follow the one-to-one line and
length composition residuals are flatter than the
line.](fims-diagnostics_files/figure-html/composition-residual-distribution-1.png)

[`stockplotr::plot_composition_residual_pattern()`](https://rdrr.io/pkg/stockplotr/man/plot_composition_residual_pattern.html)
summarizes the residuals by bin (or by year, with `by = "year"`),
showing the mean and spread of the residuals in each bin. A mean away
from zero is a bias, e.g., consistently too few old fish expected. A
runs test is applied to the signs of the residuals across years within
each bin, and filled points flag bins with a non-random pattern.

``` r

stockplotr::plot_composition_residual_pattern(composition, comp_type = "age")
```

![Mean and range of Pearson residuals by age for the fishery and the
survey, centered on
zero.](fims-diagnostics_files/figure-html/composition-residual-pattern-1.png)

Pearson residuals for individual bins can hide trends that show up when
the composition is summarized.
[`stockplotr::plot_composition_francis()`](https://rdrr.io/pkg/stockplotr/man/plot_composition_francis.html)
plots the observed mean age (or length) in each year, with intervals
based on the sample size, against the expected mean. If the intervals
are much narrower than the spread of the points around the line, the
sample sizes are too large. The panel labels give the Francis (2011)
TA1.8 weight and its interval: a weight below one suggests the sample
sizes should be reduced.

``` r

stockplotr::plot_composition_francis(composition)
#> ℹ Both age and length compositions found; use `comp_type` to plot one type at a time.
```

![Observed mean age and mean length by year with intervals and the
expected mean as a line for the fishery and the survey, declining over
time.](fims-diagnostics_files/figure-html/composition-francis-1.png)

[`stockplotr::plot_composition_samples()`](https://rdrr.io/pkg/stockplotr/man/plot_composition_samples.html)
compares the input sample size with the effective sample size implied by
the fit to each year, and gives the McAllister-Ianelli weight (the
harmonic mean of the effective sample sizes divided by the mean input
sample size). The `data_big` compositions all have an input sample size
of 200, so the points line up on a single vertical line.

``` r

stockplotr::plot_composition_samples(composition)
#> ℹ Both age and length compositions found; use `comp_type` to plot one type at a time.
```

![Effective sample size against input sample size for each composition,
with McAllister-Ianelli weights in the panel
labels.](fims-diagnostics_files/figure-html/composition-samples-1.png)

The two weighting methods often disagree. Here, the McAllister-Ianelli
weights are near one for the age compositions and much larger than one
for the length compositions, consistent with the small SDNR above,
whereas the Francis weights are larger than one for the fishery and
closer to one for the survey, whose intervals include one. Neither is
applied automatically; they are a guide to whether the input sample
sizes are reasonable.

Each of these functions returns a `ggplot` object, so it can be modified
with {ggplot2}, e.g., by adding labels or a theme.

``` r

stockplotr::plot_composition_residuals(
  composition,
  comp_type = "age",
  fleet = "survey1"
) +
  ggplot2::labs(title = "Survey age composition residuals") +
  ggplot2::theme_bw()
```

![The bubble plot of survey age composition residuals with a black and
white theme and a
title.](fims-diagnostics_files/figure-html/customize-1.png)

## Likelihood profile

Once we have a model that is fit, we can run a likelihood profile to see
the impact of each data type on a given parameter. In this example, we
will test the impact on R₀ but any value can be tested by changing the
`parameter_name` argument. *Note: The parameter name must match what it
is called in the `label` column of the `parameters` tibble.* An optional
input is the `module_name` the parameter is associated with. However, as
long as there is only one parameter with that name, `module_name` can be
left NULL.
[`run_fims_likelihood()`](https://NOAA-FIMS.github.io/FIMS/reference/run_fims_likelihood.md)
function takes a fitted FIMS model, finds the MLE estimate for the
parameter being profiled over (in this case R₀), and profiles over a
vector of values based on the `min`, `max`, and `length` user inputs. In
the example below, it will profile over 5 values that range from the
`MLE value - 1` to the `MLE value + 1`. If you are running many models
at once, it can be computationally more efficient to use multiple cores.
To do this, change the `n_cores` argument to as many as you want/can
use. *NOTE: If left empty, the default for `n_cores` is one less than
the number of cores on your machine so this could unexpectedly use up a
lot of your computing power.*

``` r

like_fit <- run_fims_likelihood(
  model = base_model,
  parameters = parameters,
  parameter_name = "log_rzero",
  data = data_big,
  n_cores = 1,
  min = -1,
  max = 1,
  length = 3
)
```

### Visualize results

Use
[`plot_likelihood()`](https://NOAA-FIMS.github.io/FIMS/reference/plot_likelihood.md)
to visualize the profile. The plot shows the change in total likelihood
over the R₀ values profiled in the solid black line and the change in
likelihood for each data type in the color lines below it. This plot
indicates that the R₀ value estimated by the base model (13.9) is the
value that leads to the lowest likelihood and all of the data types
support this (i.e., the data do not conflict).

``` r

fig_likelihood_profile <- plot_likelihood(like_fit)
print(fig_likelihood_profile)
```

![Curved lines showing change in likelihood in total and for each data
type.](fims-diagnostics_files/figure-html/unnamed-chunk-2-1.png)

This function creates a `ggplot` object that can be customized and added
onto. The default theme is
[`stockplotr::theme_noaa`](https://rdrr.io/pkg/stockplotr/man/theme_noaa.html),
however to change the theme or colors used, you can simply add them
after the main plot function.

``` r

fig_likelihood_custom_theme <- plot_likelihood(like_fit) +
  ggplot2::theme_bw()
print(fig_likelihood_custom_theme)
```

![The same curved-line plot as above but with a different ggplot
theme.](fims-diagnostics_files/figure-html/unnamed-chunk-3-1.png)

### Clean up

Once you are finished running a FIMS model, it is always good practice
to clear the C++ memory from one FIMS model run to the next.

``` r

clear()
```

## Retrospective analysis

A retrospective analysis is a common model diagnostic used to assess the
stability of estimates of parameters and derived quantities, such as
fishing mortality and spawning biomass, and if there is a consistent
pattern in the estimates as years of data are removed. The process
involves removing *n* years of data from the end of the time series and
refitting the model. This is an iterative process where the user
typically runs 5–10 models, with each run (often called “peels”)
progressively removing another year of data. Estimates from these peels
are then compared to the model run with the full dataset (reference
model). The Mohn’s rho statistic can be used to compare the relative
difference between the reference model and each peel. Mohn’s rho
statistic is calculated as:

``` math
\rho = \frac{1}{n} \sum_{i=1}^{n} \frac{x_{p,y} - x_{base,y}}{x_{base,y}}
```

where $`n`$ is the number of retrospective peels, $`x_{p, y}`$ is the
estimated value (e.g., spawning biomass, fishing mortality, etc.) from
peel $`p`$ at its terminal year $`y`$, and $`x_{base,y}`$ is the value
from the reference model, $`base`$, at that same year $`y`$. The
terminal year of a peel is its last model year, which is the last year
of catch, index, and composition data it keeps.

Some things to note about
[`run_fims_retrospective()`](https://NOAA-FIMS.github.io/FIMS/reference/run_fims_retrospective.md)
is that you can provide data that is already a `FIMSFrame` object or you
can give it one that is not. In the example below, we are using the
`FIMSFrame` data object (`data_4_model`) created above. Additionally, it
expects a vector of positive values of `years_to_remove` from the base
model, starting from 0. If you are running many peels, it may be more
efficient to use multiple cores, which can be specified with the
`n_cores` argument.

> NOTE: If left empty, the default for `n_cores` is one less than the
> number of cores on your machine so this could unexpectedly use up a
> lot of your computing power.

``` r

retro_fit <- run_fims_retrospective(
  years_to_remove = 0:2,
  data_4_model,
  parameters,
  n_cores = 1
)
#> ℹ ...Running sequentially on a single core
#> ℹ running model with 0 years of data removed
#> ✔ Starting optimization ...
#> ℹ Restarting optimizer 3 times to improve gradient.
#> ℹ Maximum gradient went from 0.00731 to 0.00034 after 3 steps.
#> ✔ Finished optimization
#> ✔ Finished sdreport
#> ✔ Convergence: "OK"
#> ℹ FIMS model version: 0.11.0.9000
#> ℹ Total run time was 58.07971 seconds
#> ℹ Number of parameters: fixed_effects=49, random_effects=29, and total=78
#> ℹ Maximum gradient= 0.00034
#> ℹ Negative log likelihood (NLL):
#> • Marginal NLL= 3236.90285
#> • Total NLL= 3170.4821
#> ℹ Terminal SB= 1728.51866
#> ℹ running model with 1 years of data removed
#> 
#> ✔ Starting optimization ...
#> ℹ Restarting optimizer 3 times to improve gradient.
#> ℹ Maximum gradient went from 0.00268 to 3e-04 after 3 steps.
#> ✔ Finished optimization
#> ✔ Finished sdreport
#> ✔ Convergence: "OK"
#> ℹ FIMS model version: 0.11.0.9000
#> ℹ Total run time was 55.37175 seconds
#> ℹ Number of parameters: fixed_effects=48, random_effects=28, and total=76
#> ℹ Maximum gradient= 3e-04
#> ℹ Negative log likelihood (NLL):
#> • Marginal NLL= 3133.19053
#> • Total NLL= 3069.12217
#> ℹ Terminal SB= 1715.26502
#> ℹ running model with 2 years of data removed
#> 
#> ✔ Starting optimization ...
#> ℹ Restarting optimizer 3 times to improve gradient.
#> ℹ Maximum gradient went from 0.00755 to 0.00025 after 3 steps.
#> ✔ Finished optimization
#> ✔ Finished sdreport
#> ✔ Convergence: "OK"
#> ℹ FIMS model version: 0.11.0.9000
#> ℹ Total run time was 47.17186 seconds
#> ℹ Number of parameters: fixed_effects=47, random_effects=27, and total=74
#> ℹ Maximum gradient= 0.00025
#> ℹ Negative log likelihood (NLL):
#> • Marginal NLL= 3033.76712
#> • Total NLL= 2972.36544
#> ℹ Terminal SB= 1601.43725
```

### Mohn’s Rho

Once you have run a retrospective, you can then calculate the Mohn’s rho
statistic for spawning biomass by:

``` r

rho_sb <- calculate_mohns_rho(retro_fit, quantity = "spawning_biomass")
rho_sb
#> # A tibble: 1 × 3
#>   label            module_name mohns_rho
#>   <chr>            <chr>           <dbl>
#> 1 spawning_biomass Population    -0.0550
```

[`calculate_mohns_rho()`](https://NOAA-FIMS.github.io/FIMS/reference/calculate_mohns_rho.md)
returns a table with 1 row per series. A quantity such as
`index_expected` has 1 series per fleet, so it gets 1 rho per fleet:

``` r

calculate_mohns_rho(retro_fit, quantity = "index_expected")
#> # A tibble: 2 × 5
#>   label          module_name module_id fleet   mohns_rho
#>   <chr>          <chr>           <int> <chr>       <dbl>
#> 1 index_expected Fleet               1 fleet1    -0.0558
#> 2 index_expected Fleet               2 survey1   -0.0452
```

### Visualize the results

To visualize the results of the retrospective analysis, we can use
[`stockplotr::plot_spawning_biomass()`](https://rdrr.io/pkg/stockplotr/man/plot_spawning_biomass.html)
with one line for each peel. The function returns a `ggplot` object,
which you can customize by adding layers as you normally would to a
`ggplot`.

``` r

fig_retrospective_sb <- stockplotr::plot_spawning_biomass(
  retro_fit[["estimates"]] |>
    dplyr::rename(estimate = estimated) |>
    dplyr::mutate(
      uncertainty_label = "se",
      # label needed for stockplotr; makes all peels from same model
      model = "FIMS"
    ),
  group = "model",
  # The estimates have no unit column, so give the unit of weight_at_age
  unit_label = "mt",
  ref_line = NULL,
  interactive = FALSE,
  model = unique(retro_fit[["estimates"]][["model"]])
)
print(fig_retrospective_sb)
```

![Plot of spawning biomass showing a small negative bias with removed
years.](fims-diagnostics_files/figure-html/plot-spawning-biomass-1.png)

We can compare the spawning biomass estimates from the reference model
and each peel for the last six years. Each peel removes all of the data
after its last year, including catch, so it has fewer years than the
reference model. Its column is `NA` in the last rows of the table.

``` r

retro_fit[["estimates"]] |>
  dplyr::filter(label == "spawning_biomass") |>
  dplyr::select(label, year, estimated, model) |>
  dplyr::rename(estimate = estimated) |>
  tidyr::pivot_wider(
    names_from = model,
    values_from = estimate
  ) |>
  tail()
#> # A tibble: 6 × 5
#>   label             year reference `retro-1` `retro-2`
#>   <chr>            <int>     <dbl>     <dbl>     <dbl>
#> 1 spawning_biomass    26     1979.     1912.     1926.
#> 2 spawning_biomass    27     1895.     1811.     1830.
#> 3 spawning_biomass    28     1849.     1747.     1769.
#> 4 spawning_biomass    29     1724.     1608.     1601.
#> 5 spawning_biomass    30     1827.     1715.       NA 
#> 6 spawning_biomass    31     1729.       NA        NA
```

### Clean up

Once you are finished running a FIMS model, it is always good practice
to clear the C++ memory from one FIMS model run to the next.

``` r

clear()
```

## References

Carvalho, F., Punt, A.E., Chang, Y.-J., Maunder, M.N., and Piner, K.R.
2017. Can diagnostic tests help identify model misspecification in
integrated stock assessments? Fisheries Research 192: 28–40.

Francis, R.I.C.C. 2011. Data weighting in statistical fisheries stock
assessment models. Canadian Journal of Fisheries and Aquatic Sciences
68: 1124–1138.
