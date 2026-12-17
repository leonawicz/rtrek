test_that("Memory Alpha advertises the supported portals", {
  x <- memory_alpha("portals")

  expect_named(x, c("id", "url"))
  expect_setequal(
    x$id, c("alternate", "people", "science", "series", "society", "technology")
  )
  expect_identical(anyDuplicated(x$id), 0L)
  expect_identical(
    x$url[x$id == "alternate"], "Portal:Narada_incursion_reality"
  )
  expect_error(memory_alpha("NOENDPOINT"), "Invalid endpoint: portal ID",
               fixed = TRUE)
})

test_that("Memory Alpha parses the non-series portal layouts", {
  local_clear_cache(ma_portal_df)
  filler <- "<table><tr><td>Layout</td></tr></table>"
  table <- function(html) paste0("<table><tr><td>", html, "</td></tr></table>")

  pages <- list(
    "Portal:Narada incursion reality" = paste0(
      strrep(filler, 4),
      table(paste0(
        "<span>People</span><b>Starfleet</b>",
        '<a href="/wiki/Christine_Chapel_(alternate_reality)">Christine Chapel</a>'
      ))
    ),
    "Portal:People" = paste0(
      strrep(filler, 2),
      table('<span>Species</span><a href="/wiki/Category:Klingons">Klingons</a>')
    ),
    "Portal:Science" = paste0(
      filler,
      table('<span>Disciplines</span><a href="/wiki/Anatomy">Anatomy</a>')
    ),
    "Portal:Society and Culture" = paste0(
      strrep(filler, 3),
      table(paste0(
        '<div><span>Empires</span>',
        '<a href="/wiki/Roman_Empire">Roman Empire</a></div>'
      )),
      strrep(filler, 3),
      table(paste0(
        '<div><span>Traditions</span>',
        '<a href="/wiki/Kolinahr">Kolinahr</a></div>'
      ))
    ),
    "Portal:Technology" = paste0(
      strrep(filler, 3),
      "<h2><span>Devices:</span></h2>",
      table('<a href="/wiki/Tricorder">Tricorder</a>')
    )
  )

  local_mocked_bindings(
    .mw_api = function(wiki, action, page, ...) {
      expect_identical(wiki, "alpha")
      expect_identical(action, "parse")
      if (is.null(pages[[page]])) stop("Unexpected fixture page: ", page)
      wiki_page(page, pages[[page]])
    },
    .package = "rtrek"
  )

  alternate <- memory_alpha("alternate")
  expect_named(alternate, c("id", "url", "group", "subgroup"))
  expect_identical(alternate$id, "Christine Chapel")
  expect_identical(alternate$group, "People")
  expect_identical(alternate$subgroup, "Starfleet")

  expected <- list(
    people = c(Klingons = "Species"),
    science = c(Anatomy = "Disciplines"),
    society = c("Roman Empire" = "Empires", Kolinahr = "Traditions"),
    technology = c(Tricorder = "Devices")
  )
  for (id in names(expected)) {
    x <- memory_alpha(id)
    expect_named(x, c("id", "url", "group"))
    expect_identical(stats::setNames(x$group, x$id), expected[[id]])
  }
})

test_that("Memory Alpha follows a portal through a category to an article", {
  local_clear_cache(ma_portal_df, ma_category_pages, ma_select)
  local_mocked_bindings(
    .mw_api = function(wiki, action, page = NULL, cmtitle = NULL, ...) {
      expect_identical(wiki, "alpha")
      if (identical(action, "query")) {
        expect_identical(cmtitle, "Category:Klingons")
        return(list(query = list(categorymembers = wiki_members("Azetbur"))))
      }
      expect_identical(action, "parse")
      if (identical(page, "Portal:People")) {
        return(wiki_page(page, paste0(
          strrep("<table><tr><td>Layout</td></tr></table>", 2),
          "<table><tr><td><span>Species</span>",
          '<a href="/wiki/Category:Klingons">Klingons</a></td></tr></table>'
        )))
      }
      expect_identical(page, "Azetbur")
      wiki_page(page, "<p>A Klingon chancellor.</p>")
    },
    .package = "rtrek"
  )

  expect_identical(
    memory_alpha("people/Klingons"),
    tibble::tibble(Klingons = "Azetbur", url = "Azetbur")
  )
  endpoint <- "people/Klingons/Azetbur"
  x <- memory_alpha(endpoint)
  expect_named(x, c("title", "content", "metadata", "categories"))
  expect_identical(x$title, "Azetbur")
  expect_s3_class(x$content[[1]], "xml_nodeset")
  expect_identical(rvest::html_text(x$content[[1]]), "A Klingon chancellor.")
  expect_error(memory_alpha("people/Klingons/NOCHARACTER"),
               "Invalid endpoint: NOCHARACTER", fixed = TRUE)
  expect_error(memory_alpha(paste0(endpoint, "/extra")),
               "is an article but `endpoint` does not terminate here",
               fixed = TRUE)
})
