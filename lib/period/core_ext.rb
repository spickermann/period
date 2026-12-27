# frozen_string_literal: true

require "period"

module Period
  module DateTimeExtensions
    def to_period(type, **options)
      Period.from(self, type: type, **options)
    end
  end

  module StringExtensions
    def to_period(type = nil, calendar: nil, time_zone: nil)
      return Period.parse(self, calendar: calendar) if type.nil?

      klass = Period.class_for(type)
      parsed = Period.parse(self, calendar: calendar)
      return parsed if parsed.is_a?(klass)
      if parsed && !parsed.is_a?(Day)
        raise ArgumentError, "Period label does not match #{type}"
      end

      Period.from(self, type: type, calendar: calendar, time_zone: time_zone)
    end
  end
end

Date.include(Period::DateTimeExtensions)
Time.include(Period::DateTimeExtensions)
String.include(Period::StringExtensions)
