# frozen_string_literal: true

require "tzinfo"

module Period
  module TimeZone
    class NamedZone < Adapter
      def self.from_identifier(value)
        new(TZInfo::Timezone.get(value))
      rescue TZInfo::InvalidTimezoneIdentifier
        raise ArgumentError, "Unknown time zone: #{value.inspect}"
      end

      def initialize(tzinfo)
        @tzinfo = tzinfo
        freeze
      end

      def localize(time)
        @tzinfo.to_local(time.getutc)
      end

      def at_local(wall_time, strict: false)
        periods = @tzinfo.periods_for_local(wall_time)
        unless periods.empty?
          # A repeated wall clock time denotes the earlier instant.
          offset = periods.map(&:observed_utc_offset).max
          return localize(wall_time - offset)
        end

        raise InvalidInput, "Nonexistent local timestamp: #{wall_time}" if strict

        # A forward transition may skip midnight or an entire civil date.
        # Locate the transition whose local gap contains the requested boundary.
        transition = @tzinfo.transitions_up_to(wall_time + 172_800, wall_time - 172_800).find do |candidate|
          before = candidate.at.to_time + candidate.previous_offset.observed_utc_offset
          after = candidate.at.to_time + candidate.offset.observed_utc_offset
          before <= wall_time && wall_time < after
        end
        raise ArgumentError, "Unable to resolve local time #{wall_time}" unless transition

        localize(transition.at.to_time)
      end
    end
  end
end
