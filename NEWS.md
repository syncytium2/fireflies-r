# fireflies (development version)

Empty units.

- `check` now warns about units with no events (in every condition, or in some), middle-level
  units where nothing has events, and middle-level units with no value for a measure, and lists
  the rows. Whether to keep them is your decision. `--accept-empty` (`accept_empty = TRUE` in R)
  records that you are keeping them and turns the warnings into notes. Nothing is removed.
- The SE in `summarize_levels()` and the figures counts only middle-level units that have a value.
  It used to count those without one, which made the bars too short.

Commands.

- `fireflies stats` fits a mixed model to one measure and reports F tests and every contrast
  family the model supports; `fireflies plot` writes a before/after or side-by-side figure as
  PDF or PNG and never overwrites. Both run the checks first and take `--json`.
- Exit 1 now also covers messages from the model or figure, such as a singular fit. An internal
  error exits 70; it used to exit 1, the code for warnings.
- Data without conditions can be modeled: the default is `group + (1 | top) + (1 | middle)`, so
  groups are compared across top-level units. `posthoc(by = "group")` gives their contrasts. With
  one group, the default is the condition effect alone.
- Series are never pooled. The figures and models used to combine every series in a file; they now
  stop unless `series` names one.
- A declared column missing from the data stops the figures and models. Without the middle-level
  column, `fit_nested()` used to fit anyway, with each top-level unit as one middle-level unit.
- `fit_nested()`: rows with an empty level, group or condition are excluded and listed, and
  `excluded` gives row numbers in the data as supplied, also when `compare` or `series` is used.
- `posthoc()` keeps Kenward-Roger df above 3000 rows, where it used to fail.
- The default linear axis reaches below 0 when the data do.

Statistics.

- `fit_nested()` fits a linear mixed model to one measure (`afex::mixed`, Kenward-Roger df,
  sum-to-zero contrasts), with fixed and random effects written in level words: default
  `group * condition + (1 | top) + (1 + condition | middle) + (1 | bottom)`, the full nesting,
  less any term the data cannot support by design. Rows whose transformed value is missing
  (an amplitude with no events) are left out of the fit and listed, not dropped from the
  data. `posthoc()` gives Bonferroni-adjusted pairwise contrasts, pooled or within group, on
  the model scale, with ratios of geometric means for log10 fits.
- Models are fitted with lme4's `bobyqa` optimizer. The default optimizer stopped short on the
  bundled amplitude data and reported a convergence failure that `bobyqa` does not.
- New imports: afex, emmeans, lme4.

Figures.

- `plot_before_after()` draws the bottom and middle levels and the group mean on one figure (the
  top level is not drawn), one panel per group: bottom-level units as a swarm, middle-level means joined across conditions, and the group mean +/- SE
  of those means. `plot_levels()` draws one condition with the groups side by side.
  `summarize_levels()` returns the means behind both.
- Nothing is hidden: values above the axis are counted in a note, and empty units (no
  events, rate 0) are counted n/N under each condition.
- New imports: ggplot2, ggbeeswarm, scales.

# fireflies 0.2.0 (not released; part of the development version)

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
