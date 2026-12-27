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
      previous = Fiber[:period_context]
      options = context.dup
      options[:calendar] = Calendar.resolve(calendar) unless calendar.nil?
      options[:time_zone] = TimeZone.resolve(time_zone) unless time_zone.nil?
      Fiber[:period_context] = [Fiber.current, options.freeze].freeze
      yield
    ensure
      Fiber[:period_context] = previous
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
      # Fiber storage is inherited by new fibers and threads; period contexts are not.
      owner, options = Fiber[:period_context]
      owner.equal?(Fiber.current) ? options : {}
    end

    def framework_calendar(storage: false)
      weekday = storage ? storage_weekday : framework_weekday
      weekday ? Calendar.new(week_starts_on: weekday, minimum_days_in_first_week: 4) : :iso
    end

    def storage_weekday
      if defined?(Rails) && Rails.respond_to?(:application) && Rails.application
        Rails.application.config.beginning_of_week
      elsif Date.respond_to?(:beginning_of_week_default)
        Date.beginning_of_week_default
      else
        framework_weekday
      end
    end

    def framework_weekday
      Date.beginning_of_week if Date.respond_to?(:beginning_of_week)
    end
  end
end
