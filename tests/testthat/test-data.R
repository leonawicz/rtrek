test_that("the dataset catalog points to loadable package data", {
  x <- st_datasets()

  expect_s3_class(x, "data.frame")
  expect_named(x, c("dataset", "description"))
  expect_identical(anyDuplicated(x$dataset), 0L)
  expect_true(all(nzchar(x$description)))
  expect_setequal(x$dataset, c(
    "stGeo", "stSpecies", "stTiles", "stBooks", "stSeries",
    "stapiEntities", "stLogos", "tlBooks", "tlEvents", "tlFootnotes"
  ))

  for (name in x$dataset) {
    data <- getExportedValue("rtrek", name)
    expect_s3_class(data, "data.frame")
    expect_gt(nrow(data), 0L)
  }
  expect_type(attr(stapiEntities, "ignored columns"), "character")
  expect_identical(anyDuplicated(stapiEntities$id), 0L)
})

test_that("the books helper sends the intended URL to the browser", {
  opened <- character()
  withr::local_options(list(browser = function(url) {
    opened <<- c(opened, url)
    invisible(NULL)
  }))

  st_books_wiki()
  expect_identical(opened, "https://en.wikipedia.org/wiki/List_of_Star_Trek_novels")
})
