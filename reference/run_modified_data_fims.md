# Modify data for a FIMS Model

Function to remove a given number of years of data and run FIMS model.
This function is called by run_fims_retrospective()

The new end year is the end year of `data`, from
[`get_end_year()`](https://NOAA-FIMS.github.io/FIMS/reference/get_FIMSFrame.md),
minus `years_to_remove`. All data after the new end year, including
catch, are removed. Weight at age for the year after the new end year is
kept, because biomass is also calculated at the start of that year. A
data stream that started after the new end year is removed.

## Usage

``` r
run_modified_data_fims(years_to_remove = 0, data, parameters)
```

## Arguments

- years_to_remove:

  number of years to remove

- data:

  full dataset used in base model run

- parameters:

  input parameters used in base FIMS model. Rows with a `timing` after
  the new end year, such as `log_Fmort`, `log_devs`, and `log_M`, are
  removed.

## Value

FIMS model fitted with years of data removed

## Examples

``` r
if (FALSE) { # \dontrun{
library(FIMS)
# Use built-in dataset from FIMS
data("data_big")
data_4_model <- FIMSFrame(data_big)
# Create a parameters object
parameters <- setup_default_parameters(data = data_4_model)
# Fit a FIMS model with 1 year of data removed
fit <- run_modified_data_fims(
  years_to_remove = 1,
  data = data_big,
  parameters = parameters
)
} # }
```
