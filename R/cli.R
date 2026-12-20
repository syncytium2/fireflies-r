# Command-line interface. The `fireflies` command (install_cli()) is a two-line
# shim that calls cli() and exits with its return value, so everything here is
# testable from R. Written for people and for coding agents: --json gives a
# stable machine-readable report, and exit codes say what happened.

.EXIT <- c(ok = 0L, warnings = 1L, refused = 2L, usage = 64L, internal = 70L)

.cli_help <- list(
  main = c(
    "fireflies: check data nested three levels deep (cells in slices in animals, horses",
    "in races at racetracks, pupils in classes in schools), then draw and model it.",
    "",
    "Usage: fireflies <command> [options]",
    "",
    "Commands:",
    "  check             Check an export against its column settings.",
    "  stats             Fit a mixed model to one measure, with pairwise contrasts.",
    "  plot              Draw one measure: units, middle-level means and group means.",
    "  settings-template Write a starting column settings file.",
    "  help [command]    Show help for a command.",
    "",
    "Options: --version, --help",
    "",
    "Exit codes: 0 no warnings; 1 warnings, from the checks or the model (output",
    "written); 2 export refused (a declared column is missing); 64 usage, settings or",
    "model error; 70 internal error.",
    "",
    "Format: https://github.com/syncytium2/fireflies-r"),
  check = c(
    "Usage: fireflies check <export.csv> --settings <settings.csv> [options]",
    "",
    "Reads the export, checks it against the settings, and reports every problem with",
    "the rows involved. No row is dropped. Rows are numbered from 1 after the header.",
    "",
    "Options:",
    "  --settings FILE   Column settings CSV (required). See: fireflies settings-template",
    "  --labels FILE     Label renames CSV (column,from,to), applied before checking.",
    "  --accept-empty    Empty units have been looked at and are to be kept: report them",
    "                    as notes, not warnings.",
    "  --json            Print a JSON report instead of text.",
    "  --max-rows N      Row numbers listed per finding (default 8 for text, 50 for",
    "                    JSON; 0 lists all). Each finding's n is always the full count.",
    "",
    "JSON fields: fireflies_version, command, source, status (ok | warnings | refused),",
    "level (label of the lowest level), levels {top, middle, bottom} (labels), n_rows,",
    "counts[] (group, top, middle, bottom, rows: distinct units per group),",
    "findings[] (check, severity: error | warning | note, message, n, rows[],",
    "rows_truncated)."),
  stats = c(
    "Usage: fireflies stats <export.csv> --settings <settings.csv> --measure NAME [options]",
    "",
    "Checks the export as 'fireflies check' does, then fits a linear mixed model to one",
    "measure (afex, Kenward-Roger df) and gives F tests and Bonferroni-adjusted contrasts.",
    "Every contrast family the model supports is reported; choosing among them is yours.",
    "",
    "Options:",
    "  --settings FILE   Column settings CSV (required).",
    "  --measure NAME    The measure's column name (required).",
    "  --series NAME     The series to model; required if the file holds several.",
    "  --compare A,B     Conditions to model, in recording order. Default: all.",
    "  --fixed TERMS     Fixed effects, in the words group and condition.",
    "                    Default: 'group * condition', or the one that has two levels.",
    "  --random TERMS    Random effects, in the words top, middle, bottom, condition.",
    "                    Default: '(1 | top) + (1 + condition | middle) + (1 | bottom)',",
    "                    less any level the data do not have or repeat; for data without",
    "                    conditions, '(1 | top) + (1 | middle)'.",
    "  --labels FILE     Label renames CSV (column,from,to), applied first.",
    "  --accept-empty    Empty units have been looked at and are to be kept: report them",
    "                    as notes, not warnings.",
    "  --json            Print a JSON report instead of text.",
    "  --max-rows N      Row numbers listed per finding; 0 lists all.",
    "",
    "Exit 1 means warnings from the checks or messages from the model (such as a",
    "singular fit); the report is complete. See the JSON fields 'findings' and 'messages'.",
    "The transform comes from the settings; contrasts are on that scale, with ratios",
    "added for log10."),
  plot = c(
    "Usage: fireflies plot <export.csv> --settings <settings.csv> --measure NAME --out FILE",
    "                      [options]",
    "",
    "Checks the export as 'fireflies check' does, then draws one measure: each unit, the",
    "middle-level means, and the group mean +/- SE of those means. Two or more conditions",
    "give a before/after figure; one condition, or none, puts the groups side by side.",
    "",
    "Options:",
    "  --settings FILE   Column settings CSV (required).",
    "  --measure NAME    The measure's column name (required).",
    "  --out FILE        Figure to write, .pdf or .png (required). Never overwritten.",
    "  --series NAME     The series to draw; required if the file holds several.",
    "  --compare A,B     Conditions to draw, in order. Default: all.",
    "  --condition A     Draw this one condition, groups side by side.",
    "  --ymin N, --ymax N  Axis limits. Values above the top are counted on the figure.",
    "  --width N, --height N  Size in inches.",
    "  --labels FILE     Label renames CSV (column,from,to), applied first.",
    "  --accept-empty    Empty units have been looked at and are to be kept: report them",
    "                    as notes, not warnings.",
    "  --json            Print a JSON report instead of text.",
    "  --max-rows N      Row numbers listed per finding; 0 lists all.",
    "",
    "Exit 1 means the figure was written and there are warnings to read."),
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

.row_list <- function(r, max_rows) {
  keep <- if (max_rows > 0) utils::head(r, max_rows) else r
  list(n = length(r), rows = I(as.integer(keep)), rows_truncated = length(keep) < length(r))
}

.findings_json <- function(f, max_rows) {
  out <- lapply(seq_len(nrow(f)), function(i)
    c(list(check = f$check[i], severity = f$severity[i], message = f$message[i]),
      .row_list(f$rows[[i]], max_rows)))
  if (length(out)) out else I(list())
}

.to_json <- function(x) jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", na = "null",
                                         digits = NA, pretty = TRUE, dataframe = "rows")

