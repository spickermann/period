# frozen_string_literal: true

RSpec.describe Period, :aggregate_failures do
  it "resolves explicit, nested context, configured and fallback options" do # standard:disable RSpec/ExampleLength
    instant = Time.utc(2027, 1, 1, 7, 50)
    described_class.configure do |config|
      config.calendar = :us
      config.time_zone = "-08:00"
    end
    expect(Period::Week.parse!("2026-W01").start_date).to eq(Date.new(2025, 12, 28))
    expect(Period::Year.from(instant).to_s).to eq("2026")

    described_class.with_context(calendar: :iso, time_zone: "UTC") do
      expect(Period::Week.parse!("2026-W01").start_date).to eq(Date.new(2025, 12, 29))
      expect(Period::Year.from(instant).to_s).to eq("2027")
      expect(Period::Year.from(instant, time_zone: "-08:00").to_s).to eq("2026")
      expect(Period::Week.parse!("2026-W01", calendar: :us).start_date).to eq(Date.new(2025, 12, 28))
      described_class.with_context(time_zone: "-08:00") do
        expect(Period::Year.from(instant).to_s).to eq("2026")
        expect(Period::Week.parse!("2026-W01").start_date).to eq(Date.new(2025, 12, 29))
      end
      expect(Period::Year.from(instant).to_s).to eq("2027")
    end
    expect(Period::Year.from(instant).to_s).to eq("2026")
  end

  it "restores contexts after exceptions and validation errors" do # standard:disable RSpec/ExampleLength
    described_class.with_context(calendar: :us) do
      expect do
        described_class.with_context(calendar: :iso) { raise IOError, "failure" }
      end.to raise_error(IOError, "failure")
      expect do
        described_class.with_context(calendar: :invalid) { raise IOError, "not reached" }
      end.to raise_error(ArgumentError)
      expect(Period::Week.parse!("2026-W01").calendar.week_starts_on).to eq(:sunday)
    end
    expect(Period::Week.parse!("2026-W01").calendar.week_starts_on).to eq(:monday)
  end

  it "isolates interleaved fibers and threads" do # standard:disable RSpec/ExampleLength
    calendar = -> { Period::Week.parse!("2026-W01").calendar.week_starts_on }
    fiber = Fiber.new do
      described_class.with_context(calendar: :us) do
        Fiber.yield calendar.call
        calendar.call
      end
    end
    expect(fiber.resume).to eq(:sunday)
    expect(calendar.call).to eq(:monday)
    expect(Thread.new { described_class.with_context(calendar: :us) { calendar.call } }.value).to eq(:sunday)
    expect(calendar.call).to eq(:monday)
    expect(fiber.resume).to eq(:sunday)
  end

  it "does not publish a partially configured or failed configuration" do # standard:disable RSpec/ExampleLength
    expect do
      described_class.configure do |config|
        config.calendar = :us
        config.time_zone = false
      end
    end.to raise_error(ArgumentError)
    expect(Period::Week.parse!("2026-W01").calendar.week_starts_on).to eq(:monday)
  end

  it "does not inherit context into fibers or threads created inside the block" do
    described_class.with_context(calendar: :us) do
      expect(Fiber.new { Period::Week.parse!("2026-W01").calendar.week_starts_on }.resume).to eq(:monday)
      expect(Thread.new { Period::Week.parse!("2026-W01").calendar.week_starts_on }.value).to eq(:monday)
      expect(Period::Week.parse!("2026-W01").calendar.week_starts_on).to eq(:sunday)
    end
  end

  it "isolates thread contexts while both are active" do # standard:disable RSpec/ExampleLength
    entered = Queue.new
    release = Queue.new
    thread = Thread.new do
      described_class.with_context(calendar: :us, time_zone: "-08:00") do
        entered << true
        release.pop
        [Period::Week.current.calendar.week_starts_on, Period::Year.from(Time.utc(2027, 1, 1, 1)).year]
      end
    end
    entered.pop
    described_class.with_context(calendar: :iso, time_zone: "UTC") do
      expect(Period::Week.current.calendar.week_starts_on).to eq(:monday)
      expect(Period::Year.from(Time.utc(2027, 1, 1, 1)).year).to eq(2027)
      release << true
      expect(thread.value).to eq([:sunday, 2026])
    end
  ensure
    thread&.kill if thread&.alive?
  end
end
