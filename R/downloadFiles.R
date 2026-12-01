#' Download files from the file archive
#'
#'
#' @param files Character vector of files to download.
#' @param destFolder Character of the folder to put files in. Relative paths work (at least on linux).
#' @param overwrite Overwrite existing files on disk? Boolean.
#' @return Status messages on the actions taken for each file.
#' @export
#' @examples
#' \dontrun{
#' ## To download all files in the file archive.
#' myFiles <- listFileArchive()$filesInArchive
#' downloadFiles(files = myFiles, destFolder = "temp")
#' }
#'
#' @concept files
downloadFiles <- function(files = NULL,
                          destFolder = NULL,
                          overwrite = F) {
  checkCon()

  if (!tibble::is_tibble(files)) files <- tibble::tibble(filename = files)

  url <- .getFtpUrl()

  # parent = as.environment(asNamespace("seatrackR"))

  tempEnv <- new.env()

  getFile <- function(x, destFolder = destFolder, overwrite = overwrite) {
    x <- as.list(x)
    x$downloaded <- FALSE
    if (!is.null(destFolder)) {
      full_path <- file.path(destFolder, x$filename)
    } else {
      full_path <- x$filename
    }

    if (file.exists(full_path) && overwrite == FALSE) {
      warning(paste("File", x$filename, "already exists, use overwrite = True to overwrite"))
      return(x)
    }

    tmp <- strsplit(url$url, "//")
    getUrl <- paste0(tmp[[1]][1], "//", url$pwd, "@", tmp[[1]][2], "/", x$filename)
    getHandle <- httr::handle(getUrl)



    mess <- lapply(getUrl, factory(function(y) {
      rawOut <- httr::with_config(
        httr::config(
          ssl_verifypeer = FALSE,
          ssl_verifyhost = FALSE,
          use_ssl = TRUE
        ),
        httr::GET(url = y, handle = getHandle)
      )
      assign("rawOut", rawOut, envir = tempEnv)
    }))


    if (!is.null(mess[[1]]$err)) {
      warning(paste(x$filename,":", mess[[1]]$err))
      return(x)
    } else {
      bin <- httr::content(tempEnv$rawOut, type = "raw")
      writeBin(bin, full_path)
    }

    return(x)

  }

  new_files <- apply(files, 1, function(x) getFile(x, overwrite = overwrite, destFolder = destFolder))
  new_file_df <- do.call(rbind, lapply(new_files, tibble::as_tibble))
  return(new_file_df)
}
