# fireflies for coding agents

fireflies checks data nested three levels deep: cells in slices in animals, horses in races
at racetracks, pupils in classes in schools. Today it has one working command, `check`. `plot`
and `stats` are planned as commands and answer "not available yet" (exit 64). In R, the
development version has `plot_before_after()`, `plot_levels()`, `fit_nested()` and `posthoc()`;
they are not in a release and may change.

## Install

```sh
Rscript -e 'install.packages("remotes"); remotes::install_github("syncytium2/fireflies-r")'
Rscript -e 'fireflies::install_cli()'   # writes ~/.local/bin/fireflies; that folder must be on PATH
```

This installs the development version, which this page describes. It needs R 4.1 or later and
also installs jsonlite, ggplot2, ggbeeswarm, scales, afex and emmeans. The only release, 0.1.0,
checks calcium-imaging data only and requires the roles `animal`, `slice`, `condition` and
`event_count`.

No install of the command is needed to use it from R: `fireflies::cli(c("check", ...))`
returns the same exit status.

## Use

1. Get a settings file: `fireflies settings-template --out settings.csv`.
2. Edit its `column` values to the export's column names, and its `label` values to the
   names of the levels. Required roles: `top` and `middle` (the outer two levels), and one
   `metric` row per measure. Optional: `bottom` (a third level), `condition` (repeated
   measurements of a unit; set `reference` on it, e.g. `baseline`), `condition_order` (a
   condition applied more than once), `series` (separate analyses in one file, such as
   detectors or streams), `group` (a grouping of `top` units) and `event_count`. Each metric
   needs a `metric_type`: `rate` (0 when there are no events), `per_event_size` (missing when
   there are no events, above 0 otherwise), `per_event_spread` (missing when there are no
   events, 0 or more otherwise) or `other` (anything not built from events). `animal`,
   `slice` and `cell` are accepted for `top`, `middle` and `bottom`. Examples:
   `inst/extdata/columns-example.csv` (calcium imaging) and
   `inst/extdata/races-settings.csv` (horse racing). Full format:
   [docs/input-format.md](docs/input-format.md).
3. Run `fireflies check export.csv --settings settings.csv --json` and branch on the exit code.

| exit | meaning | what to do |
|---|---|---|
| 0 | no warnings | proceed |
| 1 | warnings; the report is complete | read `findings`; show them to the person; do not edit their data to silence them |
| 2 | refused: a declared column is not in the file | fix the settings (column names), not the data |
| 64 | usage or settings error; message on stderr | fix the command or the settings file |

## JSON report (stdout, with `--json`)

```json
{
  "fireflies_version": "0.2.0", "command": "check", "source": "export.csv",
  "status": "warnings", "level": "cell",
  "levels": {"top": "animal", "middle": "slice", "bottom": "cell"}, "n_rows": 1354,
  "counts": [{"group": "A", "top": 4, "middle": 6, "bottom": 133, "rows": 266}],
  "findings": [{"check": "events vs measures", "severity": "warning",
                "message": "...", "n": 20, "rows": [12, 40, 41], "rows_truncated": true}]
}
```

- `status`: `ok`, `warnings` or `refused`. `severity`: `error`, `warning` or `note`.
- `rows`: data rows numbered from 1 after the header; at most `--max-rows` (default 50; 0 for
  all). `n` is always the full count.
- `levels` gives the label of each level; `level` is the label of the lowest one. `counts`
  holds distinct units per group at each level; `bottom` is `null` for two-level data.

## Rules

- fireflies never drops rows. Report findings; leave choices about the data to the person.
- Do not decide recording windows, timing, or which units to keep from the data. Those are
  made before export.
- The example data in `inst/extdata/` are simulated.
