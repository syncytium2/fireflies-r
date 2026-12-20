# fit_nested() and posthoc(): linear mixed models for nested data, with
# Kenward-Roger degrees of freedom (afex::mixed, pbkrtest), and Bonferroni-
# adjusted pairwise contrasts from emmeans.
#
# The defaults: fixed effects group x condition; random intercepts for every level
# and a condition slope per middle-level unit; sum-to-zero contrasts; the measure's transform
# applied before fitting; contrasts on the model scale, with log10 contrasts also
# back-transformed to ratios. Everything is an argument.

.ff_transform <- function(tr) switch(tr,
  sqrt = sqrt, log10 = log10, none = identity,
  .ff_stop("unknown transform '", tr, "'", call. = FALSE))

.ff_deparse <- function(f) paste(trimws(deparse(f, width.cutoff = 500L)), collapse = " ")

# Default random effects: the full nesting, less any term these data cannot
# support by design. A level is left out when it cannot be told apart from the level
# above it or from the residual. That depends only on which rows exist, never on how
# a fit turns out: a singular or unconverged fit is reported, not simplified.
.ff_default_random <- function(md) {
  top <- nlevels(md$middle) > nlevels(droplevels(md$top))
  if (nlevels(md$condition) < 2) {
    if (!top) return("(1 | top)")
    return(if (anyDuplicated(md$middle)) "(1 | top) + (1 | middle)" else "(1 | top)")
  }
  slope  <- anyDuplicated(md[c("middle", "condition")]) > 0
  bottom <- !is.null(md$bottom) && anyDuplicated(md$bottom) > 0 &&
    nlevels(droplevels(md$bottom)) > nlevels(md$middle)
  paste(c(if (top) "(1 | top)", if (slope) "(1 + condition | middle)" else "(1 | middle)",
          if (bottom) "(1 | bottom)"), collapse = " + ")
}

