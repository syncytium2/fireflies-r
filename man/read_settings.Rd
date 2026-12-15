\name{read_settings}
\alias{read_settings}
\alias{example_settings}
\alias{read_labels}
\title{Column settings and label renames}
\description{
Read the settings file that says which columns of an export hold the three
nested levels (for example animal, slice and cell, or racetrack, race and
horse), the condition, group and event count, and what each measure is.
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
Roles: \code{top} and \code{middle} are required; \code{bottom},
\code{condition}, \code{condition_order}, \code{group}, \code{series} and
\code{event_count} are optional; give one \code{metric} row per measure. On the
level rows, \code{label} names the level in messages; without one, the column
name is used. \code{animal}, \code{slice} and \code{cell} are accepted for
\code{top}, \code{middle} and \code{bottom}, and become their labels. Metric types: \code{rate}, \code{per_event_size},
\code{per_event_spread}, \code{other}. A blank transform takes the type's
default (\code{sqrt} for rates and spreads, \code{log10} for sizes).

Label renames have columns \code{column}, \code{from}, \code{to}.
}
\value{A data frame (class \code{fireflies_settings} for settings).}
\examples{
example_settings()
read_settings(system.file("extdata", "races-settings.csv", package = "fireflies"))
}
