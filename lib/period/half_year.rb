# frozen_string_literal: true

module Period
  class HalfYear < Value
    TYPE = :half_year
    LABEL = /\A([0-9]{4})-H([0-9])\z/i
    COMPONENTS = %i[year half].freeze
    FORMAT = "%04d-H%d"
    MONTHS = 6

    attr_reader :half

    def initialize(year:, half:)
      validate_year(year)
      validate_component(half, 1..2, :half)
      @year = year
      @half = half
      month_boundaries((half - 1) * MONTHS + 1)
    end
  end
end
