\name{cli}
\alias{cli}
\alias{install_cli}
\title{The fireflies command}
\description{
\code{cli()} runs the \code{fireflies} command-line tool from R.
\code{install_cli()} writes a small \code{fireflies} script that calls it, so
the tool can be run from a shell or by a coding agent.
}
\usage{
cli(args = commandArgs(trailingOnly = TRUE))
install_cli(dir = "~/.local/bin", overwrite = FALSE)
}
\arguments{
\item{args}{Command-line arguments.}
\item{dir}{Folder for the script; it should be on your PATH.}
\item{overwrite}{Replace an existing script.}
}
\details{
Commands: \code{check <export.csv> --settings <settings.csv> [--labels FILE]
[--json] [--max-rows N]}; \code{stats <export.csv> --settings <settings.csv>
--measure NAME [--series NAME] [--compare A,B] [--fixed TERMS]
[--random TERMS] [--labels FILE] [--json] [--max-rows N]};
\code{plot <export.csv> --settings <settings.csv> --measure NAME --out FILE
[--series NAME] [--compare A,B | --condition A] [--ymin N] [--ymax N]
[--width N] [--height N] [--labels FILE] [--json] [--max-rows N]};
\code{settings-template [--out FILE]};
\code{help [command]}; \code{--version}.

\code{stats} and \code{plot} run the checks first, then call
\code{\link{fit_nested}()} and \code{\link{posthoc}()}, or
\code{\link{plot_before_after}()} or \code{\link{plot_levels}()}.

All three take \code{--accept-empty}, which records that you are keeping empty
units and reports them as notes.

Exit codes: 0 no warnings; 1 warnings from the checks or messages from the
model or figure (output written); 2 export refused; 64 usage, settings or model
error; 70 internal error.
}
\value{
\code{cli()}: the exit status, invisibly. \code{install_cli()}: the script's
path, invisibly.
}
\examples{
csv <- system.file("extdata", "demo.csv", package = "fireflies")
set <- system.file("extdata", "columns-example.csv", package = "fireflies")
status <- cli(c("check", csv, "--settings", set))
status
}
