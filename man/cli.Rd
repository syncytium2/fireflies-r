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
[--json] [--max-rows N]}; \code{settings-template [--out FILE]};
\code{help [command]}; \code{--version}.

Exit codes: 0 no warnings; 1 warnings (report written); 2 export refused;
64 usage or settings error.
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
