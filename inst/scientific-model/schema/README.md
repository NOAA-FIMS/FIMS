# Scientific graph contract v0.1.0 / v0.2.0

The initial canonical representation is an ordinary data-only R list returned
by `compile_scientific_model()`, with class `fims_scientific_model`. No RTMB
objects, callbacks, parameter offsets or optimizer settings occur in it. The
normalized scientific model is retained once under `model`; graph nodes refer
to its scientific IDs and normalized field paths.

| Field | Meaning |
| --- | --- |
| `graph_version`, `variant`, `model_id` | Versioned closed scientific variant and model identity |
| `axes`, `units` | Named coordinates, including latent entry years, and physical units |
| `model` | Validated normalized inputs; no additional scientific defaults |
| `parameter_roles`, `parameters` | Independent scientific identities, declarations, units and all reference paths |
| `symbol_bindings` | Mathematical symbols mapped to parameter/state IDs or input field paths |
| `states`, `latent_process` | State axes/boundaries and native process coordinates/distribution/measure |
| `derived_quantities` | B0, annual spawning biomass, recruitment, catch and index, with axes/units/equation IDs |
| `equations` | Registered IDs/versions, events, output units/axes, mathematical descriptions and equation dependencies |
| `temporal_edges` | Cross-year scientific dependencies; lag is destination year minus source year |
| `factors`, `priors` | Explicit observation/process instances, density conventions and normalized source paths; no priors in this variant |
| `equation_source_paths` | Equation-to-input trace links |
| `target_boundary` | Joint sampling/process density; integration and optimization excluded |

Spawning in year y drives recruitment entering year y+1. Recruitment and age-zero
abundance share the entry year (lag zero). End-year survivors advance into the
next year's abundance, retaining terminal-age survivors. The initial year has
unfished abundance and no recruitment-deviation coordinate.

Equation descriptions are mathematical registry entries, not expressions evaluated
with R `eval()`. The double evaluator implements this registered closed variant.
Before evaluation/reporting, it recompiles the retained normalized model and
checks exact graph consistency, so edits cannot silently change density constants
or mismatch equations and inputs. To change science, edit the model and recompile.
This check favors auditability over repeated-evaluation performance; it is not
an AD objective lifecycle.

A general graph interpreter, machine-validated JSON interchange schema, schema
migration and general inference plans remain future work. A first closed-variant
parameter/target compiler and RTMB execution adapter are now available. The reserved
`scientific-model-v0.1.schema.json` is not supplied or claimed implemented.

The v0.3 graph adds the length axis, five biological equation nodes, fixed
coefficient identities and `biology_products`. Cached products are regenerated
from the retained specification during validation. Spawning/B0 nodes use joint
reproductive output; empirical schedules retain their original scientific result.

V0.4 permits parameter-dependent biology. `biology_products_at` distinguishes
fixed coefficients from initial estimated coefficients; initial products never
serve as the fitted cache. Conditional length-at-age factors record age, counts,
counting measure, distribution version and sample source path. The factor uses
the biological probability row; it does not apply fishing selection.

V0.5 permits the growth-CV role to be estimated with the same axes, normal-bin
probabilities and factors. The graph still labels initial products and the
execution plan records on-tape biological evaluation. No additional latent
coordinate or Jacobian is introduced by making the CV coefficient free.

V0.6 weight factors record exact measured length, weight, log SD, arithmetic mean,
continuous weight measure and source paths. The power node declares the reference
length explicitly, with mean-weight units kg/fish. No likelihood for sampled
length frequency is added by these conditional weight factors.

V0.7 maturity factors record exact length, mature/examined counts, classification
assumptions, counting measure and source paths. The existing maturity roles may
be free; initial products remain labeled and cannot replace fitted products.
No additional integration coordinate or likelihood Jacobian is introduced.
