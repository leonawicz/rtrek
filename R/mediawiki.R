.mw_perform <- function(req) httr2::req_perform(req)

.mw_host <- function(wiki) {
  switch(wiki,
         alpha = "https://memory-alpha.fandom.com",
         beta = "https://memory-beta.fandom.com",
         stop("Unknown MediaWiki site.", call. = FALSE)
  )
}

# Public functions accept the relative URLs previously extracted from links.
.mw_title <- function(x) {
  gsub("_", " ", utils::URLdecode(sub("#.*$", "", x)), fixed = TRUE)
}

# Build a wiki-relative path from a decoded API title, not a query value.
.mw_path <- function(x) {
  x <- utils::URLencode(gsub(" ", "_", x, fixed = TRUE),
                        reserved = TRUE, repeated = TRUE)
  for (code in c("%3A", "%2F", "%2C", "%28", "%29", "%27")) {
    x <- gsub(code, utils::URLdecode(code), x, fixed = TRUE)
  }
  x
}

.mw_request <- function(url) {
  httr2::request(url) |>
    httr2::req_user_agent("rtrek (https://github.com/leonawicz/rtrek)") |>
    httr2::req_timeout(30)
}

.mw_error <- function(message, class = "rtrek_wiki_error") {
  stop(structure(
    list(message = message, call = NULL),
    class = unique(c(class, "rtrek_wiki_error", "error", "condition"))
  ))
}

.mw_api <- function(wiki, ...) {
  params <- c(list(...), list(format = "json", formatversion = "2"))
  req <- do.call(httr2::req_url_query, c(
    list(.mw_request(paste0(.mw_host(wiki), "/api.php"))), params
  ))
  context <- sprintf("Memory %s API (%s)",
                     if (wiki == "alpha") "Alpha" else "Beta", params$action)

  .antidos(paste0("mediawiki_", wiki))
  resp <- tryCatch(.mw_perform(req), error = function(e) {
    .mw_error(paste0(context, ": ", conditionMessage(e)),
              "rtrek_wiki_request_error")
  })
  out <- tryCatch(
    httr2::resp_body_json(resp, simplifyVector = FALSE),
    error = function(e) .mw_error(paste0(context, ": expected a JSON response."),
                                  "rtrek_wiki_response_error")
  )
  if (!is.list(out)) {
    .mw_error(paste0(context, ": unexpected response."),
              "rtrek_wiki_response_error")
  }
  if (!is.null(out$error)) {
    code <- out$error$code
    if (identical(code, "missingtitle")) {
      .mw_error(sprintf("Wiki page not found: %s.", params$page),
                "rtrek_wiki_not_found")
    }
    .mw_error(sprintf("%s [%s]: %s", context, code, out$error$info))
  }
  out
}

.mw_html <- function(html) {
  # Pass bytes so an empty or malformed fragment cannot be treated as a URL.
  xml2::read_html(
    charToRaw(enc2utf8(paste0("<html><body>", html, "</body></html>"))),
    encoding = "UTF-8", options = c("RECOVER", "NOERROR", "NOWARNING", "NONET")
  )
}

.mw_parse <- function(wiki, page, categories = FALSE) {
  out <- .mw_api(wiki, action = "parse", page = .mw_title(page),
                 redirects = "1", prop = if (categories) "text|categories" else "text")
  if (!is.list(out$parse)) {
    .mw_error("MediaWiki did not return a parsed page.", "rtrek_wiki_response_error")
  }
  parsed <- out$parse
  if (!is.character(parsed$text) || length(parsed$text) != 1L) {
    .mw_error("MediaWiki did not return rendered page content.",
              "rtrek_wiki_response_error")
  }
  doc <- .mw_html(parsed$text)
  content <- rvest::html_element(doc, "body > .mw-parser-output")
  if (inherits(content, "xml_missing")) content <- rvest::html_element(doc, "body")
  list(title = parsed$title, content = content, categories = parsed$categories)
}

.mw_category_members <- function(wiki, id, page, strip_prefix) {
  args <- list(wiki = wiki, action = "query", list = "categorymembers",
               cmtitle = .mw_title(page), cmlimit = "max")
  pages <- list()
  seen <- list()
  continuation <- NULL

  repeat {
    out <- do.call(.mw_api, c(args, continuation))
    if (is.null(out$query$categorymembers)) {
      .mw_error("MediaWiki did not return category members.",
                "rtrek_wiki_response_error")
    }
    pages[[length(pages) + 1L]] <- vapply(
      out$query$categorymembers, function(x) x$title, character(1)
    )
    continuation <- out$continue
    if (is.null(continuation)) break
    if (any(vapply(seen, identical, logical(1), y = continuation))) {
      .mw_error("MediaWiki repeated a category continuation token.",
                "rtrek_wiki_response_error")
    }
    seen[[length(seen) + 1L]] <- continuation
  }

  titles <- as.character(unlist(pages, use.names = FALSE))
  stats::setNames(tibble::tibble(strip_prefix(titles), .mw_path(titles)), c(id, "url"))
}

.mw_article_categories <- function(wiki, categories) {
  visible <- Filter(function(x) {
    !isTRUE(x$hidden) && !identical(x$hidden, "")
  }, categories)
  names <- vapply(visible, function(x) {
    if (!is.null(x$category)) x$category else x[["*"]]
  }, character(1))
  names <- sub("^Category:", "", names)
  labels <- gsub("_", " ", names, fixed = TRUE)
  keep <- !grepl(paste0("^Memory ", if (wiki == "alpha") "Alpha" else "Beta",
                        " pages with"), labels)
  tibble::tibble(categories = labels[keep],
                 url = .mw_path(paste0(rep("Category:", sum(keep)), labels[keep])))
}

