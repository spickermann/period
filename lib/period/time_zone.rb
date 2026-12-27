# frozen_string_literal: true

module Period
  # Distinguish invalid user data from calendar/time-zone configuration errors.
  class InvalidInput < ArgumentError; end
  private_constant :InvalidInput

  module TimeZone
    DATE = /\A([0-9]{4})-([0-9]{1,2})-([0-9]{1,2})\z/
    TIMESTAMP = /\A([0-9]{4})-([0-9]{1,2})-([0-9]{1,2})[T ]([0-9]{2}):([0-9]{2})(?::([0-9]{2})(\.[0-9]+)?)?(Z|[+-][0-9]{2}:?[0-9]{2})?\z/
    OFFSET = /\A[+-](?:[01][0-9]|2[0-3]):?[0-5][0-9]\z/

    class Adapter; end

    autoload :NamedZone, "period/time_zone/named_zone"

    class << self
      def resolve(value)
        case value
        when Adapter then value
        when "UTC", "Z" then FixedOffset.new("UTC")
        when String
          OFFSET.match?(value) ? FixedOffset.new(value) : resolve_named_zone(value)
        else resolve_named_zone(value)
        end
      end

      def active_support_zone(value)
        return unless defined?(ActiveSupport::TimeZone)

        return value if value.is_a?(ActiveSupport::TimeZone)

        ActiveSupport::TimeZone[value] if value.is_a?(String)
      end

      def resolve_named_zone(value)
        zone = active_support_zone(value)
        return NamedZone.new(zone.tzinfo) if zone
        raise ArgumentError, "Invalid time zone: #{value.inspect}" unless value.is_a?(String)

        NamedZone.from_identifier(value)
      rescue LoadError => error
        raise unless error.path == "tzinfo"

        raise LoadError, "Named time zones require the optional tzinfo gem; add gem \"tzinfo\" to your Gemfile"
      end

      def date_for(value, zone)
        if value.is_a?(DateTime) || value.is_a?(Time)
          instant_date(value, zone)
        elsif value.is_a?(Date)
          civil_date(value.year, value.month, value.day)
        elsif value.is_a?(String)
          parse_date(value, zone)
        else
          raise InvalidInput, "Expected a date, time or unambiguous date/time string"
        end
      end

      def civil_date(year, month, day)
        unless (1..12).cover?(month) && (1..31).cover?(day) && Date.valid_date?(year, month, day, Date::GREGORIAN)
          raise InvalidInput, "Invalid date: #{year}-#{month}-#{day}"
        end
        Date.new(year, month, day, Date::GREGORIAN)
      end

      def instant_date(time, zone)
        local = zone ? zone.localize(time.to_time) : time
        civil_date(local.year, local.month, local.day)
      end

      def parse_date(value, zone)
        unless value.valid_encoding? && value.encoding.ascii_compatible?
          raise InvalidInput, "Invalid date/time string encoding"
        end
        raise InvalidInput, "Invalid date/time string" if value.include?("\0")

        value = value.strip
        if (match = DATE.match(value))
          return civil_date(*match.captures.map(&:to_i))
        end

        parse_timestamp(value, zone)
      end

      def parse_timestamp(value, zone)
        match = TIMESTAMP.match(value)
        raise InvalidInput, "Invalid date/time: #{value.inspect}" unless match

        year, month, day, hour, minute, second = match.captures.first(6).map(&:to_i)
        civil_date(year, month, day)
        offset = match[8]
        validate_timestamp(hour, minute, second, offset, value)

        seconds = second + (match[7] ? Rational(match[7]) : 0)
        wall_time = Time.utc(year, month, day, hour, minute, seconds)
        if offset
          instant_date(Time.new(year, month, day, hour, minute, seconds, offset), zone)
        else
          target = zone || FixedOffset.new("UTC")
          instant_date(target.at_local(wall_time, strict: true), target)
        end
      end

      def validate_timestamp(hour, minute, second, offset, value)
        valid_offset = offset.nil? || offset == "Z" || OFFSET.match?(offset)
        unless hour < 24 && minute < 60 && second < 60 && valid_offset
          raise InvalidInput, "Invalid timestamp: #{value.inspect}"
        end
      end
    end

    class FixedOffset < Adapter
      def initialize(offset)
        @offset = offset.dup.freeze
        freeze
      end

      def localize(time)
        (@offset == "UTC") ? time.getutc : time.getlocal(@offset)
      end

      def at_local(wall_time, **)
        localize(Time.new(wall_time.year, wall_time.month, wall_time.day,
          wall_time.hour, wall_time.min, wall_time.sec + wall_time.subsec, @offset))
      end
    end
  end
  private_constant :TimeZone
end
