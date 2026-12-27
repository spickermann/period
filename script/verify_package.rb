# frozen_string_literal: true

require "rubygems/package"
require "tmpdir"
require "open3"
require "rbconfig"
require "digest"

project = File.expand_path("..", __dir__)
existing_artifact = File.expand_path(ARGV.first) if ARGV.first

Dir.mktmpdir("period-package") do |directory|
  artifact = existing_artifact || File.join(directory, "period.gem")
  Dir.chdir(project) do
    specification = Gem::Specification.load("period.gemspec")
    abort "Runtime dependencies must be empty" unless specification.runtime_dependencies.empty?
    abort "Unexpected minimum Ruby" unless specification.required_ruby_version.to_s == ">= 3.4.0"
    required = %w[README.md CHANGELOG.md RELEASING.md MIT-LICENSE
      lib/period.rb lib/period/core_ext.rb lib/period/active_record.rb lib/period/railtie.rb
      lib/period/active_record/integration.rb lib/period/time_zone/named_zone.rb]
    abort "Missing package files" unless (required - specification.files).empty?
    Gem::Package.build(specification, false, false, artifact) unless existing_artifact
    packaged = Gem::Package.new(artifact).spec
    unless packaged.name == specification.name && packaged.version == specification.version &&
        packaged.files == specification.files && packaged.runtime_dependencies.empty? &&
        packaged.required_ruby_version == specification.required_ruby_version &&
        packaged.metadata == specification.metadata
      abort "Package metadata does not match the release source"
    end
  end

  environment = ENV.keys.grep(/\ABUNDLE_/).to_h { |key| [key, nil] }.merge(
    "GEM_HOME" => File.join(directory, "gems"),
    "GEM_PATH" => File.join(directory, "gems"),
    "RUBYOPT" => nil,
    "RUBYLIB" => nil
  )
  output, error, status = Open3.capture3(environment, RbConfig.ruby, "-rrubygems/gem_runner",
    "-e", "Gem::GemRunner.new.run(ARGV)", "--", "install", artifact, "--local", "--no-document", chdir: directory)
  abort "Installation failed:\n#{output}\n#{error}" unless status.success?

  smoke = <<~'RUBY'
    require "period"
    installed = Gem.loaded_specs.fetch("period")
    abort "Loaded from source checkout" unless File.realpath(installed.full_gem_path).start_with?(File.realpath(ENV.fetch("GEM_HOME")) + "/")
    abort "Unexpected runtime dependencies" unless installed.runtime_dependencies.empty?
    abort "Optional dependency loaded" if defined?(Rails) || defined?(ActiveSupport) || defined?(TZInfo)
    abort "Core extension loaded" if Date.method_defined?(:to_period)
    quarter = Period.parse!("2026-q3")
    abort "Quarter failed" unless quarter.frozen? && quarter.months.map(&:to_s) == %w[2026-07 2026-08 2026-09]
    abort "Leap year failed" unless Period::Year.parse!("2024").day_count == 366
    week = Period::Week.parse!("2026-W01", calendar: :us)
    abort "Calendar failed" unless week.start_date == Date.new(2025, 12, 28)
    abort "UTC failed" unless quarter.to_time_range(time_zone: "UTC") == (Time.utc(2026, 7, 1)...Time.utc(2026, 10, 1))
    abort "Fixed offset failed" unless Period::Year.from(Time.utc(2027, 1, 1, 7), time_zone: "-08:00").to_s == "2026"
    abort "TZInfo loaded for fixed offset" if defined?(TZInfo)
    begin
      Period::Day.current(time_zone: "Europe/Berlin")
      abort "Named zone worked without optional TZInfo"
    rescue LoadError => error
      abort error.message unless error.message.include?("optional tzinfo gem")
    end
    abort "UTC failed after optional dependency error" unless quarter.to_time_range(time_zone: "UTC").begin.utc?
    require "period/core_ext"
    abort "Core extension failed" unless "2026-H1".to_period == Period::HalfYear.new(year: 2026, half: 1)
    puts "Installed #{installed.full_name} on Ruby #{RUBY_VERSION}: isolated standalone smoke passed"
  RUBY
  output, error, status = Open3.capture3(environment, RbConfig.ruby, "-e", smoke, chdir: directory)
  abort "Smoke test failed:\n#{output}\n#{error}" unless status.success?
  puts output
  puts "Package SHA256: #{Digest::SHA256.file(artifact).hexdigest}"
end
