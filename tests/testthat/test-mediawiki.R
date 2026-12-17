test_that("the series portal returns title links, not secondary links", {
  html <- paste0(
    '<div class="mw-parser-output">',
    '<h2><span class="mw-headline">Television series</span></h2>',
    '<div class="media-tile"><div class="media-tile--text">',
    '<div class="font-weight-bold"><i>',
    '<a href="/wiki/Star_Trek:_The_Next_Generation">',
    'Star Trek: The Next Generation</a></i></div>',
    '<div class="media-tile--row"><a href="/wiki/TNG_Season_1">1</a></div>',
    '</div></div>',
    '<h2><span class="mw-headline">Films</span></h2>',
    '<div class="media-tile"><div class="media-tile--text">',
    '<div class="font-weight-bold">',
    '<a href="/wiki/Star_Trek:_The_Motion_Picture">',
    '<span><i>Star Trek: The Motion Picture</i></span></a></div>',
    '<div class="media-tile--row">',
    '<a href="/wiki/Credits_for_Star_Trek:_The_Motion_Picture">Credits</a>',
    '</div></div></div>',
    '</div>'
  )
  testthat::local_mocked_bindings(
    .mw_api = function(wiki, action, page, ...) {
      expect_identical(wiki, "alpha")
      expect_identical(action, "parse")
      expect_identical(page, "Portal:TV and films")
      list(parse = list(title = page, text = html))
    },
    .package = "rtrek"
  )

  # Don't reuse a live result or leave a fixture result in the portal cache.
  memoise::forget(ma_portal_df)
  x <- tryCatch(
    memory_alpha("series"),
    finally = memoise::forget(ma_portal_df)
  )

  expect_identical(names(x), c("id", "url", "group"))
  expect_identical(x$id, c("Next Generation", "Motion Picture"))
  expect_identical(x$url, c(
    "Star_Trek:_The_Next_Generation",
    "Star_Trek:_The_Motion_Picture"
  ))
  expect_identical(x$group, c("Television series", "Films"))
})

test_that("wiki articles expose text, metadata and visible categories", {
  local_mocked_bindings(
    .mw_api = function(wiki, action, page, redirects, prop, ...) {
      expect_true(wiki %in% c("alpha", "beta"))
      expect_identical(action, "parse")
      expect_identical(page, "Test character")
      expect_identical(redirects, "1")
      expect_identical(prop, "text|categories")

      wiki_page(
        "Canonical character",
        paste0(
          "<aside><section><div>",
          '<h3 class="pi-data-label">Species:</h3>',
          '<div class="pi-data-value">Klingon</div>',
          "</div></section></aside>",
          "<p>First paragraph.</p><h2>Biography</h2><p>Second paragraph.</p>"
        ),
        list(
          list(category = "Test_characters"),
          list(category = "Hidden", hidden = TRUE),
          list(category = "Memory_Alpha_pages_with_notes"),
          list(category = "Memory_Beta_pages_with_notes")
        )[c(1, 2, if (wiki == "alpha") 3 else 4)]
      )
    },
    .package = "rtrek"
  )

  for (article in list(ma_article, mb_article)) {
    x <- article("Test_character", content_format = "character",
                 content_nodes = "p")
    expect_identical(x$title, "Canonical character")
    expect_identical(x$content[[1]], c("First paragraph.", "Second paragraph."))
    expect_identical(x$metadata[[1]]$Species, "Klingon")
    expect_identical(
      x$categories[[1]],
      tibble::tibble(categories = "Test characters", url = "Category:Test_characters")
    )

    xml <- article("Test_character")$content[[1]]
    expect_s3_class(xml, "xml_nodeset")
    expect_identical(rvest::html_name(xml), c("p", "h2", "p"))
  }
})

