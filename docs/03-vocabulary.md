# 03 — Vocabulary

The shared vocabularies live in [`precono-schema`](https://github.com/precono/precono-schema):

- `schema/enums.json` — closed enums.
- `schema/dictionary.json` — the diagnostic-code dictionary, namespaced per
  library.

## Enums (`schema/enums.json`)

| Enum | Values | Used by |
|---|---|---|
| `severity` | `error`, `warning`, `info`, `hint` | `Diagnostic.severity`, dictionary `default_severity` |
| `level` | `trace`, `debug`, `info`, `warn`, `error`, `fatal` | `Channel.level`, `LogEvent.level` |
| `status` | `open`, `resolved`, `suppressed` | `Diagnostic.status` |

Each runtime exposes the vocabularies as constants:

| Runtime | Constants |
|---|---|
| Ruby | `Precono::SEVERITIES`, `Precono::LEVELS`, `Precono::STATUSES` |
| Rust | `Severity::ALL`, `Level::ALL`, `Status::ALL`, `precono::schema().enum_values("severity")` |
| Python | `SEVERITIES`, `LEVELS`, `STATUSES` |
| TypeScript | `SEVERITIES`, `LEVELS`, `STATUSES` |

The conformance testsuite asserts that the runtime vocabularies equal
`enums.json` and that every rejected test value fails validation with keyword
`enum`.

### Levels

`level` is ordered from most to least verbose:

```
trace < debug < info < warn < error < fatal
```

`warn` is deliberately spelled `warn` (not `warning`): it is the logging level
vocabulary. Diagnostics use the separate `severity` vocabulary, whose second
value is `warning`.

## Diagnostic-code dictionary (`schema/dictionary.json`)

Every diagnostic code is namespaced by the library that owns it:

| Namespace prefix | Source | Library |
|---|---|---|
| `METANORMA_`, `ISO_`, `STANDOC_`, `GB_` | `metanorma` | Metanorma core, flavor/validator prefixes |
| `RELATON_` | `relaton` | Relaton bibliographic data |
| `KALEIDL_` | `kaleidl` | Kaleidl |
| `PLURIMATH_` | `plurimath` | Plurimath |
| `GLOSSARIST_` | `glossarist` | Glossarist |
| `MOXML_` | `moxml` | Moxml |
| `PUBID_` | `pubid` | PubID |
| `LUTAML_` | `lutaml` | Lutaml |
| `ISODOC_` | `isodoc` | Isodoc |
| `EXAMPLE_` | `example` | Illustrative profile |

### Entry shape

```json
{
  "RELATON_PARSE_ERROR": {
    "source": "relaton",
    "default_severity": "error",
    "summary": "Relaton could not parse the input document or record.",
    "doc_url": "https://github.com/relaton/relaton"
  }
}
```

| Field | Requirement | Description |
|---|---|---|
| `source` | **required** | Library that owns the code (matches a profile `source`). |
| `summary` | **required** | One-line description. |
| `default_severity` | optional | Advisory default severity for the code. |
| `doc_url` | optional | Link to the library's documentation for the code. |

### Sample codes

| Code | Source | Default severity |
|---|---|---|
| `METANORMA_DOCUMENT_NOT_FOUND` | metanorma | error |
| `METANORMA_COMPILE_ERROR` | metanorma | error |
| `METANORMA_DEPRECATED_OPTION` | metanorma | warning |
| `ISO_MISSING_TITLE` | metanorma | error |
| `ISO_XREF_UNRESOLVED` | metanorma | warning |
| `STANDOC_XREF_UNRESOLVED` | metanorma | warning |
| `STANDOC_BIBDATA_MISSING` | metanorma | error |
| `GB_HEADER_INVALID` | metanorma | error |
| `GB_NORMATIVE_REF_MISSING` | metanorma | warning |
| `RELATON_PARSE_ERROR` | relaton | error |
| `RELATON_FETCH_ERROR` | relaton | error |
| `RELATON_SCHEMA_INVALID` | relaton | error |
| `RELATON_ITEM_NOT_FOUND` | relaton | warning |
| `RELATON_DUPLICATE_ITEM` | relaton | warning |
| `KALEIDL_PROFILE_NOT_FOUND` | kaleidl | error |
| `KALEIDL_PROFILE_INVALID` | kaleidl | error |
| `PLURIMATH_PARSE_ERROR` | plurimath | error |
| `GLOSSARIST_TERM_NOT_FOUND` | glossarist | warning |
| `MOXML_PARSE_ERROR` | moxml | error |
| `PUBID_INVALID_IDENTIFIER` | pubid | error |
| `LUTAML_SERIALIZATION_ERROR` | lutaml | error |
| `ISODOC_TEMPLATE_ERROR` | isodoc | error |
| `EXAMPLE_NOTICE` | example | info |

The complete list (35 codes) is in
[`schema/dictionary.json`](https://github.com/precono/precono-schema/blob/main/schema/dictionary.json).

## Ownership

- A code's namespace is the source's uppercased name plus `_`
  (`RELATON_`, …), extended by a profile's `code_prefixes`
  (`metanorma` owns `METANORMA_`, `ISO_`, `STANDOC_`, `GB_`).
- A library must not emit code `OTHER_LIB_X` under its own source; the
  profile-registry validator rejects it with `/code [namespace]`.
- Profiles are views of the dictionary: every code in a profile's `codes`
  must match its shared dictionary entry exactly (checked by
  `ruby scripts/validate_schema.rb` in `precono-schema`).

## Adding a code

1. Add the entry to `schema/dictionary.json`.
2. Add the same entry to the owning library's `profiles/<library>.json`
   (and the profile path to `manifest.json` if it is a new profile).
3. Run `ruby scripts/validate_schema.rb` in `precono-schema`.
4. Add conformance vectors if the code introduces a new behaviour.
5. Bump the schema's minor version (additive change) — see
   [05 — Versioning](05-versioning.md).
