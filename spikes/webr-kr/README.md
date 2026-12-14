# Does Kenward-Roger run in webR? (2026-12-14) — yes

Question: can `lme4` → `pbkrtest` → `afex::mixed(method = "KR")` run in R compiled to
WebAssembly (webR), so fireflies' statistics could run in a visitor's browser with the data
never leaving their machine?

Test: the same script, `fit.R`, in native R and in webR 0.6.1 under Node (`spike.mjs`). Data:
`demo.csv`, the simulated data on the fireflies front page (no recordings). Model:
`y ~ group_id * treatment + (1|mouse_id) + (1 + treatment|slice_id) + (1|roi_id)`, bobyqa,
Kenward-Roger df, then Bonferroni drug-vs-baseline contrasts per group from `emmeans`.

| | native R | webR |
|---|---|---|
| R | 4.5.2 | 4.6.0 |
| lme4 / pbkrtest / afex / emmeans | 2.0.1 / 0.5.5 / 1.5.1 / 2.0.3 | 2.0.6 / 0.5.5 / 1.5.1 / 2.0.4 |
| three fits | 3.8 s | 10.5 s (plus ~21 s one-time package download) |

Results (`native.csv`, `webr.csv`):

- Frequency and amplitude: every df, F, t and p agree to within 1.1e-5 relative.
- Width: up to 1.2% relative difference. Width is a singular fit (an estimate on the boundary),
  and webR has a newer lme4; which of the two causes it was not separated.
- Every significance call at 0.05 is the same.

Rerun: `npm install` here, put `demo.csv` beside the scripts, then
`Rscript -e 'source("fit.R"); fit_all("demo.csv", "native.csv")'` and `node spike.mjs`.

Not tested: a real browser (only Node), memory on a phone, larger data sets.
