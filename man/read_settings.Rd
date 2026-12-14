\name{read_settings}
\alias{read_settings}
\alias{example_settings}
\alias{read_labels}
\title{Column settings and label renames}
\description{
Read the settings file that says which column of an export is the animal,
slice, cell, condition, group and event count, and what each measure is.
Mistakes in the settings stop with a message naming the problem.
}
\usage{
read_settings(path)
example_settings()
read_labels(path)
}
\arguments{
\item{path}{A CSV path, or a data frame with the same columns.}
}
\details{
Settings columns: \code{role}, \code{column}, \code{metric_type},
\code{transform}, \code{label}, \code{unit}, \code{reference}.
Roles: \code{animal}, \code{slice}, \code{condition} and \code{event_count} are
required; \code{cell}, \code{group}, \code{condition_order} and \code{series} are optional; give one \code{metric} row
per measure. Metric types: \code{rate}, \code{per_event_size},
\code{per_event_spread}, \code{other}. A blank transform takes the type's
default (\code{sqrt} for rates and spreads, \code{log10} for sizes).

Label renames have columns \code{column}, \code{from}, \code{to}.
}
\value{A data frame (class \code{fireflies_settings} for settings).}
\examples{
example_settings()
}
