# fireflies for coding agents

fireflies checks calcium-imaging event summaries recorded as cells within slices within
animals. Today it has one working command, `check`. `plot` and `stats` are planned and answer
"not available yet" (exit 64).

## Install

```sh
Rscript -e 'install.packages("remotes"); remotes::install_github("syncytium2/fireflies-r")'
Rscript -e 'fireflies::install_cli()'   # writes ~/.local/bin/fireflies; that folder must be on PATH
```

No install of the command is needed to use it from R: `fireflies::cli(c("check", ...))`
returns the same exit status.

## Use

1. Get a settings file: `fireflies settings-template --out settings.csv`.
2. Edit its `column` values to the export's column names. Required roles: `animal`, `slice`,
   `condition`, `event_count`, and one `metric` row per measure. Optional: `cell` (omit for
   one row per slice), `group`, `condition_order` (a condition applied more than once),
   `series` (separate analyses in one file, such as detectors or streams). Set `reference` on
   the `condition` row (e.g. `baseline`). Each metric needs a `metric_type`: `rate` (0 when
   there are no events), `per_event_size` (missing when there are no events, above 0
   otherwise), `per_event_spread` (missing when there are no events, 0 or more otherwise) or
   `other`. Full format: [docs/input-format.md](docs/input-format.md).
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
  "fireflies_version": "0.0.0.9000", "command": "check", "source": "export.csv",
  "status": "warnings", "level": "cell", "n_rows": 1354,
  "counts": [{"group": "A", "animals": 4, "slices": 6, "cells": 133, "rows": 266}],
  "findings": [{"check": "events vs measures", "severity": "warning",
                "message": "...", "n": 20, "rows": [12, 40, 41], "rows_truncated": true}]
}
```

- `status`: `ok`, `warnings` or `refused`. `severity`: `error`, `warning` or `note`.
- `rows`: data rows numbered from 1 after the header; at most `--max-rows` (default 50; 0 for
  all). `n` is always the full count.
- `cells` is `null` for slice-level data.

## Rules

- fireflies never drops rows. Report findings; leave choices about the data to the person.
- Do not decide recording windows, timing, or which cells or slices to keep from the data.
  Those are made before export.
- The example data in `inst/extdata/demo.csv` are simulated.
