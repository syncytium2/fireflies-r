# fireflies (R package, in development)

fireflies checks, plots and models calcium-imaging event data recorded as cells within slices
within animals: every cell, every slice and every group on one figure, and mixed models that
treat slices and animals, not cells, as the units that were sampled.

Front page, with example figures on simulated data: https://fireflies.tonydefazio.com

**Status: early development.** What exists:

- **The export checker.** `check_export()` reads an export and a small settings CSV that says
  which column is the animal, slice, cell, condition, group and event count, and what each
  measure is. It reports every problem with the rows involved and drops nothing. Format and
  checks: [`docs/input-format.md`](docs/input-format.md).

  ```r
  # install.packages("remotes"); remotes::install_github("syncytium2/fireflies-r")
  library(fireflies)
  check_export_file(system.file("extdata", "demo.csv", package = "fireflies"),
                    example_settings())
  ```
- [`spikes/webr-kr/`](spikes/webr-kr/): a test showing the statistics (`afex` with
  Kenward-Roger degrees of freedom) run in webR, R compiled to WebAssembly. That is what will let
  fireflies run in a browser with your data staying on your machine.

- **The `fireflies` command.** The same checker from a shell, for people and coding agents:

  ```sh
  Rscript -e 'fireflies::install_cli()'        # writes ~/.local/bin/fireflies
  fireflies settings-template --out settings.csv  # then edit the column names
  fireflies check export.csv --settings settings.csv
  fireflies check export.csv --settings settings.csv --json
  ```

  Exit codes: 0 no warnings, 1 warnings (report written), 2 export refused, 64 usage or
  settings error. `fireflies help check` describes the JSON fields. For coding agents:
  [AGENTS.md](AGENTS.md).

Planned: figures and models, as `fireflies plot` and `fireflies stats` and in R, and a
browser version that loads the same package.

All data in this repository are simulated.

## License

MIT ([LICENSE.md](LICENSE.md)): free to use, modify and share, keeping the copyright notice.
The packages fireflies calls (lme4, afex, pbkrtest, emmeans and others) keep their own
licenses.
