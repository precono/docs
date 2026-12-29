# 04 — Profiles and registry

A deep stack has many libraries with different lifecycles: relaton, kaleidl,
glossarist, plurimath, moxml, lutaml, pubid, isodoc, ceradoc, metanorma and
flavors. Codes, attributes and channel names are owned by many libraries, so
no single file owns them all.

A **profile** is a library's contribution to the Precono registry.

## What a profile declares

Profile fragments live in `precono-schema/profiles/<library>.json` and are
validated against `schema/profile.schema.json`.

| Field | Requirement | Description |
|---|---|---|
| `profile` | **required** | Profile name, `^[a-z][a-z0-9_]*$` (same namespace as `source`). |
| `source` | **required** | Value used in `Diagnostic.source` / `Channel.source` for this library. |
| `schema_version` | **required** | Precono schema SemVer the profile targets. |
| `profile_version` | optional, default `0.1.0` | SemVer of the profile itself. |
| `description` | optional | Human-readable description. |
| `code_prefixes` | optional | Diagnostic-code prefixes owned by the profile (`^[A-Z][A-Z0-9_]*_$`). Extends the implicit `SOURCE.upcase + "_"`. |
| `codes` | optional | Diagnostic-code dictionary entries owned by the profile (same shape as the shared dictionary). |
| `extensions` | optional | Extension attributes the profile owns: key → `{type, description?, applies_to?}`. |
| `channels` | optional | Channels the profile declares: `{name, level, source, description?}`. |

