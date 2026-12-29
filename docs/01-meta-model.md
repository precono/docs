# 01 — Meta-model

Precono has two kinds of message that share one core:

1. **Diagnostics** — errors, warnings, info and hints produced by libraries
   and consumed as API data (not as strings).
2. **Channels and log events** — structured telemetry emitted on
   dot-namespaced logging channels.

The core is **neutral and engine/runtime-independent**. It is defined once, as
JSON Schema plus JSON vocabulary files, in
[`precono-schema`](https://github.com/precono/precono-schema), and every
runtime implements the same contract, validated against the same cross-runtime
conformance vectors in [`precono-testsuite`](https://github.com/precono/precono-testsuite).

## Core objects

| Object | Purpose |
|---|---|
| `Diagnostic` | A single error / warning / info / hint emitted as API data. |
| `Location` | Where a diagnostic applies: document, element id, line, column, half-open span. |
| `Channel` | A declared telemetry channel: dot-namespaced name, minimum level, owning source. |
| `LogEvent` | A telemetry event emitted on a channel. |
| `Diagnostics` | A collection payload of `Diagnostic` objects. |
| `RelatedDiagnostic` | Inline object in `Diagnostic.related`: related code, message, location. |

## Building blocks

### Attribute types

- **Primitives**: string, integer, number, boolean, object, array.
- **Enums**: shared closed vocabularies (`severity`, `level`, `status`) in
  `schema/enums.json`.
- **Dictionary entries**: diagnostic codes namespaced per library, each with a
  one-line summary, advisory default severity and optional documentation URL
  (`schema/dictionary.json`).
- **Object references**: e.g. `Diagnostic.location → Location`,
  `Diagnostics.diagnostics[] → Diagnostic`.
- **Arrays and maps**: `notes` (array of strings), `related` (array of
  `RelatedDiagnostic`), `metadata` / `attributes` / `unmapped` (maps of
  free-form JSON values).

### Requirement levels

| Level | Meaning |
|---|---|
| **required** | Must be present in a valid message (JSON Schema `required`). |
| **recommended** | Producers should populate it when meaningful; validators accept its absence (e.g. `location` on a Diagnostic, `timestamp` is required, `message` on a LogEvent is recommended). |
| **optional** | Free to omit or include. |

An `at_least_one`-style constraint is expressed with `minProperties`: a
`Location` must contain at least one locating attribute
(`document`, `element_id`, `line`, `column` or `span`).

### Dictionary and enums

One shared vocabulary file holds the closed enums, and one shared dictionary
file holds every diagnostic code, namespaced per library (`ISO_*`,
`STANDOC_*`, `GB_*`, `RELATON_*`, `KALEIDL_*`, `PLURIMATH_*`, `GLOSSARIST_*`,
`MOXML_*`, `PUBID_*`, `LUTAML_*`, `METANORMA_*`, `ISODOC_*`). See
[03 — Vocabulary](03-vocabulary.md).

### Profiles and extensions

No single file owns every code and channel. Each library ships a **profile
fragment** declaring its `source` value, code prefixes, dictionary entries,
namespaced extension attributes and declared channels. The host aggregates
declared profiles into a registry. See
[04 — Profiles and registry](04-profiles-and-registry.md).

### Versioning and unknowns

Every model carries a semver `schema_version` (default `0.1.0`). The change
policy is additive: new optional attributes, codes, profiles and enum values
bump the minor version; breaking changes bump the major. Unknown fields from a
newer emitter are preserved verbatim in `unmapped`, so older consumers never
break. See [05 — Versioning](05-versioning.md).

## Single source of truth

```
precono-schema ── schema/*.json ─┐
                                 ├── runtimes (rs · ruby · python · ts)
precono-testsuite ── vectors/*.json┘           │
                                               ▼
                                      emit: Diagnostic · Channel · LogEvent
                                               │
                                               ▼
                                 host: metanorma aggregates diagnostics
                                       and channel config from providers
```

- **One schema, many runtimes.** The runtimes do not each invent their own
  model; they load or embed the same schema documents and pass the same
  conformance vectors.
- **Models are generated/validated from the schema**, not hand-rolled per
  runtime: required attributes, enum membership and code namespace ownership
  are checked at emit time — fail fast in specs, not at the consumer.
- **Export adapters are outside the core.** JSON, text, SARIF, LSP and
  OCSF-style projections consume the neutral models (see
  [07 — Export adapters](07-export-adapters.md)).

## Graph

```mermaid
graph TD
  subgraph schema[Single source of truth — precono-schema]
    CORE[core schema: Diagnostic · Location · Channel · LogEvent · Diagnostics<br/>enums · dictionary · requirement levels · semver]
    PROF[profile fragments: relaton · metanorma · example<br/>codes · extensions · channels]
    PROF --> REG[registry: merged dictionary + profiles + channels]
    CORE --> REG
  end
  REG --> GEN[runtimes: precono-rs · precono-ruby · precono-python · precono-ts]
  GEN --> EMIT[emitters: libraries construct typed Diagnostic / Channel / LogEvent]
  EMIT --> HOST[host: metanorma aggregates diagnostics + channel config]
  HOST --> P1[text / JSON presenter]
  HOST --> P2[SARIF / LSP projection]
  HOST --> P3[JSON logs → OCSF adapter → Splunk/OTel]
  HOST --> P4[spec capture / null handler]
```

## Design lineage

The meta-model decision is recorded in
[metanorma/metanorma#2078](https://github.com/metanorma/metanorma/issues/2078).
Precono adopts the OCSF **meta-model structure** — JSON/YAML-authored
definitions of objects composed of typed attributes, a shared dictionary and
enums, requirement levels, profiles as mixin overlays, namespaced extensions,
and semver versioning validated against a metaschema — and none of OCSF's
security-telemetry vocabulary. OCSF's mandatory `class_uid`/`type_uid` shape
is security-event specific and has no analogue for compiler diagnostics or
channel configuration; an OCSF event adapter is an optional export, not the
core model.
