#' Star Trek logos
#'
#' Download an image of a Star Trek logo and return a ggplot object.
#'
#' By default the downloaded file is not retained (`keep = FALSE`). If
#' `keep = TRUE` and `file` is not provided, the PNG filename is derived
#' from `url`. Whether or not the output file is kept, a ggplot object
#' of the image is returned.
#' For more information on attribution, see [stLogos()].
#'
#' @param url character, the url of the image, must be one from the dataset
#' [stLogos()]. See example.
#' @param file character, output file name when `keep = TRUE`. Optional.
#' @param keep logical, retain the downloaded file. Defaults to `FALSE`.
#'
#' @return a ggplot object
#' @export
#' @seealso [stLogos()]
#'
#' @examples
#' \dontrun{st_logo(stLogos$url[1])}
st_logo <- function(url, file, keep = FALSE){
  path <- "https://raw.githubusercontent.com/leonawicz/treklogos/master/logos/png"
  url <- file.path(path, gsub("\\.gif", ".png", basename(url)))
  tmp <- tempfile(fileext = ".png")
  on.exit(unlink(tmp), add = TRUE)
  .rtrek_download(url, destfile = tmp, quiet = TRUE, mode = "wb")
  x <- png::readPNG(tmp)
  if(keep){
    if(missing(file)) file <- basename(url)
    if(dir.exists(file) || !file.copy(tmp, file, overwrite = TRUE)){
      stop("Could not save logo to: ", file, call. = FALSE)
    }
  }
  asp <- dim(x)[1] / dim(x)[2]
  x <- grid::rasterGrob(x, interpolate = TRUE)
  ggplot2::ggplot() +
    ggplot2::annotation_custom(x, xmin = -Inf, xmax = Inf, ymin = -Inf, ymax = Inf) +
    ggplot2::theme(aspect.ratio = asp)
}
