# Plain-R tests for fit_nested() and posthoc(), on the simulated data.
library(fireflies)

n_pass <- 0L
check <- function(label, ok) {
  if (!isTRUE(ok)) stop("FAILED: ", label, call. = FALSE)
  n_pass <<- n_pass + 1L
  cat("ok  ", label, "\n")
}
demo <- read.csv(system.file("extdata", "demo.csv", package = "fireflies"), stringsAsFactors = FALSE)
s <- example_settings()

fit <- suppressMessages(fit_nested(demo, s, "freq"))
check("fit has F tests for group, condition and their interaction",
      identical(fit$anova$term, c("group", "condition", "group:condition")))
check("Kenward-Roger denominator df are fractional and small",
      all(fit$anova$den_df < 100) && any(fit$anova$den_df != round(fit$anova$den_df)))
check("default model: the full nesting",
      grepl("+ (1 | top) + (1 + condition | middle) + (1 | bottom)", fit$formula, fixed = TRUE))
check("frequency keeps every row (sqrt admits zeros)", fit$n[["rows"]] == nrow(demo))
check("print runs", length(capture.output(print(fit))) > 3)

# Same fit by hand with lme4/afex.
d <- demo; d$slice <- factor(paste(d$mouse_id, d$slice_id))
d$treatment <- factor(d$treatment, levels = c("drug", "baseline")); d$group_id <- factor(d$group_id)
d$roi <- factor(paste(d$slice, d$roi_id)); d$mouse_id <- factor(d$mouse_id)
ref <- suppressMessages(afex::mixed(sqrt(freq) ~ group_id * treatment + (1 | mouse_id) +
                                      (1 + treatment | slice) + (1 | roi),
                                    data = d, method = "KR", progress = FALSE,
                                    control = lme4::lmerControl(optimizer = "bobyqa")))
check("matches afex::mixed fitted directly",
      isTRUE(all.equal(fit$anova$F, ref$anova_table$F, tolerance = 1e-5)))

ph <- posthoc(fit)
check("condition contrast reads after minus before", ph$contrast == "drug - baseline")
check("Bonferroni recorded", attr(ph, "adjust") == "bonferroni")
ph2 <- posthoc(fit, "group_condition")
check("within each group, and within each condition: 4 + 2 x 6 rows", nrow(ph2) == 4 + 2 * 6)

amp <- suppressMessages(fit_nested(demo, s, "amp_median"))
check("amplitude: rows without events are left out, and counted",
      length(amp$excluded) == sum(is.na(demo$amp_median)))
check("amplitude: the default model converges", !length(amp$messages))
pa <- posthoc(amp)
check("log10 fit gives ratios", isTRUE(all.equal(pa$ratio, 10^pa$estimate)))

i <- suppressMessages(fit_nested(demo, s, "freq", random = "(1 | top) + (1 | middle)"))
check("other random structures can be written with level words",
      grepl("(1 | top) + (1 | middle)", i$formula, fixed = TRUE))
check("unknown term stops", inherits(try(fit_nested(demo, s, "freq", random = "(1 | slice)"),
                                         silent = TRUE), "try-error"))

# The default drops a term only when the rows cannot support it.
rand <- function(d, set = s, ...) sub("^y ~ [^(]*[+] ", "", suppressMessages(fit_nested(d, set, "freq", ...))$formula)
two_level <- aggregate(freq ~ group_id + mouse_id + slice_id + treatment, demo, mean)
s2 <- as.data.frame(s); s2 <- read_settings(s2[!s2$role %in% c("bottom", "event_count") & s2$column %in% names(two_level), ])
check("two levels, one row per slice and condition: intercepts only",
      rand(two_level, s2) == "(1 | top) + (1 | middle)")
check("one condition: no condition effect, no cell intercept",
      rand(demo, compare = "baseline") == "(1 | top) + (1 | middle)")
once <- demo; once$roi_id <- paste(once$roi_id, once$treatment)
check("different cells in each condition: no cell intercept",
      rand(once) == "(1 | top) + (1 + condition | middle)")
first <- demo[demo$slice_id %in% tapply(demo$slice_id, demo$mouse_id, function(v) v[1]), ]
check("one slice per animal: no animal intercept", rand(first) == "(1 + condition | middle) + (1 | bottom)")

cat(sprintf("\n%d checks passed\n", n_pass))
