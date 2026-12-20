\name{plot_before_after}
\alias{plot_before_after}
\alias{plot_levels}
\alias{summarize_levels}
\title{Figures of nested data: units, middle-level means and group means}
\description{
\code{plot_before_after()} draws, for each group, every bottom-level unit
(cells, horses) as a small dot, each middle-level unit's mean (slices, races)
as a colored dot joined across conditions, and the group mean +/- SE of the
middle-level means in black. \code{plot_levels()} draws the same layers at one
condition with the groups side by side. \code{summarize_levels()} returns the
means behind both.

Nothing is dropped: values above the axis are counted in a small note, and
for rate measures with an event count, the number of empty units (no events,
rate 0) is written as n/N under each condition.
}
\usage{
plot_before_after(data, settings = NULL, measure, compare = NULL,
  axis = NULL, ylabel = NULL, x_labels = NULL, cells = TRUE,
  empty_counts = NULL, shape = NULL, nudge = 0.35, nudge_shift = 0,
  swarm_width = 0.3, swarm_method = "smiley", panel_spacing = NULL,
  x_expand = NULL, hide_xlabels = FALSE, hide_xticks = FALSE,
  hide_facet_titles = FALSE, top_margin = 0.5, left_margin = 0.5,
  font = "sans", font_size = 11, series = NULL)
plot_levels(data, settings = NULL, measure, condition = NULL, axis = NULL,
  ylabel = NULL, cells = TRUE, empty_counts = NULL, shape = NULL,
  nudge = 0.35, swarm_width = 0.3, swarm_method = "smiley",
  panel_spacing = NULL, x_expand = NULL, hide_xlabels = FALSE,
  hide_xticks = FALSE, top_margin = 0.5, left_margin = 0.5,
  font = "sans", font_size = 11, series = NULL)
summarize_levels(data, settings = NULL, measure, compare = NULL,
  series = NULL)
}
\arguments{
\item{data}{A data frame, or the result of \code{check_export()}.}
\item{settings}{Column settings (see \code{read_settings()}); not needed when
\code{data} is a check result.}
\item{measure}{The measure's column name, declared as a \code{metric}.}
\item{compare}{Conditions to show, in order. Default: the reference condition,
then the others as they appear.}
\item{condition}{The one condition \code{plot_levels()} shows. Default: the
reference condition, or the only one.}
\item{axis}{Optional list: \code{scale} (\code{"log"}, \code{"pseudolog"},
\code{"sqrt"} or \code{"linear"}), \code{min}, \code{max}, \code{ticks},
\code{sigma} (the width of the pseudolog axis's linear region). Missing entries
come from the measure type (rate: pseudolog; per-event size: log; per-event
spread: sqrt; other: linear) and the data. Give the same axis to every figure in
a set so they can be compared by eye.}
\item{ylabel}{Y-axis title. Default: the measure's label and unit.}
\item{x_labels}{Condition labels: a function or a named vector.}
\item{cells}{Draw the bottom-level units.}
\item{empty_counts}{Write n/N empty units under each condition. Default: on for
\code{rate} measures when an event count is declared.}
\item{shape}{One point shape for every middle-level unit, or \code{NULL} to
change shape after every twelve colors within a group.}
\item{nudge, nudge_shift}{Offset of the middle-level means from their
condition, and an asymmetry toward the first condition.}
\item{swarm_width, swarm_method}{Spread and arrangement of the small dots
(\code{ggbeeswarm::geom_quasirandom}).}
\item{panel_spacing}{Gap between group panels, in points.}
\item{x_expand}{Padding on each side of a panel, in condition widths.}
\item{hide_xlabels, hide_xticks, hide_facet_titles}{For panels inside a
composed page.}
\item{top_margin, left_margin}{Panel padding, cm.}
\item{font, font_size}{Text family and size. The default \code{"sans"} works on
every graphics device; give \code{"Arial"} where the device has it, as the
lab's manuscript figures do.}
\item{series}{The series to draw. Required when the settings declare a
\code{series} column that holds more than one; series are never pooled.}
}
\details{
Middle-level units are keyed by their top-level unit as well, so slice
\code{s1} in two animals is two slices. Colors are numbered within each group:
Okabe-Ito, then Paul Tol, twelve in all; past twelve the shape changes.

The figures reproduce, layer for layer, the figure code the fireflies author's
lab uses for its manuscript figures.
}
\value{A ggplot object, or for \code{summarize_levels()} a list with
\code{data}, \code{middle} (\code{s_mean}, \code{s_median}) and \code{group}
(\code{g_mean}, \code{g_se}, \code{g_ymin}, \code{g_ymax}, \code{n_middle}).}
\examples{
ex <- function(f) system.file("extdata", f, package = "fireflies")
demo <- read.csv(ex("demo.csv"))
plot_before_after(demo, example_settings(), "freq",
  axis = list(max = 1, ticks = c(0, 0.003, 0.01, 0.03, 0.1, 0.3, 1), sigma = 0.003))
plot_levels(read.csv(ex("races.csv")), ex("races-settings.csv"), "speed_m_s",
  axis = list(min = 14, max = 18))
}
