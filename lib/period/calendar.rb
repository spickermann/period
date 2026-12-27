# frozen_string_literal: true

module Period
  class Calendar
    WEEKDAYS = %i[sunday monday tuesday wednesday thursday friday saturday].freeze

    attr_reader :week_starts_on, :minimum_days_in_first_week

    def initialize(week_starts_on:, minimum_days_in_first_week:)
      unless WEEKDAYS.include?(week_starts_on) &&
          minimum_days_in_first_week.is_a?(Integer) && (1..7).cover?(minimum_days_in_first_week)
        raise ArgumentError, "Expected a weekday symbol and 1–7 minimum days in week one"
      end

      @week_starts_on = week_starts_on
      @minimum_days_in_first_week = minimum_days_in_first_week
      freeze
    end

    def initialize_copy(other)
      super
      freeze
    end

    def ==(other)
      other.instance_of?(self.class) &&
        week_starts_on == other.week_starts_on &&
        minimum_days_in_first_week == other.minimum_days_in_first_week
    end

    def eql?(other) = self == other

    def hash
      [self.class, week_starts_on, minimum_days_in_first_week].hash
    end

    def first_week_start(year)
      # Week one contains the minimum-days-th day of January.
      start_of_week(Date.new(year, 1, minimum_days_in_first_week, Date::GREGORIAN))
    end

    def weeks_in_year(year)
      (first_week_start(year + 1) - first_week_start(year)).to_i / 7
    end

    def week_for(date)
      year = date.year
      if date < first_week_start(year)
        year -= 1
      elsif date >= first_week_start(year + 1)
        year += 1
      end
      [year, (date - first_week_start(year)).to_i / 7 + 1]
    end

    ISO = new(week_starts_on: :monday, minimum_days_in_first_week: 4)
    US = new(week_starts_on: :sunday, minimum_days_in_first_week: 1)

    def self.resolve(calendar)
      case calendar
      when :iso then ISO
      when :us then US
      when Calendar then calendar
      else raise ArgumentError, "Unknown calendar: #{calendar.inspect}"
      end
    end

    private

    def start_of_week(date)
      date - (date.wday - WEEKDAYS.index(week_starts_on)) % 7
    end
  end
end
