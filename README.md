# fireflies (R package, in development)

fireflies checks, plots and models calcium-imaging event data recorded as cells within slices
within animals: every cell, every slice and every group on one figure, and mixed models that
treat slices and animals, not cells, as the units that were sampled.

Front page, with example figures on simulated data: https://fireflies.tonydefazio.com

**Status: nothing here is installable yet.** What exists:

- [`docs/input-format.md`](docs/input-format.md): the draft input format. One table of event
  summaries plus a small settings CSV that says which column is which.
- [`spikes/webr-kr/`](spikes/webr-kr/): a test showing the statistics (`afex` with
  Kenward-Roger degrees of freedom) run in webR, R compiled to WebAssembly. That is what will let
  fireflies run in a browser with your data staying on your machine.

Planned: the export checker, the figures and the models as an R package, a command-line tool
over them, and a browser version that loads the same package.

All data in this repository are simulated.

## License

MIT ([LICENSE.md](LICENSE.md)): free to use, modify and share, keeping the copyright notice.
The packages fireflies calls (lme4, afex, pbkrtest, emmeans and others) keep their own
licenses.
