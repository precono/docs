# 07 — Export adapters

Export adapters live **outside the core**. The core emits neutral
`Diagnostic`, `Channel`, `LogEvent` and `Diagnostics` models; presenters and
projections consume those models. Nothing in the core knows about a terminal,
a CI system, an editor or a SIEM.

```
Precono models ──▶ JSON (structured logs, interchange)
               ├──▶ text presenter (CLI, human output)
               ├──▶ SARIF projection (static analysis results)
               ├──▶ LSP projection (editor diagnostics)
               └──▶ OCSF-style adapter (Splunk / OTel pipelines)
```

## JSON adapter

Every model serializes to a JSON object (`to_h` / `to_json` in Ruby,
`to_value` / `to_json` in Rust, `to_dict` / `to_json` in Python,
`*ToJson` in TypeScript). Serialization rules:

- `schema_version` is always present.
- Optional attributes are omitted when absent, never `null`.
- Unknown fields captured in `unmapped` are written back as top-level fields.

Dispatch on the presence of `diagnostics` (a `Diagnostics` payload), `channel`
plus `timestamp` (a `LogEvent`), `severity` plus `code` (a `Diagnostic`), or
`name` plus `level` plus `source` (a `Channel`).

```json
{
  "schema_version": "0.1.0",
  "code": "RELATON_PARSE_ERROR",
  "severity": "error",
  "message": "Unexpected token at line 1",
  "source": "relaton",
  "location": { "document": "sources/a.adoc", "line": 1, "column": 1 }
}
```

For structured logs, one JSON object per line (NDJSON) is the natural stream
format for `LogEvent`s and diagnostics alike.

## Text presenter

A minimal CLI rendering of a `Diagnostic`:

```
sources/iso-12345.adoc:42:3: warning[STANDOC_XREF_UNRESOLVED]: Unresolved cross-reference to '#clause-5'.
  note: Check the anchor name.
  related: ISO_XREF_UNRESOLVED (sources/iso-12345.adoc:17:1)
```

Suggested layout:

- `<document>:<line>:<column>: <severity>[<code>]: <message>`
- one indented line per `notes` entry
- one indented line per `related` entry
- `status` and `metadata` shown only with `--verbose`
- A `LogEvent` renders as
  `<timestamp> <LEVEL> <channel> <message> <attributes as key=value>`

Exit codes are the host's decision: usually non-zero when at least one
`severity == "error"` is present.

## SARIF projection

Project a `Diagnostic` to a SARIF 2.1.0 `result` inside a `run`:

| Precono | SARIF |
|---|---|
| `code` | `ruleId` (and a `rules` entry with `id: code`, `shortDescription.text: dictionary summary`) |
| `message` | `message.text` |
| `severity`: `error` | `level: "error"` |
| `severity`: `warning` | `level: "warning"` |
| `severity`: `info`, `hint` | `level: "note"` |
| `location.document` | `locations[0].physicalLocation.artifactLocation.uri` |
| `location.line`, `location.column` | `locations[0].physicalLocation.region.startLine`, `startColumn` |
| `location.span` | `region.charOffset = span.start`, `region.charLength = span.end - span.start` |
| `notes` | append as lines to `message.text` (or `message.markdown`) |
| `related` | `relatedLocations` / additional `locations` |
| `correlation_id` | `properties.correlation_id` |
| `metadata` | `properties.<key>` |
| `source` | `properties.source` (and `tool.driver.name` at run level) |

```json
{
  "version": "2.1.0",
  "runs": [
    {
      "tool": { "driver": { "name": "metanorma", "rules": [{ "id": "STANDOC_XREF_UNRESOLVED" }] } },
      "results": [
        {
          "ruleId": "STANDOC_XREF_UNRESOLVED",
          "level": "warning",
          "message": { "text": "Unresolved cross-reference to '#clause-5'." },
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": { "uri": "sources/iso-12345.adoc" },
                "region": { "startLine": 42, "startColumn": 3 }
              }
            }
          ],
          "properties": { "source": "metanorma", "correlation_id": "8d5f1c0e" }
        }
      ]
    }
  ]
}
```

