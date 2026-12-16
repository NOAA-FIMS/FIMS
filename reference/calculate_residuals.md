# Calculate residuals for the data in a FIMS estimates tibble

Calculates residuals for every data observation in the tibble returned
by
[`get_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md).
For a fitted model,
[residuals()](https://NOAA-FIMS.github.io/FIMS/reference/residuals.FIMSFit.md)
is usually more convenient; use this function when you only have the
estimates, e.g., estimates saved to a file.

## Usage

``` r
calculate_residuals(estimates, type = c("pearson"))
```

## Arguments

- estimates:

  A tibble returned from
  [`get_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md).
  It must have the columns `observed`, `expected`, `distribution`, and
  `input_type`. The `log_sd` column is needed for normal and log-normal
  data.

- type:

  A string specifying the type of residual. Only `"pearson"` is
  available at this time.

## Value

The `estimates` tibble with a `resids` column placed after `observed`.
An existing `resids` column is replaced.

## Details

observation. The `type` argument follows `residuals.sdmTMB()` in the
sdmTMB package so other types, e.g., one-step-ahead residuals, can be
added later.

Only Pearson residuals, i.e., `type = "pearson"`, are currently
available. A Pearson residual is the observed value minus its expected
value on the scale of the data, divided by the standard deviation the
likelihood implies for that observation.

The calculation depends on the distribution used for each data stream:

- `normal`: `expected` is the mean, \\\mu\\, and \\\sigma\\ is
  `exp(log_sd)`. The residual is \\(y - \mu) / \sigma\\.

- `log_normal`: `expected` is the mean on the log scale, \\\mu\\, and
  \\\sigma\\ is `exp(log_sd)`, the standard deviation on the log scale.
  The residual uses the mean, \\\exp(\mu + \sigma^2 / 2)\\, and the
  variance, \\\exp(2\mu + \sigma^2)(\exp(\sigma^2) - 1)\\, on the scale
  of the data.

- `multinomial`: `observed` is the number in each bin and `expected` is
  the expected proportion in each bin, \\p\\. The sample size, \\N\\, is
  the sum of the observations in a composition, i.e., across the bins
  for one fleet, data type, and year, which is the size used in the
  likelihood. The residual is \\(y - Np) / \sqrt{Np(1 - p)}\\.

Residuals are `NA` for rows that are not data, i.e., `input_type` is not
`"data"`; for missing observations, i.e., `NA` or -999; for rows where
the variance is not positive, e.g., an expected proportion of zero; and
for any other distribution. If any bin of a multinomial composition is
missing, all bins of that composition are `NA` because FIMS leaves the
whole composition out of the likelihood.

## See also

[`residuals.FIMSFit()`](https://NOAA-FIMS.github.io/FIMS/reference/residuals.FIMSFit.md),
[`get_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)

## Examples

``` r
data("estimates_big_optimized")
calculate_residuals(estimates_big_optimized) |>
  dplyr::filter(!is.na(resids)) |>
  dplyr::select(label, fleet, year, age, length, observed, resids)
#> # A tibble: 2,100 × 7
#>    label            fleet   year   age length observed  resids
#>    <chr>            <chr>  <int> <dbl>  <dbl>    <dbl>   <dbl>
#>  1 agecomp_expected fleet1     1     1     NA       14 -0.0641
#>  2 agecomp_expected fleet1     1     2     NA       20 -0.574 
#>  3 agecomp_expected fleet1     1     3     NA       23 -0.451 
#>  4 agecomp_expected fleet1     1     4     NA       30  1.01  
#>  5 agecomp_expected fleet1     1     5     NA       20 -0.0772
#>  6 agecomp_expected fleet1     1     6     NA       10 -2.03  
#>  7 agecomp_expected fleet1     1     7     NA       22  1.60  
#>  8 agecomp_expected fleet1     1     8     NA       11  0.359 
#>  9 agecomp_expected fleet1     1     9     NA       12  1.24  
#> 10 agecomp_expected fleet1     1    10     NA        6 -0.670 
#> # ℹ 2,090 more rows
```
