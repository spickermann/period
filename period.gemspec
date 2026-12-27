# frozen_string_literal: true

require_relative "lib/period/version"

Gem::Specification.new do |spec|
  spec.authors = ["Martin Spickermann"]
  spec.email = ["spickermann@gmail.com"]
  spec.homepage = "https://github.com/spickermann/period"
  spec.license = "MIT"

  spec.name = "period"
  spec.version = Period::VERSION::STRING
  spec.summary = "Immutable, typed calendar periods"
  spec.description = <<-DESCRIPTION
    Models calendar years, half-years, quarters, months, weeks and days
    with calendar-aware navigation, conversions and optional Rails persistence.
  DESCRIPTION

  spec.files = Dir.glob(
    ["CHANGELOG.md", "MIT-LICENSE", "README.md", "RELEASING.md", "lib/**/*.rb"], base: __dir__
  ).sort
  spec.require_paths = ["lib"]
  spec.required_ruby_version = ">= 3.4.0"

  spec.metadata["rubygems_mfa_required"] = "true"
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/master/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["allowed_push_host"] = "https://rubygems.org"
end
