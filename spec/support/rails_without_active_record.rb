# frozen_string_literal: true

require "rails"
require "period"

class PeriodSmokeApplication < Rails::Application
  config.eager_load = false
  config.secret_key_base = "period-smoke-test"
  config.logger = Logger.new(IO::NULL)
end

PeriodSmokeApplication.initialize!
abort if defined?(ActiveRecord)
abort unless Period::Year.parse!("2026").to_s == "2026"
