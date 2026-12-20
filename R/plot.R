# plot_before_after(): nested data on one figure (the top level is not drawn). Bottom-level
# units as a swarm of small dots, middle-level means as larger colored dots
# joined across conditions, and the group mean +/- SE of the middle-level means
# in black. One panel per group. Nothing is dropped: values above the axis are
# counted in a note, and empty units (no events) can be counted under each
# condition.

# An expected problem with the request or its settings, as opposed to a bug: cli()
# exits 64 for these and 70 for any other error.
.ff_stop <- function(..., call. = FALSE)
  stop(structure(class = c("fireflies_error", "error", "condition"),
                 list(message = paste0(...), call = NULL)))

# The data and settings behind every figure and model. Stops when a declared
# column is absent (a missing level would otherwise merge units) or when the file
# holds several series and none was chosen (they would otherwise be pooled).
# .row is the row number in the data as given.
#' @noRd
.ff_data <- function(data, settings, measure = NULL, series = NULL) {
  if (inherits(data, "fireflies_check")) {
    s <- data$settings; d <- data$data
  } else {
    s <- if (inherits(settings, "fireflies_settings")) settings else read_settings(settings)
    if (!is.data.frame(data)) .ff_stop("data must be a data frame or a check_export() result")
    d <- data
  }
  metrics <- s$column[s$role == "metric"]
  if (!is.null(measure) && !(length(measure) == 1 && measure %in% metrics))
    .ff_stop("'", paste(measure, collapse = ", "), "' is not a metric in the settings. Metrics: ",
             paste(metrics, collapse = ", "))
  need <- c(s$column[s$role != "metric"], measure)
  miss <- setdiff(need, names(d))
  if (length(miss)) .ff_stop("declared column(s) not in the data: ", paste(miss, collapse = ", "))
  if (!nrow(d)) .ff_stop("the data have no rows")
  d$.row <- seq_len(nrow(d))

  scol <- .col(s, "series")
  if (is.null(scol)) {
    if (!is.null(series)) .ff_stop("a series was given, but the settings declare no 'series' column")
  } else {
    v <- as.character(d[[scol]])
    found <- unique(v[!.blank(v)])
    if (is.null(series)) {
      if (length(unique(v)) > 1) .ff_stop(
        "'", scol, "' holds ", length(unique(v)), " series, which are never pooled; choose one: ",
        paste(found, collapse = ", "))
    } else {
      if (length(series) != 1 || !series %in% found) .ff_stop(
        "series '", paste(series, collapse = ", "), "' is not in '", scol, "'. Series found: ",
        paste(found, collapse = ", "))
      d <- d[v %in% series, , drop = FALSE]
    }
  }
  list(d = d, s = s)
}

# Notes about rows that a figure or model combines: one condition applied more
# than once to a unit (role condition_order).
.ff_repeat_note <- function(d, s) {
  ocol <- .col(s, "condition_order"); ccol <- .col(s, "condition")
  if (is.null(ocol) || is.null(ccol)) return(character(0))
  n <- tapply(as.character(d[[ocol]]), list(paste(d$.middle, d$.x, sep = " | ")),
              function(v) length(unique(v)))
  if (!any(n > 1)) return(character(0))
  sprintf(paste0("%d middle-level unit and condition pair(s) have the condition at more than one ",
                 "'%s'; those applications are combined as one condition."), sum(n > 1), ocol)
}

