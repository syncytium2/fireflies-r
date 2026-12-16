# fit_nested() and posthoc(): linear mixed models for nested data, with
# Kenward-Roger degrees of freedom (afex::mixed, pbkrtest), and Bonferroni-
# adjusted pairwise contrasts from emmeans.
#
# The defaults follow the analysis written for the author's lab's pairs5
# manuscript by Amanda Gibson (fixed effects group x condition; a random
# intercept and condition slope per middle-level unit; sum-to-zero contrasts;
# the measure's transform applied before fitting; contrasts on the model scale,
# log10 contrasts also back-transformed to ratios). Everything is an argument.

.ff_transform <- function(tr) switch(tr,
  sqrt = sqrt, log10 = log10, none = identity,
  stop("unknown transform '", tr, "'", call. = FALSE))

#' Fit a linear mixed model to nested data
#'
#' @inheritParams summarize_levels
#' @param compare The conditions to model, in recording order (before, then
#'   after). Default: all, reference first.
#' @param fixed Fixed effects, written with the words \code{group} and
#'   \code{condition}. Default \code{"group * condition"}.
#' @param random Random effects, written with the words \code{top},
#'   \code{middle}, \code{bottom} and \code{condition}. Default
#'   \code{"(1 + condition | middle)"}: an intercept and a condition effect per
#'   middle-level unit.
#' @param transform \code{"sqrt"}, \code{"log10"} or \code{"none"}. Default: the
#'   measure's transform in the settings.
#' @param condition_levels Factor order of the conditions in the model, which
#'   sets the direction of every contrast (first minus later ones). Default: the
#'   reverse of \code{compare}, so contrasts read after minus before.
#' @param group_levels Factor order of the groups. Default: as they appear.
#' @return An object of class \code{fireflies_fit}: \code{model} (the
#'   \code{afex::mixed} fit), \code{anova} (F tests with Kenward-Roger df),
#'   \code{formula}, \code{n} (rows, units per level), \code{excluded} (rows
#'   left out because the transformed value is missing or not finite, such as
#'   an amplitude with no events) and the arguments used.
fit_nested <- function(data, settings = NULL, measure, compare = NULL,
                       fixed = "group * condition",
                       random = "(1 + condition | middle)",
                       transform = NULL, condition_levels = NULL, group_levels = NULL) {
  for (p in c("afex", "emmeans"))
    if (!requireNamespace(p, quietly = TRUE))
      stop("fit_nested() needs the '", p, "' package: install.packages('", p, "')",
           call. = FALSE)
  sm <- summarize_levels(data, settings, measure, compare)
  d <- sm$data; s <- sm$settings
  m <- .ff_metric(s, measure)
  if (is.null(transform)) transform <- m$transform
  col <- function(r) { v <- s$column[s$role == r]; if (length(v)) v else NULL }

  y <- suppressWarnings(.ff_transform(transform)(d$.y))
  ok <- is.finite(y)
  md <- data.frame(y = y, group = as.character(d$.group), condition = as.character(d$.x),
                   middle = d$.middle,
                   top = factor(d[[col("top")]]),
                   stringsAsFactors = FALSE)
  if (!is.null(col("bottom")))
    md$bottom <- factor(paste(d$.middle, d[[col("bottom")]], sep = " / "))
  md <- md[ok, , drop = FALSE]
  if (is.null(condition_levels)) condition_levels <- rev(levels(d$.x))
  if (is.null(group_levels)) group_levels <- levels(droplevels(d$.group))
  md$condition <- factor(md$condition, levels = intersect(condition_levels, md$condition))
  md$group     <- factor(md$group, levels = intersect(group_levels, md$group))
  md$middle    <- droplevels(md$middle)

  terms_used <- all.vars(stats::as.formula(paste("~", fixed, "+", gsub("\\|", "+", random))))
  bad <- setdiff(terms_used, names(md))
  if (length(bad)) stop("unknown term(s) in fixed or random: ", paste(bad, collapse = ", "),
                        ". Use group, condition, top, middle, bottom.", call. = FALSE)
  if ("group" %in% terms_used && nlevels(md$group) < 2)
    stop("only one group in the data; drop 'group' from fixed", call. = FALSE)

  f <- stats::as.formula(paste("y ~", fixed, "+", random))
  old <- options(contrasts = c("contr.sum", "contr.poly")); on.exit(options(old))
  msgs <- character(0)
  fit <- withCallingHandlers(
    afex::mixed(f, data = md, method = "KR", progress = FALSE),
    warning = function(w) { msgs <<- c(msgs, conditionMessage(w)); invokeRestart("muffleWarning") },
    message = function(e) { msgs <<- c(msgs, trimws(conditionMessage(e))); invokeRestart("muffleMessage") })
  an <- as.data.frame(fit$anova_table)
  an <- data.frame(term = rownames(an), num_df = an[["num Df"]], den_df = an[["den Df"]],
                   F = an$F, p = an[["Pr(>F)"]], row.names = NULL)
  n <- c(rows = nrow(md), top = nlevels(droplevels(md$top)), middle = nlevels(md$middle))
  if (!is.null(md$bottom)) n["bottom"] <- nlevels(droplevels(md$bottom))
  structure(list(model = fit, anova = an, formula = deparse(f), n = n,
                 excluded = which(!ok), transform = transform, measure = measure,
                 levels = list(condition = levels(md$condition), group = levels(md$group)),
                 messages = unique(msgs), settings = s),
            class = "fireflies_fit")
}

