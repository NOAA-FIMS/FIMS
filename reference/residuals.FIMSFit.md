# Residuals of a fitted FIMS model

Calculates residuals for the data in a fitted FIMS model, like
[`stats::residuals()`](https://rdrr.io/r/stats/residuals.html) does for
other model objects. Residuals are calculated when you ask for them
rather than stored in the output of
[`get_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md),
so other types, e.g., one-step-ahead residuals that require additional
model runs, can be added without slowing down
[`get_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md).

## Usage

``` r
# S3 method for class 'FIMSFit'
residuals(object, type = c("pearson"), ...)
```

## Arguments

- object:

  A `FIMSFit` object returned from
  [`fit_fims()`](https://NOAA-FIMS.github.io/FIMS/reference/fit_fims.md).

- type:

  A string specifying the type of residual. Only `"pearson"` is
  available at this time.

- ...:

  Unused; present for compatibility with
  [`stats::residuals()`](https://rdrr.io/r/stats/residuals.html).

## Value

A tibble with one row per data observation, i.e., rows of
[`get_estimates()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFit.md)
where `input_type` is `"data"`, and the columns `module_name`,
`module_id`, `label`, `fleet`, `year`, `age`, `length`, `distribution`,
`observed`, `expected`, and `resids`. `resids` is `NA` for missing
observations and for distributions without a residual calculation; see
[`calculate_residuals()`](https://NOAA-FIMS.github.io/FIMS/reference/calculate_residuals.md).

## Details

See
[`calculate_residuals()`](https://NOAA-FIMS.github.io/FIMS/reference/calculate_residuals.md)
for how the residuals are calculated for each distribution. Because the
data in a FIMS model come from several types of data, e.g., indices,
landings, and compositions, the residuals are returned in a tibble along
with the columns needed to identify each observation rather than as a
vector.

## See also

[`calculate_residuals()`](https://NOAA-FIMS.github.io/FIMS/reference/calculate_residuals.md),
[`augment.FIMSFit()`](https://NOAA-FIMS.github.io/FIMS/reference/augment.FIMSFit.md)

## Examples

``` r
data("fit_big_optimized")
residuals(fit_big_optimized)
#> # A tibble: 2,160 × 11
#>    module_name module_id label    fleet  year   age length distribution observed
#>    <chr>           <int> <chr>    <chr> <int> <dbl>  <dbl> <chr>           <dbl>
#>  1 Fleet               1 agecomp… flee…     1     1     NA multinomial        14
#>  2 Fleet               1 agecomp… flee…     1     2     NA multinomial        20
#>  3 Fleet               1 agecomp… flee…     1     3     NA multinomial        23
#>  4 Fleet               1 agecomp… flee…     1     4     NA multinomial        30
#>  5 Fleet               1 agecomp… flee…     1     5     NA multinomial        20
#>  6 Fleet               1 agecomp… flee…     1     6     NA multinomial        10
#>  7 Fleet               1 agecomp… flee…     1     7     NA multinomial        22
#>  8 Fleet               1 agecomp… flee…     1     8     NA multinomial        11
#>  9 Fleet               1 agecomp… flee…     1     9     NA multinomial        12
#> 10 Fleet               1 agecomp… flee…     1    10     NA multinomial         6
#> # ℹ 2,150 more rows
#> # ℹ 2 more variables: expected <dbl>, resids <dbl>
```
