# frozen_string_literal: true

module Period
  class Year < Value
    TYPE = :year
    LABEL = /\A([0-9]{4})\z/
    COMPONENTS = [:year].freeze
    FORMAT = "%04d"
    MONTHS = 12

    def initialize(year:)
      validate_year(year)
      @year = year
      month_boundaries(1)
    end
  end
end
