# frozen_string_literal: true

module Period
  class Day < Value
    TYPE = :day
    LABEL = /\A([0-9]{4})-([0-9]{1,2})-([0-9]{2})\z/
    COMPONENTS = %i[year month day].freeze
    FORMAT = "%04d-%02d-%02d"
    MONTHS = nil

    attr_reader :month, :day

    def initialize(year:, month:, day:)
      validate_year(year)
      validate_component(month, 1..12, :month)
      validate_component(day, 1..31, :day)
      @year = year
      @month = month
      @day = day
      date = TimeZone.civil_date(year, month, day)
      set_boundaries(date, date)
    end
  end
end
