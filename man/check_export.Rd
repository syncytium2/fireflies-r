\name{check_export}
\alias{check_export}
\alias{check_export_file}
\alias{print.fireflies_check}
\alias{format.fireflies_check}
\title{Check an export of event summaries}
\description{
Checks an export against its column settings and reports every problem. No
row is dropped: the checks warn, and the data come back whole.
}
\usage{
check_export(data, settings, labels = NULL, source = NULL)
check_export_file(path, settings, labels = NULL)
\method{print}{fireflies_check}(x, ...)
\method{format}{fireflies_check}(x, max_rows = 8, ...)
}
\arguments{
\item{data}{A data frame, one row per cell (or slice) and condition.}
\item{path}{Path to the export CSV.}
\item{settings}{A settings CSV path, data frame, or \code{read_settings()} result.}
\item{labels}{Optional label renames, applied before checking.}
\item{source}{Optional name of the data's origin, shown in the report.}
\item{x}{A \code{fireflies_check} result.}
\item{max_rows}{How many row numbers to list per finding.}
\item{...}{Passed on.}
}
\details{
Checks: declared columns present; empty IDs; event counts are whole numbers of
0 or more; each measure agrees with the event count according to its type;
values a chosen axis cannot show; nesting (slice IDs reused across animals,
animals in more than one group, cell IDs reused across slices); duplicate rows
for one cell and condition (within one \code{condition_order} and \code{series}, if declared); slices without the reference condition; labels
that differ only in case or spacing; groups with fewer than 3 animals.

Severity \code{error} means the export cannot be read as declared (status
\code{"refused"}). \code{warning} marks rows the figures or models would
mishandle. \code{note} is information.
}
\value{
A list of class \code{fireflies_check}: \code{status} (\code{"ok"},
\code{"warnings"} or \code{"refused"}), \code{findings} (one row per finding,
with the row numbers involved), \code{counts} (animals, slices, cells and rows
per group), \code{level} (\code{"cell"} or \code{"slice"}) and \code{data} (all
rows, renames applied, plus \code{.unit}, a nested unit ID).
}
\examples{
res <- check_export_file(
  system.file("extdata", "demo.csv", package = "fireflies"),
  example_settings())
res
}
