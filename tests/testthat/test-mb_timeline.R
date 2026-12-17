test_that("the timeline rejects invalid selectors without a request", {
  expect_error(mb_timeline("invalid"), "must be numeric years", fixed = TRUE)
  expect_error(mb_timeline(c("past", "future")),
               "can only be a vector for numeric years", fixed = TRUE)
  expect_error(mb_timeline("1890s"), "must be in the range", fixed = TRUE)
  expect_error(mb_timeline("2500s"), "must be in the range", fixed = TRUE)
})

test_that("the timeline parses years, decade pages and chronology indexes", {
  local_clear_cache(
    mb_category_pages, mb_select, decade_year_pages,
    .mb_tl_list, mb_tl_past, mb_tl_future
  )

  story_table <- function(title) paste0(
    "<table><tr><th>Title</th><th>Series</th><th>Date</th>",
    "<th>Media</th><th>Notes</th><th>Image</th></tr>",
    '<tr><td><b><a href="/wiki/Fixture_story">', title, "</a></b></td>",
    "<td>TNG</td><td>2360</td><td>episodenovelization</td>",
    "<td>2361: A note</td>",
    '<td><a href="/wiki/File:Cover.jpg">Cover</a></td></tr></table>'
  )
  year <- function(page) paste0(
    "<h2>Year and events</h2><ul><li>Event for ", page, ".</li></ul>",
    "<h2>Stories</h2>", story_table(paste("Story for", page)),
    "<h2>External links</h2><ul><li>Exclude this.</li></ul>"
  )
  index <- function(target) paste0(
    '<h2><span class="mw-headline"><a href="/wiki/', target, '">',
    target, "</a></span></h2>", story_table(paste("Index story for", target))
  )

  local_mocked_bindings(
    .mw_api = function(wiki, action, page = NULL, cmtitle = NULL, ...) {
      expect_identical(wiki, "beta")
      if (identical(action, "query")) {
        members <- switch(cmtitle,
                          "Category:Timeline" = "Category:Decades",
                          "Category:Decades" = c("2360s", "2370s"),
                          stop("Unexpected fixture category: ", cmtitle)
        )
        return(list(query = list(categorymembers = wiki_members(members))))
      }

      expect_identical(action, "parse")
      html <- switch(page,
                     "2360s" = paste0(
                       '<h2><span id="Years">Years</span></h2>',
                       '<ul><li><a href="/wiki/2360">2360</a></li>',
                       '<li><a href="/wiki/2361">2361</a></li>',
                       '<li><a href="/wiki/2370">2370</a></li></ul>'
                     ),
                     "Memory Beta Chronology: Recent Past" = index("1800"),
                     "Memory Beta Chronology: Far Future" = index("2500"),
                     NULL
      )
      if (is.null(html)) {
        allowed <- c("2360", "2361", "2370s", "1800", "2500",
                     "Billions of years ago", "Millions of years ago",
                     "Thousands of years ago")
        if (!page %in% allowed) stop("Unexpected fixture page: ", page)
        html <- year(page)
      }
      wiki_page(page, html)
    },
    .package = "rtrek"
  )

  x <- mb_timeline(2360)
  expect_named(x, c("events", "stories"))
  expect_named(x$events, c("period", "details"))
  expect_identical(x$events$details, "Event for 2360.")
  expect_named(
    x$stories,
    c("title", "title_url", "colleciton", "collection_url", "section",
      "context", "series", "date", "media", "notes", "image_url")
  )
  expect_identical(x$stories$title_url, "Fixture_story")
  expect_identical(x$stories$date, "2361")
  expect_identical(x$stories$notes, "A note")
  expect_identical(x$stories$media, "episode novelization")
  expect_identical(x$stories$image_url, "File:Cover.jpg")

  html <- mb_timeline(2360, html = TRUE)$events$details
  expect_true("<li>Event for 2360.</li>" %in% html)
  expect_false(any(grepl("Exclude this", html, fixed = TRUE)))

  expect_identical(mb_timeline(2360:2361)$events$period, c("2360", "2361"))
  expect_identical(mb_timeline("2360s")$events$period, c("2360", "2361"))
  expect_identical(mb_timeline("2370s")$events$period, "2370s")

  past <- mb_timeline("past")
  future <- mb_timeline("future")
  main <- mb_timeline("main")
  expect_identical(
    past$events$period,
    c("Billions of years ago", "Millions of years ago", "Thousands of years ago", "1800")
  )
  expect_identical(future$events$period, "2500")
  expect_identical(future$stories$title, "Index story for 2500")
  expect_true("Index story for 1800" %in% past$stories$title)
  expect_identical(main$events$period, c("2360", "2361", "2370s"))
  expect_identical(
    mb_timeline("complete")$events,
    dplyr::bind_rows(past$events, main$events, future$events)
  )
})
