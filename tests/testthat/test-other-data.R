test_that("transcripts select the right download and read both RDS shapes", {
  local_clear_cache(.st_transcripts)
  paths <- character()
  urls <- character()
  clean <- tibble::tibble(title = "Fixture episode", transcript = list(
    tibble::tibble(speaker = "Worf", dialogue = "A fixture line.")
  ))
  raw <- tibble::tibble(title = "Fixture episode",
                        transcript = list("Worf: A fixture line."))

  local_mocked_bindings(
    .rtrek_download = function(url, destfile, ...) {
      urls <<- c(urls, basename(url))
      paths <<- c(paths, destfile)
      saveRDS(if (basename(url) == "prepped.rds") clean else raw, destfile)
    },
    .package = "rtrek"
  )

  expect_identical(st_transcripts(), clean)
  expect_identical(st_transcripts("raw"), raw)
  expect_identical(st_transcripts("clean"), clean)
  expect_identical(urls, c("prepped.rds", "raw.rds"))
  expect_false(any(file.exists(paths)))
  expect_error(st_transcripts("unknown"), "'arg' should be one of", fixed = TRUE)
})

test_that("logos retrieve a PNG and honor the keep argument", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  local_mocked_bindings(
    .rtrek_download = function(url, destfile, ...) {
      expect_identical(basename(url), "fixture.png")
      png::writePNG(matrix(0.5, nrow = 2, ncol = 3), destfile)
    },
    .package = "rtrek"
  )

  url <- "https://fixture.invalid/fixture.gif"
  expect_true(inherits(st_logo(url), "ggplot"))
  expect_false(file.exists("fixture.png"))

  file <- file.path(dir, "saved.png")
  expect_true(inherits(st_logo(url, file = file, keep = TRUE), "ggplot"))
  expect_equal(dim(png::readPNG(file)), c(2, 3))
})
