# fireflies input format (development version)

fireflies reads one table in which each row is a unit nested three levels deep: cells in
slices in animals, horses in races at racetracks, pupils in classes in schools, patients in
wards in hospitals. A second small file, the **column settings**, tells fireflies which column
is which and what to call each level. Nothing about any one field or lab is built in.

The checker (`check_export()`, `fireflies check`) implements everything on this page. The
figure and model functions, and `fireflies plot` and `fireflies stats`, read the same format.

## The data table (CSV)

Any column names. The settings file maps them to these roles:

| role | required | meaning |
|---|---|---|
| `top` | yes | the outermost level: animal, racetrack, school |
| `middle` | yes | the level inside it: slice, race, class; each belongs to one `top` |
| `bottom` | no | the innermost level: cell, horse, pupil; leave it out for two-level data |
| `condition` | no | repeated measurements of the same unit (baseline and drug, before and after); `reference` names the comparison level |
| `condition_order` | no | position of the condition, when one condition is applied more than once (wash-in, wash-out, re-application) |
| `series` | no | separates independent analyses kept in one file (detector, stream, run); rows in different series are never compared or pooled, so figures and models need one chosen |
| `group` | no | a grouping of `top` units (genotype, sex, track surface, school district) |
| `event_count` | no | number of events counted for that row, when the measures are built from events |
| `metric` | at least one | a value to plot and test; one settings row per metric |

The older role names `animal`, `slice` and `cell` are still accepted for `top`, `middle` and
`bottom`.

IDs need only be unique within their parent: race `R1` at two racetracks is two races. fireflies
builds a nested ID itself.

## The column settings (CSV)

Columns: `role, column, metric_type, transform, label, unit, reference`. On the three level
rows, `label` is the word used in messages and counts (`racetrack`, `race`, `horse`); without
one, the column name is used. Examples:
[`columns-example.csv`](../inst/extdata/columns-example.csv) (calcium imaging) and
[`races-settings.csv`](../inst/extdata/races-settings.csv) (horse racing).

`metric_type` says how a metric relates to the event count. It drives both the checks and the
default axis:

| metric_type | when `event_count` is 0 | when `event_count` > 0 | can be 0? | default transform |
|---|---|---|---|---|
| `rate` | must be 0 | must be > 0 | yes | `sqrt` |
| `per_event_size` | must be missing | must be present, > 0 | no | `log10` |
| `per_event_spread` | must be missing | must be present, >= 0 | yes | `sqrt` |
| `other` | not checked | not checked | yes | none |

Without an `event_count`, these rules are not checked and a note says so; the axis checks
still apply. Use `other` for measures not built from events, such as a finish time or a test
score.

`per_event_spread` is for values like the onset spread of a synchronous event, where 0 is a
real, maximal result; a log axis would drop exactly those rows.

Optional label renames: `labels-example.csv` (`column, from, to`). Without it, labels are used
exactly as written.

## What the checker reports

Nothing is dropped: every finding names the rows involved and the data come back whole.
Mistakes in the settings file stop with a message. A file is refused (`error`) only when a
declared column is absent or it has no rows. Otherwise each finding is a `warning` (rows the
figures or models would mishandle, or a sign of a broken export) or a `note`.

| check | severity | what it looks for |
|---|---|---|
| columns | error | a declared column is not in the file; lists the columns found |
| ids | warning | empty IDs at any level, or empty condition or group labels |
| event counts | warning | event count missing, negative or not a whole number |
| event counts | note | no event count declared, so event-based measures are not checked against one |
| measures | warning | text that is not a number in a measure column |
| events vs measures | warning | a measure that disagrees with the event count, per `metric_type` |
| axis | warning | values the chosen transform cannot show (0 or below on `log10`) |
| nesting | warning | a `top` unit in more than one group |
| nesting | note | `middle` IDs reused across `top` units, or `bottom` IDs reused across `middle` units; each is read within its parent |
| duplicates | warning | the same unit more than once, in the same condition, `condition_order` and `series` where those are declared |
| series | note | how many series the file holds |
| conditions | warning | the reference condition is absent, or a `middle` unit has no reference rows (it cannot be compared with the reference) |
| conditions | note | `middle` units with only reference rows; no reference declared |
| empty units | warning | `bottom` units with no events in any condition, or in some; `middle` units with no events; `middle` units with no value for a measure. A note once you accept them (`--accept-empty`) |
| labels | warning | condition or group labels that differ only in case or spacing (`Drug`, `drug `) |
| labels | note | renames applied from the labels file |
| counts | note | a group with fewer than 3 `top` units |

The report also counts the units at each level, and the rows, per group.

## Empty units

A cell with no events has a rate of 0 and no amplitude, so it lowers a mean rate and is absent
from a mean amplitude. A slice with no events anywhere has no amplitude at all and leaves that
comparison. Whether such units are real silence or failed recordings is not in the table, so
fireflies flags them and you decide: keep them (`--accept-empty`, or `accept_empty = TRUE` in R)
or remove their rows before export. Without an `event_count`, a unit is empty when its rates are
0 and its per-event measures are missing.

## Not fireflies' job

Recording windows, timing, which units to keep, rejecting bad units: decide those before
export. fireflies checks what it receives.
