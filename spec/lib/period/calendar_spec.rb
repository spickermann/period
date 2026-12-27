# frozen_string_literal: true

RSpec.describe Period::Calendar, :aggregate_failures do
  it "validates and freezes custom rules" do # standard:disable RSpec/ExampleLength
    calendar = described_class.new(week_starts_on: :saturday, minimum_days_in_first_week: 7)
    expect(calendar).to be_frozen
    expect(calendar.dup).to be_frozen
    expect(calendar.week_starts_on).to eq(:saturday)
    expect(calendar.minimum_days_in_first_week).to eq(7)
    expect { described_class.new(week_starts_on: :funday, minimum_days_in_first_week: 4) }.to raise_error(ArgumentError)
    expect { described_class.new(week_starts_on: :monday, minimum_days_in_first_week: 0) }.to raise_error(ArgumentError)
    expect { described_class.new(week_starts_on: :monday, minimum_days_in_first_week: 4.0) }.to raise_error(ArgumentError)
  end

  it "agrees with ISO date week numbering around year boundaries and leap years" do # standard:disable RSpec/ExampleLength
    [1999, 2000, 2020, 2025, 2026, 2027].each do |year|
      (Date.new(year, 12, 20)..Date.new(year + 1, 1, 10)).each do |date|
        week = Period::Week.from(date, calendar: :iso)
        expect([week.year, week.week]).to eq([date.cwyear, date.cweek])
        expect(week.cover?(date)).to be(true)
      end
    end
  end

  it "handles US and custom week conventions" do
    expect(Period::Week.parse!("2026-W01", calendar: :us).start_date).to eq(Date.new(2025, 12, 28))
    expect(Period::Week.parse!("2026-W01", calendar: :iso).start_date).to eq(Date.new(2025, 12, 29))
    expect(Period::Week.from(Date.new(2026, 12, 27), calendar: :us).to_s).to eq("2027-W01")
    custom = described_class.new(week_starts_on: :sunday, minimum_days_in_first_week: 7)
    expect(Period::Week.parse!("2026-W01", calendar: custom).start_date).to eq(Date.new(2026, 1, 4))
  end

  it "retains rules for equality, hashing, order and navigation" do # standard:disable RSpec/ExampleLength
    week = Period::Week.parse!("2026-W01", calendar: :us)
    equivalent = described_class.new(week_starts_on: :sunday, minimum_days_in_first_week: 1)
    same = Period::Week.parse!("2026-W01", calendar: equivalent)
    iso = Period::Week.parse!("2026-W01", calendar: :iso)
    expect(week).to eq(same)
    expect(week.hash).to eq(same.hash)
    expect(week).not_to eq(iso)
    expect(week <=> iso).to be_nil
    Period.with_context(calendar: :iso) do
      expect(week.next.calendar).to eq(equivalent)
      expect(week.weeks).to eq([week])
      expect(week.weeks(calendar: :iso).size).to eq(2)
      expect(week.to_period(:week)).to eq(week)
    end
  end

  it "allows boundaries beyond the label domain" do # standard:disable RSpec/ExampleLength
    first = Period::Week.parse!("0001-W01", calendar: :us)
    expect(first.start_date.year).to eq(0)
    expect { first.previous }.to raise_error(RangeError)
    last = Period::Week.from(Date.new(9999, 12, 28), calendar: :iso)
    expect(last.end_date.year).to eq(10_000)
    expect { last.next }.to raise_error(RangeError)
  end

  it "preserves rule identity even when distinct rules yield the same week boundaries" do # standard:disable RSpec/ExampleLength
    first = described_class.new(week_starts_on: :monday, minimum_days_in_first_week: 1)
    second = described_class.new(week_starts_on: :monday, minimum_days_in_first_week: 4)
    one = Period::Week.parse!("2025-W01", calendar: first)
    two = Period::Week.parse!("2025-W01", calendar: second)
    expect(one.start_date).to eq(two.start_date)
    expect(one).not_to eq(two)
    expect(one <=> two).to be_nil
  end

  it "round-trips boundary dates with every combination of custom week rules" do # standard:disable RSpec/ExampleLength
    %i[sunday monday tuesday wednesday thursday friday saturday].product((1..7).to_a).each do |weekday, minimum|
      calendar = described_class.new(week_starts_on: weekday, minimum_days_in_first_week: minimum)
      (Date.new(2025, 12, 25)..Date.new(2026, 1, 8)).each do |date|
        week = Period::Week.from(date, calendar: calendar)
        expect(week.cover?(date)).to be(true)
        expect(week.next.previous).to eq(week)
      end
    end
  end
end
