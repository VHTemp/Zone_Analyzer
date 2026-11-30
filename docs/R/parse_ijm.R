# Functions used by the documentation to read the header of the ImageJ macros (.ijm) of Zone Analyzer.
#
# Header of a macro:
# /**
#  * @name        correctZoi
#  * @location    Fiji/macros/za_library/core/
#  * @description ...
#  *              (continuation lines)
#  *
#  * @usage       ...
#  * @param name  description
#  * @return      ...
#  * @output      ...
#  */

# Read the header of a .ijm file. Return a list (name, location, description, usage, param, return, output, file),
# or NULL if the file has no header.
read_ijm_header <- function(path) {
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  start <- grep("^\\s*/\\*\\*", lines)[1]
  end <- grep("\\*/", lines)[1]
  if (is.na(start) || is.na(end) || end <= start + 1) {
    return(NULL)
  }
  header <- lines[(start + 1):(end - 1)]
  header <- sub("^\\s*\\* ?", "", header) # remove the leading " * "

  tags <- list(name = "", location = "", description = "", usage = "",
               param = character(0), return = "", output = "")
  current <- ""
  for (line in header) {
    if (grepl("^@[a-z]+", line)) {
      tag <- sub("^@([a-z]+).*$", "\\1", line)
      value <- trimws(sub("^@[a-z]+", "", line))
      current <- tag
      if (tag == "param") {
        tags$param <- c(tags$param, value)
      } else {
        tags[[tag]] <- value
      }
    } else if (current != "" && trimws(line) != "") {
      value <- trimws(line)
      if (current == "param") {
        last <- length(tags$param)
        if (last > 0) {
          tags$param[last] <- paste(tags$param[last], value)
        }
      } else if (tags[[current]] == "") {
        tags[[current]] <- value
      } else {
        tags[[current]] <- paste(tags[[current]], value, sep = "\n")
      }
    }
  }
  tags$file <- basename(path)
  tags
}

# Escape the characters that have a meaning in markdown
escape_md <- function(x) {
  x <- gsub("\\\\", "\\\\\\\\", x)
  x <- gsub("([*_`#|])", "\\\\\\1", x)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x
}

# Text of several lines, with markdown line breaks
format_lines <- function(x) {
  gsub("\n", "  \n", escape_md(x), fixed = TRUE)
}

# Print (in markdown) the documentation of a macro. To be used in a chunk with "results: asis".
print_ijm_doc <- function(tags, level = 3) {
  cat(strrep("#", level), " ", tags$name, "\n\n", sep = "")
  cat("**File:** `", tags$file, "`  \n", sep = "")
  cat("**Location:** `", tags$location, "`\n\n", sep = "")
  if (tags$description != "") {
    cat(format_lines(tags$description), "\n\n", sep = "")
  }
  if (tags$usage != "") {
    cat("**Usage**\n\n```\n", tags$usage, "\n```\n\n", sep = "")
  }
  if (length(tags$param) == 1 && grepl("^none", tags$param[1])) {
    cat("**Parameters:** ", escape_md(tags$param[1]), "\n\n", sep = "")
  } else if (length(tags$param) > 0) {
    cat("**Parameters**\n\n")
    cat("| Parameter | Description |\n")
    cat("|---|---|\n")
    for (p in tags$param) {
      param_name <- sub("\\s.*$", "", p)
      param_description <- trimws(sub("^\\S+", "", p))
      cat("| `", param_name, "` | ", escape_md(param_description), " |\n", sep = "")
    }
    cat("\n")
  }
  if (tags$return != "") {
    cat("**Return:** ", format_lines(tags$return), "\n\n", sep = "")
  }
  if (tags$output != "") {
    cat("**Output:** ", format_lines(tags$output), "\n\n", sep = "")
  }
}

# Print the documentation of all the macros of a folder
print_ijm_folder <- function(folder, level = 3, recursive = FALSE) {
  files <- sort(list.files(folder, pattern = "\\.ijm$", full.names = TRUE, recursive = recursive))
  for (f in files) {
    tags <- read_ijm_header(f)
    if (!is.null(tags)) {
      print_ijm_doc(tags, level = level)
    }
  }
}