.mw_article <- function(wiki, page, content_format, content_nodes, browse, aside) {
  parsed <- .mw_parse(wiki, page, categories = TRUE)
  nodes <- rvest::html_children(parsed$content)
  metadata <- aside(parsed$content)
  content <- nodes[rvest::html_name(nodes) %in% content_nodes &
                     !grepl("<aside.*aside>", nodes)]
  if (content_format == "character") {
    content <- gsub("[]", "", rvest::html_text(content, trim = TRUE), fixed = TRUE)
  }
  if (browse) utils::browseURL(paste0(.mw_host(wiki), "/wiki/", .mw_path(parsed$title)))
  tibble::tibble(title = parsed$title, content = list(content),
                 metadata = list(metadata),
                 categories = list(.mw_article_categories(wiki, parsed$categories)))
}

.mw_search <- function(wiki, text, browse) {
  out <- .mw_api(wiki, action = "query", list = "search", srsearch = text,
                 srprop = "snippet", srlimit = "10")
  hits <- out$query$search
  if (is.null(hits)) {
    .mw_error("MediaWiki did not return search results.", "rtrek_wiki_response_error")
  }
  title <- vapply(hits, function(x) x$title, character(1))
  snippet <- vapply(hits, function(x) {
    if (is.null(x$snippet) || !nzchar(x$snippet)) return("")
    rvest::html_text(rvest::html_element(.mw_html(x$snippet), "body"), trim = TRUE)
  }, character(1))
  if (browse) {
    utils::browseURL(paste0(.mw_host(wiki), "/wiki/Special:Search?query=",
                            utils::URLencode(text, reserved = TRUE, repeated = TRUE)))
  }
  tibble::tibble(title = title, text = snippet, url = .mw_path(title))
}

.mw_aside_image <- function(x) {
  links <- rvest::html_attr(rvest::html_elements(x, ".image-thumbnail"), "href")
  links <- links[!is.na(links)]
  for (link in links) {
    path <- sub("[?#].*$", "", link)
    if (grepl("/wiki/(File|Image):", path, ignore.case = TRUE)) {
      title <- sub("^.*/wiki/", "", path)
      return(.mw_path(sub("^(File|Image):", "File:", .mw_title(title),
                          ignore.case = TRUE)))
    }
    # The infobox can link straight to a CDN asset, including a scaled variant.
    parts <- strsplit(path, "/", fixed = TRUE)[[1]]
    files <- parts[grepl("\\.(jpe?g|png|webp)$", parts, ignore.case = TRUE)]
    if (length(files)) return(.mw_path(paste0("File:", .mw_title(files[1L]))))
  }
  NA_character_
}

.mw_image <- function(wiki, page, file = NULL, keep = FALSE) {
  title <- .mw_title(page)
  if (!grepl("^(File|Image):", title, ignore.case = TRUE)) title <- paste0("File:", title)
  out <- .mw_api(wiki, action = "query", titles = title, redirects = "1",
                 prop = "imageinfo", iiprop = "url")
  pages <- out$query$pages
  info <- if (length(pages)) pages[[1L]]$imageinfo
  url <- if (length(info)) info[[1L]]$url
  if (!is.character(url) || length(url) != 1L || !grepl("^https://", url)) {
    .mw_error(sprintf("No downloadable image found for %s.", title))
  }

  resp <- tryCatch(.mw_perform(.mw_request(url)), error = function(e) {
    .mw_error(paste0("Wiki image download failed: ", conditionMessage(e)),
              "rtrek_wiki_request_error")
  })
  bytes <- httr2::resp_body_raw(resp)
  starts <- function(signature) {
    length(bytes) >= length(signature) &&
      identical(bytes[seq_along(signature)], signature)
  }
  ext <- if (starts(as.raw(c(255, 216, 255)))) {
    "jpg"
  } else if (starts(as.raw(c(137, 80, 78, 71, 13, 10, 26, 10)))) {
    "png"
  } else if (length(bytes) >= 12L && starts(charToRaw("RIFF")) &&
             identical(bytes[9:12], charToRaw("WEBP"))) {
    "webp"
  } else {
    .mw_error("The wiki image response was not JPEG, PNG, or WebP.")
  }

  tmp <- tempfile(fileext = paste0(".", ext))
  on.exit(unlink(tmp), add = TRUE)
  writeBin(bytes, tmp)
  img <- switch(ext, jpg = jpeg::readJPEG(tmp), png = png::readPNG(tmp),
                webp = webp::read_webp(tmp))

  if (keep) {
    if (is.null(file)) {
      stem <- basename(sub("^(File|Image):", "", title, ignore.case = TRUE))
      file <- paste0(gsub(" ", "_", tools::file_path_sans_ext(stem), fixed = TRUE),
                     ".", ext)
    }
    if (!file.copy(tmp, file, overwrite = TRUE)) {
      stop("Could not save wiki image to: ", file, call. = FALSE)
    }
  }

  grob <- grid::rasterGrob(img, interpolate = TRUE)
  ggplot2::ggplot() +
    ggplot2::annotation_custom(grob, xmin = -Inf, xmax = Inf, ymin = -Inf, ymax = Inf) +
    ggplot2::theme(aspect.ratio = dim(img)[1L] / dim(img)[2L])
}
