# frozen_string_literal: true

RSpec.describe Period, :aggregate_failures do
  describe "construction and parsing" do
    {
      "2026" => [Period::Year, {year: 2026}, :year],
      "2026-H1" => [Period::HalfYear, {year: 2026, half: 1}, :half_year],
      "2026-Q3" => [Period::Quarter, {year: 2026, quarter: 3}, :quarter],
      "2026-12" => [Period::Month, {year: 2026, month: 12}, :month],
      "2026-W52" => [Period::Week, {year: 2026, week: 52}, :week],
      "2026-12-27" => [Period::Day, {year: 2026, month: 12, day: 27}, :day]
    }.each do |label, (klass, components, type)|
      it "constructs, parses and serializes #{label}" do
        value = klass.new(**components)
        expect(value.type).to eq(type)
        expect(components.keys.map { |component| value.public_send(component) }).to eq(components.values)
        expect([described_class.parse(label), described_class.parse!(label), klass.parse(label), klass.parse!(label)]).to all(eq(value))
        expect([value.to_s, value.as_json, value.to_param]).to all(eq(label))
      end
    end

    {
      " 2026-q3  " => "2026-Q3",
      "2026-h2" => "2026-H2",
      "2026-w1" => "2026-W01",
      "2026-2" => "2026-02",
      "0001-1-01" => "0001-01-01"
    }.each do |input, expected|
      it "normalizes #{input.inspect}" do
        expect(described_class.parse!(input).to_s).to eq(expected)
      end
    end

    [nil, 2026, "", "26", "0000", "10000", "2026-H0", "2026-H3", "2026-Q5",
      "2026-00", "2026-13", "2025-W53", "2026-W00", "2026-W54", "2026-02-29",
      "2026-04-31", "2026-01-00", "2026-01-32", "12/31/2026", "2026-Q03",
      "2026-01-01T00:00:00Z", "2026-01-01 junk", "\x002026", "\xFF".b.force_encoding("UTF-8")].each do |input|
      it "rejects #{input.inspect}" do
        expect(described_class.parse(input)).to be_nil
        expect { described_class.parse!(input) }.to raise_error(Period::ParseError)
      end
    end

    it "does not parse labels of another type" do
      expect(Period::Month.parse("2026-Q3")).to be_nil
      expect { Period::Month.parse!("2026-Q3") }.to raise_error(Period::ParseError)
    end

    it "does not swallow configuration errors" do
      expect { described_class.parse("invalid", calendar: :unknown) }.to raise_error(ArgumentError, /calendar/)
      expect { Period::Month.parse("invalid", calendar: false) }.to raise_error(ArgumentError, /calendar/)
    end

    it "requires explicit constructor components and integers" do # standard:disable RSpec/ExampleLength
      expect { Period::Year.new }.to raise_error(ArgumentError)
      expect { Period::Year.new(year: "2026") }.to raise_error(ArgumentError)
      expect { Period::Quarter.new(year: 2026, quarter: 1.0) }.to raise_error(ArgumentError)
      expect { Period::Day.new(year: 2026, month: 1, day: -1) }.to raise_error(ArgumentError)
      expect { Period::Week.new(year: 2025, week: 53) }.to raise_error(ArgumentError)
      expect { Period::Year.new(year: 0) }.to raise_error(RangeError)
      expect { Period::Year.new(year: 10_000) }.to raise_error(RangeError)
    end

    it "uses the proleptic Gregorian calendar" do
      expect(Period::Day.parse("1500-02-29")).to be_nil
      expect(Period::Day.parse!("1600-02-29").next.to_s).to eq("1600-03-01")
      expect(Period::Year.parse!("1582").day_count).to eq(365)
    end
  end

  describe ".from" do
    it "converts a date to each period type" do
      date = Date.new(2026, 8, 15)
      labels = %w[2026 2026-H2 2026-Q3 2026-08 2026-W33 2026-08-15]
      types = %i[year half_year quarter month week day]
      expect(types.map { |type| described_class.from(date, type: type, calendar: :iso).to_s }).to eq(labels)
    end

    it "rejects ambiguous inputs and unsupported types" do
      expect { described_class.from("01/02/2026", type: :day) }.to raise_error(ArgumentError)
      expect { described_class.from("2026-Q3", type: :year) }.to raise_error(ArgumentError)
      expect { described_class.from(Date.new(2026, 12, 27), type: :hour) }.to raise_error(ArgumentError)
      expect { Period::Month.from(nil) }.to raise_error(ArgumentError)
    end

    it "rejects normalized Ruby date/time overflows" do
      %w[2026-02-30 2026-02-30T00:00:00Z 2026-01-01T24:00:00 2026-01-01T12:60:00
        2026-01-01T12:00:60 2026-01-01T12:00:00+25:00].each do |input|
        expect { Period::Day.from(input) }.to raise_error(ArgumentError)
      end
    end
  end

  describe ".current" do
    it "uses the current date in the effective zone" do
      allow(Time).to receive(:now).and_return(Time.utc(2027, 1, 1, 7, 50))
      expect(described_class.current(:year, time_zone: "UTC").to_s).to eq("2027")
      expect(Period::Year.current(time_zone: "-08:00").to_s).to eq("2026")
      expect { described_class.current(:hour) }.to raise_error(ArgumentError)
    end
  end

  it "does not load Rails or modify core classes in standalone use" do # standard:disable RSpec/ExampleLength
    expect_ruby_success(<<~RUBY)
      require "period"
      abort if defined?(Rails) || defined?(ActiveSupport) || defined?(TZInfo)
      abort if [Date, DateTime, Time, String].any? { |klass| klass.method_defined?(:to_period) }
      abort unless Period::Year.current(time_zone: "UTC").is_a?(Period::Year)
      abort unless Period::Year.current(time_zone: "+05:30").is_a?(Period::Year)
      abort if defined?(TZInfo)
    RUBY
  end
end
