# frozen_string_literal: true

RSpec.describe Period, :aggregate_failures do
  {
    "2026" => ["2025", "2027", 365],
    "2026-H1" => ["2025-H2", "2026-H2", 181],
    "2026-Q4" => ["2026-Q3", "2027-Q1", 92],
    "2026-12" => ["2026-11", "2027-01", 31],
    "2026-W53" => ["2026-W52", "2027-W01", 7],
    "2024-02-29" => ["2024-02-28", "2024-03-01", 1]
  }.each do |label, (previous, following, count)|
    it "navigates and counts days for #{label}" do # standard:disable RSpec/ExampleLength
      value = described_class.parse!(label, calendar: :iso)
      expect([value.previous.to_s, value.prev.to_s, (value - 1).to_s]).to all(eq(previous))
      expect([value.next.to_s, (value + 1).to_s]).to all(eq(following))
      expect(value + 0).to eq(value)
      expect(value + 2 - 2).to eq(value)
      expect(value + -1).to eq(value.previous)
      expect(value.day_count).to eq(count)
    end
  end

  it "handles leap years and inclusive date ranges" do
    month = Period::Month.parse!("2024-02")
    expect(month.to_date_range).to eq(Date.new(2024, 2, 1)..Date.new(2024, 2, 29))
    expect(month.to_range).to eq(month.to_date_range)
    expect(Period::Year.parse!("2000").day_count).to eq(366)
    expect(Period::Year.parse!("1900").day_count).to eq(365)
  end

  it "rejects arithmetic with non-integers and labels outside the domain" do # standard:disable RSpec/ExampleLength
    month = Period::Month.parse!("0001-01")
    expect { month + 1.0 }.to raise_error(ArgumentError)
    expect { month - "1" }.to raise_error(ArgumentError)
    expect { month.previous }.to raise_error(RangeError)
    expect { Period::Day.parse!("9999-12-31").next }.to raise_error(RangeError)
    expect(Period::Year.parse!("9999").end_date.year).to eq(9999)
  end

  it "has consistent immutable equality and hashing" do # standard:disable RSpec/ExampleLength
    value = Period::Month.parse!("2026-12")
    equal = Period::Month.new(year: 2026, month: 12)
    expect(value).to eq(equal)
    expect(value).to eql(equal)
    expect(value.hash).to eq(equal.hash)
    expect({value => :yes}[equal]).to eq(:yes)
    expect([value, value.start_date, value.end_date, value.dup]).to all(be_frozen)
    expect(value).not_to eq("2026-12")
    expect(value).not_to eq(Period::Day.parse!("2026-12-01"))
    expect(value).not_to eq(value.next)
    expect { value.instance_variable_set(:@year, 2027) }.to raise_error(FrozenError)
  end

  it "orders only compatible values" do
    value = Period::Month.parse!("2026-12")
    expect([value.next, value, value.previous].sort).to eq([value.previous, value, value.next])
    expect(value <=> Period::Year.parse!("2026")).to be_nil
    expect(value <=> "2026-12").to be_nil
    expect { value < Period::Year.parse!("2026") }.to raise_error(ArgumentError)
  end

  it "distinguishes containment from overlap" do # standard:disable RSpec/ExampleLength
    month = Period::Month.parse!("2026-12")
    week = Period::Week.parse!("2026-W53", calendar: :iso)
    expect(month.cover?(month)).to be(true)
    expect(month.cover?(Date.new(2026, 12, 31))).to be(true)
    expect(month.cover?(Date.new(2027, 1, 1))).to be(false)
    expect(month.cover?(Period::Day.parse!("2026-12-31"))).to be(true)
    expect(month.cover?(week)).to be(false)
    expect(month.overlap?(week)).to be(true)
    expect(week.overlap?(month)).to be(true)
    expect(month.overlap?(month.next)).to be(false)
    expect { month.overlap?(Date.new(2026, 12, 27)) }.to raise_error(ArgumentError)
  end

  it "enumerates chronologically and uses complete containment when requested" do # standard:disable RSpec/ExampleLength
    month = Period::Month.parse!("2026-12")
    expect(month.weeks(calendar: :iso).map(&:to_s)).to eq(%w[2026-W49 2026-W50 2026-W51 2026-W52 2026-W53])
    expect(month.weeks(calendar: :iso, coverage: :contained).map(&:to_s)).to eq(%w[2026-W50 2026-W51 2026-W52])
    expect(month.years(coverage: :contained)).to eq([])
    expect(month.months).to eq([month])
    expect(month.days.length).to eq(31)
    expect(month.quarters).to eq([Period::Quarter.parse!("2026-Q4")])
    expect(month.half_years).to eq([Period::HalfYear.parse!("2026-H2")])
    expect(month.periods(:day)).to eq(month.days)
    expect { month.periods(:day, coverage: :all) }.to raise_error(ArgumentError)
  end

  it "converts singular periods only when wholly covered by one target" do # standard:disable RSpec/ExampleLength
    quarter = Period::Quarter.parse!("2026-Q3")
    week = Period::Week.parse!("2026-W01", calendar: :iso)
    expect(quarter.months.map(&:to_s)).to eq(%w[2026-07 2026-08 2026-09])
    expect(quarter.to_period(:year).to_s).to eq("2026")
    expect(week.months.map(&:to_s)).to eq(%w[2025-12 2026-01])
    expect(week.years.map(&:to_s)).to eq(%w[2025 2026])
    expect { week.to_period(:month) }.to raise_error(ArgumentError, /No single/)
    expect { quarter.to_period(:month) }.to raise_error(ArgumentError)
  end
end
