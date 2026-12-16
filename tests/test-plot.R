# Plain-R tests for the figures. Checks what each layer is built from, not pixels.
library(fireflies)

n_pass <- 0L
check <- function(label, ok) {
  if (!isTRUE(ok)) stop("FAILED: ", label, call. = FALSE)
  n_pass <<- n_pass + 1L
  cat("ok  ", label, "\n")
}
built <- function(p) suppressWarnings(ggplot2::ggplot_build(p))
ex <- function(f) system.file("extdata", f, package = "fireflies")
demo <- read.csv(ex("demo.csv"), stringsAsFactors = FALSE)
s <- example_settings()

# Summaries: one mean per slice and condition; group mean of the slice means.
sm <- summarize_levels(demo, s, "freq")
check("reference condition comes first", levels(sm$data$.x)[1] == "baseline")
n_slices <- nrow(unique(demo[c("mouse_id", "slice_id")]))
check("one middle row per slice and condition", nrow(sm$middle) == 2 * n_slices)
a <- sm$middle[sm$middle$.group == "A" & sm$middle$.x == "baseline", ]
g <- sm$group[sm$group$.group == "A" & sm$group$.x == "baseline", ]
check("group mean is the mean of slice means", isTRUE(all.equal(g$g_mean, mean(a$s_mean))))
check("SE is sd / sqrt(n slices)",
      isTRUE(all.equal(g$g_se, sd(a$s_mean) / sqrt(nrow(a)))))
one <- demo[demo$mouse_id == demo$mouse_id[1] & demo$slice_id == demo$slice_id[1] &
            demo$treatment == "baseline", ]
check("slice mean is the mean of its cells",
      isTRUE(all.equal(a$s_mean[1], mean(one$freq))))
check("unknown measure stops", inherits(try(summarize_levels(demo, s, "nope"),
                                            silent = TRUE), "try-error"))

# Before/after figure: every cell is drawn, nothing dropped.
p <- plot_before_after(demo, s, "freq",
                       axis = list(max = 1, ticks = c(0, 0.01, 0.1, 1), sigma = 0.003))
b <- built(p)
check("every cell is a dot", nrow(b$data[[1]]) == nrow(demo))
check("one panel per group", length(unique(b$layout$layout$PANEL)) == 4)
check("slice lines: two points per slice", nrow(b$data[[2]]) == 2 * n_slices)
txt <- b$data[[length(b$data)]]
check("empty counts per panel and condition", nrow(txt) == 8 && all(grepl("/", txt$label)))
emp <- with(demo[demo$group_id == "A" & demo$treatment == "baseline", ],
            sum(n_events == 0 & freq == 0))
check("empty count is right for group A at baseline",
      any(txt$label == paste0(emp, "/", sum(demo$group_id == "A" & demo$treatment == "baseline"))))

# Slice IDs reused under different animals stay separate slices.
d2 <- demo; d2$slice_id <- "s1"
sm2 <- summarize_levels(d2, s, "freq")
check("reused slice IDs are nested in animals",
      nlevels(droplevels(sm2$middle$.middle)) == length(unique(demo$mouse_id)))

# Values above the axis are counted in a note, not silently hidden.
p <- plot_before_after(demo, s, "freq", axis = list(max = 0.1), empty_counts = FALSE)
lab <- unlist(lapply(built(p)$data, function(z) if ("label" %in% names(z)) z$label))
check("over-axis values are counted", any(grepl("n: [1-9]", lab)))

# Groups at one condition, and data with neither conditions nor event counts.
p <- plot_levels(demo, s, "freq", axis = list(max = 1, sigma = 0.003))
check("baseline figure: baseline cells only",
      nrow(built(p)$data[[1]]) == sum(demo$treatment == "baseline"))
races <- read.csv(ex("races.csv"))
p <- plot_levels(races, ex("races-settings.csv"), "speed_m_s", axis = list(min = 14, max = 18))
b <- built(p)
check("race figure: every horse drawn", nrow(b$data[[1]]) == nrow(races))
check("race figure: no empty counts without an event count",
      !any(vapply(b$data, function(z) "label" %in% names(z), logical(1))))
check("race figure: linear axis honors its minimum",
      isTRUE(all.equal(b$layout$panel_params[[1]]$y$limits, c(14, 18))))

cat(sprintf("\n%d checks passed\n", n_pass))
