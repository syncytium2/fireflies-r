# fireflies input format (draft, 2026-12-14)

fireflies reads one table of event summaries: one row per **cell × condition**, with cells
nested in slices and slices nested in animals. A second small file, the **column settings**,
tells fireflies which column is which. Nothing about your lab is built in.

Status: draft. Nothing here is implemented yet. Defined by fireflies; the lab's
interface2 exports are one producer that already fit it.

## The data table (CSV)

Any column names. The settings file maps them to these roles:

| role | required | meaning |
|---|---|---|
| `animal` | yes | animal ID |
| `slice` | yes | slice (or field of view) ID; each slice belongs to one animal |
| `cell` | no | cell / ROI ID; leave out for slice-level data (one row per slice × condition) |
| `condition` | yes | e.g. baseline, drug; `reference` names the comparison level |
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

Every check **warns and keeps the rows**; nothing is dropped silently. A file is refused only
when it cannot be read as this format at all (a required role missing).

1. Required roles present; each named column exists. Lists the columns found.
2. Events and metrics agree, per `metric_type` above. Lists the first offending rows.
3. Nesting: a slice under more than one animal; an animal in more than one group; a cell in
   more than one slice (after nesting). Duplicate cell × condition rows.
4. Conditions: the `reference` level exists; slices lacking the reference or any other
   condition (they cannot enter a before/after model).
5. Labels: levels that differ only in case or spaces (`Drug` vs `drug `).
6. Counts per group: animals, slices, cells. A group with fewer than 3 animals is flagged.

## Not fireflies' job

Recording windows, timing, which cells or slices to keep, dead-cell rejection: decide those
before export. fireflies plots what it receives.
