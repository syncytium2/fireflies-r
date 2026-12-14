# simulate-demo.R: makes inst/extdata/demo.csv, the simulated example data.
#
# No real data, and no parameter taken from real data. Every number below is a round value
# chosen by hand to give a plausible calcium-imaging dataset: cells (ROIs) nested in slices
# nested in mice, four groups (A-D), and a baseline and a drug recording of the same cells.
#
# What it reproduces, because the checks and figures exist to handle it:
#   - exact zeros: some cells never fire (silent), and the drug recruits some of them;
#   - frequency is counts / window, so it is quantized;
#   - three levels of random variation (mouse, slice, cell);
#   - the drug response itself varies from slice to slice;
#   - amplitude and width are missing (NA) for a cell with no events.
#
# Run from the repository root:  Rscript data-raw/simulate-demo.R

simulate_demo <- function(seed = 1, duration_s = 300) {
  set.seed(seed)
  gp <- data.frame(group_id = c("A", "B", "C", "D"),
                   silent = c(0.30, 0.50, 0.35, 0.45),   # fraction silent at baseline
                   mu     = c(-1.8, -1.9, -2.1, -2.2),   # log10 Hz, active cell
                   delta  = c(0.50, 0.10, 0.80, 0.30),   # log10 rate shift with drug
                   recruit = c(0.5, 0.2, 0.6, 0.3),      # share of silent cells the drug wakes
                   gamma  = c(0.05, 0.00, 0.10, 0.00),   # log10 amplitude shift
                   n_slices = c(6L, 6L, 7L, 7L))
  rows <- list()
  for (g in seq_len(nrow(gp))) {
    p <- gp[g, ]; s_left <- p$n_slices; m <- 0; s_n <- 0
    while (s_left > 0) {
      m <- m + 1; k <- min(sample(1:2, 1), s_left); s_left <- s_left - k
      b_m <- rnorm(1, 0, 0.15)
      for (j in seq_len(k)) {
        s_n <- s_n + 1
        sid <- sprintf("%s-s%02d", p$group_id, s_n)
        b_s <- rnorm(1, 0, 0.25); a_s <- rnorm(1, 0, 0.15); w_s <- rnorm(1, 0, 0.08)
        d_s <- rnorm(1, 0, 0.15); g_s <- rnorm(1, 0, 0.04)   # this slice's own drug response
        n <- sample(15:35, 1)
        b_i <- rnorm(n, 0, 0.4); e_i <- rnorm(n, 0, 0.2); v_i <- rnorm(n, 0, 0.12)
        sil <- runif(n) < p$silent; rec <- sil & runif(n) < p$recruit
        for (t in c("baseline", "drug")) {
          drug <- t == "drug"
          act <- if (drug) !sil | rec else !sil
          wid <- 10^(0.3 + w_s + v_i + rnorm(n, 0, 0.03))
          f <- 10^(p$mu + b_m + b_s + b_i + if (drug) p$delta + d_s else 0)
          f <- ifelse(act, f / (1 + f * wid), 0)           # an event takes time: rate saturates
          ev <- rpois(n, f * duration_s)
          amp <- 10^(-1.5 + a_s + e_i + rnorm(n, 0, 0.1) + if (drug) p$gamma + g_s else 0)
          rows[[length(rows) + 1]] <- data.frame(
            group_id = p$group_id, mouse_id = sprintf("%s-m%02d", p$group_id, m),
            slice_id = sid, roi_id = sprintf("%s-r%02d", sid, seq_len(n)), treatment = t,
            duration = duration_s, n_events = ev, freq = ev / duration_s,
            amp_median = ifelse(ev > 0, amp, NA), width_median = ifelse(ev > 0, wid, NA))
        }
      }
    }
  }
  d <- do.call(rbind, rows)
  d$group_id <- factor(d$group_id, levels = gp$group_id)
  d$treatment <- factor(d$treatment, levels = c("baseline", "drug"))
  d$slice_id <- factor(d$slice_id); d$mouse_id <- factor(d$mouse_id)
  d
}

if (sys.nframe() == 0L) {
  write.csv(simulate_demo(), file.path("inst", "extdata", "demo.csv"), row.names = FALSE)
  message("Wrote inst/extdata/demo.csv")
}