# Every report has these fields; `extra` goes between the counts and the findings.
.report_json <- function(res, max_rows, command = "check", status = res$status, extra = NULL) {
  .to_json(c(list(
    fireflies_version = as.character(utils::packageVersion("fireflies")),
    command = command, source = res$source, status = status, level = res$level,
    levels = res$levels, n_rows = res$n_rows,
    counts = if (is.null(res$counts)) I(list()) else res$counts),
    extra, list(findings = .findings_json(res$findings, max_rows))))
}

.num_opt <- function(opt, name, positive = FALSE) {
  if (is.null(opt[[name]])) return(NULL)
  v <- suppressWarnings(as.numeric(opt[[name]]))
  if (is.na(v) || !is.finite(v) || (positive && v <= 0))
    .ff_stop("--", name, " must be a ", if (positive) "positive ", "number")
  v
}

.list_opt <- function(x) if (is.null(x)) NULL else {
  v <- trimws(strsplit(x, ",", fixed = TRUE)[[1]])
  if (!length(v) || any(!nzchar(v))) .ff_stop("--compare needs condition names separated by commas")
  v
}

# Run fn, keeping its warnings and messages as text.
.collect <- function(fn) {
  msgs <- character(0)
  value <- withCallingHandlers(fn(),
    warning = function(w) { msgs <<- c(msgs, conditionMessage(w)); invokeRestart("muffleWarning") },
    message = function(m) { msgs <<- c(msgs, trimws(conditionMessage(m)))
                            invokeRestart("muffleMessage") })
  list(value = value, messages = unique(msgs))
}

