# 05 — Versioning

## SemVer `schema_version`

The Precono schema version is SemVer (`MAJOR.MINOR.PATCH`), currently **0.1.0**.

- It is carried in the models as the `schema_version` attribute.
- It is optional on input; runtimes materialise the default `"0.1.0"` and
  always serialize it.
- Schema file `$id`s are versioned: `https://precono.org/schema/0.1/<file>`.
- Profiles declare the schema version they target in `schema_version`.
- The conformance testsuite declares `suite_version` and `schema_version`.

## Change policy: additive

| Change | Bump |
|---|---|
| New optional attribute on an existing object | minor |
| New diagnostic code in the dictionary / a profile | minor |
| New profile fragment | minor |
| New channel declared by a profile | minor |
| New enum value | minor |
| New extension declaration | minor |
| New required attribute, renamed/removed attribute, narrowed enum, changed type or meaning | major |

Minor releases are **additive and backwards compatible**:

- Existing messages remain valid under the new schema.
- Consumers built for an older minor version tolerate messages from a newer
  emitter because unknown fields are preserved in `unmapped` (and written
  back on serialization). A new optional attribute on `Diagnostic` shows up
  in an old model's `unmapped` map instead of breaking parsing.
- New codes from a newer library do not require the consumer to know them:
  the schema only constrains the code's shape (`^[A-Z][A-Z0-9_]*$`).

Major releases (breaking changes) require explicit migration: consumers pin
the `schema_version` major.minor they validate against and reject unknown
majors rather than guessing.

## Pinning and compatibility checks

- Runtimes pin the schema version they implement (`SCHEMA_VERSION = "0.1.0"`
  in Ruby/Python/TypeScript, `SCHEMA_VERSION` in Rust) and embed/load the
  matching `precono-schema` files.
- The conformance testsuite manifest pins `schema_version`; each runtime's
  conformance test asserts its `SCHEMA_VERSION` equals the manifest's.
- Profile fragments state `schema_version` (target) and optionally
  `profile_version`.
- `ruby scripts/validate_schema.rb` in `precono-schema` enforces that every
  schema `enum`, every profile's `schema_version`, and the dictionary
  `schema_version` match the manifest's version.

## Deprecation

Before a code or attribute is ever removed (a major change):

1. Mark the dictionary entry `"deprecated": true` with a summary naming the
   replacement (additive, minor version).
2. Keep emitting/accepting it for at least one minor cycle.
3. Remove only in a major version.

## Testsuite versioning

The shared vectors evolve with the schema:

- `suite_version` tracks the testsuite itself; `schema_version` pins the
  schema the vectors target.
- New vectors are additive. A vector change that reflects an intentional
  schema change lands with the schema's version bump.
- Every runtime must pass every vector for the pinned schema version.
