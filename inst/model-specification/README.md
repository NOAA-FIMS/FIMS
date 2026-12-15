# User-facing model specification assets

This directory owns versioned user-specification schemas and complete analyst
examples. The normalized specification describes scientific choices and data;
it must not expose RTMB objects, DLL IDs or flattened backend parameter offsets.

- `schema/`: structural/type/version validation contracts.
- `examples/`: complete small specifications linked to scientific reference cases.

Executable package builders/validators will live in flat `R/model_specification*.R`
files. Those file families and the schemas are planned, not yet implemented here.
See the [directory contract](../rtmb/development-plan/DIRECTORY_STRUCTURE.md).
