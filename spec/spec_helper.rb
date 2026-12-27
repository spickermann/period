# frozen_string_literal: true

require "simplecov"
require "simplecov-lcov"

SimpleCov.start do
  enable_coverage :branch
  if respond_to?(:cover)
    cover "lib/**/*.rb"
  else
    track_files "lib/**/*.rb"
    add_filter ["/spec/", "/bundle/", "/vendor/"]
  end

  if ENV["CI"]
    SimpleCov::Formatter::LcovFormatter.config do |config|
      config.report_with_single_file = true
      config.single_report_path = "coverage/lcov.info"
    end
    formatter SimpleCov::Formatter::LcovFormatter
  end
end

require "period"
require "open3"

module PeriodSpecHelpers
  def expect_ruby_success(source)
    # Source is defined by the specs, not external input. Keep it out of the command arguments.
    output, error, status = Open3.capture3("ruby", "-Ilib", "-", stdin_data: source, chdir: File.expand_path("..", __dir__))
    expect(status.success?).to be(true), "#{output}\n#{error}"
  end
end

RSpec.configure do |config|
  config.include PeriodSpecHelpers
  config.filter_run_excluding rails: true if ENV.fetch("RAILS_VERSION", "").empty?
  config.around do |example|
    example.run
  ensure
    Period.configure do |settings|
      settings.calendar = nil
      settings.storage_calendar = nil
      settings.time_zone = nil
    end
  end
  config.expect_with(:rspec) { |expectations| expectations.syntax = :expect }
  config.mock_with(:rspec) { |mocks| mocks.verify_partial_doubles = true }
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed
end
