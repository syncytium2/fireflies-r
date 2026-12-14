# check_export(): reports every problem in an export and drops nothing.
#
# Severities:
#   error   - the export cannot be read as declared (a declared column is absent).
#             Checking stops; status "refused".
#   warning - rows the figures or models will mishandle, or that suggest a
#             broken export. Rows are kept.
#   note    - worth knowing; nothing is wrong.

.new_findings <- function() {
  data.frame(check = character(0), severity = character(0), message = character(0),
             n = integer(0), rows = I(list()), stringsAsFactors = FALSE)
}

.add <- function(f, check, severity, message, rows = integer(0)) {
  rbind(f, data.frame(check = check, severity = severity, message = message,
                      n = length(rows), rows = I(list(as.integer(rows))),
                      stringsAsFactors = FALSE))
}

.col <- function(s, role) {
  x <- s$column[s$role == role]
  if (length(x)) x else NULL
}

.as_num <- function(x) suppressWarnings(as.numeric(as.character(x)))

.fmt_vals <- function(x, max = 6) {
  x <- unique(x)
  out <- paste(sprintf("'%s'", utils::head(x, max)), collapse = ", ")
  if (length(x) > max) out <- paste0(out, sprintf(" and %d more", length(x) - max))
  out
}

#' Check an export against column settings
#'
#' @param data A data frame, one row per cell (or slice) and condition.
#' @param settings Column settings: a path, a data frame, or the result of
#'   \code{read_settings()}.
#' @param labels Optional label renames (\code{read_labels()}), applied before
#'   checking.
#' @param source Optional name of the data's origin, shown in the report.
#' @return An object of class \code{fireflies_check}: \code{status},
#'   \code{findings}, \code{counts}, \code{level} and \code{data} (all rows,
#'   renames applied, plus \code{.unit}, a nested unit ID).
check_export <- function(data, settings, labels = NULL, source = NULL) {
  s <- if (inherits(settings, "fireflies_settings")) settings else read_settings(settings)
  if (!is.null(labels) && !is.data.frame(labels)) labels <- read_labels(labels)
  if (!is.data.frame(data)) stop("data must be a data frame", call. = FALSE)
  f <- .new_findings()
  level <- if (is.null(.col(s, "cell"))) "slice" else "cell"
  out <- function(status, d = data, counts = NULL)
    structure(list(status = status, findings = f, counts = counts, level = level,
                   data = d, settings = s, source = source, n_rows = nrow(data)),
              class = "fireflies_check")

  # Declared columns present.
  missing <- setdiff(s$column, names(data))
  if (length(missing)) {
    f <- .add(f, "columns", "error", sprintf(
      "Declared column(s) not in the data: %s. Columns found: %s.",
      paste(missing, collapse = ", "), paste(names(data), collapse = ", ")))
    return(out("refused"))
  }
  if (!nrow(data)) {
    f <- .add(f, "columns", "error", "The data have no rows.")
    return(out("refused"))
  }
  rows <- seq_len(nrow(data))

  # Label renames.
  id_roles <- intersect(c("animal", "slice", "cell", "condition", "group"), s$role)
  for (r in id_roles) data[[.col(s, r)]] <- trimws(as.character(data[[.col(s, r)]]))
  if (!is.null(labels) && nrow(labels)) {
    for (i in seq_len(nrow(labels))) {
      cn <- labels$column[i]
      if (!cn %in% names(data)) {
        f <- .add(f, "labels", "note", sprintf(
          "Rename for column '%s' skipped: no such column.", cn))
        next
      }
      hit <- which(as.character(data[[cn]]) == labels$from[i])
      if (length(hit)) {
        data[[cn]] <- as.character(data[[cn]])
        data[[cn]][hit] <- labels$to[i]
        f <- .add(f, "labels", "note", sprintf("Renamed '%s' to '%s' in column '%s'.",
                  labels$from[i], labels$to[i], cn), hit)
      }
    }
  }

  # Missing IDs.
  for (r in id_roles) {
    v <- data[[.col(s, r)]]
    blank <- which(is.na(v) | !nzchar(v))
    if (length(blank)) f <- .add(f, "ids", "warning", sprintf(
      "Column '%s' (%s) is empty in %d row(s).", .col(s, r), r, length(blank)), blank)
  }

  # Event counts.
  ec_col <- .col(s, "event_count")
  ec <- .as_num(data[[ec_col]])
  bad_ec <- which(is.na(ec) | ec < 0 | ec != round(ec))
  if (length(bad_ec)) f <- .add(f, "event counts", "warning", sprintf(
    "Column '%s' (event count) is missing, negative or not a whole number in %d row(s).",
    ec_col, length(bad_ec)), bad_ec)
  ok_ec <- !is.na(ec) & ec >= 0 & ec == round(ec)
  zero <- ok_ec & ec == 0
  some <- ok_ec & ec > 0

  # Events and measures agree.
  for (i in which(s$role == "metric")) {
    cn <- s$column[i]; type <- s$metric_type[i]; tr <- s$transform[i]
    raw <- data[[cn]]
    v <- .as_num(raw)
    nonnum <- which(!is.na(raw) & nzchar(trimws(as.character(raw))) & is.na(v))
    if (length(nonnum)) f <- .add(f, "measures", "warning", sprintf(
      "Column '%s' has text that is not a number in %d row(s): %s.",
      cn, length(nonnum), .fmt_vals(raw[nonnum])), nonnum)
    bad <- switch(type,
      rate             = which((zero & (is.na(v) | v != 0)) | (some & (is.na(v) | v <= 0))),
      per_event_size   = which((zero & !is.na(v)) | (some & (is.na(v) | v <= 0))),
      per_event_spread = which((zero & !is.na(v)) | (some & (is.na(v) | v < 0))),
      other            = integer(0))
    bad <- setdiff(bad, nonnum)
    if (length(bad)) {
      rule <- switch(type,
        rate = "be 0 when there are no events and above 0 when there are",
        per_event_size = "be missing when there are no events and above 0 when there are",
        per_event_spread = "be missing when there are no events and 0 or more when there are")
      f <- .add(f, "events vs measures", "warning", sprintf(
        "'%s' (%s) should %s; %d row(s) disagree with '%s'.",
        cn, type, rule, length(bad), ec_col), bad)
    }
    cant <- switch(tr, log10 = which(!is.na(v) & v <= 0), sqrt = which(!is.na(v) & v < 0),
                   integer(0))
    cant <- setdiff(cant, c(bad, nonnum))
    if (length(cant)) f <- .add(f, "axis", "warning", sprintf(
      "'%s' has %d value(s) that a %s axis cannot show (%s).", cn, length(cant), tr,
      if (tr == "log10") "0 or below" else "below 0"), cant)
  }

  # Nesting.
  an <- data[[.col(s, "animal")]]; sl <- data[[.col(s, "slice")]]
  slice_key <- paste(an, sl, sep = " / ")
  per_slice <- tapply(an, sl, function(x) length(unique(x)))
  multi <- names(per_slice)[per_slice > 1]
  if (length(multi)) f <- .add(f, "nesting", "note", sprintf(
    "%d slice ID(s) appear under more than one animal: %s. Each is read as a different slice within its animal.",
    length(multi), .fmt_vals(multi)), which(sl %in% multi))
  gcol <- .col(s, "group")
  if (!is.null(gcol)) {
    per_an <- tapply(data[[gcol]], an, function(x) length(unique(x)))
    multi <- names(per_an)[per_an > 1]
    if (length(multi)) f <- .add(f, "nesting", "warning", sprintf(
      "%d animal(s) appear in more than one group: %s.", length(multi), .fmt_vals(multi)),
      which(an %in% multi))
  }
  if (level == "cell") {
    cl <- data[[.col(s, "cell")]]
    unit <- paste(slice_key, cl, sep = " / ")
    reused <- tapply(slice_key, cl, function(x) length(unique(x)))
    if (any(reused > 1)) f <- .add(f, "nesting", "note", sprintf(
      "%d cell ID(s) repeat across slices; each is read as a different cell within its slice.",
      sum(reused > 1)))
  } else unit <- slice_key
  cond <- data[[.col(s, "condition")]]
  ocol <- .col(s, "condition_order")
  scol <- .col(s, "series")
  key <- paste(unit, cond, if (is.null(ocol)) "" else data[[ocol]],
               if (is.null(scol)) "" else data[[scol]], sep = " | ")
  dup <- which(duplicated(key) | duplicated(key, fromLast = TRUE))
  if (length(dup)) f <- .add(f, "duplicates", "warning", sprintf(
    "%d row(s) repeat the same %s and condition%s.", length(dup), level,
    paste0(if (!is.null(ocol)) sprintf(" at the same '%s'", ocol) else "",
           if (!is.null(scol)) sprintf(" in the same '%s'", scol) else "",
           if (is.null(ocol)) paste0(". If a condition was applied more than once on purpose, ",
                                     "declare the column that orders them as role 'condition_order'")
           else "",
           if (is.null(scol)) paste0(". If the file holds separate analyses (streams, ",
                                     "detectors, runs), declare that column as role 'series'")
           else "")), dup)
  if (!is.null(scol)) {
    sv <- unique(as.character(data[[scol]]))
    f <- .add(f, "series", "note", sprintf(
      "%d series in '%s' (%s), each checked as a separate analysis.",
      length(sv), scol, .fmt_vals(sv)))
  }

  # Conditions.
  ref <- s$reference[s$role == "condition"]
  lv <- unique(cond[!is.na(cond) & nzchar(cond)])
  if (is.na(ref)) {
    f <- .add(f, "conditions", "note",
              "No reference condition declared; before/after checks skipped.")
  } else if (!ref %in% lv) {
    f <- .add(f, "conditions", "warning", sprintf(
      "Reference condition '%s' is not in the data. Conditions found: %s.", ref, .fmt_vals(lv)))
  } else {
    has_ref <- tapply(cond %in% ref, slice_key, any)
    has_oth <- tapply(!is.na(cond) & nzchar(cond) & !(cond %in% ref), slice_key, any)
    no_ref <- names(has_ref)[!has_ref]
    if (length(no_ref)) f <- .add(f, "conditions", "warning", sprintf(
      "%d slice(s) have no '%s' rows, so they cannot enter a before/after comparison: %s.",
      length(no_ref), ref, .fmt_vals(no_ref)), which(slice_key %in% no_ref))
    only_ref <- names(has_oth)[!has_oth]
    if (length(only_ref) && length(lv) > 1) f <- .add(f, "conditions", "note", sprintf(
      "%d slice(s) have only '%s' rows (baseline figures only): %s.",
      length(only_ref), ref, .fmt_vals(only_ref)), which(slice_key %in% only_ref))
  }

  # Labels that differ only in case or spacing.
  for (r in intersect(c("condition", "group"), s$role)) {
    v <- data[[.col(s, r)]]
    u <- unique(v[!is.na(v)])
    k <- tolower(gsub("[[:space:]_-]+", "", u))
    clash <- u[k %in% k[duplicated(k)]]
    if (length(clash)) f <- .add(f, "labels", "warning", sprintf(
      "Column '%s' has labels that differ only in case or spacing: %s. They are kept apart.",
      .col(s, r), .fmt_vals(clash)), which(v %in% clash))
  }

  # Counts.
  grp <- if (is.null(gcol)) rep("all", nrow(data)) else data[[gcol]]
  counts <- do.call(rbind, lapply(split(seq_len(nrow(data)), grp), function(ix) data.frame(
    animals = length(unique(an[ix])), slices = length(unique(slice_key[ix])),
    cells = if (level == "cell") length(unique(unit[ix])) else NA_integer_,
    rows = length(ix))))
  counts <- cbind(group = rownames(counts), counts); rownames(counts) <- NULL
  few <- counts$group[counts$animals < 3]
  if (length(few)) f <- .add(f, "counts", "note", sprintf(
    "Group(s) with fewer than 3 animals: %s. Group-level statistics will be weak.",
    .fmt_vals(few)))

  data$.unit <- unit
  status <- if (any(f$severity == "warning")) "warnings" else "ok"
  out(status, data, counts)
}

