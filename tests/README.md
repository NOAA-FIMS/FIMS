# :test_tube: Testing cheat sheet

FIMS uses [GoogleTest](https://google.github.io/googletest) to build a C++ unit testing framework and [{testthat}](https://testthat.r-lib.org/) to build an R testing framework following guidance in [testing chapter of R packages](https://r-pkgs.org/tests.html).

## Adding a new test

### :scroll: Create a test file using `FIMS:::use_*_template()`

- Calling [`FIMS:::use_gtest_template()`](https://noaa-fims.github.io/FIMS/reference/use_gtest_template.html) will create a new C++ test file, e.g., `tests/gtest/test_FileName_ClassName_FunctionName.cpp`, for GoogleTest and register the test in `tests/gtest/CMakeLists.txt`.

- Calling [`FIMS:::use_testthat_template()`](https://noaa-fims.github.io/FIMS/reference/use_testthat_template.html) will create a new R test file, e.g., `tests/testthat/test-function_name.R`, for {testthat} following the [tidyverse test conventions](https://style.tidyverse.org/tests.html).

### :floppy_disk: Prepare test data for the new test

Prepare the test data in the new file or in a separate file if you plan on reusing the data in multiple test files.

- In-line test data: make the data directly in the new test file within the `setup` section.
- C++ reusable test data: create a fixture file, e.g., `tests/gtest/test_XXX_test_fixture.hpp`, to prepare reusable unit-test data, or create an integration file, e.g., `tests/gtest/integration/XXX.hpp`, to set up integration-test data for C++ tests.
- If you used a test fixture from GoogleTest to use the same data configuration for multiple tests, `TearDown() override{}` can be used to clean up the test and then the test fixture will be deleted. See [GoogleTest user's guide](https://google.github.io/googletest/primer.html#same-data-multiple-tests) for more details.
- R reusable test data: add code to the `prepare_test_data()` function in [`tests/testthat/helper-integration-tests-setup-run.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-setup-run.R), including code to save the new data object, e.g., `base::saveRDS(object, file = testthat::test_path("fixtures", "data_name.RDS"))`, and call `prepare_test_data()` in the `setup` section of the new test file to load the data using
  ```r
  if (!file.exists(testthat::test_path("fixtures", "data_name.RDS"))) {
    prepare_test_data()
  }
  ```
- Use pre-existing integration data, e.g., `tests/testthat/fixtures/integration_test_data_components.RData` and `tests/testthat/fixtures/integration_test_data.RData`, by loading them within the `setup` section, e.g., `load(testthat::test_path("fixtures", "integration_test_data.RData"))` or within `prepare_test_data()`, where these data objects can be updated by running `data-raw/data_big.R`.
- Use pre-existing package data, e.g., `FIMS::data_big`, `FIMS::parameters_big`, `FIMS::fit_big_optimized`, and `FIMS::estimates_big_optimized`, by referring to them directly in tests. Update these objects by running `source(file.path("data-raw", "data_big.R"))` after changing the model or estimate-generation code. The fits are only saved again when their version or estimates change, so delete `data/fit_big_optimized.rda` to force a new save.

### :pencil: Edit the code in the new test file

Follow the structure of the new test file to write appropriate correctness, edge-handling, and error-handling tests.

### :stopwatch: Add benchmarks for a test

Benchmarks measure performance of selected C++ workloads (for example, a
population dynamics calculation) using
[Google Benchmark](https://github.com/google/benchmark). Benchmarks live in
`tests/google_benchmark/` and are separate from unit tests.

- Call
  `FIMS:::use_google_benchmark_template(name = "FileName_ClassName_FunctionName")`
  to
  create a new simple benchmark file
  `tests/google_benchmark/benchmark_FileName_ClassName_FunctionName.cpp` and
  register it in `tests/google_benchmark/CMakeLists.txt`.
- Template modes:
  - Simple (default): use when the benchmark can call production code directly
    without a test fixture, e.g.
    `FIMS:::use_google_benchmark_template(name = "FileName_ClassName_FunctionName")`.
  - Fixture: use when the benchmark should reuse a GoogleTest fixture setup and
    link against gtest, e.g.
    `FIMS:::use_google_benchmark_template(name = "FileName_ClassName_FunctionName", type = "fixture")`.
- The generated file includes TODO comments that show where to:
  - include the appropriate header (simple) or test fixture (fixture mode)
  - set up any shared state for the benchmark
  - call the workload you want to time inside the benchmark loop
- Whenever possible, reuse the same GoogleTest fixture that the corresponding
  unit test uses so that the benchmark and test exercise the same workload.
- Add a benchmark only when you care about performance of a specific,
  well-defined workload (for example, after profiling has identified it as
  slow, or when guarding against regressions in a critical section of code).

#### :hammer: Helper functions to set up tests

The following :hammer: helper functions are available to assist with writing integration tests in R.

- `setup_and_run_FIMS_without_wrappers()`: Set up a FIMS model without wrappers (in [`tests/testthat/helper-integration-tests-setup-run.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-setup-run.R)).
- `setup_and_run_FIMS_with_wrappers()`: Set up a FIMS model with wrappers (in [`tests/testthat/helper-integration-tests-setup-run.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-setup-run.R)).
- `verify_fims_deterministic()`: Compare the model output from a FIMS deterministic run against the expected "truth" from an operating model (in [`tests/testthat/helper-integration-tests-validation.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-validation.R)).
- `verify_fims_nll()`: Compare the negative log likelihood (NLL) from a FIMS model against the expected NLL calculated from an operating model (in [`tests/testthat/helper-integration-tests-validation.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-validation.R)).
- `validate_fims()`: Compare the output from a FIMS model where parameters are estimated against the expected "truth" from an operating model (in [`tests/testthat/helper-integration-tests-validation.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-validation.R)).
- `run_deterministic()`: Run a FIMS model once at its input values without optimizing and return the report from `get_report()`, with names for the likelihood components, e.g., `fleet1_catch` (in [`tests/testthat/helper-integration-tests-properties.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-properties.R)).
- `pull_input()`: Pull the values of one input from a parameter tibble, ordered by year and then age (in [`tests/testthat/helper-integration-tests-properties.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-properties.R)).
- `pull_output()`: Pull the values of one output for a population or fleet from a report (in [`tests/testthat/helper-integration-tests-properties.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-properties.R)).
- `fleet_position()`: Find the position of a fleet in the report from the parameters of the run (in [`tests/testthat/helper-integration-tests-properties.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-properties.R)).
- `equilibrium_numbers_at_age()`: Calculate unfished equilibrium numbers at age, including the plus group, from recruitment and natural mortality at age (in [`tests/testthat/helper-integration-tests-properties.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-properties.R)).
- `weight_at_age_matrix()`: Arrange the weight-at-age data as a year by age matrix (in [`tests/testthat/helper-integration-tests-properties.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-properties.R)).
- `unfished_quantities()`: Calculate R0, maturity at age, proportion female, equilibrium numbers at age, and unfished spawning biomass (SB0) from the inputs (in [`tests/testthat/helper-integration-tests-properties.R`](https://github.com/NOAA-FIMS/FIMS/blob/main/tests/testthat/helper-integration-tests-properties.R)).

#### :shushing_face: Skipping tests

The following {testthat} functions can be used at the beginning of a test file to skip tests under certain conditions:

- Add [`testthat::skip_on_ci()`](https://testthat.r-lib.org/reference/skip.html) at the beginning of a test file to skip it during continuous integration runs.
- Add [`testthat::skip_on_covr()`](https://testthat.r-lib.org/reference/skip.html) at the beginning of a test file to skip it during coverage calculation.
- Add `testthat::skip_if(Sys.getenv("RUN_SLOW_TESTS") != "true", "Skipping: RUN_SLOW_TESTS is not set to true.")` at the beginning of a test file to run expensive integration tests only when `RUN_SLOW_TESTS=true`. The slow-test GitHub Actions workflow sets this variable; locally, set it before calling `devtools::test()` to run those tests.

#### :mute: Suppressing messages

- Messages for FIMS are suppressed globally in `tests/testthat.R` to keep test reports clean in the console and on GitHub Actions. If a specific function within a test still generates messages, wrap the call in `base::suppressMessages()` to silence its output.

## :computer: Run tests

### C++

- [`FIMS:::setup_and_run_gtest()`](https://noaa-fims.github.io/FIMS/reference/setup_and_run_gtest.html): Set up integration test data and run the GoogleTest suite.
- [`FIMS:::run_gtest()`](https://noaa-fims.github.io/FIMS/reference/run_gtest.html): Run the GoogleTest suite.
- C++ benchmarks are built as separate executables (for example,
  `benchmark_Population_CatchAtAge_CatchNumbersAtAge`) in
  `build/tests/google_benchmark/`.
  After configuring and building with CMake, run a benchmark directly from the
  command line, e.g.,
  `./build/tests/google_benchmark/benchmark_Population_CatchAtAge_CatchNumbersAtAge`.

### R

- Run [`devtools::load_all()`](https://devtools.r-lib.org/reference/load_all.html) and [`devtools::test()`](https://devtools.r-lib.org/reference/test.html) to execute all tests in the package. Using `devtools::load_all()` on a Windows machine will lead to `file too big` errors that can be avoided by running `withr::local_options(pkg.build_extra_flags = FALSE)` at the beginning of your R session.
- Run [`devtools::test(filter = "test_file_name")`](https://devtools.r-lib.org/reference/test.html) to execute a specific test file.
- Run [`devtools::install()`](https://devtools.r-lib.org/reference/install.html) before running `test-parallel*-.R`.
- [`FIMS:::run_r_unit_tests()`](https://noaa-fims.github.io/FIMS/reference/run_r_unit_tests.html): Run all R unit tests in the package.
- [`FIMS:::run_r_integration_tests()`](https://noaa-fims.github.io/FIMS/reference/run_r_integration_tests.html): Run all R integration tests in the package.
- [`FIMS:::remove_test_data()`](https://noaa-fims.github.io/FIMS/reference/remove_test_data.html): Remove test data from `tests/testthat/fixtures` to run the tests from fresh if changes in the core code affect FIMS input or output.
- You can interactively debug C++ code using `TMB::gdbsource()` in RStudio.

## :bug: Debug tests

### C++

- Run following lines in terminal and use gdb to debug:
```bash
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Debug
cmake --build build --parallel
ctest --test-dir build --parallel
gdb ./build/tests/gtest/population_dynamics_population.exe
c // to continue without paging
run // to see which line of code is broken
print this->log_naa // for example, print this->log_naa to see the value of log_naa; 
print i // for example, print i from the broken for loop
bt // backtrace
q // to quit
```

- Write print statements in the desired .hpp file and view them in `FIMS/build/tests/gtest/debug.txt` after you run `cmake` and `ctest`.
```cpp
n_fleets = fleets.size();
std::ofstream out("debug.txt");
out <<"number of fleets: "<<n_fleets<<"\n";
```

- Start the debugger using `R -d gdb` and then type `R` to start R. See detailed instructions [here](https://webhomes.maths.ed.ac.uk/~swood34/RCdebug/RCdebug.html).

### R

- A call to `base::browser()` can be included in the body of a function to pause execution of a test and allow for interactive debugging.
- Use `?debug` to learn how to set, unset, or query the debugging flag on a function.
- Visit the [Debugging Guide](https://support.posit.co/hc/en-us/articles/205612627-Debugging-with-the-RStudio-IDE) for instructions on debugging with the RStudio IDE.

### Long-running or crashing tests

If a test crashes or hangs, it helps to save the output so you can see which test was running last. See the help file for [`LocationReporter`](https://testthat.r-lib.org/reference/LocationReporter.html) from {testthat} to understand how the following line is helpful for C++ code:

```bash
Rscript -e "devtools::test(reporter = 'location')" > test_log.txt 2>&1
```

You can also set the following environment variables to for better diagnostics:

```bash
R_KEEP_PKG_SOURCE=yes R_BACKTRACE_ON_ERROR=full TESTTHAT_PROGRESS=plain \
  Rscript -e "devtools::test(reporter = 'location')" > test_log.txt 2>&1
```

For segfaults, running under GDB (which probably will not work on a Windows machine) gives you a native backtrace. If you are on a Windows machine and want good backtrace information, consider [installing WSL](https://nmfs-ost.github.io/noaa-fit-resources/developer%20resources/installing-wsl/).

```bash
# Linux
gdb -batch -ex "run" -ex "bt" --args R --vanilla -e "devtools::test()" > backtrace_log.txt

# Windows (with Rtools on PATH)
export PATH="/c/rtools44/usr/bin:$PATH"
gdb -batch -ex "run" -ex "bt" --args R --vanilla -e "devtools::test()" > backtrace_log.txt
```

### Random numbers

Failed tests might arise because different random numbers are used or the order of the simulation changes through model development (see [FIMS-planning discussion 25](https://github.com/NOAA-FIMS/FIMS-planning/issues/25)). One can try the following solutions:
  - Add a TRUE/FALSE parameter in each FIMS simulation module for setting up testing seed. When testing the module, set the parameter to TRUE to fix the seed number in R and conduct tests.
  - Use `set.seed()` and investigate using [{rstream}](https://www.iro.umontreal.ca/~lecuyer/myftp/papers/rstream.pdf) to generate multiple streams of random numbers to associate distinct streams of random numbers with different sources of randomness. [{rstream}](http://www-labs.iro.umontreal.ca/~lecuyer/myftp/streams00/) was specifically designed to address the issue of needing very long streams of pseudo-random numbers for parallel computations.

### Retrieving Snapshot Artifacts from GitHub Actions

When snapshot tests fail in the `R-CMD-check` GitHub Actions workflow, `{testthat}` (v3.3.0+) uploads downloadable snapshot artifacts and prints a `testthat::snapshot_download_gh()` command in the workflow logs.

1. Open the failed `R-CMD-check` run in the **Actions** tab and search the logs for `snapshot_download_gh`.
2. Run the printed command locally, or see the [testthat documentation](https://testthat.r-lib.org/reference/snapshot_download_gh.html) for general usage.

> **Note:** Running `testthat::snapshot_download_gh()` requires repository access rights (contributors without admin permissions may hit a GitHub API `403` error). If you hit a `403`, download the snapshot artifact manually from the **Artifacts** section at the bottom of the GitHub Actions run summary page.

## :raising_hand: Need help?

If any of the instructions above do not work as expected, please [report an issue on GitHub](https://github.com/NOAA-FIMS/FIMS/issues).

### :book: Definitions

- Unit test are for individual functions to test each of the smallest components.
- Functional tests are created for individual modules to ensure that the application of small components function within the requirements.
- Integration tests verify that modules work well together.
- Run-time tests include checks that are integrated into the code to catch errors related to user input.
- Platform compatibility tests are executed before releases to ensure that previously tested pieces are still performing after the code has been changed on all platforms of interest.
- Beta-testing is used to gather feedback from users during the pre-release stage.
- One-off testing is used for replicating and fixing user-reported bugs. Some of these one-off tests may eventually be integrated into the permanent testing framework.