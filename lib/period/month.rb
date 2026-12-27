# frozen_string_literal: true

module Period
  class Month < Value
    TYPE = :month
    LABEL = /\A([0-9]{4})-([0-9]{1,2})\z/
    COMPONENTS = %i[year month].freeze
    FORMAT = "%04d-%02d"
    MONTHS = 1

    attr_reader :month

    def initialize(year:, month:)
      validate_year(year)
      validate_component(month, 1..12, :month)
      @year = year
      @month = month
      month_boundaries(month)
    end
  end
end
