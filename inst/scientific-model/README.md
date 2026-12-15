# Scientific model representation assets

This directory owns the backend-independent mathematical model: typed states,
equations, probability factors, supports, constraints, event ordering, units and
independently derived reference cases.

- `schema/`: canonical scientific-model representation.
- `equations/`: scientific/statistical contracts with stable IDs and versions.
- `reference-cases/`: independent numeric evidence and provenance.

Executable canonical-model/reference interfaces will live in flat
`R/scientific_model*.R` files. No new canonical compiler is implemented yet.
See the [directory contract](../rtmb/development-plan/DIRECTORY_STRUCTURE.md).
