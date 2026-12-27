# frozen_string_literal: true

require "date"
require "period/version"
require "period/calendar"
require "period/time_zone"
require "period/configuration"
require "period/value"
require "period/year"
require "period/half_year"
require "period/quarter"
require "period/month"
require "period/week"
require "period/day"

module Period
  class ParseError < ArgumentError; end

  TYPES = {
    year: Year, half_year: HalfYear, quarter: Quarter,
    month: Month, week: Week, day: Day
  }.freeze

  class << self
    def parse(label, calendar: nil)
      # Resolve configuration separately from input validation.
      rules = resolve_calendar(calendar)
      TYPES.each_value do |klass|
        result = klass.parse(label, calendar: rules)
        return result if result
      end
      nil
    end

    def parse!(label, **options)
      parse(label, **options) || raise(ParseError, "Invalid period label: #{label.inspect}")
    end

    def from(value, type:, **options)
      class_for(type).from(value, **options)
    end

    def current(type, **options)
      class_for(type).current(**options)
    end

    def class_for(type)
      TYPES.fetch(type) { raise ArgumentError, "Unsupported period type: #{type.inspect}" }
    end
  end
end

require "period/railtie" if defined?(Rails::Railtie)
