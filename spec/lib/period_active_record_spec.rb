# frozen_string_literal: true

return if ENV.fetch("RAILS_VERSION", "").empty?

require "active_record"
require "active_support/core_ext/time"
require "active_support/core_ext/date"
require "period/active_record"

ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
ActiveRecord::Schema.verbose = false
ActiveRecord::Schema.define do
  create_table :reports do |t|
    t.string :generic
    t.string :billing_month
    t.string :reporting_week
    t.string :default_month
    t.string :unvalidated
    t.string :stable_week
    t.string :year
    t.string :half_year
    t.string :quarter
    t.string :day
  end
end

class PeriodSpecReport < ActiveRecord::Base
  self.table_name = "reports"

  attribute :generic, :period
  attribute :billing_month, :period_month
  attribute :reporting_week, :period_week, calendar: :us
  validates :billing_month, :reporting_week, :generic, period: true

  period :default_month, type: :month, validate: true, default: -> { Period::Month.parse!("2026-12") }
  period :unvalidated, type: :month
  period :stable_week, type: :week
  period :year, type: :year
  period :half_year, type: :half_year
  period :quarter, type: :quarter
  period :day, type: :day
end

RSpec.describe Period, :aggregate_failures, :rails do
  before do
    PeriodSpecReport.delete_all
  end

  it "registers all attribute types and round-trips canonical labels through SQLite" do # standard:disable RSpec/ExampleLength
    labels = {
      generic: "2026-q3", billing_month: "2026-2", reporting_week: "2026-w1",
      year: "2026", half_year: "2026-h2", quarter: "2026-q4", day: "2024-02-29"
    }
    record = PeriodSpecReport.create!(**labels).reload
    expect(record.generic).to eq(Period::Quarter.parse!("2026-Q3"))
    expect(record.billing_month).to eq(Period::Month.parse!("2026-02"))
    expect(record.reporting_week).to eq(Period::Week.parse!("2026-W01", calendar: :us))
    expect(record.year).to eq(Period::Year.parse!("2026"))
    expect(record.half_year).to eq(Period::HalfYear.parse!("2026-H2"))
    expect(record.quarter).to eq(Period::Quarter.parse!("2026-Q4"))
    expect(record.day).to eq(Period::Day.parse!("2024-02-29"))
    expect(record.default_month.to_s).to eq("2026-12")
    expect(record.read_attribute_before_type_cast(:billing_month)).to eq("2026-02")
    expect(record.read_attribute_before_type_cast(:reporting_week)).to eq("2026-W01")
    expect(record.read_attribute_before_type_cast(:generic)).to eq("2026-Q3")
  end

  it "casts date and time objects without guessing a generic time granularity" do # standard:disable RSpec/ExampleLength
    record = PeriodSpecReport.new(generic: Date.new(2026, 12, 31), billing_month: Time.utc(2027, 1, 1, 7, 50))
    described_class.with_context(time_zone: "-08:00") do
      expect(record.generic).to eq(Period::Day.parse!("2026-12-31"))
      expect(record.billing_month).to eq(Period::Month.parse!("2026-12"))
    end
    record.generic = Time.utc(2026, 1, 1)
    expect(record.generic).to be_nil
    expect(record).not_to be_valid
  end

  it "supports equality and IN queries for labels and objects" do
    november = PeriodSpecReport.create!(billing_month: "2026-11")
    december = PeriodSpecReport.create!(billing_month: "2026-12")
    PeriodSpecReport.create!(billing_month: "2027-01")
    expect(PeriodSpecReport.where(billing_month: Period::Month.parse!("2026-12"))).to contain_exactly(december)
    expect(PeriodSpecReport.where(billing_month: ["2026-11", Period::Month.parse!("2026-12")])).to contain_exactly(november, december)
  end

  it "tracks changes by value equality" do # standard:disable RSpec/ExampleLength
    record = PeriodSpecReport.create!(billing_month: "2026-1").reload
    record.billing_month = Period::Month.parse!("2026-01")
    expect(record).not_to be_changed
    record.billing_month = "2026-2"
    expect(record.billing_month_change.map(&:to_s)).to eq(%w[2026-01 2026-02])
    record.save!
    expect(record.reload.billing_month.to_s).to eq("2026-02")
    expect(record).not_to be_changed
  end

  it "preserves and validates malformed raw inputs" do # standard:disable RSpec/ExampleLength
    [123, false, "2026-13", "2026-Q3", Period::Quarter.parse!("2026-Q3"), "2026-12-01"].each do |raw|
      record = PeriodSpecReport.new(billing_month: raw)
      expect(record.billing_month).to be_nil
      expect(record.billing_month_before_type_cast).to eq(raw)
      expect(record).not_to be_valid
      expect(record.errors[:billing_month]).not_to be_empty
    end
  end

  it "accepts blanks and uses the ordinary presence validator for required fields" do # standard:disable RSpec/ExampleLength
    [nil, "", " \t"].each do |raw|
      record = PeriodSpecReport.new(billing_month: raw)
      expect(record.billing_month).to be_nil
      expect(record).to be_valid
      expect(record.save!).to be(true)
      expect(record.reload.billing_month).to be_nil
    end
    required = Class.new(PeriodSpecReport) { validates :billing_month, presence: true }
    expect(required.new).not_to be_valid
  end

  it "uses identical casting and validation for the macro and direct attributes" do # standard:disable RSpec/ExampleLength
    record = PeriodSpecReport.new(default_month: "invalid", billing_month: "invalid", unvalidated: "invalid")
    expect(record).not_to be_valid
    expect(record.errors.attribute_names).to contain_exactly(:default_month, :billing_month)
    expect(record.unvalidated).to be_nil
    expect(PeriodSpecReport.type_for_attribute("default_month")).to eq(PeriodSpecReport.type_for_attribute("billing_month"))
    expect(PeriodSpecReport.create!(unvalidated: "invalid").reload.unvalidated).to be_nil
  end

  it "raises on malformed existing database values" do
    id = PeriodSpecReport.create!.id
    ActiveRecord::Base.connection.execute("UPDATE reports SET billing_month = '2026-99' WHERE id = #{id}")
    expect { PeriodSpecReport.find(id).billing_month }.to raise_error(Period::ParseError)
    ActiveRecord::Base.connection.execute("UPDATE reports SET billing_month = '' WHERE id = #{id}")
    expect(PeriodSpecReport.find(id).billing_month).to be_nil
  end

  it "rejects week values with incompatible storage rules without relabeling" do # standard:disable RSpec/ExampleLength
    iso = Period::Week.parse!("2026-W01", calendar: :iso)
    record = PeriodSpecReport.new(reporting_week: iso)
    expect(record.reporting_week).to be_nil
    expect(record).not_to be_valid
    expect(record.reporting_week_before_type_cast).to eq(iso)
    expect(record.errors[:reporting_week]).not_to be_empty
  end

  it "does not allow request contexts to change week storage or query semantics" do # standard:disable RSpec/ExampleLength
    model = Class.new(PeriodSpecReport) do
      period :stable_week, type: :week
      period :generic, validate: true
    end
    described_class.configure { |config| config.storage_calendar = :iso }
    described_class.with_context(calendar: :us) do
      record = model.create!(stable_week: "2026-W01", generic: "2026-W01")
      expect(record.reload.stable_week.calendar.week_starts_on).to eq(:monday)
      expect(record.generic.calendar.week_starts_on).to eq(:monday)
      expect(model.where(stable_week: "2026-W01")).to contain_exactly(record)
    end
  end

  it "uses Active Support zone names and Time.zone for instants" do # standard:disable RSpec/ExampleLength
    instant = Time.utc(2027, 1, 1, 7, 50)
    Time.use_zone("Pacific Time (US & Canada)") do
      expect(Period::Year.from(instant).to_s).to eq("2026")
      expect(Period::Year.from(instant.in_time_zone).to_s).to eq("2026")
      expect(PeriodSpecReport.new(billing_month: instant.in_time_zone).billing_month.to_s).to eq("2026-12")
    end
    range = Period::Day.parse!("2011-12-30").to_time_range(time_zone: ActiveSupport::TimeZone["Pacific/Apia"])
    expect(range.begin).to eq(range.end)
    gap = Period::Day.parse!("2018-11-04").to_time_range(time_zone: ActiveSupport::TimeZone["America/Sao_Paulo"])
    repeated = Period::Day.parse!("2020-11-01").to_time_range(time_zone: ActiveSupport::TimeZone["America/Havana"])
    expect(gap.begin.hour).to eq(1)
    expect(repeated.begin.getutc).to eq(Time.utc(2020, 11, 1, 4))
  end

  it "uses Rails calendar defaults without inheriting request week starts for storage" do # standard:disable RSpec/ExampleLength
    old_default = Date.beginning_of_week_default
    old_week_start = Date.beginning_of_week
    Date.beginning_of_week_default = :sunday
    Date.beginning_of_week = :saturday
    expect(Period::Week.parse!("2026-W01").calendar.week_starts_on).to eq(:saturday)
    expect(described_class.resolve_storage_calendar.week_starts_on).to eq(:sunday)
  ensure
    Date.beginning_of_week_default = old_default
    Date.beginning_of_week = old_week_start
  end

  it "automatically installs the integration on Rails boot" do # standard:disable RSpec/ExampleLength
    expect_ruby_success(<<~RUBY)
      require "rails"
      require "active_record"
      require "period"
      class PeriodSmokeApplication < Rails::Application
        config.eager_load = false
        config.secret_key_base = "period-smoke-test"
        config.beginning_of_week = :sunday
        config.logger = Logger.new(IO::NULL)
      end
      PeriodSmokeApplication.initialize!
      ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
      ActiveRecord::Schema.verbose = false
      ActiveRecord::Schema.define { create_table(:reports) { |t| t.string :week } }
      class Report < ActiveRecord::Base
        period :week, type: :week, validate: true
      end
      Date.beginning_of_week = :monday
      report = Report.create!(week: "2026-W01").reload
      abort unless report.week.calendar.week_starts_on == :sunday
      abort if [Date, Time, String].any? { |klass| klass.method_defined?(:to_period) }
      require "period/active_record"
      abort unless Report.find(report.id).week.calendar.week_starts_on == :sunday
    RUBY
  end

  it "does not load Active Record in a Rails application that does not use it" do
    expect_ruby_success(File.read(File.expand_path("../support/rails_without_active_record.rb", __dir__)))
  end

  it "registers the generic macro and uses canonical type identities" do # standard:disable RSpec/ExampleLength
    model = Class.new(PeriodSpecReport) { period :generic, validate: true }
    type = model.type_for_attribute("generic")
    expect(type.type).to eq(:period)
    expect(model.type_for_attribute("year").type).to eq(:period_year)
    expect(type.hash).to eq(PeriodSpecReport.type_for_attribute("generic").hash)
    expect(model.create!(generic: "2026-H1").reload.generic.to_s).to eq("2026-H1")
  end

  it "rejects invalid date objects outside the supported year domain" do
    record = PeriodSpecReport.new(billing_month: Date.new(10_000, 1, 1))
    expect(record.billing_month).to be_nil
    expect(record).not_to be_valid
  end

  it "reports invalid use of the validator on a non-period attribute" do
    model = Class.new(PeriodSpecReport) { validates :id, period: true }
    expect { model.new.valid? }.to raise_error(ArgumentError, /requires a period attribute/)
  end
end
