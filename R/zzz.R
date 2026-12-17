.onLoad <- function(libname, pkgname){
  if(is.null(getOption("rtrek_antidos"))) options(rtrek_antidos = 1)
}

rtrek_api_time <- new.env()