#' @export
print.fireflies_fit <- function(x, ...) {
  cat(sprintf("fireflies fit: %s (%s), afex::mixed, Kenward-Roger df\n",
              x$measure, x$transform))
  cat(" ", x$formula, "\n")
  cat(sprintf("  %s\n", paste(names(x$n), x$n, sep = " = ", collapse = ", ")))
  if (length(x$excluded)) cat(sprintf(
    "  %d row(s) not in the fit: the transformed value is missing or not finite.\n",
    length(x$excluded)))
  cat("\n"); print(x$anova, row.names = FALSE, digits = 4)
  if (length(x$messages)) cat("\nModel messages:\n", paste0("  ", x$messages, "\n"), sep = "")
  invisible(x)
}

#' Pairwise contrasts after a nested fit
#'
#' @param fit A \code{fit_nested()} result.
#' @param by \code{"condition"}: conditions compared with groups pooled
#'   (\code{emmeans(~ condition)}). \code{"group_condition"}: conditions compared
#'   within each group and groups within each condition
#'   (\code{emmeans(~ group * condition)}, \code{simple = "each"}).
#' @param adjust P-value adjustment across the contrasts in one call
#'   (\code{emmeans} names; default \code{"bonferroni"}).
#' @param level Confidence level.
#' @return A data frame: \code{within} (the group or condition held fixed, or
#'   \code{NA}), \code{contrast}, \code{estimate}, \code{SE}, \code{lower},
#'   \code{upper} (all on the model scale), \code{df}, \code{t}, \code{p}; for a
#'   log10 fit also \code{ratio}, \code{ratio_lower}, \code{ratio_upper}
#'   (10 to the estimate and its limits: a ratio of geometric means).
posthoc <- function(fit, by = c("condition", "group_condition"), adjust = "bonferroni",
                    level = 0.95) {
  if (!inherits(fit, "fireflies_fit")) stop("fit must come from fit_nested()", call. = FALSE)
  by <- match.arg(by)
  spec <- if (by == "condition") ~ condition else ~ group * condition
  em <- suppressMessages(emmeans::emmeans(fit$model, spec))
  pr <- emmeans::contrast(em, "pairwise", simple = "each", combine = TRUE, adjust = adjust)
  t <- as.data.frame(summary(pr, infer = c(TRUE, TRUE), level = level))
  within <- if (by == "condition") rep(NA_character_, nrow(t)) else
    ifelse(as.character(t$condition) != ".", as.character(t$condition), as.character(t$group))
  out <- data.frame(within = within, contrast = as.character(t$contrast),
                    estimate = t$estimate, SE = t$SE, lower = t$lower.CL, upper = t$upper.CL,
                    df = t$df, t = t$t.ratio, p = t$p.value, stringsAsFactors = FALSE)
  if (identical(fit$transform, "log10")) {
    out$ratio <- 10^out$estimate; out$ratio_lower <- 10^out$lower; out$ratio_upper <- 10^out$upper
  }
  attr(out, "adjust") <- adjust
  out
}
