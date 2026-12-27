# frozen_string_literal: true

RSpec.describe Period, :aggregate_failures do
  it "preserves local instant dates without a configured zone" do # standard:disable RSpec/ExampleLength
    time = Time.new(2027, 1, 1, 0, 15, 0, "+09:00")
    datetime = DateTime.iso8601("2027-01-01T00:15:00+09:00")
    expect(Period::Day.from(time).to_s).to eq("2027-01-01")
    expect(Period::Day.from(datetime).to_s).to eq("2027-01-01")
    expect(Period::Day.from(time, time_zone: "UTC").to_s).to eq("2026-12-31")
    expect(Period::Day.from(datetime, time_zone: "UTC").to_s).to eq("2026-12-31")
  end

  it "never shifts date-only input" do
    date = Date.new(2027, 1, 1)
    expect(Period::Day.from(date, time_zone: "-08:00").to_s).to eq("2027-01-01")
    expect(Period::Day.from("2027-01-01", time_zone: "-08:00").to_s).to eq("2027-01-01")
  end

  it "interprets timestamps with and without offsets" do
    expect(Period::Day.from("2027-01-01T00:15:00+0900").to_s).to eq("2027-01-01")
    expect(Period::Day.from("2027-01-01T00:15:00+09:00", time_zone: "UTC").to_s).to eq("2026-12-31")
    expect(Period::Day.from("2026-12-31 23:59:59.125", time_zone: "+09:00").to_s).to eq("2026-12-31")
    expect(Period::Day.from("2027-01-01T07:50Z", time_zone: "America/Los_Angeles").to_s).to eq("2026-12-31")
  end

  it "uses the same zone conversion for coverage" do
    day = Period::Day.parse!("2026-12-31")
    instant = Time.utc(2027, 1, 1, 7, 50)
    expect(day.cover?(instant, time_zone: "UTC")).to be(false)
    expect(day.cover?(instant, time_zone: "America/Los_Angeles")).to be(true)
  end

  it "returns exclusive local-midnight ranges with actual UTC offsets" do # standard:disable RSpec/ExampleLength
    month = Period::Month.parse!("2026-12")
    expect(month.to_time_range(time_zone: "UTC")).to eq(Time.utc(2026, 12, 1)...Time.utc(2027, 1, 1))
    range = month.to_time_range(time_zone: "+05:30")
    expect(range.begin.utc_offset).to eq(19_800)
    expect(range.begin.hour).to eq(0)
    expect(range).to be_exclude_end
    expect(range.cover?(range.end)).to be(false)
  end

  it "handles both daylight saving transitions" do
    spring = Period::Day.parse!("2026-03-29").to_time_range(time_zone: "Europe/Berlin")
    autumn = Period::Day.parse!("2026-10-25").to_time_range(time_zone: "Europe/Berlin")
    expect(spring.end - spring.begin).to eq(23 * 3600)
    expect(autumn.end - autumn.begin).to eq(25 * 3600)
  end

  it "handles a nonexistent midnight, ambiguous midnight and skipped date" do # standard:disable RSpec/ExampleLength
    gap = Period::Day.parse!("2018-11-04").to_time_range(time_zone: "America/Sao_Paulo")
    repeated = Period::Day.parse!("2020-11-01").to_time_range(time_zone: "America/Havana")
    skipped = Period::Day.parse!("2011-12-30").to_time_range(time_zone: "Pacific/Apia")
    expect(gap.begin.hour).to eq(1)
    expect(gap.end - gap.begin).to eq(23 * 3600)
    expect(repeated.begin.getutc).to eq(Time.utc(2020, 11, 1, 4))
    expect(repeated.end - repeated.begin).to eq(25 * 3600)
    expect(skipped.begin).to eq(skipped.end)
    expect(skipped.cover?(skipped.begin)).to be(false)
  end

  it "rejects unknown zones and invalid zone argument types" do
    expect { Period::Day.current(time_zone: "Not/AZone") }.to raise_error(ArgumentError, /zone/)
    expect { Period::Day.current(time_zone: false) }.to raise_error(ArgumentError, /zone/)
  end

  it "rejects a nonexistent local timestamp instead of silently shifting its date" do
    expect do
      Period::Day.from("2011-12-30 12:00:00", time_zone: "Pacific/Apia")
    end.to raise_error(ArgumentError, /Nonexistent local timestamp/)
  end

  it "handles a malformed input string encoding" do
    expect { Period::Day.from("\xFF".b.force_encoding("UTF-8")) }.to raise_error(ArgumentError, /encoding/)
  end

  it "does not call to_time when preserving the timestamp's own local date" do # standard:disable RSpec/ExampleLength
    time = Time.new(2027, 1, 1, 0, 15, 0, "+09:00")
    datetime = DateTime.iso8601("2027-01-01T00:15:00+09:00")
    allow(time).to receive(:to_time).and_return(Time.utc(2026, 12, 31, 15, 15))
    allow(datetime).to receive(:to_time).and_return(Time.utc(2026, 12, 31, 15, 15))
    expect(Period::Day.from(time).to_s).to eq("2027-01-01")
    expect(Period::Day.from(datetime).to_s).to eq("2027-01-01")
  end
end