test_that("wiki search decodes snippets and returns a typed empty result", {
  local_mocked_bindings(
    .mw_api = function(wiki, action, list, srsearch, srprop, srlimit, ...) {
      expect_identical(action, "query")
      expect_identical(list, "search")
      expect_identical(srprop, "snippet")
      expect_identical(srlimit, "10")
      hits <- if (srsearch == "Worf & friends") {
        base::list(base::list(
          title = "Worf and friends",
          snippet = '<span class="searchmatch">Worf</span> &amp; friends'
        ))
      } else {
        base::list()
      }
      base::list(query = base::list(search = hits))
    },
    .package = "rtrek"
  )

  for (search in list(ma_search, mb_search)) {
    expect_identical(
      search("Worf & friends"),
      tibble::tibble(title = "Worf and friends", text = "Worf & friends",
                     url = "Worf_and_friends")
    )
    expect_identical(
      search("no matches"),
      tibble::tibble(title = character(), text = character(), url = character())
    )
  }
})

test_that("the MediaWiki client distinguishes missing pages from failed requests", {
  local_mocked_bindings(
    .antidos = function(...) invisible(0),
    .mw_perform = function(req) {
      url <- httr2::url_parse(req$url)
      expect_identical(url$hostname, "memory-alpha.fandom.com")
      expect_identical(url$path, "/api.php")
      expect_identical(url$query$action, "parse")
      expect_identical(url$query$formatversion, "2")
      fixture_response('{"error":{"code":"missingtitle","info":"No such page"}}')
    },
    .package = "rtrek"
  )

  expect_error(ma_article("Missing_page"), class = "rtrek_wiki_not_found")
})

test_that("the MediaWiki client reports transport and response failures", {
  local_mocked_bindings(
    .antidos = function(...) invisible(0),
    .mw_perform = function(req) stop("fixture transport failure"),
    .package = "rtrek"
  )
  expect_error(mb_article("Worf"), class = "rtrek_wiki_request_error")
})

test_that("the MediaWiki client rejects non-JSON responses", {
  local_mocked_bindings(
    .antidos = function(...) invisible(0),
    .mw_perform = function(req) fixture_response("<html>Unavailable</html>", "text/html"),
    .package = "rtrek"
  )
  expect_error(mb_article("Worf"), class = "rtrek_wiki_response_error")
})

test_that("category pagination rejects a repeated continuation token", {
  local_mocked_bindings(
    .mw_api = function(...) list(
      query = list(categorymembers = wiki_members("Worf")),
      continue = list(cmcontinue = "repeated", continue = "-||")
    ),
    .package = "rtrek"
  )

  expect_error(
    .mw_category_members("beta", "characters", "Category:Characters", identity),
    "repeated a category continuation token", fixed = TRUE
  )
})

test_that("wiki images are decoded from bytes rather than URL extensions", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)

  image <- array(0.5, dim = c(2, 3, 3))
  paths <- file.path(dir, c("fixture.jpg", "fixture.png", "fixture.webp"))
  jpeg::writeJPEG(image, paths[1])
  png::writePNG(image, paths[2])
  webp::write_webp(image, paths[3])

  bytes <- raw()
  local_mocked_bindings(
    .mw_api = function(wiki, action, titles, ...) {
      expect_identical(action, "query")
      expect_identical(titles, "File:Example.jpg")
      list(query = list(pages = list(list(
        imageinfo = list(list(url = "https://fixture.invalid/image.jpg"))
      ))))
    },
    .mw_perform = function(req) {
      expect_identical(req$url, "https://fixture.invalid/image.jpg")
      fixture_response(bytes, "application/octet-stream")
    },
    .package = "rtrek"
  )

  for (path in paths) {
    bytes <- read_fixture_bytes(path)
    expect_true(inherits(ma_image("File:Example.jpg"), "ggplot"))
  }
  expect_length(list.files(pattern = "^Example"), 0L)

  # The last response was WebP even though the requested title ends in .jpg.
  expect_true(inherits(mb_image("Example.jpg", keep = TRUE), "ggplot"))
  expect_identical(read_fixture_bytes("Example.webp"), bytes)

  mb_image("Example.jpg", file = "custom.bin", keep = TRUE)
  expect_identical(read_fixture_bytes("custom.bin"), bytes)

  bytes <- charToRaw("not an image")
  expect_error(ma_image("Example.jpg"), "not JPEG, PNG, or WebP", fixed = TRUE)
})
