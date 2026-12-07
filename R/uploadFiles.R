#' Write files to the file archive
#'
#'
#' @param files Character vector of files to write to file archive.
#' @param originFolder Character vector of folder to find files in.
#' @param overwrite Overwrite existing data? Booldean.
#' @param ... optional additional parameters passed on to RCurl::ftpUpload.
#'
#' @return Status messages on the actions taken for each file.
#' @export
#' @examples
#' \dontrun{
#'
#' uploadFiles(files = c("test_file.txt", "test_file2.txt"), originFolder = "temp")
#' }
#' @concept files
uploadFiles <- function(files = NULL,
                        originFolder = NULL,
                        overwrite = FALSE,
                        ...) {
  # Verbose doesn't work

  checkCon()

  current_user <- DBI::dbGetQuery(con, "SELECT current_user")

  current_roles <- DBI::dbGetQuery(con, paste0("SELECT rolname FROM pg_user
                                                    JOIN pg_auth_members on (pg_user.usesysid=pg_auth_members.member)
                                                    JOIN pg_roles on (pg_roles.oid=pg_auth_members.roleid)
                                                    WHERE
                                                    pg_user.usename = '", current_user, "'"))
  current_roles <- current_roles[, 1]


  if (!("admin" %in% current_roles || "seatrack_writer" %in% current_roles)) {
    stop("Connected user needs to be part of seatrack_writer or admin group")
  }

  
  if (overwrite == FALSE) {
    fileArchive <- listFileArchive()
    to_upload <- files[!basename(files) %in% fileArchive$filesInArchive$filename]
    if (length(files) - length(to_upload) > 0) {
      print(paste(length(files) - length(to_upload), "files already exist in the file archive and will not be uploaded, use overwrite = TRUE to overwrite"))
    }
  } else {
    to_upload <- files
  }
  print(paste(length(to_upload), "files to upload"))
  if (length(to_upload) == 0) {
    return(invisible())
  }
  url <- .getFtpUrl()

  all_results <- data.frame()
  for (x in to_upload) {
    result <- writeFile(x = x, url = url, originFolder = originFolder)
    all_results <- rbind(all_results, data.frame(filename = x, uploaded = result))
  }
  if (any(all_results$uploaded == FALSE)) {
    warning(paste(sum(all_results$uploaded == FALSE), "files could not be uploaded"))
    for (x in all_results$filename[all_results$uploaded == FALSE]) {
      warning(paste("Could not upload file: ", x))
    }
  }


  return(invisible())
}


writeFile <- function(x,
                      url,
                      originFolder = originFolder,
                      ...) {
  if (!is.null(originFolder)) {
    filename <- file.path(originFolder, x)
  } else {
    filename <- paste(x)
  }

  if (!file.exists(filename)) {
    warning(paste("Cannot find file: ", filename))
    return(FALSE)
  }

  tmp <- strsplit(url$url, "//")
  getUrl <- paste0(tmp[[1]][1], "//", url$pwd, "@", tmp[[1]][2], "/", basename(x))

  getHandle <- httr::handle(getUrl)
  filePkg <- httr::upload_file(filename)

  mess <- lapply(getUrl, factory(function(x) {
    RCurl::ftpUpload(
      what = filename,
      to = getUrl,
      asText = FALSE,
      use.ssl = FALSE,
      ssl.verifypeer = FALSE,
      sslversion = 6L
    )
  }))

  if (any(grepl("OK", attr(mess[[1]][[1]], "names")))) {
    return(TRUE)
  } else {
    return(FALSE)
  }
}
