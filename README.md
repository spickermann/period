# Period

Immutable, typed calendar periods for Ruby, with optional Active Record integration.
Period represents calendar intervals, not elapsed durations.

[![License MIT](https://img.shields.io/badge/license-MIT-brightgreen.svg)](MIT-LICENSE)
[![Gem Version](https://badge.fury.io/rb/period.svg)](https://rubygems.org/gems/period)
[![Build Status](https://github.com/spickermann/period/actions/workflows/CI.yml/badge.svg)](https://github.com/spickermann/period/actions/workflows/CI.yml)

## Installation

Add to your Gemfile:

```ruby
gem "period"
```

Period requires Ruby 3.4 or newer. It has no mandatory runtime gem dependencies.
The supported Ruby series are 3.4, 4.0 and 4.1; the optional Rails integration targets Rails 8.0
and 8.1.
For named IANA time zones outside Rails, also add `gem "tzinfo"`.

## Usage

```ruby
require "period"

month = Period::Month.new(year: 2026, month: 12)
month.to_s           # => "2026-12"
month.next.to_s      # => "2027-01"
(month - 2).to_s     # => "2026-10"
month.day_count      # => 31
month.start_date     # => Date.new(2026, 12, 1)
month.end_date       # => Date.new(2026, 12, 31)
month.to_date_range  # => Date.new(2026, 12, 1)..Date.new(2026, 12, 31)
month.to_time_range(time_zone: "UTC")
# => Time.utc(2026, 12, 1)...Time.utc(2027, 1, 1)
```

| Type | Class | Constructor keywords | Canonical label |
| --- | --- | --- | --- |
| `:year` | `Period::Year` | `year:` | `2026` |
| `:half_year` | `Period::HalfYear` | `year:`, `half:` | `2026-H1` |
| `:quarter` | `Period::Quarter` | `year:`, `quarter:` | `2026-Q3` |
| `:month` | `Period::Month` | `year:`, `month:` | `2026-12` |
| `:week` | `Period::Week` | `year:`, `week:` | `2026-W52` |
| `:day` | `Period::Day` | `year:`, `month:`, `day:` | `2026-12-27` |

Use `next`, `previous` (alias `prev`), `+` and `-` to navigate by whole periods. Arithmetic
accepts integer counts. `to_range` is an alias for the inclusive `to_date_range`.

### Construction and conversion

```ruby
Period.parse("2026-q3")                 # => Period::Quarter
Period.parse("2026-Q5")                 # => nil
Period.parse!("2026-Q5")                # raises Period::ParseError
Period::Quarter.parse("2026-Q3")
Period::Month.from(Date.new(2026, 12, 27))
Period.from(Date.new(2026, 12, 27), type: :month)
Period.current(:month)
Period::Month.current
```

Constructors require all components as integer keywords. Parsing accepts period labels, trims
surrounding whitespace, normalizes lower-case H/Q/W and one-digit months and weeks, and rejects
invalid or mismatched labels. Both generic and type-specific `parse` return `nil` for invalid
labels; `parse!` raises `Period::ParseError` (a subclass of `ArgumentError`). Invalid constructor
components and invalid date/time input raise `ArgumentError`. The calendar is proleptic Gregorian
and labels are limited to years 0001–9999. Construction, navigation and conversion outside that
label domain raise `RangeError`.

`from` accepts a Date, Time, DateTime, or an unambiguous ISO-style date or timestamp string
(with a space or T separator and an optional UTC offset). Dates are civil dates and are never
shifted; timestamps with offsets denote instants. Without a configured zone, an instant keeps
its own local date; a timestamp string without an offset and `current` default to UTC.
An ambiguous local timestamp selects the earlier instant; a nonexistent local timestamp is invalid.

Values are frozen and have consistent value equality and hashing. `type` returns the type symbol;
component readers (`year`, `half`, `quarter`, `month`, `week`, `day`, as applicable) return integers.
Only values of the same type (and, for weeks, the same calendar rules) are comparable; `<=>`
returns `nil` for incompatible values. `as_json` and `to_param` return the canonical label.

### Calendars and time zones

```ruby
Period.configure do |config|
  config.calendar = :iso
  config.storage_calendar = :iso
  config.time_zone = "Europe/Berlin"
end

Period::Week.parse!("2026-W01", calendar: :us).start_date
# => Date.new(2025, 12, 28)

calendar = Period::Calendar.new(
  week_starts_on: :sunday, minimum_days_in_first_week: 4
)

Period.with_context(calendar: calendar, time_zone: "America/Los_Angeles") do
  Period::Week.current
end
```

The ISO preset starts on Monday; week 1 has at least four days in the new year.
The US preset starts on Sunday; week 1 has at least one day in the new year.
Custom calendars accept any weekday and a minimum of 1–7 days.
`week.calendar` exposes the immutable calendar retained by a Week, independent of context changes.
`week.year` is its week-numbering year, which may differ from the calendar year of its dates.
Time zones, unlike week rules, are not part of period identity.

Explicit options override nested execution-local contexts, application configuration and
framework defaults. Use `configure` during application initialization and `with_context`
for request- or job-specific overrides. Contexts are isolated between threads and fibers
and are restored after exceptions. Rails uses its current `Time.zone` and `Date.beginning_of_week`
(with four minimum days) unless overridden.

Time ranges use local midnight boundaries and exclude the following period's start.
They account for DST; an ambiguous midnight selects the earliest instant, a nonexistent
midnight advances to the first valid instant, and an entirely skipped civil date yields an empty range.
UTC and signed offset strings (for example `"+05:30"`) work without TZInfo.

### Relationships

```ruby
quarter = Period::Quarter.parse!("2026-Q3")
quarter.months.map(&:to_s)              # => ["2026-07", "2026-08", "2026-09"]
quarter.to_period(:year).to_s          # => "2026"

week = Period::Week.parse!("2026-W01", calendar: :iso)
week.months.map(&:to_s)                 # => ["2025-12", "2026-01"]
week.to_period(:month)                  # raises ArgumentError

month = Period::Month.parse!("2026-12")
month.weeks(calendar: :iso)             # overlapping weeks
month.weeks(calendar: :iso, coverage: :contained)
month.periods(:day)                     # array of all days
month.cover?(Date.new(2026, 12, 25))    # => true
month.overlap?(Period::Week.parse!("2026-W53", calendar: :iso)) # => true
```

The plural methods `years`, `half_years`, `quarters`, `months`, `weeks` and `days` delegate to
`periods(type, coverage: :overlapping)`. They always return chronologically sorted arrays, even
for zero or one match. Use `coverage: :contained` to select only fully contained target periods.
Specify `calendar:` to choose the target week rules; by default Week values retain their own rules.

Singular conversions require full containment by one target period and raise `ArgumentError`
otherwise. `cover?` requires full containment of another period; `overlap?` requires a shared
calendar day. Timestamp coverage uses the effective time zone.

### Optional core extensions

```ruby
require "period/core_ext"

Date.new(2026, 12, 27).to_period(:month)
Time.utc(2027, 1, 1, 7, 50).to_period(:year, time_zone: "UTC")
"2026-Q3".to_period
"2026-12-31 23:50:00".to_period(:year, time_zone: "-08:00")
```

Requiring `period` alone never patches the core classes. String conversions without a requested
type use `Period.parse`; with an explicit type, they accept matching labels or convert a date or
timestamp representation. Other period labels must match the requested type.

## Active Record

Period registers its types automatically on normal Rails boot. For standalone Active Record
(or if Period was required before Rails), use `require "period/active_record"`.

Use string columns:

```ruby
create_table :reports do |t|
  t.string :reporting_period
  t.string :billing_month
  t.string :reporting_week
end

class Report < ApplicationRecord
  attribute :reporting_period, :period
  attribute :billing_month, :period_month
  validates :billing_month, period: true

  period :reporting_week, type: :week, calendar: :us, validate: true
end

report = Report.create!(reporting_period: "2026-Q3", billing_month: "2026-12")
report.reload.reporting_period.class # => Period::Quarter
report.billing_month.class           # => Period::Month

Report.where(billing_month: Period::Month.parse!("2026-12"))
Report.where(billing_month: ["2026-11", "2026-12"])
```

The registered types are `:period`, `:period_year`, `:period_half_year`, `:period_quarter`,
`:period_month`, `:period_week` and `:period_day`. The convenience macro is equivalent
to `attribute` plus optional validation. Without `type:` it uses `:period`; validation is off
by default. Normal attribute options such as `default:` and `calendar:` are supported.

```ruby
period :billing_month, type: :month, validate: true,
  default: -> { Period::Month.current }
validates :billing_month, presence: true
```

Specific types accept matching labels and Period values, or Date/Time values converted to the
type. Generic types accept labels and Periods; a Date casts to Day. A generic timestamp is
invalid because its granularity cannot be inferred. Invalid assignments cast to nil while
preserving raw input in `*_before_type_cast`. Validation is opt-in and reports malformed
nonblank input; add presence validation for required fields. Do not combine with
`allow_nil: true` when malformed values must be rejected. Without validation, invalid
assignments may persist as NULL. Malformed nonblank database values raise `Period::ParseError`
when read.

Week storage uses the stable application calendar (or explicit `storage_calendar`) rather than
request context. An attribute-specific `calendar:` overrides it. Set storage defaults before
declaring/first accessing attributes; changing stored week rules requires a migration decision.
A Week with incompatible rules is invalid, not silently relabeled. Instants are converted using
the effective zone when Rails casts the attribute; convert explicitly before assignment when
the casting context must be independent of Rails' lazy evaluation.

Period supports equality and IN queries over canonical strings, not SQL interval queries or
chronological ordering across mixed period types.

## Development

```sh
bundle install
bundle exec rake
bundle exec ruby script/verify_package.rb

BUNDLE_GEMFILE=gemfiles/rails_8.0.gemfile bundle install
RAILS_VERSION=8.0 BUNDLE_GEMFILE=gemfiles/rails_8.0.gemfile bundle exec rake

BUNDLE_GEMFILE=gemfiles/rails_8.1.gemfile bundle install
RAILS_VERSION=8.1 BUNDLE_GEMFILE=gemfiles/rails_8.1.gemfile bundle exec rake
```

The Rails environments exercise Active Record against an in-memory SQLite database.
CI uses frozen lockfiles and runs the standalone and Rails environments on each supported Ruby series.
See [RELEASING.md](RELEASING.md) for the manual release process.

## License

[MIT](MIT-LICENSE).
