# frozen_string_literal: true

module Period
  class Value
    include Comparable

    attr_reader :year, :start_date, :end_date

    class << self
      def parse(label, calendar: nil)
        rules = Period.resolve_calendar(calendar)
        return unless valid_label?(label)

        match = self::LABEL.match(label.strip)
        return unless match

        components = self::COMPONENTS.zip(match.captures.map(&:to_i)).to_h
        components[:calendar] = rules if self == Week
        begin
          new(**components)
        rescue InvalidInput, RangeError
          nil
        end
      end

      def parse!(label, **options)
        parse(label, **options) || raise(ParseError, "Invalid #{self::TYPE} label: #{label.inspect}")
      end

      def from(value, calendar: nil, time_zone: nil)
        rules = Period.resolve_calendar(calendar)
        date = TimeZone.date_for(value, Period.resolve_time_zone(time_zone))
        from_date(date, rules)
      end

      def current(calendar: nil, time_zone: nil)
        zone = Period.resolve_time_zone(time_zone) || TimeZone.resolve("UTC")
        from(Time.now, calendar: calendar, time_zone: zone)
      end

      private

      def valid_label?(label)
        label.is_a?(String) && label.valid_encoding? && label.encoding.ascii_compatible? && !label.include?("\0")
      end

      def from_date(date, rules)
        case self::TYPE
        when :week
          year, week = rules.week_for(date)
          new(year: year, week: week, calendar: rules)
        when :day
          new(year: date.year, month: date.month, day: date.day)
        when :month
          new(year: date.year, month: date.month)
        when :quarter
          new(year: date.year, quarter: (date.month - 1) / 3 + 1)
        when :half_year
          new(year: date.year, half: (date.month - 1) / 6 + 1)
        when :year
          new(year: date.year)
        else
          raise ArgumentError, "Unsupported period type: #{self::TYPE.inspect}"
        end
      end
    end

    def initialize_copy(other)
      super
      freeze
    end

    def type
      self.class::TYPE
    end

    def to_s
      format(self.class::FORMAT, *self.class::COMPONENTS.map { |component| public_send(component) })
    end

    def as_json(*)
      to_s
    end

    def to_param = to_s

    def ==(other)
      compatible?(other) && start_date == other.start_date
    end

    def eql?(other) = self == other

    def hash
      [self.class, start_date, calendar_rules].hash
    end

    def <=>(other)
      start_date <=> other.start_date if compatible?(other)
    end

    def next
      self + 1
    end

    def previous
      self - 1
    end

    def prev = previous

    def +(other)
      validate_count(other)
      date = if self.class::MONTHS
        start_date >> (other * self.class::MONTHS)
      else
        start_date + other * day_count
      end
      self.class.from(date, calendar: calendar_rules)
    end

    def -(other)
      validate_count(other)
      self + -other
    end

    def day_count
      (end_date - start_date).to_i + 1
    end

    def to_date_range
      start_date..end_date
    end

    def to_range = to_date_range

    def to_time_range(time_zone: nil)
      zone = Period.resolve_time_zone(time_zone) || TimeZone.resolve("UTC")
      zone.at_local(midnight(start_date))...zone.at_local(midnight(end_date + 1))
    end

    def cover?(value, time_zone: nil)
      if value.is_a?(Value)
        start_date <= value.start_date && end_date >= value.end_date
      else
        date = TimeZone.date_for(value, Period.resolve_time_zone(time_zone))
        to_date_range.cover?(date)
      end
    end

    def overlap?(other)
      raise ArgumentError, "Expected a period" unless other.is_a?(Value)

      start_date <= other.end_date && other.start_date <= end_date
    end

    def to_period(type, calendar: nil)
      target = Period.from(start_date, type: type, calendar: calendar.nil? ? calendar_rules : calendar)
      return target if target.cover?(self)

      raise ArgumentError, "No single #{type} covers #{self}"
    end

    def periods(type, coverage: :overlapping, calendar: nil)
      unless %i[overlapping contained].include?(coverage)
        raise ArgumentError, "Unsupported coverage: #{coverage.inspect}"
      end

      target = Period.from(start_date, type: type, calendar: calendar.nil? ? calendar_rules : calendar)
      results = []
      loop do
        results << target if coverage == :overlapping || cover?(target)
        break if target.end_date >= end_date

        target = target.next
      end
      results
    end

    def years(**options) = periods(:year, **options)
    def half_years(**options) = periods(:half_year, **options)
    def quarters(**options) = periods(:quarter, **options)
    def months(**options) = periods(:month, **options)
    def weeks(**options) = periods(:week, **options)
    def days(**options) = periods(:day, **options)

    protected

    def calendar_rules
      nil
    end

    private

    def compatible?(other)
      other.instance_of?(self.class) && calendar_rules == other.calendar_rules
    end

    def validate_component(value, range, name)
      unless value.is_a?(Integer) && range.cover?(value)
        raise InvalidInput, "Invalid #{name}: #{value.inspect}"
      end
    end

    def validate_year(year)
      raise InvalidInput, "Expected an integer year" unless year.is_a?(Integer)
      raise RangeError, "Year outside 0001–9999: #{year}" unless (1..9999).cover?(year)
    end

    def set_boundaries(start_date, end_date)
      @start_date = start_date.freeze
      @end_date = end_date.freeze
      freeze
    end

    def month_boundaries(month)
      start = Date.new(year, month, 1, Date::GREGORIAN)
      set_boundaries(start, (start >> self.class::MONTHS) - 1)
    end

    def validate_count(count)
      raise ArgumentError, "Expected an integer period count" unless count.is_a?(Integer)
    end

    def midnight(date)
      Time.utc(date.year, date.month, date.day)
    end
  end
  private_constant :Value
end
