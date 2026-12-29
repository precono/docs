# 06 — Ractor safety

Precono's core Ruby runtime (`precono-ruby`) is designed for the Ruby Ractor
stack: models are immutable, shareable value objects, and no mutable global
state sits between Ractors.

## Frozen, shareable value objects

- Models are `Data`-based value objects: `Precono::Diagnostic`,
  `Precono::Location`, `Precono::Span`, `Precono::RelatedDiagnostic`,
  `Precono::Channel`, `Precono::LogEvent`, `Precono::Diagnostics`.
  `Data` instances are frozen at construction.
- Constructors **deep-freeze** every nested value — strings are frozen,
  arrays and hashes are rebuilt and frozen recursively
  (`Precono::DeepFreeze`). A parsed `Diagnostic` is therefore
  `Ractor.shareable?` even when it carries `location`, `related`, `notes`,
  `metadata` and `unmapped`.
- `Ractor.shareable?` holds for enum vocabularies (`Precono::SEVERITIES`,
  `Precono::LEVELS`, `Precono::STATUSES`) and for `Precono::Registry`
  instances (frozen after construction, profiles deep-frozen).
- `Violation` value objects returned by validation are frozen as well.

## Stateless validation and immutable schema data

- Schema documents (`precono-schema/schema/*.json`), enums and the profile
  metaschema are loaded once at require time into deeply frozen constants
  (`Precono::Schema::DIAGNOSTIC`, `…::LOCATION`, `…::ENUMS_DOC`, …). There is
  no mutable cache, no memoized class variable, no global registry.
- Validation is stateless: `Precono.validate` / `Precono::Validator.new`
  build nothing shared; they read the frozen constants and return fresh
  frozen violations. Calling validation and parsing inside a Ractor works.
- Enum constants are frozen arrays from the schema; there is one source of
  truth, not per-Ractor copies.

## Per-Ractor loggers

A logger is stateful (buffers, IO, level thresholds) and must not cross
Ractors. Precono separates **configuration** from **logger state**:

1. The host builds the frozen, shareable configuration once — the
   `Precono::Registry` (merged channels, code dictionary, extension
   declarations) and the host's frozen log configuration (selected channel
   names, thresholds, correlation ids).
2. Each Ractor receives the frozen configuration (Ractor arguments or
   shareable constants) and **materialises its own logger** from it: a
   per-Ractor emitter that filters declared channels by level and constructs
   `Precono::LogEvent` / `Precono::Diagnostic` values.
3. Emitted messages are shareable value objects and can be moved out of the
   Ractor (`Ractor#value` in Ruby 4.0, `#take` in earlier versions) or
   serialized to JSON there.

This is why `Precono::Channel` and `Precono::Registry` are plain frozen data:
config must be shareable, while mutable sinks stay per-Ractor.

## Conformance

`precono-ruby/spec/ractor_spec.rb` asserts:

- parsed diagnostics are frozen and `Ractor.shareable?`, including nested
  location, span, notes and metadata;
- channels, log events and diagnostics collections are shareable;
- enum vocabularies are shareable;
- a diagnostic can be moved to another Ractor and serialized there;
- validation and parsing run inside a Ractor.

## Notes

- `Data.define` requires Ruby ≥ 3.2; the gem declares `required_ruby_version
  >= 3.2.0`.
- The gem is stdlib-only (`json`); no runtime dependencies keep the Ractor
  surface small.
- Ractor APIs remain experimental in Ruby 4.0 (the runtime prints an
  experimental warning when a Ractor is spawned).
