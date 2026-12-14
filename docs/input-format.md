# fireflies input format (draft, 2026-12-14)

fireflies reads one table of event summaries: one row per **cell × condition**, with cells
nested in slices and slices nested in animals. A second small file, the **column settings**,
tells fireflies which column is which. Nothing about your lab is built in.

Status: draft. The checker is implemented (`check_export()`); figures and models are not yet.
The format is defined by fireflies; the lab's interface2 exports are one producer that already
fits it.

## The data table (CSV)

Any column names. The settings file maps them to these roles:

| role | required | meaning |
|---|---|---|
| `animal` | yes | animal ID |
| `slice` | yes | slice (or field of view) ID; each slice belongs to one animal |
| `cell` | no | cell / ROI ID; leave out for slice-level data (one row per slice × condition) |
| `condition` | yes | e.g. baseline, drug; `reference` names the comparison level |
| `condition_order` | no | position of the condition in the recording, when one condition is applied more than once (wash-in, wash-out, re-application) |
| `series` | no | separates independent analyses kept in one file (detector, stream, run); rows in different series are never compared or pooled |
| `group` | no | between-animal group (genotype, sex, treatment arm, ...) |
| `event_count` | yes | number of events detected for that row |
| `metric` | at least one | a value to plot and test; one settings row per metric |

Cell IDs need only be unique within a slice; fireflies builds a nested ID itself.

## The column settings (CSV)

Columns: `role, column, metric_type, transform, label, unit, reference`. Example:
[`inst/extdata/columns-example.csv`](../inst/extdata/columns-example.csv).

`metric_type` says how a metric relates to the event count. It drives both the checks and the
default axis:

| metric_type | when `event_count` is 0 | when `event_count` > 0 | can be 0? | default transform |
|---|---|---|---|---|
| `rate` | must be 0 | must be > 0 | yes | `sqrt` |
| `per_event_size` | must be missing | must be present, > 0 | no | `log10` |
| `per_event_spread` | must be missing | must be present, >= 0 | yes | `sqrt` |
| `other` | not checked | not checked | yes | none |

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
| ids | warning | empty animal, slice, cell, condition or group IDs |
| event counts | warning | event count missing, negative or not a whole number |
| measures | warning | text that is not a number in a measure column |
| events vs measures | warning | a measure that disagrees with the event count, per `metric_type` |
| axis | warning | values the chosen transform cannot show (0 or below on `log10`) |
| nesting | warning | an animal in more than one group |
| nesting | note | slice IDs reused across animals, or cell IDs reused across slices; each is read within its parent |
| duplicates | warning | the same cell (or slice) and condition more than once, at the same `condition_order` and in the same `series` if declared |
| series | note | how many series the file holds |
| conditions | warning | the reference condition is absent, or a slice has no reference rows (it cannot enter a before/after comparison) |
| conditions | note | slices with only reference rows; no reference declared |
| labels | warning | condition or group labels that differ only in case or spacing (`Drug`, `drug `) |
| labels | note | renames applied from the labels file |
| counts | note | a group with fewer than 3 animals |

The report also counts animals, slices, cells and rows per group.

## Not fireflies' job

Recording windows, timing, which cells or slices to keep, dead-cell rejection: decide those
before export. fireflies plots what it receives.
