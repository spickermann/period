# frozen_string_literal: true

module Period
  class Week < Value
    TYPE = :week
    LABEL = /\A([0-9]{4})-W([0-9]{1,2})\z/i
    COMPONENTS = %i[year week].freeze
    FORMAT = "%04d-W%02d"
    MONTHS = nil

    attr_reader :week, :calendar

    def initialize(year:, week:, calendar: nil)
      @calendar = Period.resolve_calendar(calendar)
      validate_year(year)
      validate_component(week, 1..@calendar.weeks_in_year(year), :week)
      @year = year
      @week = week
      start = @calendar.first_week_start(year) + (week - 1) * 7
      set_boundaries(start, start + 6)
    end

    protected

    def calendar_rules
      calendar
    end
  end
end
