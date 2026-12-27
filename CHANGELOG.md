# Changelog

## 1.0.0 - 2026-12-27

- Implement immutable Gregorian year, half-year, quarter, month, week and day value objects.
- Add strict and tolerant parsing, explicit constructors, date/time conversion, navigation,
  comparison, date/time ranges, containment and overlap relationships.
- Add ISO, US and custom week conventions, execution-local context, optional named time zones
  via TZInfo or Active Support, and DST-aware time boundaries.
- Add opt-in Ruby core extensions and optional Active Record attribute types, validation and
  the convenience model macro, with stable week storage calendars.
- Remove the mandatory Active Support dependency; require Ruby 3.4 or newer.
- Modernize the development setup, CI matrix and package verification.

### Compatibility with the early prototype

The unreleased prototype's implicit current-year constructor and keyword-based
`Year.from(time: ..., string: ...)` are replaced by explicit constructors, `.current`,
`.from(value)` and `.parse` / `.parse!`. The former `start`, `finish` and `to_r` timestamp API
is intentionally replaced by `start_date`, `end_date`, `to_date_range` and `to_time_range`.
Date ranges include their final date; time ranges exclude the next local midnight.
`next`, `previous` and `prev` retain their conceptual meaning.
