# Identity checks

A refactor, a change that rewrites code without changing what it computes, should give the same numbers as the code before it. These scripts check that on the models of `core_configurations()` (`tests/testthat/helper-core-configurations.R`).

`identity.R` loads a FIMS source tree with `pkgload::load_all()` and runs each model on the schedule core. A tree from before the catch-at-age core was removed runs it with `options(fims.core = "schedule")`. It saves the joint objective and gradient of the fixed and random effects (`obj$env$f()`) at the starting values and at 1 nearby point, the same in every tree, and the report at that point. With `full` as a 3rd argument, it also saves `get_estimates()` and 2 simulated data sets. `compare.R` compares 2 saved files value by value with `identical()`, prints the largest difference of each value that differs, and exits with status 1 if any does.

To check a branch against the commit it is based on, from the top folder of the branch, with the saved files outside the tree:

```sh
git worktree add ../FIMS-identity-base <base commit>
Rscript tools/identity/identity.R ../FIMS-identity-base ../base.rds
Rscript tools/identity/identity.R . ../new.rds
Rscript tools/identity/compare.R ../base.rds ../new.rds
git worktree remove ../FIMS-identity-base
```

For the full check, add `full` to both runs, as in `Rscript tools/identity/identity.R . ../new.rds full`.

A model that stops saves its error, and the error is compared like any other value. A PR that changes values on purpose says which models and values change, and why.

The folder is in `.Rbuildignore`, so it is not part of the installed package. The scripts need pkgload, withr, testthat, tidyr and the packages FIMS imports.
