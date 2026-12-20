# Plain-R tests (no testthat): run by R CMD check, or Rscript tests/test-check.R
# after installing the package.
library(fireflies)

n_pass <- 0L
check <- function(label, ok) {
  if (!isTRUE(ok)) stop("FAILED: ", label, call. = FALSE)
  n_pass <<- n_pass + 1L
  cat("ok  ", label, "\n")
}
has <- function(res, check_name, severity, pattern = NULL) {
  f <- res$findings
  hit <- f$check == check_name & f$severity == severity
  if (!is.null(pattern)) hit <- hit & grepl(pattern, f$message)
  any(hit)
}

s <- example_settings()
demo <- read.csv(system.file("extdata", "demo.csv", package = "fireflies"),
                 stringsAsFactors = FALSE)

# Clean data.
# Most tests are not about empty cells, which the demo data have.
chk <- function(...) check_export(..., accept_empty = TRUE)
chk_file <- function(...) check_export_file(..., accept_empty = TRUE)
r <- chk(demo, s)
check("simulated demo data pass with no warnings", r$status == "ok")
check("no rows dropped", nrow(r$data) == nrow(demo))
check("cell level detected", r$level == "cell")
check("counts: 4 groups", nrow(r$counts) == 4 && sum(r$counts$rows) == nrow(demo))
check("print runs", length(capture.output(print(r))) > 5)

# Settings mistakes stop with a message naming the problem.
bad <- as.data.frame(s)
check("missing required role stops",
      inherits(try(read_settings(bad[bad$role != "top", ]), silent = TRUE), "try-error"))
b2 <- bad; b2$metric_type[b2$column == "freq"] <- "speed"
e <- try(read_settings(b2), silent = TRUE)
check("unknown metric type stops and names it", grepl("speed", e))
b3 <- bad; b3$transform[b3$role == "metric"] <- NA
check("blank transform takes the type's default",
      identical(read_settings(b3)$transform[b3$role == "metric"], c("sqrt", "log10", "log10")))

# Declared column absent: refused, not an R error.
r <- chk(demo[, names(demo) != "n_events"], s)
check("absent column refuses", r$status == "refused" && has(r, "columns", "error", "n_events"))

# Events and measures disagree.
d <- demo
z <- which(d$n_events == 0)[1]; e1 <- which(d$n_events > 0)[1:2]
d$amp_median[z] <- 0.05          # value with no events
d$freq[e1[1]] <- 0               # events but rate 0
d$width_median[e1[2]] <- NA      # events but no width
r <- chk(d, s)
check("events-vs-measures warnings", r$status == "warnings" &&
      has(r, "events vs measures", "warning", "amp_median") &&
      has(r, "events vs measures", "warning", "freq") &&
      has(r, "events vs measures", "warning", "width_median"))
check("offending rows are named", z %in% unlist(r$findings$rows))
check("rows kept", nrow(r$data) == nrow(d))

# Spread type admits 0.
s_sp <- as.data.frame(s); s_sp$metric_type[s_sp$column == "width_median"] <- "per_event_spread"
s_sp$transform[s_sp$column == "width_median"] <- NA
d <- demo; d$width_median[which(d$n_events > 0)[1]] <- 0
r <- chk(d, read_settings(s_sp))
check("spread of 0 is accepted", r$status == "ok")
r <- chk(d, s)
check("size of 0 is flagged", has(r, "events vs measures", "warning", "width_median"))

# Bad event counts and non-numeric text.
d <- demo; d$n_events[3] <- -1; d$amp_median <- as.character(d$amp_median)
d$amp_median[which(demo$n_events > 0)[1]] <- "n/a"
r <- chk(d, s)
check("negative event count flagged", has(r, "event counts", "warning"))
check("text in a measure flagged", has(r, "measures", "warning", "n/a"))

# Nesting.
d <- demo; d$group_id[d$mouse_id == d$mouse_id[1]][1] <- "B"
r <- chk(d, s)
check("animal in two groups flagged", has(r, "nesting", "warning", "more than one group"))
d <- demo; d$roi_id <- sub("^.*-(r[0-9]+)$", "\\1", d$roi_id)
r <- chk(d, s)
check("cell IDs reused across slices are nested, not merged",
      has(r, "nesting", "note", "more than one slice;") && r$status == "ok" &&
      length(unique(r$data$.unit)) == length(unique(demo$roi_id)))
