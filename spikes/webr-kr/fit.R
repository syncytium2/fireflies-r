# Same fit in native R and in webR; writes one CSV of every number to compare.
# Model = the site's corrected model, Kenward-Roger df via afex.
fit_all <- function(csv, out) {
  suppressPackageStartupMessages({ library(afex); library(emmeans) })
  emm_options(pbkrtest.limit = 1e6, lmerTest.limit = 1e6)
  d <- read.csv(csv, stringsAsFactors = TRUE)
  d$treatment <- factor(d$treatment, levels = c("baseline", "drug"))
  specs <- list(freq = list(col = "freq", f = sqrt),
                amp  = list(col = "amp_median", f = log10),
                width = list(col = "width_median", f = log10))
  rows <- list()
  for (v in names(specs)) {
    s <- specs[[v]]
    dd <- d[!is.na(d[[s$col]]), ]
    dd$y <- s$f(dd[[s$col]])
    t0 <- proc.time()[["elapsed"]]
    m <- suppressWarnings(suppressMessages(afex::mixed(
      y ~ group_id * treatment + (1 | mouse_id) + (1 + treatment | slice_id) + (1 | roi_id),
      data = dd, method = "KR", progress = FALSE,
      control = lme4::lmerControl(optimizer = "bobyqa", optCtrl = list(maxfun = 2e5)))))
    secs <- proc.time()[["elapsed"]] - t0
    a <- as.data.frame(anova(m))
    rows[[length(rows) + 1]] <- data.frame(var = v, kind = "anova", term = rownames(a),
      df_num = a[["num Df"]], df_den = a[["den Df"]], stat = a[["F"]], p = a[["Pr(>F)"]],
      secs = secs)
    pr <- summary(pairs(emmeans(m, ~ treatment | group_id), reverse = TRUE),
                  by = NULL, adjust = "bonferroni")
    pr <- as.data.frame(pr)
    rows[[length(rows) + 1]] <- data.frame(var = v, kind = "pair",
      term = paste(pr$group_id, pr$contrast), df_num = NA, df_den = pr$df,
      stat = pr$t.ratio, p = pr$p.value, secs = NA)
  }
  res <- do.call(rbind, rows)
  write.csv(res, out, row.names = FALSE)
  invisible(res)
}
