# Regenerates inst/extdata/races.csv: simulated horse races, to show that
# fireflies checks any three-level nesting, not only cells in slices in animals.
# Horses (bottom) run in races (middle) at racetracks (top); racetracks are
# grouped by surface. Every value is simulated. Run from the package root:
#   Rscript data-raw/simulate-races.R

set.seed(20261214)
tracks <- data.frame(track = sprintf("track-%02d", 1:8),
                     surface = rep(c("turf", "dirt"), each = 4))
rows <- list()
for (i in seq_len(nrow(tracks))) {
  track_speed <- rnorm(1, if (tracks$surface[i] == "turf") 16.4 else 16.0, 0.25)
  for (r in seq_len(sample(4:6, 1))) {
    distance <- sample(c(1200, 1600, 2000), 1)
    race_speed <- track_speed + rnorm(1, 0, 0.2) - (distance - 1200) / 4000
    n <- sample(7:12, 1)
    speed <- round(race_speed + rnorm(n, 0, 0.3), 2)
    rows[[length(rows) + 1]] <- data.frame(
      track = tracks$track[i], surface = tracks$surface[i],
      race = sprintf("R%d", r), horse = sprintf("H%02d", seq_len(n)),
      distance_m = distance, speed_m_s = speed,
      finish_time_s = round(distance / speed, 2))
  }
}
races <- do.call(rbind, rows)
write.csv(races, "inst/extdata/races.csv", row.names = FALSE)
