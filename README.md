# fireflies

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25205043.svg)](https://doi.org/10.5281/zenodo.25205043)

Checks for calcium-imaging event data recorded as cells within slices within animals.

Before an export is plotted or modeled, fireflies checks that it says what it should: that
event counts and measures agree, that every cell sits in one slice and every slice in one
animal, that no cell is listed twice, that each slice has a baseline, and that labels are
consistent. It reports every problem with the rows involved and drops nothing. A small
settings file maps your column names to roles, so nothing about one lab's exports is built in.

Output on a copy of the bundled simulated data with three problems planted (line breaks
added):

```
$ fireflies check export.csv --settings settings.csv
fireflies check of export.csv: WARNINGS (1328 rows, cell level)

 group animals slices cells rows
     A       4      6   133  266
     B       3      6   160  320
     C       6      7   201  376
     D       7      7   183  366

WARNING events vs measures: 'amp_median' (per_event_size) should be missing when there
        are no events and above 0 when there are; 3 row(s) disagree with 'n_events'.
        [rows 3, 4, 8]
WARNING conditions: 1 slice(s) have no 'baseline' rows, so they cannot enter a
        before/after comparison: 'C-m03 / C-s03'. [rows 693, 694, ... 26 in all]
WARNING labels: Column 'treatment' has labels that differ only in case or spacing:
        'drug', 'Drug'. They are kept apart. [rows 36, 37, ... 677 in all]

Rows are numbered from 1 after the header. No rows were dropped.
```

Front page, with example figures on simulated data: https://fireflies.tonydefazio.com

## Install

```r
install.packages("remotes")
remotes::install_github("syncytium2/fireflies-r")
```

Requires R 4.1 or later; depends only on base R and jsonlite.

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
check_export_file(system.file("extdata", "demo.csv", package = "fireflies"),
                  example_settings())
```

## Use from a shell, or from a coding agent

```sh
Rscript -e 'fireflies::install_cli()'            # writes ~/.local/bin/fireflies
fireflies settings-template --out settings.csv   # then edit the column names
fireflies check export.csv --settings settings.csv
fireflies check export.csv --settings settings.csv --json
```

Exit codes: 0 no warnings, 1 warnings (report written), 2 export refused, 64 usage or
settings error. `fireflies help check` describes the JSON fields. For coding agents:
[AGENTS.md](AGENTS.md).

## The settings file

One row per column role: `animal`, `slice`, `condition` and `event_count` are required;
`cell`, `group`, `condition_order` and `series` are optional; one `metric` row per measure,
typed `rate`, `per_event_size`, `per_event_spread` or `other`. The type says how a measure
relates to the event count: a rate is 0 when there are no events, an amplitude is missing.
Full format and the list of checks: [docs/input-format.md](docs/input-format.md).

## Status

Version 0.1.0 checks exports. Planned: the figures (every cell, every slice and every group
on one figure) and mixed models that treat slices and animals, not cells, as the sampled
units, as `fireflies plot` and `fireflies stats`; and a browser version that loads the same
package. [`spikes/webr-kr/`](spikes/webr-kr/) shows the planned models (`afex` with
Kenward-Roger degrees of freedom) running in webR, R compiled to WebAssembly, so the browser
version can keep your data on your machine. Changes: [NEWS.md](NEWS.md).

All data in this repository are simulated: `inst/extdata/demo.csv` is made by
[`data-raw/simulate-demo.R`](data-raw/simulate-demo.R) from hand-picked values.

## Citing

DeFazio R (2026). fireflies: checks for calcium-imaging event data from cells nested in
slices and animals. Version 0.1.0. https://doi.org/10.5281/zenodo.25205043

Also in [CITATION.cff](CITATION.cff) and, in R, `citation("fireflies")`. Cite the version you
used; each release has its own DOI on Zenodo.

## License

MIT ([LICENSE.md](LICENSE.md)): free to use, modify and share, keeping the copyright notice.
