# User-facing model specification assets

This directory owns versioned user-specification schemas and complete analyst
examples. The normalized specification describes scientific choices and data;
it must not expose RTMB objects, DLL IDs or flattened backend parameter offsets.

- `schema/`: structural/type/version validation contracts.
- `examples/`: complete small specifications linked to scientific reference cases.

The experimental R interface in `R/model_specification.R` now provides
`read_model_specification()`, `validate_model_specification()` and
`normalize_model_specification()`. It implements the versioned v0.1.0 through v0.7.0 contracts and
cross-field scientific checks, without requiring RTMB or adding dependencies.
Canonical scientific graph generation and fitting remain separate, future steps.

After installing this checkout:

```r
path <- system.file("model-specification/examples/reference-catch-at-age-iid.json",
                    package = "FIMS")
spec <- FIMS::read_model_specification(path)
FIMS::validate_model_specification(spec)
```

R callers may supply nested lists with ordinary unnamed vectors for arrays.
JSON readers enforce actual JSON array syntax. Normalization is idempotent;
it orders fields and parameter IDs deterministically and samples by year,
retains scalar values and shared parameter references, and adds no defaults.
Unsupported fields, missing/nonfinite values, axis mismatches, unknown parameter
IDs, unsupported parameter roles and invalid observations fail with user paths.
No optimizer or backend objects are accepted in the scientific specification.
See the [directory contract](../rtmb/development-plan/DIRECTORY_STRUCTURE.md).
