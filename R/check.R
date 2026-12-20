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
#' @param data A data frame, one row per unit at the lowest level (and condition).
#' @param settings Column settings: a path, a data frame, or the result of
#'   \code{read_settings()}.
#' @param labels Optional label renames (\code{read_labels()}), applied before
#'   checking.
#' @param accept_empty \code{TRUE} once you have decided to keep empty units (no
#'   events, or no value): they are then reported as notes, not warnings.
#' @param source Optional name of the data's origin, shown in the report.
#' @return An object of class \code{fireflies_check}: \code{status},
#'   \code{findings}, \code{counts}, \code{level} and \code{data} (all rows,
#'   renames applied, plus \code{.unit}, a nested unit ID).
check_export <- function(data, settings, labels = NULL, source = NULL,
                         accept_empty = FALSE) {
  s <- if (inherits(settings, "fireflies_settings")) settings else read_settings(settings)
  if (!is.null(labels) && !is.data.frame(labels)) labels <- read_labels(labels)
  if (!is.data.frame(data)) stop("data must be a data frame", call. = FALSE)
  f <- .new_findings()
  lab <- function(r) { x <- s$label[s$role == r]; if (length(x)) x else NA_character_ }
  levels <- list(top = lab("top"), middle = lab("middle"), bottom = lab("bottom"))
  has_bottom <- !is.null(.col(s, "bottom"))
  level <- if (has_bottom) levels$bottom else levels$middle
  out <- function(status, d = data, counts = NULL)
    structure(list(status = status, findings = f, counts = counts, level = level,
                   levels = levels, data = d, settings = s, source = source,
                   n_rows = nrow(data)),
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
  id_roles <- intersect(c("top", "middle", "bottom", "condition", "group"), s$role)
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
      "Column '%s' (%s) is empty in %d row(s).", .col(s, r),
      if (r %in% .level_roles) lab(r) else r, length(blank)), blank)
  }

  # Event counts (optional). Without one, measures are not checked against events.
  ec_col <- .col(s, "event_count")
  if (!is.null(ec_col)) {
    ec <- .as_num(data[[ec_col]])
    bad_ec <- which(is.na(ec) | ec < 0 | ec != round(ec))
    if (length(bad_ec)) f <- .add(f, "event counts", "warning", sprintf(
      "Column '%s' (event count) is missing, negative or not a whole number in %d row(s).",
      ec_col, length(bad_ec)), bad_ec)
    ok_ec <- !is.na(ec) & ec >= 0 & ec == round(ec)
    zero <- ok_ec & ec == 0
    some <- ok_ec & ec > 0
  } else {
    zero <- some <- rep(FALSE, nrow(data))
    ev <- s$column[s$role == "metric" & s$metric_type != "other"]
    if (length(ev)) f <- .add(f, "event counts", "note", sprintf(
      "No event count declared, so %s %s not checked against events.",
      .fmt_vals(ev), if (length(ev) == 1) "is" else "are"))
  }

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
  L1 <- levels$top; L2 <- levels$middle; L3 <- levels$bottom
  an <- data[[.col(s, "top")]]; sl <- data[[.col(s, "middle")]]
  slice_key <- paste(an, sl, sep = " / ")
  per_slice <- tapply(an, sl, function(x) length(unique(x)))
  multi <- names(per_slice)[per_slice > 1]
  if (length(multi)) f <- .add(f, "nesting", "note", sprintf(
    "%d %s ID(s) appear under more than one %s: %s. Each is read as a different %s within its %s.",
    length(multi), L2, L1, .fmt_vals(multi), L2, L1), which(sl %in% multi))
  gcol <- .col(s, "group")
  if (!is.null(gcol)) {
    per_an <- tapply(data[[gcol]], an, function(x) length(unique(x)))
    multi <- names(per_an)[per_an > 1]
    if (length(multi)) f <- .add(f, "nesting", "warning", sprintf(
      "%d %s(s) appear in more than one group: %s.", length(multi), L1, .fmt_vals(multi)),
      which(an %in% multi))
  }
  if (has_bottom) {
    cl <- data[[.col(s, "bottom")]]
    unit <- paste(slice_key, cl, sep = " / ")
    reused <- tapply(slice_key, cl, function(x) length(unique(x)))
    if (any(reused > 1)) f <- .add(f, "nesting", "note", sprintf(
      "%d %s ID(s) appear under more than one %s; each is read as a different %s within its %s.",
      sum(reused > 1), L3, L2, L3, L2))
  } else unit <- slice_key
  ccol <- .col(s, "condition")
  cond <- if (is.null(ccol)) rep("", nrow(data)) else data[[ccol]]
  ocol <- .col(s, "condition_order")
  scol <- .col(s, "series")
  key <- paste(unit, cond, if (is.null(ocol)) "" else data[[ocol]],
               if (is.null(scol)) "" else data[[scol]], sep = " | ")
  dup <- which(duplicated(key) | duplicated(key, fromLast = TRUE))
  if (length(dup)) f <- .add(f, "duplicates", "warning", sprintf(
    "%d row(s) repeat the same %s%s.", length(dup), level,
    paste0(if (!is.null(ccol)) " and condition" else "",
           if (!is.null(ocol)) sprintf(" at the same '%s'", ocol) else "",
           if (!is.null(scol)) sprintf(" in the same '%s'", scol) else "",
           if (is.null(ccol)) paste0(". If each ", level, " is measured more than once on ",
                                     "purpose, declare the column that tells the measurements ",
                                     "apart as role 'condition'")
           else if (is.null(ocol)) paste0(". If a condition was applied more than once on purpose, ",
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
  ref <- if (is.null(ccol)) NA else s$reference[s$role == "condition"]
  lv <- unique(cond[!is.na(cond) & nzchar(cond)])
  if (is.null(ccol)) {
    # No conditions: nothing to compare against a reference.
  } else if (is.na(ref)) {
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
      "%d %s(s) have no '%s' rows, so they cannot be compared with '%s': %s.",
      length(no_ref), L2, ref, ref, .fmt_vals(no_ref)), which(slice_key %in% no_ref))
    only_ref <- names(has_oth)[!has_oth]
    if (length(only_ref) && length(lv) > 1) f <- .add(f, "conditions", "note", sprintf(
      "%d %s(s) have only '%s' rows, so they enter no comparison: %s.",
      length(only_ref), L2, ref, .fmt_vals(only_ref)), which(slice_key %in% only_ref))
  }

  # Empty units. Whether to keep them is the user's decision, so they are a warning
  # until it is made. Empty means no events; without an event count, a rate of 0
  # and no per-event value.
  series <- if (is.null(scol)) "" else data[[scol]]
  if (is.null(ec_col)) {
    ev <- which(s$role == "metric" & s$metric_type != "other")
    empty <- if (!length(ev)) rep(FALSE, nrow(data)) else Reduce(`&`, lapply(ev, function(i) {
      v <- .as_num(data[[s$column[i]]])
      if (s$metric_type[i] == "rate") !is.na(v) & v == 0 else is.na(v)
    }))
  } else empty <- zero
  all_by <- function(x, ...) stats::ave(as.integer(!x), paste(..., sep = " | "), FUN = sum) == 0
  n_of <- function(rows, ...) length(unique(paste(..., sep = " | ")[rows]))
  flag_empty <- function(f, message, rows) .add(
    f, "empty units", if (isTRUE(accept_empty)) "note" else "warning",
    paste0(message, if (isTRUE(accept_empty)) " Kept, as accepted." else paste0(
      " Decide whether to keep them (--accept-empty, or accept_empty = TRUE in R) or to ",
      "remove them from the export.")), rows)
  many <- length(lv) > 1
  if (has_bottom) {
    never <- all_by(empty, unit, series)
    if (any(never)) f <- flag_empty(f, sprintf(
      "%d of %d %s(s) have no events%s.", n_of(never, unit, series), n_of(rows, unit, series), L3,
      if (many) " in any condition" else ""), which(never))
    part <- empty & !never
    if (any(part)) f <- flag_empty(f, sprintf(
      "%d of %d %s(s) have events in one condition and none in another.",
      n_of(part, unit, series), n_of(rows, unit, series), L3), which(part))
  }
  silent <- all_by(empty, slice_key, cond, series)
  where <- if (many) " in at least one condition" else ""
  if (any(silent)) f <- flag_empty(f, sprintf(
    "%d %s(s) have no events%s%s: %s.", n_of(silent, slice_key), L2,
    if (has_bottom) sprintf(" in any %s", L3) else "", where, .fmt_vals(slice_key[silent])),
    which(silent))
  for (cn in s$column[s$role == "metric"]) {
    none <- all_by(is.na(.as_num(data[[cn]])), slice_key, cond, series) & !silent
    if (any(none)) f <- flag_empty(f, sprintf(
      "%d %s(s) have no '%s' value%s: %s.", n_of(none, slice_key), L2, cn, where,
      .fmt_vals(slice_key[none])), which(none))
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
    top = length(unique(an[ix])), middle = length(unique(slice_key[ix])),
    bottom = if (has_bottom) length(unique(unit[ix])) else NA_integer_,
    rows = length(ix))))
  counts <- cbind(group = rownames(counts), counts); rownames(counts) <- NULL
  few <- counts$group[counts$top < 3]
  if (length(few)) f <- .add(f, "counts", "note", sprintf(
    "Group(s) where the %s count is below 3: %s. Group-level statistics will be weak.",
    L1, .fmt_vals(few)))

  data$.unit <- unit
  status <- if (any(f$severity == "warning")) "warnings" else "ok"
  out(status, data, counts)
}

#' Check an export file
#'
#' @param path Path to the export CSV.
#' @inheritParams check_export
#' @return As \code{check_export()}.
check_export_file <- function(path, settings, labels = NULL, accept_empty = FALSE) {
  if (!file.exists(path)) stop("export not found: ", path, call. = FALSE)
  d <- read.csv(path, check.names = FALSE, stringsAsFactors = FALSE,
                na.strings = c("", "NA"))
  check_export(d, settings, labels, source = basename(path), accept_empty = accept_empty)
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
    cn <- x$counts
    lv <- unlist(x$levels)
    if (all(is.na(cn$bottom))) cn$bottom <- NULL
    names(cn) <- ifelse(names(cn) %in% names(lv), lv[names(cn)], names(cn))
    lines <- c(lines, "", utils::capture.output(print(cn, row.names = FALSE)))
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
