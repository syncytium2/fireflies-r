# fireflies

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25205043.svg)](https://doi.org/10.5281/zenodo.25205043)

Checks for data nested three levels deep: cells in slices in animals, horses in races at
racetracks, pupils in classes in schools. The development version also has figures and mixed
models for the same data, in R and from a shell.

Data like these have more rows than independent samples, and an export can go wrong in ways
a spreadsheet hides. Before anything is plotted or modeled, fireflies checks that every unit
sits in exactly one parent, that no unit is listed twice, that each unit has its reference
condition, that labels are spelled consistently, and, for event data, that event counts and
measures agree. It reports every problem with the rows involved and drops nothing. A small
settings file maps your column names to the three levels and names them, so nothing about
one field or lab is built in.

Horse racing (simulated data, bundled as `races.csv`):

```
$ fireflies check races.csv --settings races-settings.csv --max-rows 3
fireflies check of races.csv: OK (381 rows, horse level)

 group racetrack race horse rows
  dirt         4   20   180  180
  turf         4   21   201  201

NOTE    nesting: 6 race ID(s) appear under more than one racetrack: 'R1', 'R2', 'R3',
        'R4', 'R5', 'R6'. Each is read as a different race within its racetrack.
        [rows 1, 2, 3, ... 381 in all]
NOTE    nesting: 12 horse ID(s) appear under more than one race; each is read as a
        different horse within its race.

Rows are numbered from 1 after the header. No rows were dropped.
```

Calcium imaging, on a copy of the bundled simulated data with three problems planted:

```
$ fireflies check export.csv --settings settings.csv --max-rows 3
fireflies check of export.csv: WARNINGS (1328 rows, cell level)

 group animal slice cell rows
     A      4     6  133  266
     B      3     6  160  320
     C      6     7  201  376
     D      7     7  183  366

WARNING events vs measures: 'amp_median' (per_event_size) should be missing when there
        are no events and above 0 when there are; 3 row(s) disagree with 'n_events'.
        [rows 3, 4, 8]
WARNING conditions: 1 slice(s) have no 'baseline' rows, so they cannot be compared with
        'baseline': 'C-m03 / C-s03'. [rows 693, 694, 695, ... 26 in all]
WARNING empty units: 169 of 677 cell(s) have no events in any condition. Decide whether
        to keep them (--accept-empty, or accept_empty = TRUE in R) or to remove them from
        the export. [rows 24, 59, 118, ... 334 in all]
WARNING empty units: 163 of 677 cell(s) have events in one condition and none in another.
        Decide whether to keep them (--accept-empty, or accept_empty = TRUE in R) or to
        remove them from the export. [rows 3, 4, 8, ... 163 in all]
WARNING labels: Column 'treatment' has labels that differ only in case or spacing:
        'Drug', 'drug'. They are kept apart. [rows 36, 37, 38, ... 677 in all]

Rows are numbered from 1 after the header. No rows were dropped.
```

Cells and slices with no events are flagged, not removed: whether they are real silence or
failed recordings is yours to decide. `--accept-empty` records that you are keeping them.

Line breaks are added in both. Front page, with example figures on simulated data:
https://fireflies.tonydefazio.com

## Install

```r
install.packages("remotes")
remotes::install_github("syncytium2/fireflies-r")
```

This installs the development version, which this page describes. Requires R 4.1 or later; also
installs jsonlite, ggplot2, ggbeeswarm, scales, afex and emmeans.

The only release, 0.1.0, checks calcium-imaging data only and requires the roles `animal`,
`slice`, `condition` and `event_count`. To install it:
`remotes::install_github("syncytium2/fireflies-r@v0.1.0")`.

## Use in R

```r
library(fireflies)
res <- check_export_file("export.csv", "settings.csv")
res               # the report
res$status        # "ok", "warnings" or "refused"
res$findings      # one row per finding, with the rows involved
```

Try it on the bundled simulated data:

```r
ex <- function(f) system.file("extdata", f, package = "fireflies")
check_export_file(ex("races.csv"), ex("races-settings.csv"))
check_export_file(ex("demo.csv"), example_settings())
```

## Use from a shell, or from a coding agent

```sh
Rscript -e 'fireflies::install_cli()'            # writes ~/.local/bin/fireflies
fireflies settings-template --out settings.csv   # then edit the column names
fireflies check export.csv --settings settings.csv
fireflies check export.csv --settings settings.csv --json
fireflies stats export.csv --settings settings.csv --measure freq
fireflies plot export.csv --settings settings.csv --measure freq --out freq.pdf
```

`stats` and `plot` run the checks first and take `--json` too. On the bundled races:

```
$ fireflies stats races.csv --settings races-settings.csv --measure speed_m_s
...
fireflies fit: speed_m_s (none), afex::mixed, Kenward-Roger df
  y ~ group + (1 | top) + (1 | middle)
  rows = 381, top = 8, middle = 41, bottom = 381

  term num_df den_df     F       p
 group      1  5.987 6.747 0.04088

Groups (Bonferroni over 1, measured scale):
    contrast estimate     SE   lower    upper    df      t       p
 dirt - turf  -0.4086 0.1573 -0.7937 -0.02349 5.987 -2.598 0.04088
```

Each track has one surface, so the test rests on 8 racetracks, not on 41 races or 381 horses.

Exit codes: 0 no warnings, 1 warnings from the checks or messages from the model (output
written), 2 export refused, 64 usage, settings or model error, 70 internal error.
`fireflies help check`, `help stats` and `help plot` describe the options. For coding agents:
[AGENTS.md](AGENTS.md).

## The settings file

One row per column role. `top` and `middle` are required; `bottom` is optional, for a third
level. Each level row can carry a `label` (`racetrack`, `race`, `horse`) that the report uses.
Also optional: `condition` (repeated measurements of a unit, with a `reference` such as
`baseline`), `condition_order`, `series`, `group` and `event_count`. Give one `metric` row per
measure, typed `rate`, `per_event_size`, `per_event_spread` or `other`; for event data the type
says how a measure relates to the event count (a rate is 0 when there are no events, an
amplitude is missing). The older role names `animal`, `slice` and `cell` still work. Full
format and the list of checks: [docs/input-format.md](docs/input-format.md).

## Status

- **Released (0.1.0):** the checker, for calcium-imaging data.
- **In development (this version):** the checker for any three-level data; in R,
  `plot_before_after()`, `plot_levels()`, `fit_nested()` and `posthoc()`; and
  `fireflies plot` and `fireflies stats`, which run them from a shell. They are not in a release and may change. The figures draw the bottom-level units, the middle-level means and
  the group mean; the top level is not drawn. The default model has a random intercept and
  condition effect for each middle-level unit and no other random effects; the `random`
  argument sets others. Data without conditions get an intercept for each top-level and each
  middle-level unit instead.
- **Planned:** a browser version that loads the same package. [`spikes/webr-kr/`](spikes/webr-kr/) tests mixed models (`afex` with
  Kenward-Roger degrees of freedom) in webR, R compiled to WebAssembly, so the browser version
  can keep your data on your machine.

The example model on the front page was chosen for its simulated design and is not the
package's default. Changes: [NEWS.md](NEWS.md).

All data in this repository are simulated: `inst/extdata/demo.csv` is made by
[`data-raw/simulate-demo.R`](data-raw/simulate-demo.R) and `inst/extdata/races.csv` by
[`data-raw/simulate-races.R`](data-raw/simulate-races.R).

## Citing

DeFazio R (2026). fireflies: checks for calcium-imaging event data from cells nested in
slices and animals. Version 0.1.0. https://doi.org/10.5281/zenodo.25205043

Also in [CITATION.cff](CITATION.cff) and, in R, `citation("fireflies")`. That DOI covers 0.1.0,
the calcium-imaging checker only. The development version has no release or DOI yet; if you used
it, give the commit as well.

## License

MIT ([LICENSE.md](LICENSE.md)): free to use, modify and share, keeping the copyright notice.
