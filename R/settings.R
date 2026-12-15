# Column settings: which column of an export plays which role, and what each
# measure is. Format: docs/input-format.md. Mistakes in the settings stop with a
# message, because nothing useful can be checked against a wrong map.

# Three nested levels: top (an animal, a school, a racetrack), middle (a slice, a
# class, a race) and bottom (a cell, a pupil, a horse). The bottom level is
# optional. The older names animal, slice and cell are still accepted for top,
# middle and bottom, and become those levels' labels.
.roles_single   <- c("top", "middle", "bottom", "condition", "condition_order", "group",
                     "series", "event_count")
.roles_required <- c("top", "middle")
.role_alias     <- c(animal = "top", slice = "middle", cell = "bottom")
.level_roles    <- c("top", "middle", "bottom")
.metric_types   <- c("rate", "per_event_size", "per_event_spread", "other")
.transforms     <- c("sqrt", "log10", "none")
.default_transform <- c(rate = "sqrt", per_event_size = "log10",
                        per_event_spread = "sqrt", other = "none")

#' @noRd
.blank <- function(x) is.na(x) | !nzchar(trimws(x))

validate_settings <- function(s, where = "settings") {
  fail <- function(...) stop(where, ": ", ..., call. = FALSE)
  if (!is.data.frame(s)) fail("must be a data frame or a CSV path")
  names(s) <- trimws(tolower(names(s)))
  for (col in c("role", "column"))
    if (!col %in% names(s)) fail("needs a '", col, "' column. Columns found: ",
                                 paste(names(s), collapse = ", "))
  for (col in c("metric_type", "transform", "label", "unit", "reference"))
    if (!col %in% names(s)) s[[col]] <- NA_character_
  s[] <- lapply(s, function(x) { x <- trimws(as.character(x)); x[.blank(x)] <- NA; x })
  s <- s[!(is.na(s$role) & is.na(s$column)), , drop = FALSE]
  s$role <- tolower(s$role)

  bad_role <- setdiff(s$role, c(.roles_single, names(.role_alias), "metric"))
  if (length(bad_role))
    fail("unknown role(s): ", paste(bad_role, collapse = ", "), ". Roles are: ",
         paste(c(.roles_single, "metric"), collapse = ", "),
         " (animal, slice and cell are accepted for top, middle and bottom).")
  alias <- !is.na(s$role) & s$role %in% names(.role_alias)
  level_label <- ifelse(alias, s$role, s$column)
  s$role[alias] <- .role_alias[s$role[alias]]
  if (any(is.na(s$column))) fail("every row needs a column name (role '",
                                  s$role[is.na(s$column)][1], "' has none)")
  dup <- s$role[s$role != "metric" & duplicated(s$role)]
  if (length(dup)) fail("role '", dup[1], "' is given more than once")
  dupc <- s$column[duplicated(s$column)]
  if (length(dupc)) fail("column '", dupc[1], "' is given more than one role")
  miss <- setdiff(.roles_required, s$role)
  if (length(miss)) fail("missing required role(s): ", paste(miss, collapse = ", "))
  if (!any(s$role == "metric")) fail("declare at least one role 'metric'")

  m <- s$role == "metric"
  if (any(is.na(s$metric_type[m])))
    fail("metric '", s$column[m & is.na(s$metric_type)][1], "' needs a metric_type: ",
         paste(.metric_types, collapse = ", "))
  bad_t <- setdiff(s$metric_type[m], .metric_types)
  if (length(bad_t)) fail("unknown metric_type '", bad_t[1], "'. Types are: ",
                          paste(.metric_types, collapse = ", "))
  s$transform[m & is.na(s$transform)] <-
    .default_transform[s$metric_type[m & is.na(s$transform)]]
  bad_x <- setdiff(s$transform[m], .transforms)
  if (length(bad_x)) fail("unknown transform '", bad_x[1], "'. Transforms are: ",
                          paste(.transforms, collapse = ", "))
  s$label[m & is.na(s$label)] <- s$column[m & is.na(s$label)]
  lv <- s$role %in% .level_roles & is.na(s$label)
  s$label[lv] <- level_label[lv]
  rownames(s) <- NULL
  class(s) <- c("fireflies_settings", "data.frame")
  s
}

#' Read a column settings file
#'
#' @param path Path to a settings CSV, or a data frame with the same columns.
#' @return A validated settings data frame.
read_settings <- function(path) {
  if (is.data.frame(path)) return(validate_settings(path))
  if (!file.exists(path)) stop("settings file not found: ", path, call. = FALSE)
  s <- read.csv(path, colClasses = "character", na.strings = c("", "NA"),
                check.names = FALSE, strip.white = TRUE)
  validate_settings(s, where = basename(path))
}

#' Settings for the bundled simulated example data
#'
#' @return The settings in \code{inst/extdata/columns-example.csv}.
example_settings <- function() {
  read_settings(system.file("extdata", "columns-example.csv", package = "fireflies"))
}

#' Read a label rename file
#'
#' @param path Path to a CSV with columns \code{column}, \code{from}, \code{to},
#'   or a data frame with those columns.
#' @return A data frame of renames.
read_labels <- function(path) {
  l <- if (is.data.frame(path)) path else {
    if (!file.exists(path)) stop("labels file not found: ", path, call. = FALSE)
    read.csv(path, colClasses = "character", check.names = FALSE, strip.white = TRUE)
  }
  names(l) <- trimws(tolower(names(l)))
  if (!all(c("column", "from", "to") %in% names(l)))
    stop("labels need columns column, from, to", call. = FALSE)
  l <- l[, c("column", "from", "to")]
  l[] <- lapply(l, as.character)
  l
}