#' Middle-level and group summaries of one measure
#'
#' @param data A data frame, or the result of \code{check_export()}.
#' @param settings Column settings (ignored when \code{data} is a check result).
#' @param measure The measure's column name.
#' @param compare Conditions to include, in plotting order. Default: the
#'   reference condition first, then the others in the order they appear.
#' @param series The series to use. Required when the settings declare a
#'   \code{series} column that holds more than one; series are never pooled.
#' @return A list: \code{data} (the rows used, with \code{.x}, \code{.middle},
#'   \code{.group} and \code{.y}), \code{middle} (one row per middle-level unit
#'   and condition: \code{s_mean}, \code{s_median}) and \code{group} (one row per
#'   group and condition: \code{g_mean}, \code{g_se}, \code{g_ymin},
#'   \code{g_ymax}, \code{n_middle}).
summarize_levels <- function(data, settings = NULL, measure, compare = NULL,
                             series = NULL) {
  x <- .ff_data(data, settings, measure, series); d <- x$d; s <- x$s
  col <- function(r) { v <- s$column[s$role == r]; if (length(v)) v else NULL }
  ccol <- col("condition")
  cond <- if (is.null(ccol)) rep("all", nrow(d)) else as.character(d[[ccol]])
  if (is.null(compare)) {
    lv  <- unique(cond[!.blank(cond)])
    ref <- if (is.null(ccol)) NA else s$reference[s$role == "condition"]
    compare <- if (!is.na(ref) && ref %in% lv) c(ref, setdiff(lv, ref)) else lv
  }
  if (anyDuplicated(compare)) .ff_stop("a condition is listed twice in compare")
  miss <- setdiff(compare, cond)
  if (length(miss)) .ff_stop("condition(s) not in the data: ", paste(miss, collapse = ", "),
                         call. = FALSE)
  unlabeled <- d$.row[.blank(cond)]
  keep <- cond %in% compare
  d <- d[keep, , drop = FALSE]; cond <- cond[keep]
  gcol <- col("group")
  d$.group  <- factor(if (is.null(gcol)) "all" else as.character(d[[gcol]]))
  d$.middle <- factor(paste(d[[col("top")]], d[[col("middle")]], sep = " / "))
  d$.x      <- factor(cond, levels = compare)
  d$.y      <- suppressWarnings(as.numeric(as.character(d[[measure]])))
  ec <- col("event_count")
  d$.empty  <- if (is.null(ec)) NA else
    suppressWarnings(as.numeric(d[[ec]])) == 0 & !is.na(d$.y) & d$.y == 0

  mid <- stats::aggregate(list(.y = d$.y),
                          by = list(.group = d$.group, .middle = d$.middle, .x = d$.x),
                          FUN = function(v) c(mean = mean(v, na.rm = TRUE),
                                              median = stats::median(v, na.rm = TRUE)))
  mid <- data.frame(mid[c(".group", ".middle", ".x")],
                    s_mean = mid$.y[, "mean"], s_median = mid$.y[, "median"])
  mid <- mid[order(mid$.group, mid$.middle, mid$.x), ]
  grp <- do.call(rbind, lapply(split(mid, list(mid$.group, mid$.x), drop = TRUE), function(m)
    data.frame(.group = m$.group[1], .x = m$.x[1],
               g_mean = mean(m$s_mean, na.rm = TRUE),
               g_se = stats::sd(m$s_mean, na.rm = TRUE) / sqrt(nrow(m)),
               n_middle = sum(!is.na(m$s_mean)))))
  grp$g_ymin <- grp$g_mean - grp$g_se
  grp$g_ymax <- grp$g_mean + grp$g_se
  rownames(mid) <- rownames(grp) <- NULL
  list(data = d, middle = mid, group = grp, settings = s, measure = measure,
       unlabeled = unlabeled, notes = .ff_repeat_note(d, s))
}