Example (abridged [`profiles/relaton.json`](https://github.com/precono/precono-schema/blob/main/profiles/relaton.json)):

```json
{
  "profile": "relaton",
  "profile_version": "0.1.0",
  "schema_version": "0.1.0",
  "source": "relaton",
  "description": "Relaton — bibliographic data parsing, fetching and validation.",
  "code_prefixes": ["RELATON_"],
  "codes": {
    "RELATON_PARSE_ERROR": {
      "source": "relaton",
      "default_severity": "error",
      "summary": "Relaton could not parse the input document or record.",
      "doc_url": "https://github.com/relaton/relaton"
    }
  },
  "extensions": {
    "relaton.bibitem_id": {
      "type": "string",
      "description": "Identifier of the bibliographic item being processed.",
      "applies_to": ["Diagnostic", "LogEvent"]
    }
  },
  "channels": [
    {
      "name": "relaton.parse",
      "level": "info",
      "source": "relaton",
      "description": "Parsing of bibliographic records."
    }
  ]
}
```

## Namespace ownership lint

On top of metaschema validation, every profile fragment is linted:

| Rule | Violation keyword | Pointer |
|---|---|---|
| Every code starts with `source` uppercased plus `_`, or one of `code_prefixes` | `namespace` | `/codes/<CODE>` |
| Every extension key is `<profile>.<attribute>` (`^[a-z][a-z0-9_]*\.[a-z][a-z0-9_]*$`) | `namespace` | `/extensions/<key>` |
| Every channel's first name segment equals `source` (or `profile`) | `namespace` | `/channels/<index>/name` |
| Every channel's `source` equals the profile's `source` | `const` | `/channels/<index>/source` |

## Extension mechanism

Extension attributes are carried in the `metadata` map of a `Diagnostic`
(and in `attributes` of a `LogEvent`), keyed as `<profile>.<attribute>`:

```json
{
  "metadata": {
    "relaton.bibitem_id": "ISO 12345",
    "metanorma.document_type": "article"
  }
}
```

`extensions` declarations give each attribute a JSON type
(`string`, `integer`, `number`, `boolean`, `object`, `array`), an optional
description, and the objects it `applies_to` (`Diagnostic`, `LogEvent`,
`Channel`).

### Registry validation rules

`validate_with_registry(target, message, profiles)` runs the schema validation,
then the registry checks for a `diagnostic`:

| Rule | Violation keyword | Pointer |
|---|---|---|
| `source` must name a registered profile source (skip code check when it does not) | `unregistered_source` | `/source` |
| `code` must start with an allowed prefix of that source (`code_prefixes` plus implicit `SOURCE_`) | `namespace` | `/code` |
| A namespaced `metadata` key (`<prefix>.<attribute>`) must be declared by some registered profile | `undeclared_extension` | `/metadata/<key>` |
| Its JSON value type must match the declared `type` | `type` | `/metadata/<key>` |

Notes:

- Extension lookup is across the merged registry: a `relaton` diagnostic may
  carry `metanorma.document_type` if the `metanorma` profile is registered.
- Plain (unnamespaced) `metadata` keys are free-form and never rejected.
- An extension declared by a profile may be emitted by any source registered
  in the same registry.

## How a library declares a profile

1. **Copy** `profiles/example.json` to `profiles/<library>.json` in
   `precono-schema`; remove the illustrative entries.
2. **Fill in** `source`, `code_prefixes`, codes (with identical entries in
   `schema/dictionary.json`), `extensions`, and `channels`.
3. **Register** the path in `manifest.json`.
4. **Validate** with `ruby scripts/validate_schema.rb`.

At runtime, the library exposes a **provider API** — a small, read-only
function or constant returning its profile fragment and declared channels.
For example, in Ruby:

```ruby
module Relaton
  def self.precono_profile
    PRECONO_PROFILE
  end

  def self.precono_channels
    precono_profile["channels"]
  end
end
```

A library depends only on `precono` (to construct validated `Diagnostic`,
`Channel` and `LogEvent` value objects). It **never** depends on the host, and
never on another library's profile. Emit-time validation enforces the
essential part of ownership: the constructor rejects a diagnostic whose code
does not match an allowed prefix or whose severity is not in the shared enum.

## How a host aggregates declared channels and providers

The host (metanorma) is the only component that sees many libraries. It
**queries provider APIs** to collect the profile fragments of the providers it
has loaded (or was configured with) and builds a `Registry`:

```ruby
providers = [Relaton.precono_profile, Metanorma.precono_profile, Kaleidl.precono_profile]
registry = Precono::Registry.new(providers)

registry.sources     #=> ["relaton", "metanorma", "kaleidl"]
registry.codes       # merged diagnostic-code dictionary
registry.extensions  # merged extension declarations
registry.channels    # every declared channel
registry.validate("diagnostic", diagnostic.to_h)
```

The aggregate is generated, not hand-maintained:

- the **code dictionary** is the union of the profiles' `codes`, one view of
  `schema/dictionary.json`;
- the **configurable channel list** is the union of the profiles' declared
  channels (`metanorma.compile`, `metanorma.validate`, `relaton.parse`, …);
- the **extension declarations** are the union of the profiles' `extensions`,
  used by registry validation;
- **docs** can be generated from the same merged dictionary (summaries,
  `doc_url`) instead of being written by hand.

**Dependency direction.** relaton never depends on metanorma; metanorma never
depends on the other libraries' internals. Every library depends only on
`precono`; the host depends on `precono` and on the provider APIs:

```
relaton ──▶ precono ◀── metanorma ──▶ relaton (optional: queries provider API)
kaleidl ──▶ precono ◀── metanorma
```

The host enforces registry validation at boundaries where diagnostics from
many libraries meet (compile pipeline, presenters, exports), using the merged
registry. Each library's own specs verify its emitted diagnostics against its
own profile fragment.

## Per-Ractor loggers from frozen config

The merged registry, profile fragments and channel declarations are immutable
data. A host can therefore build the registry **once** (in the main Ractor),
deep-freeze it (`Precono::Registry` is frozen after construction), and pass it
to worker Ractors. Each Ractor materialises its own logger from that frozen
configuration instead of sharing a mutable logger object. See
[06 — Ractor safety](06-ractor-safety.md).