## LSP projection

Project a `Diagnostic` to an LSP `Diagnostic` (Language Server Protocol 3.17):

| Precono | LSP |
|---|---|
| `message` | `message` |
| `severity`: `error` | `severity: 1` |
| `severity`: `warning` | `severity: 2` |
| `severity`: `info` | `severity: 3` |
| `severity`: `hint` | `severity: 4` |
| `code` | `code` |
| `source` | `source` |
| `location.line`, `column` (1-based) | `range.start.line = line - 1`, `range.start.character = column - 1` (0-based, UTF-16 code units) |
| `location.span` | convert offsets to `range.end` using the document text |
| `related` | `relatedInformation` (`location` + `message`) |
| `metadata`, `correlation_id`, `status` | `data` (opaque to the client) |

```json
{
  "range": {
    "start": { "line": 41, "character": 2 },
    "end": { "line": 41, "character": 2 }
  },
  "severity": 2,
  "code": "STANDOC_XREF_UNRESOLVED",
  "source": "metanorma",
  "message": "Unresolved cross-reference to '#clause-5'."
}
```

A `Location` without a line has no LSP range; such diagnostics go to a
file-level diagnostic (`range` from line 0 to the document end) or the
host's output panel.

## OCSF-style mapping notes

OCSF (Open Cybersecurity Schema Framework) is a security-telemetry schema.
Precono adopted OCSF's **meta-model structure**, not its vocabulary
(metanorma/metanorma#2078). An optional OCSF event adapter lets Precono
messages flow into OCSF/SIEM or OTel pipelines. It is a host-side adapter,
never part of the core model.

| Precono | OCSF-style field |
|---|---|
| `message` | `message` |
| `correlation_id` | `correlation_uid` |
| `severity` `error` | `severity_id: 4` (High) / `severity: "High"` |
| `severity` `warning` | `severity_id: 3` (Medium) |
| `severity` `info` | `severity_id: 1` (Informational) |
| `severity` `hint` | `severity_id: 1` (Informational) |
| `level` `fatal` | `severity_id: 6` (Fatal) |
| `level` `error` | `severity_id: 4` (High) |
| `level` `warn` | `severity_id: 3` (Medium) |
| `level` `info` | `severity_id: 1` (Informational) |
| `level` `debug`, `trace` | `severity_id: 1` (Informational) or dropped |
| `status` `open` | `status_id: 1` (New) |
| `status` `resolved` | `status_id: 2` (Closed) |
| `status` `suppressed` | `status_id: 3` (Suppressed) |
| `timestamp` | `time` (Unix epoch milliseconds) |
| `channel` | event class / activity or `metadata.log_name` |
| `attributes`, `metadata` | top-level OCSF attributes or `unmapped` |
| unknown Precono fields | OCSF `unmapped` map |

Notes:

- `class_uid`, `type_uid`, `activity_id` and `metadata.version` are
  OCSF-required and event-class specific — the host supplies them (for
  example a "software build" event class for `metanorma.compile`), not the
  core model.
- OpenTelemetry log pipelines can consume the same fields without OCSF:
  `severity` → `SeverityText`/`SeverityNumber`, `channel` → instrumentation
  scope name/`event.name`, `correlation_id` → trace/span correlation
  attribute, `attributes` → log record attributes.
- Keep the adapter lossless: put any Precono field with no OCSF counterpart
  into OCSF `unmapped` or `additional_fields` rather than dropping it.

## Adapter checklist

- Adapters read models; they never re-parse `JSON` strings back into their own
  ad-hoc types.
- Adapters are deterministic: the same model renders the same output.
- Adapters live in the host or a presenter package, not in the runtimes.