#' Check an export file
#'
#' @param path Path to the export CSV.
#' @inheritParams check_export
#' @return As \code{check_export()}.
check_export_file <- function(path, settings, labels = NULL) {
  if (!file.exists(path)) stop("export not found: ", path, call. = FALSE)
  d <- read.csv(path, check.names = FALSE, stringsAsFactors = FALSE,
                na.strings = c("", "NA"))
  check_export(d, settings, labels, source = basename(path))
}

#' @export
format.fireflies_check <- function(x, max_rows = 8, ...) {
  sev_order <- c(error = 1, warning = 2, note = 3)
  f <- x$findings[order(sev_order[x$findings$severity]), , drop = FALSE]
  head_line <- sprintf("fireflies check%s: %s (%d rows, %s level)",
                       if (is.null(x$source)) "" else paste0(" of ", x$source),
                       toupper(x$status), x$n_rows, x$level)
  lines <- head_line
  if (!is.null(x$counts)) {
    lines <- c(lines, "", utils::capture.output(print(x$counts, row.names = FALSE)))
  }
  if (nrow(f)) {
    lines <- c(lines, "")
    for (i in seq_len(nrow(f))) {
      r <- f$rows[[i]]
      where <- if (length(r)) sprintf(" [rows %s%s]",
        paste(utils::head(r, max_rows), collapse = ", "),
        if (length(r) > max_rows) sprintf(", ... %d in all", length(r)) else "") else ""
      lines <- c(lines, sprintf("%-7s %s: %s%s", toupper(f$severity[i]), f$check[i],
                                f$message[i], where))
    }
  } else lines <- c(lines, "", "No problems found.")
  lines <- c(lines, "", "Rows are numbered from 1 after the header. No rows were dropped.")
  lines
}

#' @export
print.fireflies_check <- function(x, ...) {
  cat(format(x, ...), sep = "\n")
  invisible(x)
}