d <- demo; d$slice_id <- sub("^.*-(s[0-9]+)$", "\\1", d$slice_id)
r <- chk(d, s)
check("slice IDs reused across animals are a note", has(r, "nesting", "note", "more than one animal"))
d <- rbind(demo, demo[1, ])
r <- chk(d, s)
check("duplicate cell x condition flagged",
      has(r, "duplicates", "warning") && all(c(1, nrow(d)) %in% r$findings$rows[[which(r$findings$check == "duplicates")]]))

rep2 <- demo[demo$slice_id == demo$slice_id[1] & demo$treatment == "drug", ]
d <- rbind(cbind(demo, order = ifelse(demo$treatment == "baseline", 1, 2)),
           cbind(rep2, order = 3))
r <- chk(d, s)
check("repeated condition without an order column: duplicates, with advice",
      has(r, "duplicates", "warning", "condition_order"))
s_o <- rbind(as.data.frame(s)[, 1:7], data.frame(role = "condition_order", column = "order",
             metric_type = NA, transform = NA, label = NA, unit = NA, reference = NA))
r <- chk(d, read_settings(s_o))
check("repeated condition at a different order is not a duplicate",
      !has(r, "duplicates", "warning") && r$status == "ok")

d <- rbind(cbind(demo, stream = "fast"), cbind(demo, stream = "slow"))
r <- chk(d, s)
check("two analyses in one file without a series column: duplicates, with advice",
      has(r, "duplicates", "warning", "series"))
s_se <- rbind(as.data.frame(s)[, 1:7], data.frame(role = "series", column = "stream",
              metric_type = NA, transform = NA, label = NA, unit = NA, reference = NA))
r <- chk(d, read_settings(s_se))
check("series keeps analyses apart", r$status == "ok" && has(r, "series", "note", "2 series"))

# Conditions.
d <- demo[!(demo$slice_id == demo$slice_id[1] & demo$treatment == "baseline"), ]
r <- chk(d, s)
check("slice without the reference flagged", has(r, "conditions", "warning", "no 'baseline'"))
d <- demo[!(demo$slice_id == demo$slice_id[1] & demo$treatment == "drug"), ]
r <- chk(d, s)
check("baseline-only slice is a note", has(r, "conditions", "note", "only 'baseline'"))
s_nr <- as.data.frame(s); s_nr$reference <- NA
r <- chk(demo, read_settings(s_nr))
check("no reference: noted, still ok", has(r, "conditions", "note") && r$status == "ok")
d <- demo; d$treatment[d$treatment == "drug"] <- "Drug"; d$treatment[1:3] <- "drug"
r <- chk(d, s)
check("case-only label clash flagged", has(r, "labels", "warning", "Drug"))

# Label renames.
d <- demo; d$treatment[d$treatment == "baseline"] <- "base"
r <- chk(d, s, labels = data.frame(column = "treatment", from = "base", to = "baseline"))
check("rename applied before checking", r$status == "ok" && has(r, "labels", "note", "Renamed"))

# Slice-level data (no cell role).
sl <- aggregate(cbind(n_events, freq) ~ group_id + mouse_id + slice_id + treatment, demo, sum)
s_sl <- as.data.frame(s)
s_sl <- s_sl[!(s_sl$role == "bottom" | s_sl$column %in% c("amp_median", "width_median")), ]
r <- chk(sl, read_settings(s_sl))
check("slice-level data checked at slice level", r$level == "slice" && r$status == "ok" &&
      all(is.na(r$counts$bottom)))

# Small groups.
d <- demo[demo$group_id != "A" | demo$mouse_id %in% unique(demo$mouse_id[demo$group_id == "A"])[1:2], ]
r <- chk(d, s)
check("group with under 3 animals noted", has(r, "counts", "note", "'A'"))

# File entry point.
r <- chk_file(system.file("extdata", "demo.csv", package = "fireflies"),
                       system.file("extdata", "columns-example.csv", package = "fireflies"))
