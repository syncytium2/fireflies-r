# Plain-R tests of the command-line interface (no testthat).
library(fireflies)

n_pass <- 0L
check <- function(label, ok) {
  if (!isTRUE(ok)) stop("FAILED: ", label, call. = FALSE)
  n_pass <<- n_pass + 1L
  cat("ok  ", label, "\n")
}
run <- function(...) {
  out <- character(0); err <- character(0)
  zz <- textConnection("err", "w", local = TRUE)
  sink(zz, type = "message")
  out <- capture.output(status <- cli(c(...)))
  sink(type = "message"); close(zz)
  list(status = status, out = out, err = err)
}

csv <- system.file("extdata", "demo.csv", package = "fireflies")
set <- system.file("extdata", "columns-example.csv", package = "fireflies")

r <- run()
check("no arguments: help, exit 0", r$status == 0 && any(grepl("Commands:", r$out)))
r <- run("--version")
check("--version", r$status == 0 && grepl("^fireflies [0-9]", r$out[1]))
r <- run("help", "check")
check("help check", r$status == 0 && any(grepl("--settings", r$out)))
r <- run("check", "--help")
check("check --help", r$status == 0 && any(grepl("Exit|JSON", r$out)))

r <- run("check", csv, "--settings", set, "--json")
j <- jsonlite::fromJSON(paste(r$out, collapse = "\n"), simplifyVector = FALSE)
check("empty cells: exit 1 until accepted", r$status == 1 && length(j$findings) == 2 &&
      all(vapply(j$findings, function(f) f$check == "empty units", NA)))
r <- run("check", csv, "--settings", set, "--accept-empty")
check("clean export: exit 0, text report", r$status == 0 && any(grepl("OK", r$out)))

r <- run("check", csv, "--settings", set, "--json", "--accept-empty")
j <- jsonlite::fromJSON(paste(r$out, collapse = "\n"), simplifyVector = FALSE)
check("JSON parses with the documented fields",
      all(c("fireflies_version", "command", "source", "status", "level", "levels", "n_rows",
            "counts", "findings") %in% names(j)))
check("JSON: status ok, 1354 rows, 4 groups",
      j$status == "ok" && j$n_rows == 1354 && length(j$counts) == 4 && all(vapply(j$findings, function(f) f$severity == "note", NA)))

# Warnings: exit 1; rows truncated per --max-rows, n is the full count.
d <- read.csv(csv, stringsAsFactors = FALSE)
d$freq[d$n_events > 0][1:20] <- 0
bad <- tempfile(fileext = ".csv"); write.csv(d, bad, row.names = FALSE)
r <- run("check", bad, "--settings", set, "--json", "--max-rows", "5")
j <- jsonlite::fromJSON(paste(r$out, collapse = "\n"), simplifyVector = FALSE)
f <- Filter(function(x) x$check == "events vs measures", j$findings)[[1]]
check("warnings: exit 1", r$status == 1 && j$status == "warnings")
check("rows truncated to --max-rows, n is the full count",
      f$n == 20 && length(f$rows) == 5 && isTRUE(f$rows_truncated))
r <- run("check", bad, "--settings", set, "--json", "--max-rows=0")
j <- jsonlite::fromJSON(paste(r$out, collapse = "\n"), simplifyVector = FALSE)
f <- Filter(function(x) x$check == "events vs measures", j$findings)[[1]]
check("--max-rows=0 lists all rows", length(f$rows) == 20 && !isTRUE(f$rows_truncated))

# Refused: exit 2.
d2 <- d[, names(d) != "n_events"]
bad2 <- tempfile(fileext = ".csv"); write.csv(d2, bad2, row.names = FALSE)
r <- run("check", bad2, "--settings", set, "--json")
j <- jsonlite::fromJSON(paste(r$out, collapse = "\n"), simplifyVector = FALSE)
check("refused: exit 2, error finding", r$status == 2 && j$status == "refused" &&
      j$findings[[1]]$severity == "error")

# Usage errors: exit 64, message on stderr, nothing on stdout.
r <- run("check", csv)
check("missing --settings: exit 64", r$status == 64 && any(grepl("--settings", r$err)) &&
      !length(r$out))
r <- run("check", csv, "--settings", set, "--colour")
check("unknown option: exit 64", r$status == 64 && any(grepl("unknown option", r$err)))
r <- run("check", "no-such-file.csv", "--settings", set)
check("missing export: exit 64", r$status == 64 && any(grepl("not found", r$err)))
r <- run("frobnicate")
check("unknown command: exit 64", r$status == 64)
for (cmd in c("stats", "plot")) {
  r <- run("help", cmd)
  check(paste("help", cmd), r$status == 0 && any(grepl("--measure", r$out)))
}
bs <- tempfile(fileext = ".csv"); writeLines(c("role,column", "slice,slice_id"), bs)
r <- run("check", csv, "--settings", bs)
check("bad settings: exit 64, names the problem", r$status == 64 &&
      any(grepl("missing required role", r$err)))

# settings-template.
r <- run("settings-template")
check("settings-template to stdout", r$status == 0 && grepl("^role,column", r$out[1]))
out <- tempfile(fileext = ".csv")
r <- run("settings-template", "--out", out)
check("settings-template --out writes a readable file",
      r$status == 0 && nrow(read_settings(out)) > 0)
r <- run("settings-template", "--out", out)
check("settings-template refuses to overwrite", r$status == 64)

# install_cli writes an executable script (to a temp folder).
td <- tempfile(); dir.create(td)
p <- suppressMessages(install_cli(td))
check("install_cli writes the script", file.exists(p))
check("install_cli refuses to overwrite", inherits(try(install_cli(td), silent = TRUE), "try-error"))

cat(sprintf("\n%d checks passed\n", n_pass))
