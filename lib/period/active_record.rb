# frozen_string_literal: true

require "period"
require "active_record"

module Period
  module ActiveRecordIntegration
    class AttributeType < ::ActiveRecord::Type::Value
      attr_reader :period_type, :calendar

      def initialize(period_type: nil, calendar: nil)
        @period_type = period_type
        @calendar = Period.resolve_storage_calendar(calendar)
        @period_class = Period.class_for(period_type) if period_type
        super()
      end

      def type
        period_type ? :"period_#{period_type}" : :period
      end

      def cast(value)
        case value
        when Value
          value if compatible?(value)
        when String
          parser.parse(value, calendar: calendar)
        else
          cast_temporal(value)
        end
      rescue InvalidInput, RangeError
        nil
      end

      def serialize(value)
        cast(value)&.to_s
      end

      def deserialize(value)
        return if blank_input?(value)

        parser.parse!(value, calendar: calendar)
      end

      def blank_input?(value)
        value.nil? || (value.is_a?(String) && value.valid_encoding? && value.blank?)
      end

      def ==(other)
        super && period_type == other.period_type && calendar == other.calendar
      end

      def eql?(other) = self == other

      def hash
        [super, period_type, calendar].hash
      end

      private

      def cast_temporal(value)
        if value.is_a?(DateTime) || value.is_a?(Time)
          @period_class&.from(value, calendar: calendar)
        elsif value.is_a?(Date)
          (@period_class || Day).from(value, calendar: calendar)
        end
      end

      def parser
        @period_class || Period
      end

      def compatible?(value)
        (!@period_class || value.instance_of?(@period_class)) &&
          (!value.is_a?(Week) || value.calendar == calendar)
      end
    end

    class PeriodValidator < ::ActiveModel::EachValidator
      def validate_each(record, attribute, value)
        type = record.class.type_for_attribute(attribute.to_s)
        unless type.is_a?(AttributeType)
          raise ArgumentError, "Period validation requires a period attribute: #{attribute}"
        end

        raw = record.read_attribute_before_type_cast(attribute)
        if value.nil? && !type.blank_input?(raw)
          record.errors.add(attribute, :invalid, **options)
        end
      end
    end

    module Model
      def period(name, type: nil, validate: false, **options)
        attribute_type = type.nil? ? :period : :"period_#{Period.class_for(type)::TYPE}"
        attribute(name, attribute_type, **options)
        validates(name, period: true) if validate
      end
    end

    def self.install
      ::ActiveRecord::Type.register(:period, AttributeType)
      TYPES.each_key do |type|
        ::ActiveRecord::Type.register(:"period_#{type}") do |**options|
          AttributeType.new(period_type: type, **options)
        end
      end
      ::ActiveRecord::Base.extend(Model)
      ::ActiveRecord::Base.const_set(:PeriodValidator, PeriodValidator)
    end
  end
end

Period::ActiveRecordIntegration.install
