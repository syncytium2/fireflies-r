# Command-line interface. The `fireflies` command (install_cli()) is a two-line
# shim that calls cli() and exits with its return value, so everything here is
# testable from R. Written for people and for coding agents: --json gives a
# stable machine-readable report, and exit codes say what happened.

.EXIT <- c(ok = 0L, warnings = 1L, refused = 2L, usage = 64L)

.cli_help <- list(
  main = c(
    "fireflies: check data nested three levels deep (cells in slices in animals, horses",
    "in races at racetracks, pupils in classes in schools) before plotting or modeling.",
    "",
    "Usage: fireflies <command> [options]",
    "",
    "Commands:",
    "  check             Check an export against its column settings.",
    "  settings-template Write a starting column settings file.",
    "  help [command]    Show help for a command.",
    "",
    "Options: --version, --help",
    "",
    "Exit codes: 0 no warnings; 1 warnings (report written); 2 export refused",
    "(a declared column is missing); 64 usage or settings error.",
    "",
    "Not yet available: plot, stats. Format: https://github.com/syncytium2/fireflies-r"),
  check = c(
    "Usage: fireflies check <export.csv> --settings <settings.csv> [options]",
    "",
    "Reads the export, checks it against the settings, and reports every problem with",
    "the rows involved. No row is dropped. Rows are numbered from 1 after the header.",
    "",
    "Options:",
    "  --settings FILE   Column settings CSV (required). See: fireflies settings-template",
    "  --labels FILE     Label renames CSV (column,from,to), applied before checking.",
    "  --json            Print a JSON report instead of text.",
    "  --max-rows N      Row numbers listed per finding (default 8 for text, 50 for",
    "                    JSON; 0 lists all). Each finding's n is always the full count.",
    "",
    "JSON fields: fireflies_version, command, source, status (ok | warnings | refused),",
    "level (label of the lowest level), levels {top, middle, bottom} (labels), n_rows,",
    "counts[] (group, top, middle, bottom, rows: distinct units per group),",
    "findings[] (check, severity: error | warning | note, message, n, rows[],",
    "rows_truncated)."),
  `settings-template` = c(
    "Usage: fireflies settings-template [--out FILE]",
    "",
    "Writes an example column settings CSV to FILE, or to standard output. Edit the",
    "column names to match your export. Roles: top, middle (required); bottom,",
    "condition, condition_order, group, series, event_count (optional); one metric row",
    "per measure, with metric_type rate | per_event_size | per_event_spread | other.",
    "The label column names each level in messages (e.g. racetrack, race, horse).",
    "animal, slice and cell are accepted for top, middle and bottom.")
)

.say <- function(lines, con = stdout()) writeLines(lines, con)

.parse_args <- function(args, flags, valued) {
  pos <- character(0); opt <- list(); i <- 1L
  while (i <= length(args)) {
    a <- args[i]
    if (startsWith(a, "--")) {
      kv <- strsplit(sub("^--", "", a), "=", fixed = TRUE)[[1]]
      key <- kv[1]
      if (key %in% flags) {
        opt[[key]] <- TRUE
      } else if (key %in% valued) {
        if (length(kv) > 1) opt[[key]] <- paste(kv[-1], collapse = "=")
        else if (i < length(args)) { i <- i + 1L; opt[[key]] <- args[i] }
        else stop("option --", key, " needs a value", call. = FALSE)
      } else stop("unknown option --", key, call. = FALSE)
    } else pos <- c(pos, a)
    i <- i + 1L
  }
  list(pos = pos, opt = opt)
}

.check_json <- function(res, max_rows) {
  f <- res$findings
  findings <- lapply(seq_len(nrow(f)), function(i) {
    r <- f$rows[[i]]
    keep <- if (max_rows > 0) utils::head(r, max_rows) else r
    list(check = f$check[i], severity = f$severity[i], message = f$message[i],
         n = f$n[i], rows = I(as.integer(keep)), rows_truncated = length(keep) < length(r))
  })
  out <- list(
    fireflies_version = as.character(utils::packageVersion("fireflies")),
    command = "check", source = res$source, status = res$status, level = res$level,
    levels = res$levels, n_rows = res$n_rows,
    counts = if (is.null(res$counts)) I(list()) else res$counts,
    findings = if (length(findings)) findings else I(list()))
  jsonlite::toJSON(out, auto_unbox = TRUE, null = "null", na = "null", digits = NA,
                   pretty = TRUE, dataframe = "rows")
}

