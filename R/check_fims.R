#' Run R integration tests
#'
#' Intended for developers to run the R integration tests.
#' @keywords developer
#' @examples
#' \dontrun{
#' run_r_integration_tests()
#' }
run_r_integration_tests <- function() {
  devtools::test(filter = "integration")
  devtools::test(filter = "parallel")
}

#' Run R unit tests
#'
#' Intended for developers to run the R unit tests.
#' @keywords developer
#' @examples
#' \dontrun{
#' run_r_unit_tests()
#' }
run_r_unit_tests <- function() {
  # A unit test is a file that run_r_integration_tests() does not run. Its
  # filters match anywhere in a name, so "parallel" also runs
  # test-slow-parallel-caa-mle-wrappers.R.
  test_files <- gsub(
    "^test-|\\.R$", "",
    list.files(path = testthat::test_path(), pattern = "^test-.*\\.R$")
  )
  unit_tests <- test_files[!grepl("integration|parallel", test_files)]
  # devtools::test() reads the filter as a regular expression, so each name is
  # anchored: "get_estimates" alone also runs get_estimates_random_effects.
  # TODO: use purrr::pwalk() to run the tests in parallel.
  purrr::walk(
    unit_tests,
    \(x) {
      devtools::test(filter = paste0("^", x, "$"))
    }
  )
}

#' Remove test data
#'
#' Intended for developers to remove test data to run the tests from fresh.
#' Developers should run this function before testing if changes affect FIMS
#' input or output.
#'
#' @keywords developer
#' @examples \dontrun{
#' remove_test_data()
#' }
remove_test_data <- function() {
  # List the data files starting with "integration-"
  data_to_keep <- list.files(
    path = testthat::test_path("fixtures"),
    pattern = "^integration[-_].*\\.RD",
    full.names = TRUE
  )

  # List all data files
  all_files <- list.files(
    path = testthat::test_path("fixtures"),
    pattern = "\\.RDS$|\\.RData$",
    full.names = TRUE
  )

  # Remove the files that are not data_to_keep
  unlink(
    setdiff(all_files, data_to_keep),
    recursive = TRUE,
    force = TRUE
  )
}
