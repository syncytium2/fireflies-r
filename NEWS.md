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
