#!/usr/bin/env ruby
# frozen_string_literal: true

# Validates tagged JSON examples in sources/*.adoc using the precono CLI.
# Blocks marked `[source,json,precono-mcp-example]` are MCP CallToolResult
# examples whose `result.structuredContent` must be a schema-valid Precono
# Diagnostics payload. Blocks marked `[source,json,precono-example]` are
# validated directly.
#
# Usage: PRECONO_BIN=/path/to/precono ruby scripts/check_examples.rb

require "json"
require "open3"
require "tempfile"

bin = ENV.fetch("PRECONO_BIN", "precono")
sources = Dir["sources/*.adoc"].sort
failures = []
checked = 0

sources.each do |source|
  text = File.read(source)
  pattern = /^\[source,json,(precono-mcp-example|precono-example)\]\n----\n(.*?)\n----\n/m
  text.scan(pattern) do |kind, body|
    checked += 1
    begin
      parsed = JSON.parse(body)
      payload =
        if kind == "precono-mcp-example"
          parsed.fetch("result").fetch("structuredContent")
        else
          parsed
        end
    rescue JSON::ParserError, KeyError => e
      failures << "#{source}: invalid example JSON: #{e.message}"
      next
    end
    Tempfile.create(["precono-example", ".json"]) do |file|
      file.write(JSON.generate(payload))
      file.flush
      out, status = Open3.capture2e(bin, "validate", file.path)
      unless status.success?
        failures << "#{source}: example failed validation: #{out.strip}"
      end
    end
  end
end

if failures.any?
  warn failures.join("\n")
  exit 1
end

puts "checked #{checked} Precono example(s): OK"
