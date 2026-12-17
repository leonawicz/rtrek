local_clear_cache <- function(..., env = parent.frame()) {
  cached <- list(...)
  clear <- function() {
    for (f in cached) memoise::forget(f)
  }
  clear()
  withr::defer(clear(), envir = env)
}

wiki_page <- function(title, html, categories = list()) {
  list(parse = list(
    title = title,
    text = paste0('<div class="mw-parser-output">', html, "</div>"),
    categories = categories
  ))
}

wiki_members <- function(titles) {
  lapply(titles, function(title) list(title = title))
}

fixture_response <- function(body, type = "application/json") {
  if (!is.raw(body)) body <- charToRaw(enc2utf8(body))
  httr2::response(
    url = "https://fixture.invalid/",
    status_code = 200L,
    headers = list("content-type" = type),
    body = body
  )
}

read_fixture_bytes <- function(path) {
  readBin(path, what = "raw", n = file.info(path)$size)
}