.cli_stats <- function(res, opt) {
  a <- list(res, measure = opt$measure, compare = .list_opt(opt$compare), series = opt$series)
  if (!is.null(opt$fixed))  a$fixed  <- opt$fixed
  if (!is.null(opt$random)) a$random <- opt$random
  # Load the model packages first: their start-up messages are not about the fit.
  suppressWarnings(suppressMessages(for (p in c("afex", "emmeans")) requireNamespace(p, quietly = TRUE)))
  fit <- do.call(fit_nested, a)
  has <- c("group", "condition") %in% fit$fixed_terms
  families <- c(if (has[2]) "condition", if (all(has)) "group_condition", if (has[1] && !has[2]) "group")
  got <- .collect(function() lapply(stats::setNames(families, families),
                                    function(b) posthoc(fit, by = b)))
  messages <- unique(c(fit$messages, got$messages))
  list(messages = messages,
       json = function(max_rows) list(
         measure = fit$measure, series = opt$series, transform = fit$transform,
         conditions = I(rev(fit$levels$condition)), groups = I(fit$levels$group),
         formula = fit$formula, method = "afex::mixed, Kenward-Roger df, sum-to-zero contrasts",
         n = as.list(fit$n), excluded = .row_list(fit$excluded, max_rows),
         anova = fit$anova,
         contrasts = lapply(unname(families), function(b) list(
           by = b, adjust = attr(got$value[[b]], "adjust"), level = 0.95,
           scale = fit$transform, rows = got$value[[b]])),
         messages = I(messages)),
       text = function() {
         title <- c(condition = "Conditions, groups pooled",
                    group_condition = "Conditions within each group, and groups within each condition",
                    group = "Groups")
         fit$messages <- messages
         c(utils::capture.output(print(fit)),
           unlist(lapply(families, function(b) c("", sprintf(
             "%s (Bonferroni over %d, %s scale):", title[[b]], nrow(got$value[[b]]),
             if (fit$transform == "none") "measured" else fit$transform),
             .contrast_lines(got$value[[b]])))))
       })
}

.contrast_lines <- function(x) {
  if (all(is.na(x$within))) x$within <- NULL
  old <- options(width = 200); on.exit(options(old))
  utils::capture.output(print(x, row.names = FALSE, digits = 4))
}

# Checked before the export is read, so a bad path fails at once.
.check_out <- function(out) {
  if (!grepl("\\.(pdf|png)$", out, ignore.case = TRUE)) .ff_stop("--out must end in .pdf or .png")
  if (file.exists(out)) .ff_stop(out, " already exists; not overwriting")
  if (!dir.exists(dirname(out))) .ff_stop("folder does not exist: ", dirname(out))
}

.cli_plot <- function(res, opt) {
  compare <- .list_opt(opt$compare)
  if (length(compare) == 1) .ff_stop("--compare needs two or more conditions; use --condition for one")
  axis <- list(min = .num_opt(opt, "ymin"), max = .num_opt(opt, "ymax"))
  axis <- axis[!vapply(axis, is.null, logical(1))]
  width <- .num_opt(opt, "width", TRUE); height <- .num_opt(opt, "height", TRUE)
  sm <- summarize_levels(res, measure = opt$measure, series = opt$series,
                         compare = if (is.null(opt$condition)) compare else opt$condition)
  if (!any(is.finite(sm$data$.y))) .ff_stop("'", opt$measure, "' has no values to draw")
  ax <- .ff_axis(axis, .ff_metric(sm$settings, opt$measure), sm$data$.y)
  if (ax$min >= ax$max) .ff_stop("the axis minimum (", ax$min, ") must be below its maximum (", ax$max, ")")
  if (ax$scale == "log" && ax$min <= 0) .ff_stop("--ymin must be above 0 on a log axis")
  conditions <- levels(sm$data$.x); groups <- levels(droplevels(sm$data$.group))
  kind <- if (length(conditions) > 1) "before_after" else "levels"
  if (is.null(width)) width <- max(3, 1 + if (kind == "levels") 1.1 * length(groups) else
                                     0.8 * length(groups) * length(conditions))
  if (is.null(height)) height <- 3.5
  # A value below the axis is not drawn, and the figure itself does not say so.
  below <- sum(sm$data$.y < ax$min, na.rm = TRUE); above <- sum(sm$data$.y > ax$max, na.rm = TRUE)
  ext <- tolower(sub(".*\\.", "", opt$out))
  tmp <- tempfile(".fireflies-", tmpdir = dirname(opt$out), fileext = paste0(".", ext))
  on.exit(unlink(tmp))
  got <- .collect(function() {
    p <- if (kind == "before_after")
      plot_before_after(res, measure = opt$measure, compare = compare, axis = axis, series = opt$series)
    else plot_levels(res, measure = opt$measure, condition = conditions, axis = axis, series = opt$series)
    ggplot2::ggsave(tmp, p, device = ext, width = width, height = height, dpi = 300,
                    limitsize = FALSE)
  })
  if (!isTRUE(file.copy(tmp, opt$out, overwrite = FALSE))) stop("could not write ", opt$out)
  messages <- unique(c(sm$notes, if (below) sprintf(
    "%d value(s) are below the axis minimum (%s) and are not drawn.", below, format(ax$min)),
    if (length(sm$unlabeled)) sprintf("%d row(s) have no condition label and are not drawn.",
                                      length(sm$unlabeled)), got$messages))
  list(messages = messages,
       json = function(max_rows) list(
         measure = opt$measure, series = opt$series, plot = kind, out = opt$out,
         width = width, height = height, conditions = I(conditions), groups = I(groups),
         axis = list(scale = ax$scale, min = ax$min, max = ax$max),
         above_axis = above, below_axis = below, messages = I(messages)),
       text = function() c(sprintf("Wrote %s (%s, %g x %g in).", opt$out,
                                   c(before_after = "before/after", levels = "groups side by side")[[kind]],
                                   width, height),
                           if (length(messages)) c("", "Messages:", paste0("  ", messages))))
}