#' Before/after figure of nested data
#'
#' Draws nested data on one figure (the top level is not drawn), one panel per group: the bottom-level units
#' (cells, horses) as small dots, each middle-level unit's mean (slice, race) as
#' a colored dot joined across conditions, and the group mean +/- SE of those
#' means in black.
#'
#' @inheritParams summarize_levels
#' @param axis Optional list: \code{scale} (\code{"log"}, \code{"pseudolog"},
#'   \code{"sqrt"} or \code{"linear"}), \code{min}, \code{max}, \code{ticks},
#'   \code{sigma} (pseudolog only). Missing entries come from the measure's
#'   type and the data.
#' @param ylabel Y-axis title. Default: the measure's label and unit.
#' @param x_labels Labels for the conditions: a function or a named vector.
#' @param cells Draw the bottom-level units. Without a bottom level there is
#'   one row per middle-level unit, and those rows are the dots.
#' @param empty_counts Write n/N empty units under each condition. Default:
#'   on for \code{rate} measures when an event count is declared.
#' @param shape One point shape for every middle-level unit, or \code{NULL} to
#'   change shape after every twelve colors within a group.
#' @param nudge,nudge_shift Horizontal offset of the middle-level means from
#'   the condition, and an asymmetry toward the reference condition.
#' @param swarm_width,swarm_method Spread and arrangement of the small dots
#'   (\code{ggbeeswarm::geom_quasirandom}).
#' @param panel_spacing Gap between group panels, in points.
#' @param x_expand Padding on each side of a panel, in condition widths.
#' @param hide_xlabels,hide_xticks,hide_facet_titles For panels inside a
#'   composed page.
#' @param top_margin,left_margin Panel padding, cm.
#' @param font,font_size Text family and size.
#' @return A ggplot object.
plot_before_after <- function(data, settings = NULL, measure, compare = NULL,
                              axis = NULL, ylabel = NULL, x_labels = NULL,
                              cells = TRUE, empty_counts = NULL, shape = NULL,
                              nudge = 0.35, nudge_shift = 0,
                              swarm_width = 0.3, swarm_method = "smiley",
                              panel_spacing = NULL, x_expand = NULL,
                              hide_xlabels = FALSE, hide_xticks = FALSE,
                              hide_facet_titles = FALSE,
                              top_margin = 0.5, left_margin = 0.5,
                              font = "sans", font_size = 11, series = NULL) {
  sm <- summarize_levels(data, settings, measure, compare, series)
  d <- sm$data; mid <- sm$middle; grp <- sm$group
  m <- .ff_metric(sm$settings, measure)
  ax <- .ff_axis(axis, m, d$.y)
  if (is.null(ylabel)) ylabel <- .ff_ylabel(m)
  am <- .ff_aes_maps(mid, shape); colors <- am$colors; shapes <- am$shapes

  nb <- nudge - nudge_shift; nt <- nudge + nudge_shift
  p <- ggplot2::ggplot(d, ggplot2::aes(x = .data$.x, y = .data$.y, color = .data$.middle)) +
    .ff_over_max(d$.y, ax$max, levels(d$.x)[1])
  if (isTRUE(cells)) p <- p + .ff_swarm(swarm_width, swarm_method)
  p <- p +
    ggplot2::geom_line(data = mid, ggplot2::aes(x = .data$.x, y = .data$s_mean,
                         group = .data$.middle, color = .data$.middle),
                       alpha = 0.7, linewidth = .ff$line, position = .ff_nudge_ends(nb, nt)) +
    ggplot2::geom_point(data = mid, ggplot2::aes(x = .data$.x, y = .data$s_mean,
                          fill = .data$.middle, shape = .data$.middle),
                        size = .ff$large_dot, stroke = NA,
                        position = .ff_nudge_ends(nb, nt), na.rm = TRUE) +
    ggplot2::geom_errorbar(data = grp, ggplot2::aes(x = .data$.x, ymin = .data$g_ymin,
                             ymax = .data$g_ymax),
                           color = "black", width = 0.15, linewidth = .ff$line,
                           inherit.aes = FALSE) +
    ggplot2::geom_point(data = grp, ggplot2::aes(x = .data$.x, y = .data$g_mean),
                        color = "black", size = .ff$large_dot, stroke = 0,
                        inherit.aes = FALSE, na.rm = TRUE) +
    ggplot2::geom_line(data = grp, ggplot2::aes(x = .data$.x, y = .data$g_mean,
                         group = .data$.group),
                       color = "black", linewidth = .ff$line, inherit.aes = FALSE) +
    ggplot2::facet_grid(. ~ .group, scales = "free_x", space = "free_x") +
    ggplot2::scale_color_manual(values = colors) +
    ggplot2::scale_fill_manual(values = colors) +
    ggplot2::scale_shape_manual(values = shapes)

  if (!is.null(x_labels) || !is.null(x_expand)) {
    sx <- list()
    if (!is.null(x_labels)) sx$labels <- x_labels
    if (!is.null(x_expand)) sx$expand <- ggplot2::expansion(add = x_expand)
    p <- p + do.call(ggplot2::scale_x_discrete, sx)
  }
  p <- p + ggplot2::labs(x = NULL, y = ylabel) +
    .ff_theme(hide_xlabels, hide_facet_titles, hide_xticks, top_margin, left_margin,
              font, font_size) +
    .ff_y_scale(ax$scale, ax$min, ax$max, ax$ticks, ax$sigma)
  if (!is.null(panel_spacing))
    p <- p + ggplot2::theme(panel.spacing.x = grid::unit(panel_spacing, "pt"))

  .ff_add_empty(p, d, m, ax, empty_counts, hide_xlabels)
}

