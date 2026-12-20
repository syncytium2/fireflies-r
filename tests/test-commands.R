# Plain-R tests of `fireflies stats` and `fireflies plot`, run through the installed
# script in a separate process, as a shell or a coding agent runs them.
library(fireflies)

n_pass <- 0L
check <- function(label, ok) {
  if (!isTRUE(ok)) stop("FAILED: ", label, call. = FALSE)
  n_pass <<- n_pass + 1L
  cat("ok  ", label, "\n")
}
if (.Platform$OS.type == "windows") { cat("skipped on Windows\n"); quit(status = 0) }

td <- tempfile("ff"); dir.create(td)
script <- suppressMessages(install_cli(td))
run <- function(..., cmd = script, pre = character(0)) {
  o <- tempfile(); e <- tempfile()
  status <- system2(cmd, c(pre, shQuote(c(...))), stdout = o, stderr = e)
  list(status = status, out = readLines(o), err = readLines(e))
}
js <- function(r) jsonlite::fromJSON(paste(r$out, collapse = "\n"), simplifyVector = FALSE)
col <- function(rows, name) vapply(rows, function(x) as.numeric(x[[name]]), numeric(1))
same <- function(a, b) isTRUE(all.equal(a, b, tolerance = 1e-9))
ex <- function(f) system.file("extdata", f, package = "fireflies")
save_csv <- function(d) { f <- tempfile(tmpdir = td, fileext = ".csv"); write.csv(d, f, row.names = FALSE); f }
csv <- ex("demo.csv"); set <- ex("columns-example.csv")
races <- ex("races.csv"); rset <- ex("races-settings.csv")
demo <- read.csv(csv, stringsAsFactors = FALSE); s <- example_settings()
rd <- read.csv(races, stringsAsFactors = FALSE)

# ---- stats: numbers equal the R functions, called directly ----
r <- run("stats", csv, "--settings", set, "--measure", "freq", "--json"); j <- js(r)
fit <- suppressMessages(fit_nested(demo, s, "freq"))
sing <- run("stats", csv, "--settings", set, "--measure", "width_median", "--accept-empty", "--json")
check("singular fit: exit 1, and the message is in the JSON", sing$status == 1 &&
      js(sing)$status == "warnings" && any(grepl("singular", unlist(js(sing)$messages))))
check("stats: F and df equal fit_nested()", same(col(j$anova, "F"), fit$anova$F) &&
      same(col(j$anova, "den_df"), fit$anova$den_df) && same(col(j$anova, "p"), fit$anova$p))
fam <- vapply(j$contrasts, function(x) x$by, "")
check("stats: both contrast families, labelled", identical(fam, c("condition", "group_condition")))
check("stats: contrasts equal posthoc()",
      same(col(j$contrasts[[1]]$rows, "estimate"), posthoc(fit)$estimate) &&
      same(col(j$contrasts[[2]]$rows, "p"), posthoc(fit, "group_condition")$p))
check("stats: the check's fields are there too",
      all(c("counts", "levels", "n_rows", "findings") %in% names(j)))

r <- run("stats", csv, "--settings", set, "--measure", "amp_median", "--json", "--max-rows", "2"); j <- js(r)
check("stats: excluded rows are counted and listed",
      j$excluded$n == sum(is.na(demo$amp_median)) && length(j$excluded$rows) == 2 &&
      isTRUE(j$excluded$rows_truncated))
check("stats: log10 contrasts carry ratios", is.numeric(j$contrasts[[1]]$rows[[1]]$ratio))

# ---- data without conditions ----
r <- run("stats", races, "--settings", rset, "--measure", "speed_m_s", "--json"); j <- js(r)
check("no conditions, clean fit: exit 0", r$status == 0 && j$status == "ok" && !length(j$messages))
check("no conditions: racetracks get an intercept",
      grepl("y ~ group + (1 | top) + (1 | middle)", j$formula, fixed = TRUE))
check("no conditions: df come from 8 racetracks, not 41 races", j$anova[[1]]$den_df < 8)
check("no conditions: one family, groups", length(j$contrasts) == 1 && j$contrasts[[1]]$by == "group")
check("one contrast between two groups has the F test's p",
      same(j$contrasts[[1]]$rows[[1]]$p, j$anova[[1]]$p))
r <- run("stats", races, "--settings", rset, "--measure", "speed_m_s",
         "--random", "(1 | middle)", "--json")
check("--random passes through the script with its spaces",
      grepl("y ~ group + (1 | middle)", js(r)$formula, fixed = TRUE))
r <- run("stats", races, "--settings", rset, "--measure", "speed_m_s")
check("stats as text", r$status == 0 && any(grepl("Kenward-Roger", r$out)) &&
      any(grepl("dirt - turf|turf - dirt", r$out)))

