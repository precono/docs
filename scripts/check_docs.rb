#!/usr/bin/env ruby
# frozen_string_literal: true

# Checks the Precono docs repository:
#   * every fenced ```json block parses as JSON
#   * every relative markdown link resolves to a file in this repository
# Stdlib only (json). Exit status 0 when valid, 1 otherwise.

ROOT = File.expand_path("..", __dir__)

require "json"

failures = []
files = [File.join(ROOT, "README.md")] + Dir.glob(File.join(ROOT, "docs", "*.md"))

files.sort.each do |path|
  relative = path.delete_prefix("#{ROOT}/")
  text = File.read(path)

  text.scan(/```json\n(.*?)\n```/m).each_with_index do |match, index|
    begin
      JSON.parse(match.first)
    rescue JSON::ParserError => e
      failures << "#{relative}: json block #{index + 1} does not parse: #{e.message}"
    end
  end

  text.scan(/\]\(([^)]+)\)/).each do |(target)|
    next if target.start_with?("http://", "https://", "mailto:", "#")

    target_path = target.split("#").first
    next if target_path.nil? || target_path.empty?

    resolved = File.expand_path(target_path, File.dirname(path))
    failures << "#{relative}: broken relative link #{target}" unless File.exist?(resolved)
  end
end

if failures.empty?
  puts "precono docs: OK (#{files.size} markdown files)"
  exit 0
else
  warn "precono docs: #{failures.size} problem(s)"
  failures.each { |failure| warn "  - #{failure}" }
  exit 1
end