#' Command-line interface
#'
#' @param args Command-line arguments, as from \code{commandArgs(trailingOnly = TRUE)}.
#' @return The exit status, invisibly: 0 no warnings, 1 warnings, 2 export
#'   refused, 64 usage, settings or model error, 70 internal error.
cli <- function(args = commandArgs(trailingOnly = TRUE)) {
  # Rscript exits 1 on an uncaught error, which here would read as "warnings".
  tryCatch(.cli_run(args), error = function(e) {
    .say(paste0("fireflies: internal error: ", conditionMessage(e)), stderr())
    .say("Please report it: https://github.com/syncytium2/fireflies-r/issues", stderr())
    invisible(.EXIT[["internal"]])
  })
}

.cli_run <- function(args) {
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
  if (!cmd %in% c("check", "stats", "plot", "settings-template"))
    return(usage_error(sprintf("unknown command '%s'", cmd)))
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

  # check, stats, plot
  valued <- c("settings", "labels", "max-rows", switch(cmd,
    stats = c("measure", "series", "compare", "fixed", "random"),
    plot  = c("measure", "series", "compare", "condition", "out", "ymin", "ymax", "width", "height")))
  p <- tryCatch(.parse_args(rest, c("json", "accept-empty"), valued),
                error = function(e) e)
  if (inherits(p, "error")) return(usage_error(conditionMessage(p), cmd))
  if (length(p$pos) != 1) return(usage_error("give exactly one export file", cmd))
  if (is.null(p$opt$settings)) return(usage_error("--settings is required", cmd))
  for (o in switch(cmd, stats = "measure", plot = c("measure", "out")))
    if (is.null(p$opt[[o]])) return(usage_error(sprintf("--%s is required", o), cmd))
  if (!is.null(p$opt$compare) && !is.null(p$opt[["condition"]]))
    return(usage_error("give --compare or --condition, not both", cmd))
  if (cmd == "plot") {
    bad <- tryCatch(.check_out(p$opt$out), fireflies_error = function(e) e)
    if (inherits(bad, "error")) return(usage_error(conditionMessage(bad), cmd))
  }
  json <- isTRUE(p$opt$json)
  max_rows <- if (is.null(p$opt[["max-rows"]])) (if (json) 50L else 8L) else
    suppressWarnings(as.integer(p$opt[["max-rows"]]))
  if (is.na(max_rows) || max_rows < 0) return(usage_error("--max-rows must be 0 or more", cmd))
  res <- tryCatch(
    check_export_file(p$pos, p$opt$settings,
                      labels = if (is.null(p$opt$labels)) NULL else read_labels(p$opt$labels),
                      accept_empty = isTRUE(p$opt[["accept-empty"]])),
    error = function(e) e)
  if (inherits(res, "error")) return(usage_error(conditionMessage(res), cmd))
  text_rows <- if (max_rows == 0) .Machine$integer.max else max_rows
  if (cmd == "check" || res$status == "refused") {
    .say(if (json) .report_json(res, max_rows, cmd) else format(res, max_rows = text_rows))
    return(invisible(.EXIT[[res$status]]))
  }
  run <- tryCatch(switch(cmd, stats = .cli_stats, plot = .cli_plot)(res, p$opt),
                  fireflies_error = function(e) e)
  if (inherits(run, "error")) return(usage_error(conditionMessage(run), cmd))
  status <- if (length(run$messages)) "warnings" else res$status
  .say(if (json) .report_json(res, max_rows, cmd, status, run$json(max_rows))
       else c(format(res, max_rows = text_rows), "", run$text()))
  invisible(.EXIT[[status]])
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