# ---- shared by the figures --------------------------------------------------

.ff_metric <- function(s, measure) s[s$role == "metric" & s$column == measure, ]

.ff_ylabel <- function(m) if (is.na(m$unit)) m$label else sprintf("%s (%s)", m$label, m$unit)

# Axis: explicit values win; otherwise from the measure type and the data.
.ff_axis <- function(axis, m, y) {
  def_scale <- switch(m$metric_type, rate = "pseudolog", per_event_size = "log",
                      per_event_spread = "sqrt", "linear")
  ax <- utils::modifyList(list(scale = def_scale, min = NULL, max = NULL, ticks = NULL,
                               sigma = NULL), if (is.null(axis)) list() else axis)
  pos <- y[is.finite(y) & y > 0]
  if (is.null(ax$max)) ax$max <- if (length(pos)) max(pretty(c(0, max(pos)))) else 1
  if (is.null(ax$min)) ax$min <- if (ax$scale == "log")
    (if (length(pos)) 10^floor(log10(min(pos))) else 0.001) else
    if (ax$scale == "linear" && any(y < 0, na.rm = TRUE)) min(pretty(c(0, min(y, na.rm = TRUE)))) else 0
  ax
}

# Colors and shapes per middle-level unit, numbered within each group.
.ff_aes_maps <- function(mid, shape = NULL) {
  ids <- unique(mid[c(".group", ".middle")])
  ids <- ids[order(ids$.group, as.character(ids$.middle)), ]
  i <- stats::ave(seq_len(nrow(ids)), ids$.group, FUN = seq_along) - 1L
  key <- as.character(ids$.middle)
  list(colors = stats::setNames(.ff_palette[(i %% 12L) + 1L], key),
       shapes = stats::setNames(if (is.null(shape)) .ff_shapes[pmin(i %/% 12L, 3L) + 1L]
                                else rep(as.integer(shape), nrow(ids)), key))
}

# Empty-unit counts: under the condition labels when they are drawn, else just
# under the panel.
.ff_add_empty <- function(p, d, m, ax, empty_counts, hide_xlabels) {
  if (is.null(empty_counts))
    empty_counts <- identical(m$metric_type, "rate") && !all(is.na(d$.empty))
  if (!isTRUE(empty_counts)) return(p)
  if (all(is.na(d$.empty))) .ff_stop("empty_counts needs a declared event_count", call. = FALSE)
  if (hide_xlabels) p + .ff_empty_counts(d, ax$min, vjust = 2.3, pad_bottom = 12)
  else              p + .ff_empty_counts(d, ax$min, vjust = 5.6, pad_bottom = 20)
}