# ---- series are never pooled ----
two <- save_csv(rbind(cbind(demo, det = "fast"), cbind(transform(demo, freq = freq * 2), det = "slow")))
tset <- file.path(td, "series.csv"); writeLines(c(readLines(set), "series,det,,,,,"), tset)
for (cmd in c("stats", "plot")) {
  r <- run(cmd, two, "--settings", tset, "--measure", "freq", if (cmd == "plot") c("--out", file.path(td, "s.pdf")))
  check(paste0(cmd, ": several series and none chosen, exit 64, names them"),
        r$status == 64 && any(grepl("fast, slow", r$err)) && !length(r$out))
}
j <- js(run("stats", two, "--settings", tset, "--measure", "freq", "--series", "fast", "--json"))
check("--series models that series alone", j$n$rows == nrow(demo) && same(col(j$anova, "F"), fit$anova$F))
d2 <- read.csv(two); s2 <- read_settings(tset)
check("R functions refuse to pool series", inherits(try(fit_nested(d2, s2, "freq"), silent = TRUE), "try-error") &&
      inherits(try(plot_before_after(d2, s2, "freq"), silent = TRUE), "try-error"))
d2$amp_median[1] <- NA
a2 <- suppressMessages(fit_nested(d2, s2, "amp_median", series = "slow"))
check("excluded rows are numbered in the whole file", all(a2$excluded > nrow(demo)))

# ---- refused, usage, internal ----
nosl <- demo[names(demo) != "slice_id"]
for (cmd in c("stats", "plot")) {
  r <- run(cmd, save_csv(nosl), "--settings", set, "--measure", "freq", "--json",
           if (cmd == "plot") c("--out", file.path(td, "r.pdf"))); j <- js(r)
  check(paste0(cmd, ": missing column, exit 2"), r$status == 2 && j$status == "refused" && j$command == cmd)
}
check("refused: no figure is written", !file.exists(file.path(td, "r.pdf")))
check("fit_nested(): a missing slice column stops", grepl("slice_id",
      try(fit_nested(nosl, s, "freq"), silent = TRUE)))
bad <- function(label, pattern, ...) {
  r <- run(...)
  check(paste0(label, ": exit 64"), r$status == 64 && any(grepl(pattern, r$err)) && !length(r$out))
}
bad("no --measure", "--measure is required", "stats", csv, "--settings", set)
bad("unknown measure", "Metrics: freq", "stats", csv, "--settings", set, "--measure", "nope", "--json")
bad("unknown condition", "not in the data", "stats", csv, "--settings", set, "--measure", "freq", "--compare", "baseline,nope")
bad("unknown model term", "unknown term", "stats", csv, "--settings", set, "--measure", "freq", "--random", "(1 | slice)")
bad("unreadable model", "cannot read", "stats", csv, "--settings", set, "--measure", "freq", "--random", "(1 | ")
bad("plot without --out", "--out is required", "plot", csv, "--settings", set, "--measure", "freq")
bad("plot to .jpg", "pdf or .png", "plot", csv, "--settings", set, "--measure", "freq", "--out", file.path(td, "a.jpg"))
crash <- file.path(td, "crash.R")
writeLines(c('assignInNamespace(".report_json", function(...) stop("boom"), "fireflies")',
             'quit(status = fireflies::cli(), save = "no")'), crash)
r <- run("check", csv, "--settings", set, "--json", cmd = file.path(R.home("bin"), "Rscript"), pre = shQuote(crash))
check("a crash is exit 70, not 1", r$status == 70 && any(grepl("internal error: boom", r$err)) && !length(r$out))

# ---- plot ----
out <- file.path(td, "before-after.pdf")
r <- run("plot", csv, "--settings", set, "--measure", "freq", "--out", out, "--accept-empty", "--json"); j <- js(r)
check("plot: before/after PDF, exit 0", r$status == 0 && j$plot == "before_after" && file.size(out) > 1000)
size <- file.size(out)
bad("plot never overwrites", "already exists", "plot", csv, "--settings", set, "--measure", "freq", "--out", out)
check("the existing figure is untouched", file.size(out) == size)
out <- file.path(td, "levels.png")
r <- run("plot", races, "--settings", rset, "--measure", "speed_m_s", "--out", out, "--ymin", "14", "--ymax", "18", "--json"); j <- js(r)
check("plot: no conditions, groups side by side", r$status == 0 && j$plot == "levels" && file.size(out) > 1000)
r <- run("plot", races, "--settings", rset, "--measure", "speed_m_s", "--out", file.path(td, "cut.png"),
         "--ymin", "16", "--json"); j <- js(r)
check("plot: values below the axis are reported, exit 1", r$status == 1 &&
      j$below_axis == sum(rd$speed_m_s < 16, na.rm = TRUE) && any(grepl("not drawn", unlist(j$messages))))
r <- run("plot", csv, "--settings", set, "--measure", "freq", "--condition", "drug",
         "--out", file.path(td, "drug.png"), "--accept-empty", "--json")
check("plot --condition draws one condition", r$status == 0 && identical(js(r)$conditions, list("drug")))
check("no stray files", !length(setdiff(list.files(td, all.files = TRUE, no.. = TRUE, pattern = "^\\.|Rplots"), character(0))))

cat(sprintf("\n%d checks passed\n", n_pass))
