# frozen_string_literal: true

module Period
  class Configuration
    attr_reader :calendar, :storage_calendar, :time_zone

    def calendar=(value)
      @calendar = value.nil? ? nil : Calendar.resolve(value)
    end

    def storage_calendar=(value)
      @storage_calendar = value.nil? ? nil : Calendar.resolve(value)
    end

    def time_zone=(value)
      @time_zone = value.nil? ? nil : TimeZone.resolve(value)
    end
  end

  @configuration = Configuration.new.freeze

  class << self
    def configure
      config = @configuration.dup
      yield config
      @configuration = config.freeze
    end

    def with_context(calendar: nil, time_zone: nil)
      previous = Thread.current[:period_context]
      context = (previous || {}).dup
      context[:calendar] = Calendar.resolve(calendar) unless calendar.nil?
      context[:time_zone] = TimeZone.resolve(time_zone) unless time_zone.nil?
      Thread.current[:period_context] = context.freeze
      yield
    ensure
      Thread.current[:period_context] = previous
    end

    def resolve_calendar(explicit = nil)
      value = [explicit, context[:calendar], @configuration.calendar].find { |option| !option.nil? }
      Calendar.resolve(value.nil? ? framework_calendar : value)
    end

    def resolve_storage_calendar(explicit = nil)
      value = [explicit, @configuration.storage_calendar, @configuration.calendar].find { |option| !option.nil? }
      Calendar.resolve(value.nil? ? framework_calendar(storage: true) : value)
    end

    # nil means there is no configured zone: instants retain their own dates.
    def resolve_time_zone(explicit = nil)
      zone = [explicit, context[:time_zone], @configuration.time_zone].find { |value| !value.nil? }
      zone = Time.zone if zone.nil? && Time.respond_to?(:zone)
      TimeZone.resolve(zone) unless zone.nil?
    end

    private

    def context
      Thread.current[:period_context] || {}
    end

    def framework_calendar(storage: false)
      weekday = if storage && defined?(Rails) && Rails.respond_to?(:application) && Rails.application
        Rails.application.config.beginning_of_week
      elsif storage && Date.respond_to?(:beginning_of_week_default)
        Date.beginning_of_week_default
      elsif Date.respond_to?(:beginning_of_week)
        Date.beginning_of_week
      end

      weekday ? Calendar.new(week_starts_on: weekday, minimum_days_in_first_week: 4) : :iso
    end
  end
end
