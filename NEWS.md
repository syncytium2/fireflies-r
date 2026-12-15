# fireflies 0.2.0

Any three-level nesting, not only calcium imaging.

- The levels are now the roles `top`, `middle` and `bottom`, each named by its `label`
  (racetrack, race, horse). Messages and counts use those names. The roles `animal`, `slice`
  and `cell` still work and become the labels, so 0.1.0 settings files run unchanged.
- `condition` and `event_count` are optional. Without an event count, measures are not
  checked against events and a note says so; without conditions, each unit should appear
  once per series.
- The JSON report gains `levels` (each level's label). `counts` now has `top`, `middle` and
  `bottom` in place of `animals`, `slices` and `cells`, and `level` is the lowest level's
  label.
- Some messages are reworded: a slice with no reference rows "cannot be compared with
  'baseline'" rather than "cannot enter a before/after comparison".
- New simulated example: horses in races at racetracks (`races.csv`,
  `races-settings.csv`, `data-raw/simulate-races.R`).

# fireflies 0.1.0

First release.

- `check_export()` and `check_export_file()` check an export against a column settings
  file (`read_settings()`, `example_settings()`) with optional label renames
  (`read_labels()`). Checks: declared columns present; empty IDs; event counts; agreement
  between event counts and measures by measure type (`rate`, `per_event_size`,
  `per_event_spread`, `other`); values the chosen axis cannot show; nesting; duplicate rows
  (respecting the optional `condition_order` and `series` roles); missing reference
  condition; labels differing only in case or spacing; small groups. No row is dropped.
- The `fireflies` command (`install_cli()`, `cli()`): `check` with text or JSON output and
  exit codes 0 / 1 / 2 / 64, `settings-template`, `help`. See `AGENTS.md`.
- Simulated example data (`inst/extdata/demo.csv`), reproducible with
  `data-raw/simulate-demo.R`.
