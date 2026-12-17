test_that("Memory Beta advertises distinct category entry points", {
  x <- memory_beta("portals")

  expect_named(x, c("id", "url"))
  expect_identical(anyDuplicated(x$id), 0L)
  expect_true(all(startsWith(x$url, "Category:")))
  expect_true(all(c("books", "characters", "timeline") %in% x$id))
  expect_error(memory_beta("NOENDPOINT"), "Invalid endpoint: portal ID",
               fixed = TRUE)
})

test_that("Memory Beta follows category continuation and nested endpoints", {
  local_clear_cache(mb_category_pages, mb_select)
  token <- "page|123"
  local_mocked_bindings(
    .mw_api = function(wiki, action, page = NULL, cmtitle = NULL, ...) {
      expect_identical(wiki, "beta")
      args <- list(...)
      if (identical(action, "parse")) {
        expect_identical(page, "All That's Left")
        return(wiki_page(page, "<p>A novel.</p>"))
      }
      expect_identical(action, "query")
      expect_identical(args$list, "categorymembers")
      if (identical(cmtitle, "Category:Books")) {
        if (is.null(args$cmcontinue)) {
          return(list(
            query = list(categorymembers = wiki_members("Category:TOS novels")),
            continue = list(cmcontinue = token, continue = "-||")
          ))
        }
        expect_identical(args$cmcontinue, token)
        expect_identical(args$continue, "-||")
        return(list(query = list(categorymembers = wiki_members("Hardcover"))))
      }
      expect_identical(cmtitle, "Category:TOS novels")
      list(query = list(categorymembers = wiki_members("All That's Left")))
    },
    .package = "rtrek"
  )

  expect_identical(
    memory_beta("books"),
    tibble::tibble(books = c("TOS novels", "Hardcover"),
                   url = c("Category:TOS_novels", "Hardcover"))
  )
  endpoint <- "books/TOS novels/All That's Left"
  x <- memory_beta(endpoint)
  expect_named(x, c("title", "content", "metadata", "categories"))
  expect_identical(x$title, "All That's Left")
  expect_identical(rvest::html_text(x$content[[1]]), "A novel.")
  expect_error(memory_beta("books/NOBOOK"), "Invalid endpoint: NOBOOK",
               fixed = TRUE)
  expect_error(memory_beta(paste0(endpoint, "/extra")),
               "is an article but `endpoint` does not terminate here",
               fixed = TRUE)
})
