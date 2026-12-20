# fireflies for coding agents

fireflies checks data nested three levels deep: cells in slices in animals, horses in races
at racetracks, pupils in classes in schools. It then draws the data and fits mixed models.
Commands: `check`, `stats` and `plot`. `stats` runs `fit_nested()` and `posthoc()`; `plot` runs
`plot_before_after()` or `plot_levels()`. Those two commands and four functions are in the
development version, not in a release, and may change.

## Install

```sh
Rscript -e 'install.packages("remotes"); remotes::install_github("syncytium2/fireflies-r")'
Rscript -e 'fireflies::install_cli()'   # writes ~/.local/bin/fireflies; that folder must be on PATH
```

This installs the development version, which this page describes. It needs R 4.1 or later and
also installs jsonlite, ggplot2, ggbeeswarm, scales, afex, emmeans and lme4. The only release, 0.1.0,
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
4. Model or draw one measure. Both commands run the checks again first:

```sh
fireflies stats export.csv --settings settings.csv --measure freq --json
fireflies plot export.csv --settings settings.csv --measure freq --out freq.pdf --json
```

   `--compare a,b` picks conditions, in recording order. `--series x` is required when the file
   holds several series. `plot` writes .pdf or .png and never overwrites; `--condition a` draws
   one condition. `fireflies help stats` and `fireflies help plot` list every option.

| exit | meaning | what to do |
|---|---|---|
| 0 | no warnings | proceed |
| 1 | warnings from the checks, or messages from the model or figure; the output is complete | read `findings` and `messages`; show them to the person; do not edit their data to silence them |
| 2 | refused: a declared column is not in the file | fix the settings (column names), not the data |
| 64 | usage, settings or model error; message on stderr | fix the command or the settings file |
| 70 | internal error; message on stderr | report it as a bug; do not read it as a result |

Judge success by the exit code. stderr can hold package start-up lines on a good run.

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

`stats` adds `measure`, `series`, `transform`, `conditions`, `groups`, `formula`, `method`, `n`
(rows and units per level), `excluded` (`n` and `rows` not in the model because the value or a
label is missing), `anova` (`term`, `num_df`, `den_df`, `F`, `p`), `contrasts` and `messages`.
Each entry of `contrasts` is one family: `by` is `condition` (groups pooled), `group_condition`
(within each group and within each condition; `within` says which) or `group` (no conditions).
Its `rows` hold `contrast`, `estimate`, `SE`, `lower`, `upper`, `df`, `t` and `p`, adjusted within
that family by `adjust`, on the `scale` of the transform; log10 rows add `ratio` and its limits.

`plot` adds `measure`, `series`, `plot` (`before_after` or `levels`), `out`, `width`, `height`,
`conditions`, `groups`, `axis`, `above_axis` and `below_axis` (values beyond the axis) and
`messages`.

## Rules

- Empty units (a cell or a whole slice with no events, or no value) come back as `empty units`
  warnings. Show them to the person and ask whether to keep them. Pass `--accept-empty` only after
  they say to keep them; if they want them out, they remove the rows from the export.
- `stats` reports every contrast family and chooses none. Do not pick the one with the smaller p;
  ask the person which comparison was planned.
- A "singular fit" message means the data do not support all the random effects asked for. Report
  it; do not change `--random` to make it go away. The bundled `demo.csv` gives one for
  `width_median`. A "failed to converge" message means the results should not be relied on; say so,
  and let the person choose a simpler model.
- Without conditions, `stats` compares groups across `top` units: `group + (1 | top) +
  (1 | middle)`. Do not drop `(1 | top)`; each `middle` unit would then count as a replicate.
- fireflies never drops rows. Report findings; leave choices about the data to the person.
- Do not decide recording windows, timing, or which units to keep from the data. Those are
  made before export.
- The example data in `inst/extdata/` are simulated.