#' Command-line interface
#'
#' @param args Command-line arguments, as from \code{commandArgs(trailingOnly = TRUE)}.
#' @return The exit status, invisibly: 0 no warnings, 1 warnings, 2 export
#'   refused, 64 usage or settings error.
cli <- function(args = commandArgs(trailingOnly = TRUE)) {
  usage_error <- function(msg, topic = "main") {
    .say(paste0("fireflies: ", msg), stderr())
    .say(sprintf("Run 'fireflies help%s' for usage.",
                 if (topic == "main") "" else paste0(" ", topic)), stderr())
    invisible(.EXIT[["usage"]])
  }
  if (!length(args) || args[1] %in% c("--help", "-h")) { .say(.cli_help$main); return(invisible(0L)) }
  if (args[1] == "--version") {
    .say(paste("fireflies", as.character(utils::packageVersion("fireflies"))))
    return(invisible(0L))
  }
  cmd <- args[1]; rest <- args[-1]
  if (cmd == "help") {
    topic <- if (length(rest)) rest[1] else "main"
    if (!topic %in% names(.cli_help)) return(usage_error(sprintf("no help for '%s'", topic)))
    .say(.cli_help[[topic]]); return(invisible(0L))
  }
  if (!cmd %in% c("check", "settings-template")) {
    if (cmd %in% c("plot", "stats"))
      return(usage_error(sprintf("'%s' is not available yet; only 'check' is", cmd)))
    return(usage_error(sprintf("unknown command '%s'", cmd)))
  }
  if (any(rest %in% c("--help", "-h"))) { .say(.cli_help[[cmd]]); return(invisible(0L)) }

  if (cmd == "settings-template") {
    p <- tryCatch(.parse_args(rest, character(0), "out"),
                  error = function(e) e)
    if (inherits(p, "error")) return(usage_error(conditionMessage(p), cmd))
    src <- system.file("extdata", "columns-example.csv", package = "fireflies")
    if (is.null(p$opt$out)) { .say(readLines(src)); return(invisible(0L)) }
    if (file.exists(p$opt$out))
      return(usage_error(sprintf("%s already exists; not overwriting", p$opt$out), cmd))
    file.copy(src, p$opt$out)
    .say(sprintf("Wrote %s. Edit the column names to match your export.", p$opt$out), stderr())
    return(invisible(0L))
  }

  # check
  p <- tryCatch(.parse_args(rest, "json", c("settings", "labels", "max-rows")),
                error = function(e) e)
  if (inherits(p, "error")) return(usage_error(conditionMessage(p), cmd))
  if (length(p$pos) != 1) return(usage_error("give exactly one export file", cmd))
  if (is.null(p$opt$settings)) return(usage_error("--settings is required", cmd))
  json <- isTRUE(p$opt$json)
  max_rows <- if (is.null(p$opt[["max-rows"]])) (if (json) 50L else 8L) else
    suppressWarnings(as.integer(p$opt[["max-rows"]]))
  if (is.na(max_rows) || max_rows < 0) return(usage_error("--max-rows must be 0 or more", cmd))
  res <- tryCatch(
    check_export_file(p$pos, p$opt$settings,
                      labels = if (is.null(p$opt$labels)) NULL else read_labels(p$opt$labels)),
    error = function(e) e)
  if (inherits(res, "error")) return(usage_error(conditionMessage(res), cmd))
  if (json) .say(.check_json(res, max_rows))
  else .say(format(res, max_rows = if (max_rows == 0) .Machine$integer.max else max_rows))
  invisible(.EXIT[[res$status]])
}

#' Install the fireflies command
#'
#' Writes a small \code{fireflies} script that runs \code{fireflies::cli()}.
#' Nothing is written unless you call this.
#'
#' @param dir Folder for the script; should be on your PATH.
#' @param overwrite Replace an existing script.
#' @return The script's path, invisibly.
install_cli <- function(dir = "~/.local/bin", overwrite = FALSE) {
  dir <- path.expand(dir)
  if (!dir.exists(dir)) stop("folder does not exist: ", dir, call. = FALSE)
  win <- .Platform$OS.type == "windows"
  path <- file.path(dir, if (win) "fireflies.cmd" else "fireflies")
  if (file.exists(path) && !overwrite)
    stop(path, " exists; use overwrite = TRUE to replace it", call. = FALSE)
  rscript <- file.path(R.home("bin"), if (win) "Rscript.exe" else "Rscript")
  body <- if (win) {
    sprintf('@"%s" -e "quit(status = fireflies::cli())" --args %%*', rscript)
  } else c(sprintf("#!%s", rscript),
           "# fireflies command; see fireflies::install_cli()",
           "quit(status = fireflies::cli(), save = \"no\")")
  writeLines(body, path)
  if (!win) Sys.chmod(path, "755")
  on_path <- normalizePath(dir) %in%
    normalizePath(strsplit(Sys.getenv("PATH"), .Platform$path.sep)[[1]], mustWork = FALSE)
  message("Installed ", path, if (!on_path) paste0(". Add ", dir, " to your PATH.") else "")
  invisible(path)
}