check("file entry point", r$status == "ok" && r$source == "demo.csv")

# Any three-level nesting: horses in races at racetracks, with neither
# conditions nor event counts.
rs <- system.file("extdata", "races-settings.csv", package = "fireflies")
races <- read.csv(system.file("extdata", "races.csv", package = "fireflies"),
                  stringsAsFactors = FALSE)
r <- chk(races, rs)
check("race data pass with no warnings", r$status == "ok" && nrow(r$data) == nrow(races))
check("levels take their labels", r$level == "horse" &&
      identical(unlist(r$levels), c(top = "racetrack", middle = "race", bottom = "horse")))
check("messages use the labels", has(r, "nesting", "note", "more than one racetrack"))
check("printed counts use the labels",
      any(grepl("racetrack +race +horse +rows", capture.output(print(r)))))
d <- rbind(races, races[10, ])
r <- chk(d, rs)
check("duplicate horse without conditions flagged, pointing at role 'condition'",
      has(r, "duplicates", "warning", "same horse\\. .*role 'condition'"))
d <- races; d$speed_m_s[3] <- "fast"
check("non-numeric measure flagged without an event count",
      has(chk(d, rs), "measures", "warning", "speed_m_s"))
s_old <- as.data.frame(read_settings(rs)); s_old$role[s_old$role == "top"] <- "animal"
s_old$label[s_old$role == "animal"] <- NA
check("old role names still accepted, labeled by name",
      chk(races, read_settings(s_old))$levels$top == "animal")
s_ne <- as.data.frame(s); s_ne <- s_ne[s_ne$role != "event_count", ]
r <- chk(demo, read_settings(s_ne))
check("no event count: a note, not a failure",
      r$status == "ok" && has(r, "event counts", "note", "not checked against events"))

# Empty units are flagged until the user accepts them; no row is removed.
eu <- function(r) r$findings[r$findings$check == "empty units", ]
z <- demo$n_events == 0
key <- paste(demo$mouse_id, demo$slice_id, demo$roi_id)
nev <- as.logical(ave(z, key, FUN = all))
r <- check_export(demo, s); e <- eu(r)
check("empty cells: a warning until accepted", r$status == "warnings" && all(e$severity == "warning") &&
      nrow(r$data) == nrow(demo))
check("empty in every condition and in some are separate, with their rows", nrow(e) == 2 &&
      identical(e$rows[[1]], which(nev)) && identical(e$rows[[2]], which(z & !nev)))
r <- check_export(demo, s, accept_empty = TRUE)
check("accepted: the same findings, as notes", r$status == "ok" && identical(eu(r)$rows, e$rows) &&
      all(eu(r)$severity == "note"))
d <- demo; i <- d$slice_id == d$slice_id[1] & d$treatment == "drug"
d$n_events[i] <- 0; d$freq[i] <- 0; d$amp_median[i] <- NA; d$width_median[i] <- NA
e <- eu(check_export(d, s))
check("a slice with no events in one condition is named",
      any(grepl("1 slice(s) have no events in any cell in at least one condition: 'A-m01 / A-s01'",
                e$message, fixed = TRUE)) && !any(grepl("no 'amp_median' value", e$message)))
sm <- summarize_levels(d, s, "amp_median"); g <- sm$group[sm$group$.group == "A" & sm$group$.x == "drug", ]
m <- sm$middle$s_mean[sm$middle$.group == "A" & sm$middle$.x == "drug"]
check("SE counts only slices with a value", g$n_middle == 5 &&
      isTRUE(all.equal(g$g_se, sd(m, na.rm = TRUE) / sqrt(5))))
d <- demo; d$amp_median[i] <- NA
check("a slice with no value for one measure is named",
      any(grepl("1 slice(s) have no 'amp_median' value", eu(check_export(d, s))$message, fixed = TRUE)))
check("without an event count, empties are found from the measures",
      identical(eu(check_export(demo, read_settings(s_ne)))$rows[[1]], which(nev)))
check("no empties in the races", !nrow(eu(check_export(races, read_settings(rs)))))

cat(sprintf("\n%d checks passed\n", n_pass))
