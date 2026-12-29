# Precono

**Precono** is the shared core data model for harmonized diagnostics and
logging channels across the Metanorma stack (relaton, kaleidl, glossarist,
plurimath, moxml, lutaml, pubid, isodoc, metanorma and flavors).

The name comes from Latin *praeco* — herald.

Two kinds of message share one neutral, engine-independent contract:

- **Diagnostic** — errors, warnings, info and hints as API data:
  `code`, `severity`, `message`, `source`, `location`, `notes`, `related`,
  `correlation_id`, `metadata`, `unmapped`.
- **Channel** / **LogEvent** — telemetry: dot-namespaced channels such as
  `metanorma.compile` or `relaton.parse`, levels, timestamps, attributes and
  correlation identifiers.

The contract is schema-driven: one single source of truth
([`precono-schema`](https://github.com/precono/precono-schema)) defines the
objects, enums, dictionary, profiles and extensions; every runtime
(Rust, Ruby, Python, TypeScript) is validated against it and against the same
cross-runtime conformance vectors.

## Documents

| Document | Content |
|---|---|
| [01 — Meta-model](docs/01-meta-model.md) | Core objects, attribute types, requirement levels, single source of truth, graph. |
| [02 — Message shapes](docs/02-messages.md) | Field tables and examples for Diagnostic, Location, Channel, LogEvent, Diagnostics; parse/serialize semantics. |
| [03 — Vocabulary](docs/03-vocabulary.md) | Shared enums (`severity`, `level`, `status`) and the diagnostic-code dictionary. |
| [04 — Profiles and registry](docs/04-profiles-and-registry.md) | How a library declares a profile; extensions; how a host aggregates declared channels and providers. |
| [05 — Versioning](docs/05-versioning.md) | SemVer `schema_version`, additive change policy, forward compatibility via `unmapped`. |
| [06 — Ractor safety](docs/06-ractor-safety.md) | Frozen shareable value objects, per-Ractor loggers, Ruby Ractor design notes. |
| [07 — Export adapters](docs/07-export-adapters.md) | JSON, text, SARIF and LSP projections; OCSF-style mapping notes. |

## Repositories

| Repository | Role |
|---|---|
| [precono-schema](https://github.com/precono/precono-schema) | Single source of truth: JSON Schema, enums, dictionary, profile fragments, validation script. |
| [precono-testsuite](https://github.com/precono/precono-testsuite) | Cross-runtime JSON conformance vectors. |
| [precono-rs](https://github.com/precono/precono-rs) | Rust engine crate (`precono`). |
| [precono-ruby](https://github.com/precono/precono-ruby) | Ruby gem (`precono`): frozen, Ractor-safe value objects. |
| [precono-python](https://github.com/precono/precono-python) | Python package (`precono`): frozen dataclasses. |
| [precono-ts](https://github.com/precono/precono-ts) | TypeScript package (`precono`): typed models. |
| [precono.github.io](https://github.com/precono/precono.github.io) | Website: [www.precono.org](https://www.precono.org/). |

## Quick look

```json
{
  "schema_version": "0.1.0",
  "code": "STANDOC_XREF_UNRESOLVED",
  "severity": "warning",
  "message": "Unresolved cross-reference to '#clause-5'.",
  "source": "metanorma",
  "location": {
    "document": "sources/iso-12345.adoc",
    "line": 42,
    "column": 3
  },
  "metadata": { "metanorma.document_type": "article" }
}
```

```json
{
  "schema_version": "0.1.0",
  "timestamp": "2026-12-29T02:00:00Z",
  "channel": "metanorma.compile",
  "level": "info",
  "message": "Compiled document",
  "attributes": { "document": "sources/iso-12345.adoc", "duration_ms": 1200 }
}
```

## Design lineage

Recorded in [metanorma/metanorma#2078](https://github.com/metanorma/metanorma/issues/2078):
adopt the OCSF **meta-model structure** — JSON/YAML definitions of objects
composed of typed attributes, a shared dictionary/enums, per-class requirement
levels, profiles as mixin overlays, namespaced extensions, and semver
versioning validated against a metaschema — but not OCSF's security-telemetry
vocabulary.

## License

MIT — see [LICENSE](LICENSE).