#' Fit a linear mixed model to nested data
#'
#' @inheritParams summarize_levels
#' @param compare The conditions to model, in recording order (before, then
#'   after). Default: all, reference first.
#' @param fixed Fixed effects, written with the words \code{group} and
#'   \code{condition}. Default \code{"group * condition"}, or the one of the two
#'   that has at least two levels in the data.
#' @param random Random effects, written with the words \code{top},
#'   \code{middle}, \code{bottom} and \code{condition}. Default
#'   \code{"(1 | top) + (1 + condition | middle) + (1 | bottom)"}: an
#'   intercept for each unit at every level, and a condition effect per middle-level
#'   unit. Terms the data cannot support by design are left out of the default; see
#'   \code{.ff_default_random}.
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
                       random = "(1 | top) + (1 + condition | middle) + (1 | bottom)",
                       transform = NULL, condition_levels = NULL, group_levels = NULL,
                       series = NULL) {
  default_fixed <- missing(fixed); default_random <- missing(random)
  for (p in c("afex", "emmeans"))
    if (!requireNamespace(p, quietly = TRUE))
      .ff_stop("fit_nested() needs the '", p, "' package: install.packages('", p, "')",
           call. = FALSE)
  sm <- summarize_levels(data, settings, measure, compare, series)
  d <- sm$data; s <- sm$settings
  m <- .ff_metric(s, measure)
  if (is.null(transform)) transform <- m$transform
  col <- function(r) { v <- s$column[s$role == r]; if (length(v)) v else NULL }

  y <- suppressWarnings(.ff_transform(transform)(d$.y))
  ids <- c(col("top"), col("middle"), col("bottom"), col("group"))
  ok <- is.finite(y) & !Reduce(`|`, lapply(ids, function(i) .blank(as.character(d[[i]]))))
  if (!any(ok)) .ff_stop("no row of '", measure, "' can be modeled: the ", transform,
                         " value or a level's label is missing in every row")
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

  if (default_fixed) {
    has <- c(group = nlevels(md$group) > 1, condition = nlevels(md$condition) > 1)
    if (!any(has)) .ff_stop("nothing to compare: the rows hold one group and one condition")
    fixed <- if (all(has)) "group * condition" else names(has)[has]
  }
  if (default_random) random <- .ff_default_random(md)
  f <- tryCatch(stats::as.formula(paste("y ~", fixed, "+", random)), error = function(e)
    .ff_stop("cannot read the model 'y ~ ", fixed, " + ", random, "'"))
  fixed_terms <- tryCatch(all.vars(stats::as.formula(paste("~", fixed))),
                          error = function(e) .ff_stop("cannot read fixed '", fixed, "'"))
  terms_used <- setdiff(all.vars(f), "y")
  bad <- setdiff(terms_used, names(md))
  if (length(bad)) .ff_stop("unknown term(s) in fixed or random: ", paste(bad, collapse = ", "),
                        ". Use group, condition, top, middle, bottom.", call. = FALSE)
  if ("group" %in% terms_used && nlevels(md$group) < 2)
    .ff_stop("only one group in the data; drop 'group' from fixed", call. = FALSE)

  if ("condition" %in% terms_used && nlevels(md$condition) < 2)
    .ff_stop("only one condition in the data; drop 'condition' from fixed and random")
  if (!grepl("|", random, fixed = TRUE))
    .ff_stop("random needs at least one term such as (1 | middle)")

  old <- options(contrasts = c("contr.sum", "contr.poly")); on.exit(options(old))
  msgs <- sm$notes
  fit <- withCallingHandlers(
    tryCatch(afex::mixed(f, data = md, method = "KR", progress = FALSE,
                         # lme4's default optimizer can stop short on nested models.
                         control = lme4::lmerControl(optimizer = "bobyqa")),
             error = function(e) .ff_stop("the model ", .ff_deparse(f), " could not be fitted: ",
                                          conditionMessage(e))),
    warning = function(w) { msgs <<- c(msgs, conditionMessage(w)); invokeRestart("muffleWarning") },
    message = function(e) { msgs <<- c(msgs, trimws(conditionMessage(e))); invokeRestart("muffleMessage") })
  an <- as.data.frame(fit$anova_table)
  an <- data.frame(term = rownames(an), num_df = an[["num Df"]], den_df = an[["den Df"]],
                   F = an$F, p = an[["Pr(>F)"]], row.names = NULL)
  n <- c(rows = nrow(md), top = nlevels(droplevels(md$top)), middle = nlevels(md$middle))
  if (!is.null(md$bottom)) n["bottom"] <- nlevels(droplevels(md$bottom))
  structure(list(model = fit, anova = an, formula = .ff_deparse(f), n = n,
                 excluded = sort(c(d$.row[!ok], sm$unlabeled)),
                 fixed_terms = fixed_terms, series = series, transform = transform, measure = measure,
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
    "  %d row(s) not in the fit: the transformed value or a label is missing.\n",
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
#'   \code{"group"}: groups compared with conditions pooled, the default for a
#'   model without conditions.
#' @param adjust P-value adjustment across the contrasts in one call
#'   (\code{emmeans} names; default \code{"bonferroni"}).
#' @param level Confidence level.
#' @return A data frame: \code{within} (the group or condition held fixed, or
#'   \code{NA}), \code{contrast}, \code{estimate}, \code{SE}, \code{lower},
#'   \code{upper} (all on the model scale), \code{df}, \code{t}, \code{p}; for a
#'   log10 fit also \code{ratio}, \code{ratio_lower}, \code{ratio_upper}
#'   (10 to the estimate and its limits: a ratio of geometric means).
posthoc <- function(fit, by = c("condition", "group_condition", "group"), adjust = "bonferroni",
                    level = 0.95) {
  if (!inherits(fit, "fireflies_fit")) .ff_stop("fit must come from fit_nested()", call. = FALSE)
  if (missing(by) && !"condition" %in% fit$fixed_terms) by <- "group"
  by <- match.arg(by)
  absent <- setdiff(strsplit(by, "_", fixed = TRUE)[[1]], fit$fixed_terms)
  if (length(absent)) .ff_stop("the model has no fixed effect of ", paste(absent, collapse = " or "),
                               ", so by = \"", by, "\" has nothing to compare")
  spec <- switch(by, condition = ~ condition, group = ~ group, ~ group * condition)
  # emmeans drops Kenward-Roger df above 3000 rows unless told otherwise.
  em <- suppressMessages(emmeans::emmeans(fit$model, spec, lmer.df = "kenward-roger",
                                          pbkrtest.limit = fit$n[["rows"]] + 1))
  pr <- emmeans::contrast(em, "pairwise", simple = "each", combine = TRUE, adjust = adjust)
  t <- as.data.frame(summary(pr, infer = c(TRUE, TRUE), level = level))
  within <- if (by != "group_condition") rep(NA_character_, nrow(t)) else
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
