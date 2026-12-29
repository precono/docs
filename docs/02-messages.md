# 02 — Message shapes

All message objects are JSON objects in snake_case. The authoritative
definitions live in [`precono-schema/schema/*.schema.json`](https://github.com/precono/precono-schema/tree/main/schema);
this page is the field reference.

## Diagnostic

An error, warning, info or hint emitted as API data.

| Field | Type | Requirement | Description |
|---|---|---|---|
| `schema_version` | string (SemVer) | optional, default `0.1.0` | Precono schema version. Runtimes materialise the default and always serialize it. |
| `code` | string, `^[A-Z][A-Z0-9_]*$` | **required** | Namespaced diagnostic code, e.g. `RELATON_PARSE_ERROR`. The prefix is owned by the emitting library's profile. |
| `severity` | enum `severity` | **required** | `error`, `warning`, `info` or `hint`. |
| `message` | string | **required** | Human-readable message text. |
| `source` | string, `^[a-z][a-z0-9_]*$` | **required** | Library that emitted the diagnostic, e.g. `relaton`, `metanorma`. |
| `status` | enum `status` | optional | Lifecycle status: `open`, `resolved`, `suppressed`. |
| `location` | [`Location`](#location) object | recommended | Where the problem applies. |
| `notes` | array of string | optional | Additional free-text notes. |
| `related` | array of [`RelatedDiagnostic`](#relateddiagnostic) | optional | Other diagnostics related to this one. |
| `correlation_id` | string (non-empty) | optional | Opaque identifier shared by diagnostics and log events from one operation. |
| `metadata` | object (free-form map) | optional | Namespaced extension attributes, e.g. `relaton.bibitem_id`. |
| `unmapped` | object (free-form map) | input-side bag | Unknown fields preserved verbatim. See [Unknown fields](#unknown-fields-and-unmapped). |

Unknown top-level fields are allowed (`additionalProperties: true`).

### RelatedDiagnostic

Inline object inside `Diagnostic.related`:

| Field | Type | Requirement | Description |
|---|---|---|---|
| `code` | string, `^[A-Z][A-Z0-9_]*$` | **required** | Diagnostic code of the related diagnostic. |
| `message` | string | optional | Human-readable message. |
| `location` | `Location` | optional | Location of the related diagnostic. |

## Location

Where a diagnostic applies within a document or input. At least one locating
attribute must be present (`minProperties: 1`).

| Field | Type | Requirement | Description |
|---|---|---|---|
| `document` | string | optional | Document path or URI. |
| `element_id` | string | optional | Identifier of the element within the document. |
| `line` | integer ≥ 1 | optional | 1-based line number. |
| `column` | integer ≥ 1 | optional | 1-based column number. |
| `span` | object `{start, end}` | optional | Half-open character offset range `[start, end)`, both integers ≥ 0. No additional properties. |

## Channel

A declared logging/telemetry channel.

| Field | Type | Requirement | Description |
|---|---|---|---|
| `schema_version` | string (SemVer) | optional, default `0.1.0` | Precono schema version. |
| `name` | string, dot-namespaced, e.g. `metanorma.compile` | **required** | `^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$`. The first segment is owned by the declaring profile. |
| `level` | enum `level` | **required** | Declared minimum level the channel emits; hosts filter events below it. |
| `source` | string, `^[a-z][a-z0-9_]*$` | **required** | Library that owns the channel. |
| `description` | string | optional | Human-readable description. |

## LogEvent

A telemetry event emitted on a Precono channel.

| Field | Type | Requirement | Description |
|---|---|---|---|
| `schema_version` | string (SemVer) | optional, default `0.1.0` | Precono schema version. |
| `timestamp` | string, RFC 3339 `date-time` | **required** | e.g. `2026-12-29T02:00:00Z` (format is enforced by validators). |
| `channel` | string, dot-namespaced | **required** | Channel the event was emitted on. |
| `level` | enum `level` | **required** | Level of this event. |
| `message` | string | recommended | Human-readable event text. |
| `attributes` | object (free-form map) | optional | Structured event attributes. |
| `correlation_id` | string (non-empty) | optional | Ties events and diagnostics from one operation together. |
| `unmapped` | object | input-side bag | Unknown fields preserved verbatim. |

## Diagnostics

A collection payload.

| Field | Type | Requirement | Description |
|---|---|---|---|
| `schema_version` | string (SemVer) | optional, default `0.1.0` | Precono schema version. |
| `diagnostics` | array of `Diagnostic` | **required** | The diagnostics in this payload (may be empty). |
| `unmapped` | object | input-side bag | Unknown fields preserved verbatim. |

## Parse and serialize semantics

These rules are enforced identically by every runtime and tested by
[`precono-testsuite`](https://github.com/precono/precono-testsuite):

- **Defaults.** `schema_version` is optional on input; parsing materialises
  `"0.1.0"` when absent and serialization always writes it.
- **Optional attributes.** Absent optional attributes stay absent; present
  empty arrays (e.g. `notes: []`) stay present. Optionals are never serialized
  as `null`.
- **Round-trip.** `parse(input)` followed by serialize deep-equals the
  canonical `output`; serializing the parsed output again is idempotent.
- **Recursion.** `Diagnostics` parsing applies the same defaults and
  `unmapped` rules to each `Diagnostic` item.

### Unknown fields and `unmapped`

`unmapped` preserves fields a newer emitter sent that the current schema does
not know:

1. **On parse:** every unknown top-level field is captured into the model's
   `unmapped` map. An explicit input `unmapped` object is merged into the same
   map.
2. **In memory:** `model.unmapped` exposes that map.
3. **On serialize:** `unmapped` entries are written back as **top-level**
   fields. The literal `unmapped` key never appears on the wire. If an
   unmapped key collides with a declared attribute, the declared attribute
   wins.

```json
{
  "code": "RELATON_PARSE_ERROR",
  "severity": "error",
  "message": "Unexpected token at line 1",
  "source": "relaton",
  "future_field": { "a": 1 },
  "future_flag": true
}
```

Parsing this yields `unmapped == {"future_field": {"a": 1}, "future_flag": true}`;
serializing writes both fields back at the top level.

## Validation errors

Every validation problem is reported as:

| Field | Meaning |
|---|---|
| `pointer` | JSON Pointer (RFC 6901) into the validated input, relative to its root (`""` is the root). For a missing required property the pointer is the pointer of the **missing property** (e.g. `/code`, `/diagnostics/1/severity`). |
| `keyword` | The failed JSON Schema keyword (`type`, `required`, `enum`, `pattern`, `minLength`, `minimum`, `minProperties`, `format`, `additionalProperties`) or a Precono extension keyword (`namespace`, `const`, `unregistered_source`, `undeclared_extension`). |
| `message` | Optional human-readable text. |

The validator subset covers `type`, `required`, `properties`,
`additionalProperties`, `items`, `enum`, `pattern` (regex search), `minLength`,
`minimum`, `minProperties`, `format: date-time` (enforced RFC 3339) and file
`$ref`s.

## Examples

### Diagnostic — full

```json
{
  "schema_version": "0.1.0",
  "code": "STANDOC_XREF_UNRESOLVED",
  "severity": "warning",
  "message": "Unresolved cross-reference to '#clause-5'.",
  "source": "metanorma",
  "status": "open",
  "location": {
    "document": "sources/iso-12345.adoc",
    "element_id": "clause-5",
    "line": 42,
    "column": 3,
    "span": { "start": 1200, "end": 1240 }
  },
  "notes": ["Check the anchor name."],
  "related": [
    {
      "code": "ISO_XREF_UNRESOLVED",
      "message": "Same target referenced here.",
      "location": { "document": "sources/iso-12345.adoc", "line": 17, "column": 1 }
    }
  ],
  "correlation_id": "8d5f1c0e-4d7a-4d1e-9a55-000000000001",
  "metadata": {
    "metanorma.document_type": "article",
    "metanorma.flavor": "iso",
    "relaton.bibitem_id": "ISO 12345"
  }
}
```

### Channel

```json
{
  "schema_version": "0.1.0",
  "name": "metanorma.compile",
  "level": "info",
  "source": "metanorma",
  "description": "Document compile pipeline progress."
}
```

### LogEvent

```json
{
  "schema_version": "0.1.0",
  "timestamp": "2026-12-29T02:00:00Z",
  "channel": "metanorma.compile",
  "level": "info",
  "message": "Compiled document",
  "attributes": { "document": "sources/iso-12345.adoc", "duration_ms": 1200 },
  "correlation_id": "8d5f1c0e-4d7a-4d1e-9a55-000000000001"
}
```

### Diagnostics collection

```json
{
  "schema_version": "0.1.0",
  "diagnostics": [
    {
      "schema_version": "0.1.0",
      "code": "RELATON_PARSE_ERROR",
      "severity": "error",
      "message": "Unexpected token at line 1",
      "source": "relaton"
    }
  ]
}
```