#' Groups at one condition
#'
#' The same three layers as \code{plot_before_after()} for a single condition,
#' with the groups side by side: bottom-level units at each group's tick,
#' middle-level means beside them, and the group mean +/- SE of those means.
#' This is the figure for data without conditions (horses in races at
#' racetracks), and the baseline figure for data with them.
#'
#' @inheritParams plot_before_after
#' @param condition The condition to show. Default: the reference condition,
#'   or the only one.
#' @return A ggplot object.
plot_levels <- function(data, settings = NULL, measure, condition = NULL,
                        axis = NULL, ylabel = NULL, cells = TRUE, empty_counts = NULL,
                        shape = NULL, nudge = 0.35,
                        swarm_width = 0.3, swarm_method = "smiley",
                        panel_spacing = NULL, x_expand = NULL,
                        hide_xlabels = FALSE, hide_xticks = FALSE,
                        top_margin = 0.5, left_margin = 0.5,
                        font = "sans", font_size = 11, series = NULL) {
  if (is.null(condition)) {
    sm0 <- summarize_levels(data, settings, measure, series = series)
    condition <- levels(sm0$data$.x)[1]
    if (nlevels(sm0$data$.x) > 1) message("Showing condition '", condition,
                                           "'; choose another with condition =.")
  }
  sm <- summarize_levels(data, settings, measure, compare = condition, series = series)
  d <- sm$data; mid <- sm$middle; grp <- sm$group
  m <- .ff_metric(sm$settings, measure)
  ax <- .ff_axis(axis, m, d$.y)
  if (is.null(ylabel)) ylabel <- .ff_ylabel(m)
  am <- .ff_aes_maps(mid, shape)
  d$.x <- d$.group                                   # groups along x, as in the
  mid$.x <- mid$.group; grp$.x <- grp$.group         # lab's baseline figure

  p <- ggplot2::ggplot(d, ggplot2::aes(x = .data$.x, y = .data$.y, color = .data$.middle)) +
    .ff_over_max(d$.y, ax$max, levels(d$.x)[1])
  if (isTRUE(cells)) p <- p + .ff_swarm(swarm_width, swarm_method)
  p <- p +
    ggplot2::geom_point(data = mid, ggplot2::aes(x = .data$.x, y = .data$s_mean,
                          color = .data$.middle, fill = .data$.middle, shape = .data$.middle),
                        size = .ff$large_dot, stroke = NA, inherit.aes = FALSE,
                        position = ggplot2::position_nudge(x = nudge), na.rm = TRUE) +
    ggplot2::geom_errorbar(data = grp, ggplot2::aes(x = .data$.x, ymin = .data$g_ymin,
                             ymax = .data$g_ymax),
                           color = "black", width = 0.15, linewidth = .ff$line,
                           inherit.aes = FALSE) +
    ggplot2::geom_point(data = grp, ggplot2::aes(x = .data$.x, y = .data$g_mean),
                        color = "black", size = .ff$large_dot, stroke = 0,
                        inherit.aes = FALSE, na.rm = TRUE) +
    ggplot2::scale_color_manual(values = am$colors) +
    ggplot2::scale_fill_manual(values = am$colors) +
    ggplot2::scale_shape_manual(values = am$shapes) +
    ggplot2::labs(x = NULL, y = ylabel) +
    .ff_theme(hide_xlabels, FALSE, hide_xticks, top_margin, left_margin, font, font_size) +
    .ff_y_scale(ax$scale, ax$min, ax$max, ax$ticks, ax$sigma)
  if (!is.null(x_expand))
    p <- p + ggplot2::scale_x_discrete(expand = ggplot2::expansion(add = x_expand))
  if (!is.null(panel_spacing))
    p <- p + ggplot2::theme(panel.spacing.x = grid::unit(panel_spacing, "pt"))
  .ff_add_empty(p, d, m, ax, empty_counts, hide_xlabels)
}
