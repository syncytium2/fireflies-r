\name{fit_nested}
\alias{fit_nested}
\alias{posthoc}
\alias{print.fireflies_fit}
\title{Mixed models and pairwise contrasts for nested data}
\description{
\code{fit_nested()} fits a linear mixed model to one measure with
\code{afex::mixed()} and Kenward-Roger degrees of freedom (pbkrtest), with
sum-to-zero contrasts. \code{posthoc()} gives pairwise contrasts from
\code{emmeans}, Bonferroni-adjusted by default.
}
\usage{
fit_nested(data, settings = NULL, measure, compare = NULL,
  fixed = "group * condition", random = "(1 + condition | middle)",
  transform = NULL, condition_levels = NULL, group_levels = NULL)
posthoc(fit, by = c("condition", "group_condition"), adjust = "bonferroni",
  level = 0.95)
\method{print}{fireflies_fit}(x, ...)
}
\arguments{
\item{data}{A data frame, or the result of \code{check_export()}.}
\item{settings}{Column settings; not needed when \code{data} is a check result.}
\item{measure}{The measure's column name.}
\item{compare}{The conditions to model, in recording order. Default: all,
reference first.}
\item{fixed}{Fixed effects, written with the words \code{group} and
\code{condition}.}
\item{random}{Random effects, written with the words \code{top},
\code{middle}, \code{bottom} and \code{condition}. The default gives each
middle-level unit (slice, race) its own intercept and its own condition
effect. \code{"(1 | middle)"} is intercepts only; add \code{"(1 | top)"} or
\code{"(1 | bottom)"} for the other levels.}
\item{transform}{\code{"sqrt"}, \code{"log10"} or \code{"none"}; default from
the settings. Rows whose transformed value is missing or not finite (an
amplitude with no events) are left out of the fit and listed in
\code{excluded}; the data are not changed.}
\item{condition_levels, group_levels}{Factor orders. Contrasts read first level
minus later levels; the default condition order is the reverse of
\code{compare}, so condition contrasts read after minus before.}
\item{fit}{A \code{fit_nested()} result.}
\item{by}{\code{"condition"}: conditions compared with the groups pooled.
\code{"group_condition"}: conditions compared within each group, and groups
within each condition (\code{simple = "each"}).}
\item{adjust}{P-value adjustment across the contrasts of one call.}
\item{level}{Confidence level.}
\item{x}{A \code{fireflies_fit}.}
\item{...}{Ignored.}
}
\details{
Contrasts are on the model scale (square-root units, or log10 units). For a
log10 fit, \code{ratio} and its limits are 10 to the estimate and its limits:
a ratio of geometric means. A square-root contrast has no such
back-transformation and is reported on the square-root scale.

The defaults follow a mixed-model analysis Amanda Gibson wrote for the
author's lab (\code{group * condition + (1 + condition | middle)},
Kenward-Roger df, Bonferroni contrasts). On that lab's data, which are not
public, the package's F tests, df, p-values and contrasts agree with that
analysis to within 2e-5 (relative) in 48 models.

Which contrasts to report (pooled or within group) is a judgment about the F
tests; \code{posthoc()} gives either and decides nothing.
}
\value{\code{fit_nested()}: an object of class \code{fireflies_fit} with
\code{model}, \code{anova} (\code{term}, \code{num_df}, \code{den_df},
\code{F}, \code{p}), \code{formula}, \code{n}, \code{excluded},
\code{levels} and \code{messages} (model warnings, such as a singular fit).
\code{posthoc()}: a data frame with \code{within}, \code{contrast},
\code{estimate}, \code{SE}, \code{lower}, \code{upper}, \code{df}, \code{t},
\code{p}, and for log10 fits \code{ratio}, \code{ratio_lower},
\code{ratio_upper}.}
\references{
Kenward MG, Roger JH (1997). Small sample inference for fixed effects from
restricted maximum likelihood. Biometrics 53:983-997.

Halekoh U, Hojsgaard S (2014). A Kenward-Roger approximation and parametric
bootstrap methods for tests in linear mixed models - the R package pbkrtest.
J Stat Softw 59(9).
}
\examples{
demo <- read.csv(system.file("extdata", "demo.csv", package = "fireflies"))
fit <- fit_nested(demo, example_settings(), "freq")
fit
posthoc(fit)
posthoc(fit, "group_condition")
}
