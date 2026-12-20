\name{check_export}
\alias{check_export}
\alias{check_export_file}
\alias{print.fireflies_check}
\alias{format.fireflies_check}
\title{Check an export of three-level nested data}
\description{
Checks an export against its column settings and reports every problem. No
row is dropped: the checks warn, and the data come back whole.
}
\usage{
check_export(data, settings, labels = NULL, source = NULL,
  accept_empty = FALSE)
check_export_file(path, settings, labels = NULL, accept_empty = FALSE)
\method{print}{fireflies_check}(x, ...)
\method{format}{fireflies_check}(x, max_rows = 8, ...)
}
\arguments{
\item{data}{A data frame, one row per unit at the lowest level (and condition,
if declared).}
\item{path}{Path to the export CSV.}
\item{settings}{A settings CSV path, data frame, or \code{read_settings()} result.}
\item{labels}{Optional label renames, applied before checking.}
\item{source}{Optional name of the data's origin, shown in the report.}
\item{accept_empty}{\code{TRUE} once you have decided to keep empty units: they
are then reported as notes, not warnings.}
\item{x}{A \code{fireflies_check} result.}
\item{max_rows}{How many row numbers to list per finding.}
\item{...}{Passed on.}
}
\details{
Checks: declared columns present; empty IDs; if an event count is declared,
event counts are whole numbers of 0 or more and each measure agrees with the
event count according to its type; values a chosen axis cannot show; nesting
(middle-level IDs reused across top-level units, top-level units in more than
one group, bottom-level IDs reused across middle-level units); duplicate rows
for one unit (within one condition, \code{condition_order} and \code{series},
where declared); middle-level units without the reference condition; empty units; labels
that differ only in case or spacing; groups with fewer than 3 top-level units.
Messages name the levels by their labels.

An empty unit has no events (or, without an event count, rates of 0 and no
per-event value). Bottom-level units empty in every condition, those empty in
some, middle-level units with no events, and middle-level units with no value
for a measure are separate findings, each with its rows. Keeping them or
removing them before export is your decision; nothing is removed here.

Severity \code{error} means the export cannot be read as declared (status
\code{"refused"}). \code{warning} marks rows the figures or models would
mishandle. \code{note} is information.
}
\value{
A list of class \code{fireflies_check}: \code{status} (\code{"ok"},
\code{"warnings"} or \code{"refused"}), \code{findings} (one row per finding,
with the row numbers involved), \code{counts} (distinct units at the
\code{top}, \code{middle} and \code{bottom} levels, and rows, per group),
\code{levels} (each level's label), \code{level} (the lowest level's label) and
\code{data} (all rows, renames applied, plus \code{.unit}, a nested unit ID).
}
\examples{
ex <- function(f) system.file("extdata", f, package = "fireflies")
check_export_file(ex("races.csv"), ex("races-settings.csv"))
res <- check_export_file(ex("demo.csv"), example_settings())
res
}
