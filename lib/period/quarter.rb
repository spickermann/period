# frozen_string_literal: true

module Period
  class Quarter < Value
    TYPE = :quarter
    LABEL = /\A([0-9]{4})-Q([0-9])\z/i
    COMPONENTS = %i[year quarter].freeze
    FORMAT = "%04d-Q%d"
    MONTHS = 3

    attr_reader :quarter

    def initialize(year:, quarter:)
      validate_year(year)
      validate_component(quarter, 1..4, :quarter)
      @year = year
      @quarter = quarter
      month_boundaries((quarter - 1) * MONTHS + 1)
    end
  end
end
