# Building blocks of the before/after figure. Ported from the figure code that
# draws the lab's manuscript figures (plot-slices-core.R and before-after-v7.R in
# the private fireflies repository), with the same layer order, sizes, nudges and
# axis rules, so that a figure drawn here matches one drawn there. Names are
# internal; plot_before_after() is the public entry point.

.ff <- list(
  small_dot   = 0.75,   # one dot per bottom-level unit (a cell, a horse)
  large_dot   = 1.5,    # middle-level means and group means
  line        = 0.25,
  swarm_width = 0.3,
  nudge       = 0.35,
  font        = "sans",
  font_size   = 11,
  top_margin  = 0.5,    # cm
  left_margin = 0.5,    # cm
  sigma       = 0.001   # pseudolog linear-region width
)

# Okabe-Ito, then Paul Tol, for the middle level (slices, races). With more than
# twelve within one group, colors repeat and the shape changes.
.ff_palette <- c("#E69F00", "#56B4E9", "#009E73", "#F0E442", "#0072B2", "#D55E00",
                 "#CC79A7", "#999999", "#882255", "#332288", "#117733", "#88CCEE")
.ff_shapes  <- c(16L, 17L, 15L, 18L)

.num2str <- function(x, digits = 3) sprintf("%.*f", digits, x)

# Y scale. scale: "log", "pseudolog", "sqrt" or "linear". ticks NULL lets ggplot
# choose (pseudolog then uses a fixed set of decade-and-a-half breaks).
.ff_y_scale <- function(scale, lo, hi, ticks = NULL, sigma = .ff$sigma) {
  if (is.null(sigma) || is.na(sigma)) sigma <- .ff$sigma
  pseudo <- scales::pseudo_log_trans(sigma = sigma, base = 10)
  if (is.null(ticks)) {
    switch(scale,
      log       = ggplot2::scale_y_log10(limits = c(lo, hi)),
      pseudolog = ggplot2::scale_y_continuous(trans = pseudo,
                    breaks = c(0, 0.001, 0.003, 0.01, 0.03, 0.1, 0.3, 1, 1.3),
                    limits = c(lo, hi)),
      sqrt      = ggplot2::scale_y_continuous(trans = "sqrt", limits = c(0, hi),
                    labels = scales::number_format(accuracy = 0.01)),
      linear    = ggplot2::scale_y_continuous(limits = c(lo, hi)),
      stop("unknown axis scale '", scale, "': use log, pseudolog, sqrt or linear",
           call. = FALSE))
  } else {
    br <- if (length(ticks) > 1) ticks else pretty(c(lo, hi), 7)
    switch(scale,
      log       = ggplot2::scale_y_log10(limits = c(lo, hi), breaks = br),
      pseudolog = ggplot2::scale_y_continuous(trans = pseudo, limits = c(lo, hi),
                                              breaks = br),
      sqrt      = ggplot2::scale_y_continuous(transform = "sqrt", limits = c(0, hi),
                    breaks = br, labels = scales::number_format(accuracy = 0.01)),
      linear    = ggplot2::scale_y_continuous(limits = c(lo, hi), breaks = br),
      stop("unknown axis scale '", scale, "': use log, pseudolog, sqrt or linear",
           call. = FALSE))
  }
}

# One dot per bottom-level unit, spread sideways by a quasirandom swarm.
.ff_swarm <- function(width = .ff$swarm_width, method = "smiley") {
  ggbeeswarm::geom_quasirandom(method = method, alpha = 0.5, size = .ff$small_dot,
                               stroke = 0, width = width, na.rm = TRUE)
}

# Values above the axis top are not hidden silently: a small note gives their
# count and maximum.
.ff_over_max <- function(y, hi, x_anchor) {
  top <- suppressWarnings(max(y, na.rm = TRUE))
  if (!is.finite(top) || top <= hi) return(NULL)
  n <- sum(!is.na(y) & y > hi)
  ggplot2::annotate("text", x = x_anchor, y = hi, size = 1.5,
    label = paste("  mx:", .num2str(top), "n:", .num2str(n, 0), "up:", .num2str(hi, 1)))
}

.ff_theme <- function(hide_xlabels = FALSE, hide_facet_titles = FALSE, hide_xticks = FALSE,
                      top_margin = .ff$top_margin, left_margin = .ff$left_margin,
                      font = .ff$font, font_size = .ff$font_size) {
  list(
    ggplot2::theme_bw(base_size = font_size, base_family = font),
    ggplot2::theme(
      panel.border     = ggplot2::element_blank(),
      panel.grid       = ggplot2::element_blank(),
      legend.position  = "none",
      strip.text.x     = if (hide_facet_titles) ggplot2::element_blank()
                         else ggplot2::element_text(size = font_size, family = font),
      strip.background = if (hide_facet_titles) ggplot2::element_blank()
                         else ggplot2::element_rect(colour = "NA", fill = "NA"),
      axis.text.x      = if (hide_xlabels) ggplot2::element_blank() else NULL,
      axis.ticks.x     = if (hide_xticks)  ggplot2::element_blank() else NULL,
      plot.margin      = ggplot2::margin(top_margin, 0, 0, left_margin, unit = "cm"),
      axis.title.y     = ggplot2::element_text(margin = ggplot2::margin(r = -1))
    )
  )
}

# Nudge keyed to the x position within each panel: the first category moves
# right by `first`, the last moves left by `last`, any between stay. Keyed on
# position, not row order, so a missing condition cannot scramble the lines.
.ff_nudge_ends <- function(first = 0, last = 0) {
  ggplot2::ggproto(NULL, ggplot2::Position,
    required_aes = "x", first = first, last = last,
    setup_params = function(self, data) list(first = self$first, last = self$last),
    compute_layer = function(self, data, params, layout) {
      if (!nrow(data)) return(data)
      sx <- layout$layout$SCALE_X[match(data$PANEL, layout$layout$PANEL)]
      n  <- vapply(layout$panel_scales_x,
                   function(s) length(s$get_limits()), integer(1))[sx]
      k  <- round(as.numeric(data$x))
      data$x <- as.numeric(data$x) +
        ifelse(k == 1, params$first, ifelse(k == n, -params$last, 0))
      data
    })
}

# Counts of empty units (no events and a rate of 0) as n/N under each category.
.ff_empty_counts <- function(d, lo, vjust = 2.3, pad_bottom = 12, size = 7 / ggplot2::.pt) {
  # Counted per group and condition, so each panel shows its own counts.
  by  <- list(.group = d$.group, .x = d$.x)
  per <- stats::aggregate(list(n_empty = d$.empty), by = by, FUN = sum)
  nn  <- stats::aggregate(list(k = d$.empty), by = by, FUN = length)
  per$lab <- paste0(per$n_empty, "/", nn$k)
  list(
    ggplot2::geom_text(data = per, inherit.aes = FALSE,
                       ggplot2::aes(x = .data$.x, y = lo, label = .data$lab),
                       vjust = vjust, size = size, colour = "grey30"),
    ggplot2::coord_cartesian(clip = "off"),
    ggplot2::theme(plot.margin = ggplot2::margin(t = 2, r = 2, b = pad_bottom, l = 2)))
}
