# frozen_string_literal: true

RSpec.describe Period, :aggregate_failures do
  it "installs the extensions only when requested and delegates to Period" do # standard:disable RSpec/ExampleLength
    expect_ruby_success(<<~RUBY)
      require "period/core_ext"
      abort unless Date.new(2026, 12, 27).to_period(:month).to_s == "2026-12"
      abort unless Time.utc(2027, 1, 1, 7, 50).to_period(:year, time_zone: "-08:00").to_s == "2026"
      abort unless DateTime.iso8601("2027-01-01T00:05:00+09:00").to_period(:year, time_zone: "UTC").to_s == "2026"
      abort unless "2026-Q3".to_period.to_s == "2026-Q3"
      abort unless "2026-Q3".to_period(:quarter).to_s == "2026-Q3"
      abort unless "2026-12-31".to_period(:year).to_s == "2026"
      abort unless "2026-12-31 23:50:00".to_period(:year, time_zone: "-08:00").to_s == "2026"
      abort unless "invalid".to_period.nil?
      begin
        "2026-Q3".to_period(:month)
        abort "mismatched type accepted"
      rescue ArgumentError
      end
    RUBY
  end

  it "provides the same API in the running process" do
    require "period/core_ext"
    expect(Date.new(2026, 12, 27).to_period(:month).to_s).to eq("2026-12")
    expect(Time.utc(2027, 1, 1, 7, 50).to_period(:year, time_zone: "-08:00").to_s).to eq("2026")
    expect("2026-Q3".to_period(:quarter).to_s).to eq("2026-Q3")
    expect("invalid".to_period).to be_nil
  end
end
